#!/usr/bin/env bash
exec python3 - "$@" <<'PY'
import argparse
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from urllib.parse import quote, urlsplit
import xml.etree.ElementTree as xml

REPO = '{http://linux.duke.edu/metadata/repo}'
COMMON = '{http://linux.duke.edu/metadata/common}'
METADATA_LIMIT = 64 * 1024 * 1024
ENV = {**os.environ, 'LC_ALL': 'C'}


class SeedError(Exception):
    pass


class RepositoryXML(xml.TreeBuilder):
    def doctype(self, name, pubid, system):
        raise SeedError('DTD is not allowed in repository metadata')


def download(source, href, output, max_size=None):
    args = ['curl', '--disable', '--fail', '--silent', '--show-error', '--globoff', '--proto', '=http,https',
            '--output', output]
    if max_size is not None:
        args += ['--max-filesize', str(max_size)]
    subprocess.run([*args, '--', f'{source}/{quote(href, safe="/")}'], check=True)


def parse(path):
    return xml.parse(path, parser=xml.XMLParser(target=RepositoryXML())).getroot()


def href_of(node, namespace, label):
    locations = node.findall(f'{namespace}location')
    href = locations[0].get('href', '') if len(locations) == 1 else ''
    if not href or any(part in ('.', '..') or not re.fullmatch(r'[A-Za-z0-9_+~^.\-]+', part)
                       for part in href.split('/')):
        raise SeedError(f'unsafe {label} location: {href!r}')
    return href


def checksum_of(node, tag, label):
    checksums = node.findall(tag)
    if len(checksums) == 1:
        algorithm = checksums[0].get('type')
        expected = (checksums[0].text or '').strip().lower()
        width = {'sha256': 64, 'sha384': 96, 'sha512': 128}.get(algorithm)
        if width and len(expected) == width and re.fullmatch('[0-9a-f]+', expected):
            return algorithm, expected
    raise SeedError(f'missing or unsupported {label} checksum')


def matches(path, checksum):
    algorithm, expected = checksum
    with path.open('rb') as stream:
        return hashlib.file_digest(stream, algorithm).hexdigest() == expected


def extract(blob, primary, href):
    cmd = {'.zst': 'zstd', '.gz': 'gzip', '.xz': 'xz'}.get(Path(href).suffix)
    if cmd is None:
        raise SeedError(f'unsupported primary metadata compression: {href}')
    with subprocess.Popen([cmd, '-dc', '--', blob], stdout=subprocess.PIPE) as process:
        try:
            remaining = METADATA_LIMIT
            with primary.open('wb') as output:
                while chunk := process.stdout.read(256 * 1024):
                    remaining -= len(chunk)
                    if remaining < 0:
                        raise SeedError('expanded primary metadata is too large')
                    output.write(chunk)
        except BaseException:
            process.kill()
            raise
        if process.wait():
            raise SeedError('primary metadata decompression failed')


def package_index(source, scratch):
    repomd, blob, primary = (scratch / name for name in ('repomd.xml', 'primary.compressed', 'primary.xml'))
    download(source, 'repodata/repomd.xml', repomd, METADATA_LIMIT)
    root = parse(repomd)
    entries = root.findall(f'{REPO}data[@type="primary"]')
    if root.tag != f'{REPO}repomd' or len(entries) != 1:
        raise SeedError('repomd must contain exactly one primary metadata entry')
    entry = entries[0]
    href = href_of(entry, REPO, 'primary metadata')
    if not href.startswith('repodata/'):
        raise SeedError(f'primary metadata must be under repodata/: {href!r}')
    download(source, href, blob, METADATA_LIMIT)
    if not matches(blob, checksum_of(entry, f'{REPO}checksum', 'primary metadata')):
        raise SeedError('primary metadata checksum mismatch')
    extract(blob, primary, href)
    if entry.find(f'{REPO}open-checksum') is not None:
        if not matches(primary, checksum_of(entry, f'{REPO}open-checksum', 'expanded primary metadata')):
            raise SeedError('expanded primary metadata checksum mismatch')
    root = parse(primary)
    if root.tag != f'{COMMON}metadata':
        raise SeedError('unexpected primary metadata document')
    packages = {}
    for package in root.findall(f'{COMMON}package'):
        href = href_of(package, COMMON, 'package')
        name = href.rsplit('/', 1)[-1]
        if not name.endswith('.rpm') or name.startswith('.') or len(name) > 255:
            raise SeedError(f'unsafe RPM basename: {name!r}')
        if name in packages:
            raise SeedError(f'duplicate package basename: {name}')
        packages[name] = href, checksum_of(package, f'{COMMON}checksum', name)
    if not packages:
        raise SeedError('no RPM packages found in primary metadata')
    return packages


def verify(rpmkeys, package):
    verified = subprocess.run([*rpmkeys, '-Kv', package], env=ENV, text=True, errors='replace',
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    digests = set()
    signers = []
    untrusted = False
    for line in verified.stdout.splitlines():
        match = re.fullmatch(r'\s+([^:]+)(?:: ([0-9a-fA-F]{40,64}))?: (\S+)(?: .*)?', line)
        if not match:
            if line.startswith((' ', '\t')) and re.search(r'\b(signature|digest)\b', line, re.I):
                return 'CORRUPT'
            continue
        label, fingerprint, status = match.groups()
        label, status = label.lower(), status.upper()
        if 'digest' in label:
            if status == 'OK':
                digests.add(label.split()[0])
            else:
                return 'CORRUPT'
        elif 'signature' in label:
            if status in ('NOKEY', 'NOTTRUSTED'):
                untrusted = True
            elif status == 'OK':
                key_id = re.search(r'\bkey id ([0-9a-f]{8,16})$', label)
                if fingerprint:
                    signers.append(fingerprint[-16:].upper())
                elif key_id:
                    signers.append(key_id[1].upper())
                else:
                    return 'CORRUPT'
            elif status != 'NOTFOUND':
                return 'CORRUPT'
    if not ('payload' in digests or 'md5' in digests):
        return 'CORRUPT'
    if untrusted:
        return 'UNTRUSTED'
    if verified.returncode:
        return 'CORRUPT'
    if signers:
        return 'SIGNED-OK ' + ','.join(dict.fromkeys(signers))
    return 'UNSIGNED'


def write_report(report, results):
    report.parent.mkdir(parents=True, exist_ok=True)
    stream = tempfile.NamedTemporaryFile(mode='w', dir=report.parent, delete=False)
    temporary = Path(stream.name)
    try:
        with stream:
            stream.writelines(f'{result}\t{name}\n' for name, result in results.items())
        temporary.replace(report)
    finally:
        temporary.unlink(missing_ok=True)


def seed(args, keys, scratch):
    packages = package_index(args.source.rstrip('/'), scratch)
    if (args.report == args.dest or
            (args.dest in args.report.parents and args.report.suffix.lower() == '.rpm') or
            args.report.resolve() in keys):
        raise SeedError('report must not replace a candidate RPM or pinned key')
    if args.quarantine_report:
        if (args.quarantine_report == args.dest or
                (args.dest in args.quarantine_report.parents and args.quarantine_report.suffix.lower() == '.rpm') or
                args.quarantine_report.resolve() in keys):
            raise SeedError('quarantine report must not replace a candidate RPM or pinned key')

    root, incoming = scratch / 'rpmroot', scratch / 'packages'
    root.mkdir()
    incoming.mkdir()
    rpmkeys = ['rpmkeys', '--root', root, '--define', '_dbpath /rpmdb',
               '--define', '_keyring rpmdb', '--define', '_pkgverify_level digest']
    for key in keys:
        subprocess.run([*rpmkeys, '--import', key], check=True, env=ENV)

    results = {}
    primary_checksums = {}
    for name, (href, checksum) in packages.items():
        primary_checksums[name] = checksum[1]
        package = incoming / name
        try:
            download(args.source.rstrip('/'), href, package)
            result = verify(rpmkeys, package) if matches(package, checksum) else 'CORRUPT'
        except subprocess.CalledProcessError:
            result = 'CORRUPT'
        if result == 'CORRUPT':
            print(f'seed-candidate: failed download or integrity check: {name}', file=sys.stderr)
        results[name] = result

    # Strict mode: fail on any UNTRUSTED or CORRUPT
    has_untrusted_or_corrupt = any(result in ('UNTRUSTED', 'CORRUPT') for result in results.values())

    for name, result in results.items():
        if result not in ('UNTRUSTED', 'CORRUPT') and os.path.lexists(args.dest / name):
            results[name] = 'KEPT-LOCAL'

    write_report(args.report, results)

    if args.report_only:
        # Only emit report, no moving. Always succeeds; fail-closed applies to admission only.
        return

    if args.best_effort:
        # Best-effort: admit SIGNED-OK and UNSIGNED, quarantine CORRUPT
        write_quarantine_report(args.quarantine_report, results, primary_checksums, incoming)
        args.dest.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix='.seed-', dir=args.dest) as staging:
            for name, result in results.items():
                if result not in ('SIGNED-OK', 'UNSIGNED') or result == 'KEPT-LOCAL':
                    continue
                partial = Path(staging) / name
                shutil.move(incoming / name, partial)
                try:
                    os.link(partial, args.dest / name)
                except FileExistsError:
                    results[name] = 'KEPT-LOCAL'
                partial.unlink()
        write_report(args.report, results)
        if 'UNSIGNED' in results.values():
            print('seed-candidate: UNSIGNED RPMs are for unsigned development only', file=sys.stderr)
        return

    # Strict mode (default): fail on any UNTRUSTED or CORRUPT
    if has_untrusted_or_corrupt:
        raise SeedError(f'no RPMs admitted; see {args.report}')

    args.dest.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.seed-', dir=args.dest) as staging:
        for name, result in results.items():
            if result == 'KEPT-LOCAL':
                continue
            partial = Path(staging) / name
            shutil.move(incoming / name, partial)
            try:
                os.link(partial, args.dest / name)
            except FileExistsError:
                results[name] = 'KEPT-LOCAL'
            partial.unlink()
    write_report(args.report, results)
    if 'UNSIGNED' in results.values():
        print('seed-candidate: UNSIGNED RPMs are for unsigned development only', file=sys.stderr)





def main():
    parser = argparse.ArgumentParser(prog='seed-candidate.sh', description='Seed a local development candidate from a verified repository.')
    parser.add_argument('--source', required=True)
    parser.add_argument('--dest', required=True, type=Path)
    parser.add_argument('--keys', required=True, metavar='KEYFILE[,KEYFILE…]')
    parser.add_argument('--report', required=True, type=Path)
    args = parser.parse_args()
    source = urlsplit(args.source)
    if source.scheme not in ('http', 'https') or not source.hostname or source.query or source.fragment or source.username is not None:
        parser.error('--source must be an HTTP(S) repository URL without credentials, query, or fragment')
    if not all(args.keys.split(',')):
        parser.error('--keys must contain a comma-separated list of key files')
    if args.best_effort and not args.quarantine_report:
        parser.error('--best-effort requires --quarantine-report')
    if args.report_only and args.best_effort:
        parser.error('--report-only and --best-effort are mutually exclusive')
    try:
        args.dest = args.dest.resolve()
        args.report = args.report.parent.resolve() / args.report.name
        keys = [Path(name).resolve() for name in args.keys.split(',')]
        if args.quarantine_report:
            args.quarantine_report = args.quarantine_report.parent.resolve() / args.quarantine_report.name
        with tempfile.TemporaryDirectory(prefix='maqui-seed-') as scratch:
            seed(args, keys, Path(scratch))
    except (SeedError, OSError, xml.ParseError, subprocess.CalledProcessError) as error:
        parser.exit(1, f'seed-candidate: {error}\n')


def write_quarantine_report(qreport, results, primary_checksums, incoming):
    qreport.parent.mkdir(parents=True, exist_ok=True)
    stream = tempfile.NamedTemporaryFile(mode='w', dir=qreport.parent, delete=False)
    temporary = Path(stream.name)
    try:
        with stream:
            for name, result in results.items():
                if result == 'CORRUPT':
                    primary = primary_checksums.get(name, 'unknown')
                    actual = 'download-failed'
                    pkg_path = incoming / name
                    if pkg_path.exists():
                        import hashlib
                        with pkg_path.open('rb') as f:
                            actual = hashlib.file_digest(f, 'sha256').hexdigest()
                    stream.write(f'QUARANTINE\t{name}\t{primary}\t{actual}\n')
        temporary.replace(qreport)
    finally:
        temporary.unlink(missing_ok=True)




main()
PY
