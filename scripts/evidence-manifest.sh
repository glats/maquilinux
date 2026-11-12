#!/usr/bin/env bash
# scripts/evidence-manifest.sh - JSON evidence manifest writer/validator/verifier
#
# Every stage exit (test, build, ship) records an evidence manifest (schema
# "maquilinux-evidence/1"). Promotion verifies that the exact tested bytes are
# the bytes being shipped; this tool writes, validates and verifies those
# manifests. It does not run builds, VMs or publications, and it is not wired
# into any workflow here.
#
# All JSON and hashing work is delegated to `python3 -I` (isolated mode, no
# user site-packages) using only the standard library (json, hashlib, re, os,
# sys, datetime, tempfile). No jq, no pip packages, no network.
#
# Usage:
#   evidence-manifest.sh init FILE --kind K --stage S --role R --arch A \
#       [--odd-task T] [--git-revision REV]
#   evidence-manifest.sh add-input FILE PATH [--name NAME]
#   evidence-manifest.sh add-artifact FILE PATH [--name NAME]
#   evidence-manifest.sh add-check FILE ID EXIT [--command STRING]
#   evidence-manifest.sh finalize FILE
#   evidence-manifest.sh validate FILE
#   evidence-manifest.sh verify FILE PATH...
#
# Exit codes: 0 success, 1 validation failure, 2 usage error. Diagnostics go
# to stderr. "Now" can be overridden with MQL_EVIDENCE_NOW (RFC 3339 UTC) for
# deterministic tests.

set -euo pipefail

usage() {
    cat >&2 <<'EOF'
Usage: evidence-manifest.sh <command> ...

Commands:
  init FILE --kind K --stage S --role R --arch A [--odd-task T] [--git-revision REV]
      Write a new manifest with started_at=now, empty lists, result "fail".
      --git-revision defaults to `git rev-parse HEAD` of the current directory.
  add-input FILE PATH [--name NAME]
      Hash PATH (sha256) and append an input entry; name defaults to PATH.
  add-artifact FILE PATH [--name NAME]
      Hash PATH (sha256) and record its size; name defaults to the basename.
  add-check FILE ID EXIT [--command STRING]
      Append a check result; EXIT is an integer 0-255.
  finalize FILE
      Set finished_at=now and result from the checks, then validate.
  validate FILE
      Full schema validation; prints one line per problem.
  verify FILE PATH...
      Validate, require result "pass", and require every PATH to match an
      artifact entry by sha256 and size.

Exit codes: 0 success, 1 validation failure, 2 usage error.
EOF
}

if [[ -z "${1:-}" ]]; then
    usage
    exit 2
fi

# Resolve python3 up front; fail clearly if it is missing.
PYTHON3="$(command -v python3 2>/dev/null || true)"
if [[ -z "$PYTHON3" ]]; then
    echo "evidence-manifest: python3 is required but was not found on PATH" >&2
    exit 2
fi

# run_python <argv...> - invoke the embedded Python with the given argv.
run_python() {
    "$PYTHON3" -I - "$@" <<'PYEOF'
import hashlib
import json
import os
import re
import sys
import tempfile
from datetime import datetime, timezone

SCHEMA = "maquilinux-evidence/1"
KINDS = ("test", "build", "ship")
STAGES = ("R1", "R2", "R3", "R4", "none")
ROLES = ("builder", "signer", "publisher", "qualifier")

SHA_RE = re.compile(r"^[0-9a-f]{64}$")
REV_RE = re.compile(r"^[0-9a-f]{40}$")
ARCH_RE = re.compile(r"^[a-z0-9_]+$")
CHECK_ID_RE = re.compile(r"^[a-z0-9][a-z0-9._-]*$")
# An mDNS host token: a word of letters/digits/hyphens ending in ".local".
MDNS_RE = re.compile(r"\b[A-Za-z0-9-]+\.local\b")
RFC3339_RE = re.compile(r"^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$")

TOP_LEVEL_KEYS = {
    "schema", "kind", "stage", "odd_task", "role", "arch", "git_revision",
    "started_at", "finished_at", "inputs", "artifacts", "checks", "result",
}


def fail(message, code=1):
    print("evidence-manifest: %s" % message, file=sys.stderr)
    sys.exit(code)


def usage_error(message):
    print("evidence-manifest: %s" % message, file=sys.stderr)
    sys.exit(2)


def parse_ts(value):
    if not isinstance(value, str) or not RFC3339_RE.match(value):
        return None
    try:
        return datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None


def now_utc():
    env = os.environ.get("MQL_EVIDENCE_NOW")
    if env:
        if parse_ts(env) is None:
            fail("MQL_EVIDENCE_NOW is not a valid RFC 3339 UTC timestamp: %s" % env)
        return env
    return datetime.now(timezone.utc).isoformat().replace("+00:00", "Z")


def load(path):
    try:
        with open(path, "r", encoding="utf-8") as fh:
            return json.load(fh)
    except FileNotFoundError:
        fail("no such manifest: %s" % path)
    except json.JSONDecodeError as exc:
        fail("invalid JSON in %s: %s" % (path, exc))


def atomic_write(path, data):
    directory = os.path.dirname(os.path.abspath(path)) or "."
    fd, tmp = tempfile.mkstemp(dir=directory, prefix=".evidence-", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(data, fh, indent=2)
            fh.write("\n")
            fh.flush()
            os.fsync(fh.fileno())
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


def sha256_file(path):
    digest = hashlib.sha256()
    try:
        with open(path, "rb") as fh:
            for chunk in iter(lambda: fh.read(65536), b""):
                digest.update(chunk)
    except FileNotFoundError:
        fail("no such file: %s" % path)
    except OSError as exc:
        fail("cannot read %s: %s" % (path, exc))
    return digest.hexdigest()


def walk_strings(obj):
    if isinstance(obj, str):
        yield obj
    elif isinstance(obj, dict):
        for value in obj.values():
            yield from walk_strings(value)
    elif isinstance(obj, list):
        for value in obj:
            yield from walk_strings(value)


def validate(obj):
    problems = []
    if not isinstance(obj, dict):
        return ["manifest is not a JSON object"]

    for key in obj:
        if key not in TOP_LEVEL_KEYS:
            problems.append("unknown top-level key: %s" % key)

    # Required string fields with per-field constraints.
    def require_string(key):
        if key not in obj:
            problems.append("missing field: %s" % key)
            return None
        value = obj[key]
        if not isinstance(value, str):
            problems.append("field %s must be a string" % key)
            return None
        return value

    schema = require_string("schema")
    if schema is not None and schema != SCHEMA:
        problems.append("schema must be %r" % SCHEMA)

    kind = require_string("kind")
    if kind is not None and kind not in KINDS:
        problems.append("kind must be one of %s" % (KINDS,))

    stage = require_string("stage")
    if stage is not None and stage not in STAGES:
        problems.append("stage must be one of %s" % (STAGES,))

    if "odd_task" in obj and not isinstance(obj["odd_task"], str):
        problems.append("odd_task must be a string")

    role = require_string("role")
    if role is not None and role not in ROLES:
        problems.append("role must be one of %s" % (ROLES,))

    arch = require_string("arch")
    if arch is not None and not ARCH_RE.match(arch):
        problems.append("arch must match ^[a-z0-9_]+$")

    revision = require_string("git_revision")
    if revision is not None and not REV_RE.match(revision):
        problems.append("git_revision must be 40 lowercase hex characters")

    started = require_string("started_at")
    started_dt = parse_ts(started) if isinstance(started, str) else None
    if started is not None and started_dt is None:
        problems.append("started_at must be an RFC 3339 UTC timestamp")

    finished = require_string("finished_at")
    finished_dt = parse_ts(finished) if isinstance(finished, str) else None
    if finished is not None and finished_dt is None:
        problems.append("finished_at must be an RFC 3339 UTC timestamp")
    if started_dt is not None and finished_dt is not None \
            and finished_dt < started_dt:
        problems.append("finished_at must not be before started_at")

    result = require_string("result")
    if result is not None and result not in ("pass", "fail"):
        problems.append("result must be 'pass' or 'fail'")

    # List fields.
    def check_name_list(key, has_size):
        names = set()
        if key not in obj:
            problems.append("missing field: %s" % key)
            return
        value = obj[key]
        if not isinstance(value, list):
            problems.append("field %s must be a list" % key)
            return
        for index, entry in enumerate(value):
            where = "%s[%d]" % (key, index)
            if not isinstance(entry, dict):
                problems.append("%s must be an object" % where)
                continue
            name = entry.get("name")
            if not isinstance(name, str) or name == "":
                problems.append("%s.name must be a non-empty string" % where)
            elif name in names:
                problems.append("%s.name is duplicated: %s" % (key, name))
            else:
                names.add(name)
            sha = entry.get("sha256")
            if not isinstance(sha, str) or not SHA_RE.match(sha):
                problems.append("%s.sha256 must be 64 lowercase hex characters" % where)
            if has_size:
                size = entry.get("size")
                if isinstance(size, bool) or not isinstance(size, int) or size < 0:
                    problems.append("%s.size must be a non-negative integer" % where)

    check_name_list("inputs", has_size=False)
    check_name_list("artifacts", has_size=True)

    # Checks: non-empty, unique ids matching the pattern, exit 0-255.
    if "checks" not in obj:
        problems.append("missing field: checks")
    elif not isinstance(obj["checks"], list):
        problems.append("field checks must be a list")
    elif not obj["checks"]:
        problems.append("checks must contain at least one check")
    else:
        seen = set()
        exits = []
        for index, entry in enumerate(obj["checks"]):
            where = "checks[%d]" % index
            if not isinstance(entry, dict):
                problems.append("%s must be an object" % where)
                continue
            check_id = entry.get("id")
            if not isinstance(check_id, str) or not CHECK_ID_RE.match(check_id):
                problems.append("%s.id must match ^[a-z0-9][a-z0-9._-]*$" % where)
            elif check_id in seen:
                problems.append("checks.id is duplicated: %s" % check_id)
            else:
                seen.add(check_id)
            command = entry.get("command")
            if not isinstance(command, str):
                problems.append("%s.command must be a string" % where)
            exit_code = entry.get("exit")
            if isinstance(exit_code, bool) or not isinstance(exit_code, int) \
                    or exit_code < 0 or exit_code > 255:
                problems.append("%s.exit must be an integer 0-255" % where)
            elif exit_code == 0:
                exits.append(True)
            else:
                exits.append(False)

        # result pass iff every check exit is 0.
        if result == "pass":
            if any(not ok for ok in exits):
                problems.append("result is pass but a check exit is non-zero")
        elif result == "fail":
            if exits and all(ok for ok in exits):
                problems.append("result is fail but every check exit is 0")

    # No field value may carry an mDNS host token.
    for string in walk_strings(obj):
        if MDNS_RE.search(string):
            problems.append("a field value contains an mDNS host token")
            break

    return problems


def cmd_init(args):
    if len(args) != 7:
        usage_error("init expects FILE KIND STAGE ROLE ARCH ODD_TASK GIT_REVISION")
    path, kind, stage, role, arch, odd_task, revision = args
    if not kind or not stage or not role or not arch:
        usage_error("init requires --kind, --stage, --role and --arch")
    manifest = {
        "schema": SCHEMA,
        "kind": kind,
        "stage": stage,
        "role": role,
        "arch": arch,
        "git_revision": revision,
        "started_at": now_utc(),
        "inputs": [],
        "artifacts": [],
        "checks": [],
        "result": "fail",
    }
    if odd_task:
        manifest["odd_task"] = odd_task
    atomic_write(path, manifest)


def cmd_add(args, is_artifact):
    if len(args) != 3:
        usage_error("add-%s expects FILE PATH NAME" % ("artifact" if is_artifact else "input"))
    path, source, name = args
    if not name:
        name = os.path.basename(source) if is_artifact else source
    manifest = load(path)
    if not isinstance(manifest, dict):
        fail("%s is not a JSON object" % path)
    entries = manifest.setdefault("artifacts" if is_artifact else "inputs", [])
    if any(entry.get("name") == name for entry in entries):
        fail("duplicate %s name: %s" % ("artifact" if is_artifact else "input", name))
    entry = {"name": name, "sha256": sha256_file(source)}
    if is_artifact:
        entry["size"] = os.path.getsize(source)
    entries.append(entry)
    atomic_write(path, manifest)


def cmd_add_check(args):
    if len(args) != 4:
        usage_error("add-check expects FILE ID EXIT COMMAND")
    path, check_id, exit_arg, command = args
    if not CHECK_ID_RE.match(check_id):
        usage_error("check id must match ^[a-z0-9][a-z0-9._-]*$")
    try:
        exit_code = int(exit_arg)
    except ValueError:
        usage_error("EXIT must be an integer 0-255, got: %s" % exit_arg)
    if exit_code < 0 or exit_code > 255:
        usage_error("EXIT must be an integer 0-255, got: %s" % exit_arg)
    manifest = load(path)
    if not isinstance(manifest, dict):
        fail("%s is not a JSON object" % path)
    checks = manifest.setdefault("checks", [])
    if any(entry.get("id") == check_id for entry in checks):
        fail("duplicate check id: %s" % check_id)
    checks.append({"id": check_id, "command": command, "exit": exit_code})
    atomic_write(path, manifest)


def cmd_finalize(args):
    if len(args) != 1:
        usage_error("finalize expects FILE")
    path = args[0]
    manifest = load(path)
    if not isinstance(manifest, dict):
        fail("%s is not a JSON object" % path)
    checks = manifest.get("checks", [])
    if not checks:
        fail("refusing to finalize a manifest with zero checks")
    exits = [entry.get("exit") for entry in checks]
    manifest["finished_at"] = now_utc()
    manifest["result"] = "pass" if all(code == 0 for code in exits) else "fail"
    atomic_write(path, manifest)
    problems = validate(load(path))
    if problems:
        for problem in problems:
            print("evidence-manifest: %s" % problem, file=sys.stderr)
        sys.exit(1)


def cmd_validate(args):
    if len(args) != 1:
        usage_error("validate expects FILE")
    problems = validate(load(args[0]))
    for problem in problems:
        print("evidence-manifest: %s" % problem, file=sys.stderr)
    sys.exit(1 if problems else 0)


def cmd_verify(args):
    if len(args) < 1:
        usage_error("verify expects FILE PATH...")
    path = args[0]
    paths = args[1:]
    manifest = load(path)
    problems = validate(manifest)
    if problems:
        for problem in problems:
            print("evidence-manifest: %s" % problem, file=sys.stderr)
        sys.exit(1)
    if manifest["result"] != "pass":
        fail("manifest result is %r, not 'pass'" % manifest["result"])
    artifacts = manifest.get("artifacts", [])
    failures = []
    for source in paths:
        digest = sha256_file(source)
        size = os.path.getsize(source)
        match = [a for a in artifacts
                 if a.get("sha256") == digest and a.get("size") == size]
        if not match:
            failures.append("unlisted or mismatched artifact: %s" % source)
    if failures:
        for message in failures:
            print("evidence-manifest: %s" % message, file=sys.stderr)
        sys.exit(1)


def main():
    mode = sys.argv[1]
    args = sys.argv[2:]
    if mode == "init":
        cmd_init(args)
    elif mode == "add-input":
        cmd_add(args, is_artifact=False)
    elif mode == "add-artifact":
        cmd_add(args, is_artifact=True)
    elif mode == "add-check":
        cmd_add_check(args)
    elif mode == "finalize":
        cmd_finalize(args)
    elif mode == "validate":
        cmd_validate(args)
    elif mode == "verify":
        cmd_verify(args)
    else:
        usage_error("unknown command: %s" % mode)


if __name__ == "__main__":
    main()
PYEOF
}

# --- Bash-side option parsing and dispatch -------------------------------

cmd="${1:-}"
shift || true

case "$cmd" in
    init)
        file=""
        kind=""
        stage=""
        role=""
        arch=""
        odd_task=""
        git_revision=""
        while [ $# -gt 0 ]; do
            case "$1" in
                --kind) kind="${2:-}"; shift 2 ;;
                --stage) stage="${2:-}"; shift 2 ;;
                --role) role="${2:-}"; shift 2 ;;
                --arch) arch="${2:-}"; shift 2 ;;
                --odd-task) odd_task="${2:-}"; shift 2 ;;
                --git-revision) git_revision="${2:-}"; shift 2 ;;
                --*)
                    echo "evidence-manifest: unknown option: $1" >&2
                    exit 2
                    ;;
                *)
                    if [ -z "$file" ]; then
                        file="$1"
                    else
                        echo "evidence-manifest: unexpected argument: $1" >&2
                        exit 2
                    fi
                    shift
                    ;;
            esac
        done
        [ -n "$file" ] || { echo "evidence-manifest: init requires FILE" >&2; exit 2; }
        [ -n "$kind" ] || { echo "evidence-manifest: init requires --kind" >&2; exit 2; }
        [ -n "$stage" ] || { echo "evidence-manifest: init requires --stage" >&2; exit 2; }
        [ -n "$role" ] || { echo "evidence-manifest: init requires --role" >&2; exit 2; }
        [ -n "$arch" ] || { echo "evidence-manifest: init requires --arch" >&2; exit 2; }
        if [ -z "$git_revision" ]; then
            if ! git_revision="$(git rev-parse HEAD 2>/dev/null)"; then
                echo "evidence-manifest: cannot resolve git revision; pass --git-revision explicitly" >&2
                exit 1
            fi
        fi
        run_python init "$file" "$kind" "$stage" "$role" "$arch" "$odd_task" "$git_revision"
        ;;

    add-input|add-artifact)
        file=""
        source=""
        name=""
        while [ $# -gt 0 ]; do
            case "$1" in
                --name) name="${2:-}"; shift 2 ;;
                --*)
                    echo "evidence-manifest: unknown option: $1" >&2
                    exit 2
                    ;;
                *)
                    if [ -z "$file" ]; then
                        file="$1"
                    elif [ -z "$source" ]; then
                        source="$1"
                    else
                        echo "evidence-manifest: unexpected argument: $1" >&2
                        exit 2
                    fi
                    shift
                    ;;
            esac
        done
        [ -n "$file" ] || { echo "evidence-manifest: $cmd requires FILE" >&2; exit 2; }
        [ -n "$source" ] || { echo "evidence-manifest: $cmd requires PATH" >&2; exit 2; }
        run_python "$cmd" "$file" "$source" "$name"
        ;;

    add-check)
        file=""
        check_id=""
        exit_code=""
        command=""
        while [ $# -gt 0 ]; do
            case "$1" in
                --command) command="${2:-}"; shift 2 ;;
                --*)
                    echo "evidence-manifest: unknown option: $1" >&2
                    exit 2
                    ;;
                *)
                    if [ -z "$file" ]; then
                        file="$1"
                    elif [ -z "$check_id" ]; then
                        check_id="$1"
                    elif [ -z "$exit_code" ]; then
                        exit_code="$1"
                    else
                        echo "evidence-manifest: unexpected argument: $1" >&2
                        exit 2
                    fi
                    shift
                    ;;
            esac
        done
        [ -n "$file" ] || { echo "evidence-manifest: add-check requires FILE" >&2; exit 2; }
        [ -n "$check_id" ] || { echo "evidence-manifest: add-check requires ID" >&2; exit 2; }
        [ -n "$exit_code" ] || { echo "evidence-manifest: add-check requires EXIT" >&2; exit 2; }
        run_python add-check "$file" "$check_id" "$exit_code" "$command"
        ;;

    finalize|validate|verify)
        [ $# -ge 1 ] || { echo "evidence-manifest: $cmd requires FILE" >&2; exit 2; }
        run_python "$cmd" "$@"
        ;;

    help|-h|--help)
        usage
        exit 0
        ;;

    *)
        echo "evidence-manifest: unknown command: $cmd" >&2
        usage
        exit 2
        ;;
esac
