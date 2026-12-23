import json
import os
import re
import subprocess

TARGET_KEY = "maqui.install_target_serial"
LIVE_MOUNT = "/run/initramfs/live"
EFI_SYSFS = "/sys/firmware/efi/efivars"
MIN_DISK_BYTES = 30 * 1024 ** 3
ESP_BYTES = 512 * 1024 ** 2
SERIAL_RE = re.compile(r"^[A-Za-z0-9._-]{4,64}$")
IGNORED_NAME_RE = re.compile(r"^/dev/(zram|ram|fd)[0-9]*$")
LSBLK_COLUMNS = "NAME,PKNAME,TYPE,RO,SIZE,FSTYPE,MOUNTPOINTS,SERIAL,PTTYPE"
GS_KEYS = (
    "partitionChoices",
    "firmwareType",
    "efiSystemPartition",
    "efiSystemPartitionSize_i",
    "defaultFileSystemType",
    "defaultPartitionTableType",
    "enableLuksAutomatedPartitioning",
    "luksPassphrase",
    "createHybridBootloaderLayout",
    "armInstall",
)


def pretty_name():
    return "Checking the installation target"


def truthy(value):
    return str(value).strip().lower() in ("1", "true", "yes")


def cmdline_serial(cmdline):
    found = [
        token.split("=", 1)[1]
        for token in cmdline.split()
        if token.startswith(TARGET_KEY + "=")
    ]
    if len(found) != 1 or not SERIAL_RE.match(found[0]):
        return None
    return found[0]


def gs_refusals(gs):
    refusals = []
    choices = gs.get("partitionChoices")
    if not isinstance(choices, dict) or choices.get("install") != "erase":
        refusals.append("install-choice-not-erase")
    if not isinstance(choices, dict) or choices.get("swap") != "none":
        refusals.append("swap-choice-not-none")
    if gs.get("firmwareType") != "efi":
        refusals.append("firmware-not-efi")
    if gs.get("efiSystemPartition") != "/boot/efi":
        refusals.append("esp-mountpoint")
    if gs.get("efiSystemPartitionSize_i") != ESP_BYTES:
        refusals.append("esp-size")
    if gs.get("defaultFileSystemType") != "ext4":
        refusals.append("root-filesystem")
    if gs.get("defaultPartitionTableType") != "gpt":
        refusals.append("partition-table")
    if gs.get("enableLuksAutomatedPartitioning") is not False:
        refusals.append("luks-enabled")
    if gs.get("luksPassphrase"):
        refusals.append("luks-passphrase")
    if gs.get("createHybridBootloaderLayout") is not False:
        refusals.append("hybrid-layout")
    if gs.get("armInstall") is not False:
        refusals.append("arm-install")
    return refusals


class Tree:
    def __init__(self, lsblk, loops):
        self.nodes = {}
        self.parents = {}
        self.children = {}
        for top in lsblk.get("blockdevices", []):
            self._add(top, None)
        for loop in loops.get("loopdevices", []):
            node = self.nodes.get(loop.get("name"))
            if node is not None:
                node["back-file"] = loop.get("back-file") or ""

    def _add(self, dev, parent):
        path = dev["name"]
        node = self.nodes.setdefault(path, {})
        node.update(dev)
        node["mountpoints"] = [m for m in (dev.get("mountpoints") or []) if m]
        node["ro"] = truthy(dev.get("ro"))
        node["size"] = int(dev.get("size") or 0)
        self.parents.setdefault(path, set())
        self.children.setdefault(path, set())
        if parent is not None:
            self.parents[path].add(parent)
            self.children[parent].add(path)
        for child in dev.get("children") or []:
            self._add(child, path)

    def ancestors(self, path):
        seen = set()
        todo = list(self.parents.get(path, ()))
        while todo:
            current = todo.pop()
            if current not in seen:
                seen.add(current)
                todo.extend(self.parents.get(current, ()))
        return seen

    def descendants(self, path):
        seen = set()
        todo = list(self.children.get(path, ()))
        while todo:
            current = todo.pop()
            if current not in seen:
                seen.add(current)
                todo.extend(self.children.get(current, ()))
        return seen

    def closure(self, path):
        base = {path} | self.ancestors(path)
        result = set(base)
        for member in base:
            result |= self.descendants(member)
        return result

    def under(self, filename, mountpoints):
        return any(
            filename == mp or filename.startswith(mp.rstrip("/") + "/")
            for mp in mountpoints
            if mp != "/"
        )

    def live_set(self, live_source):
        if live_source not in self.nodes:
            return None
        live = self.closure(live_source)
        for path, node in self.nodes.items():
            if "/" in node["mountpoints"]:
                live |= self.closure(path)
        changed = True
        while changed:
            changed = False
            mountpoints = [mp for p in live for mp in self.nodes[p]["mountpoints"]]
            for path, node in self.nodes.items():
                backing = node.get("back-file") or ""
                if path in live or node.get("type") != "loop" or not backing:
                    continue
                if self.under(backing, mountpoints):
                    live |= self.closure(path)
                    changed = True
        return live

    def holds_iso9660(self, path):
        members = {path} | self.descendants(path)
        return any(self.nodes[m].get("fstype") == "iso9660" for m in members)

    def candidates(self, live):
        found = []
        for path, node in self.nodes.items():
            if path in live or node.get("type") == "part":
                continue
            if IGNORED_NAME_RE.match(path) or self.holds_iso9660(path):
                continue
            found.append(path)
        return sorted(found)


def system_refusals(tree, live_source, serial, efi_present):
    refusals = []
    if not efi_present:
        refusals.append("efi-variables-absent")
    live = tree.live_set(live_source)
    if live is None:
        refusals.append("live-source-unknown")
        return refusals
    found = tree.candidates(live)
    if not found:
        refusals.append("no-candidate-disk")
        return refusals
    if len(found) > 1:
        refusals.append("ambiguous-candidates:" + ",".join(found))
        return refusals
    target = found[0]
    node = tree.nodes[target]
    if node.get("type") != "disk":
        refusals.append("target-not-disk")
    if not serial or node.get("serial") != serial:
        refusals.append("target-identity-mismatch")
    if node["ro"]:
        refusals.append("target-read-only")
    if node["size"] < MIN_DISK_BYTES:
        refusals.append("target-too-small")
    related = tree.ancestors(target) | tree.descendants(target)
    if related & live:
        refusals.append("live-overlap")
    subtree = {target} | tree.descendants(target)
    if any(tree.nodes[m]["mountpoints"] for m in subtree):
        refusals.append("target-mounted")
    if tree.children[target] or node.get("pttype") or node.get("fstype"):
        refusals.append("target-not-blank")
    return refusals


def evaluate(gs, cmdline, lsblk, loops, live_source, efi_present):
    refusals = gs_refusals(gs)
    serial = cmdline_serial(cmdline)
    if serial is None:
        refusals.append("target-identity-missing")
    refusals.extend(system_refusals(Tree(lsblk, loops), live_source, serial, efi_present))
    return refusals


def collect_system():
    with open("/proc/cmdline", encoding="utf-8") as handle:
        cmdline = handle.read()
    lsblk = json.loads(
        subprocess.run(
            ["lsblk", "-J", "-b", "-p", "-o", LSBLK_COLUMNS],
            check=True,
            capture_output=True,
            text=True,
            timeout=30,
        ).stdout
    )
    loops = json.loads(
        subprocess.run(
            ["losetup", "-J", "-l", "-O", "NAME,BACK-FILE"],
            check=True,
            capture_output=True,
            text=True,
            timeout=30,
        ).stdout
    )
    live = subprocess.run(
        ["findmnt", "-n", "-o", "SOURCE", "--mountpoint", LIVE_MOUNT],
        capture_output=True,
        text=True,
        timeout=30,
    )
    live_source = live.stdout.strip() if live.returncode == 0 else ""
    return cmdline, lsblk, loops, live_source, os.path.isdir(EFI_SYSFS)


def run():
    import libcalamares

    gs = {}
    for key in GS_KEYS:
        if libcalamares.globalstorage.contains(key):
            gs[key] = libcalamares.globalstorage.value(key)
    try:
        cmdline, lsblk, loops, live_source, efi_present = collect_system()
        refusals = evaluate(gs, cmdline, lsblk, loops, live_source, efi_present)
    except Exception as error:
        refusals = ["inspection-failed:" + type(error).__name__]
    if not refusals:
        libcalamares.utils.debug("maqui-diskguard: target accepted")
        return None
    libcalamares.utils.warning("maqui-diskguard refused: " + " ".join(refusals))
    return (
        "Installation refused",
        "The installation target did not pass the safety checks, and no disk was changed: "
        + ", ".join(refusals),
    )
