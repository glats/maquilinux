import copy
import importlib.util
import json
import pathlib
import sys
import types
import unittest

ROOT = pathlib.Path(__file__).resolve().parent.parent
FIX = ROOT / "tests" / "fixtures" / "calamares-diskguard"
SPEC = importlib.util.spec_from_file_location(
    "diskguard", ROOT / "SOURCES" / "calamares-maqui-diskguard.py"
)
guard = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(guard)

SERIAL = "MAQUITARGET0001"
CMDLINE = "quiet rd.live.image maqui.install_target_serial=" + SERIAL
GS_OK = {
    "partitionChoices": {"install": "erase", "swap": "none"},
    "firmwareType": "efi",
    "efiSystemPartition": "/boot/efi",
    "efiSystemPartitionSize_i": 512 * 1024 ** 2,
    "defaultFileSystemType": "ext4",
    "defaultPartitionTableType": "gpt",
    "enableLuksAutomatedPartitioning": False,
    "luksPassphrase": "",
    "createHybridBootloaderLayout": False,
    "armInstall": False,
}
GiB = 1024 ** 3


def load(name):
    return json.loads((FIX / name).read_text())


def source(name):
    return (FIX / name).read_text().strip()


def find(devices, path):
    for dev in devices:
        if dev["name"] == path:
            return dev
        found = find(dev.get("children") or [], path)
        if found:
            return found
    return None


def disk(name, serial, size=20 * GiB, **extra):
    node = {
        "name": name,
        "pkname": None,
        "type": "disk",
        "ro": False,
        "size": size,
        "fstype": None,
        "mountpoints": [],
        "serial": serial,
        "pttype": None,
    }
    node.update(extra)
    return node


class Base(unittest.TestCase):
    def setUp(self):
        self.lsblk = load("cdrom-live.lsblk.json")
        self.loops = load("live.losetup.json")
        self.live = source("cdrom-live.source")

    def check(self, gs=None, cmdline=CMDLINE, efi=True, live=None):
        return guard.evaluate(
            GS_OK if gs is None else gs,
            cmdline,
            self.lsblk,
            self.loops,
            self.live if live is None else live,
            efi,
        )

    def refused(self, needle, **kwargs):
        result = self.check(**kwargs)
        self.assertTrue(
            any(needle in item for item in result), "%s not in %s" % (needle, result)
        )

    def target(self):
        return find(self.lsblk["blockdevices"], "/dev/vda")

    def add_top(self, node):
        self.lsblk["blockdevices"].append(node)


class Accepts(Base):
    def test_cdrom_live_with_one_blank_target(self):
        self.assertEqual(self.check(), [])

    def test_usb_live_with_separate_blank_target(self):
        self.lsblk = load("usb-live.lsblk.json")
        self.live = source("usb-live.source")
        self.assertEqual(self.check(), [])

    def test_live_loop_stack_is_not_a_candidate(self):
        tree = guard.Tree(self.lsblk, self.loops)
        live = tree.live_set(self.live)
        self.assertEqual(tree.candidates(live), ["/dev/vda"])


class Identity(Base):
    def test_missing_identity(self):
        self.refused("target-identity-missing", cmdline="quiet")

    def test_duplicate_identity_is_ambiguous(self):
        self.refused(
            "target-identity-missing",
            cmdline=CMDLINE + " maqui.install_target_serial=OTHERSERIAL1",
        )

    def test_malformed_identity(self):
        self.refused(
            "target-identity-missing",
            cmdline="maqui.install_target_serial=a;rm -rf",
        )
        self.refused("target-identity-missing", cmdline="maqui.install_target_serial=x")

    def test_wrong_serial_refused(self):
        self.refused(
            "target-identity-mismatch",
            cmdline="maqui.install_target_serial=SOMEOTHERDISK1",
        )

    def test_target_without_serial_refused(self):
        self.target()["serial"] = None
        self.refused("target-identity-mismatch")


class SelectionPolicy(Base):
    def test_each_global_storage_rule(self):
        cases = {
            "install-choice-not-erase": ("partitionChoices", {"install": "manual", "swap": "none"}),
            "swap-choice-not-none": ("partitionChoices", {"install": "erase", "swap": "small"}),
            "firmware-not-efi": ("firmwareType", "bios"),
            "esp-mountpoint": ("efiSystemPartition", "/boot"),
            "esp-size": ("efiSystemPartitionSize_i", 300 * 1024 ** 2),
            "root-filesystem": ("defaultFileSystemType", "btrfs"),
            "partition-table": ("defaultPartitionTableType", "msdos"),
            "luks-enabled": ("enableLuksAutomatedPartitioning", True),
            "luks-passphrase": ("luksPassphrase", "obscured"),
            "hybrid-layout": ("createHybridBootloaderLayout", True),
            "arm-install": ("armInstall", True),
        }
        for code, (key, value) in cases.items():
            with self.subTest(code):
                gs = copy.deepcopy(GS_OK)
                gs[key] = value
                self.refused(code, gs=gs)

    def test_missing_global_storage_keys_fail_closed(self):
        for key in GS_OK:
            if key == "luksPassphrase":
                continue
            with self.subTest(key):
                gs = copy.deepcopy(GS_OK)
                del gs[key]
                self.assertTrue(self.check(gs=gs))

    def test_efi_variables_required(self):
        self.refused("efi-variables-absent", efi=False)


class LiveMedium(Base):
    def test_unknown_live_source(self):
        for value in ("", "tmpfs", "/dev/nonexistent"):
            with self.subTest(value):
                self.refused("live-source-unknown", live=value)

    def test_only_live_disk_present_has_no_candidate(self):
        self.lsblk = load("usb-live.lsblk.json")
        self.live = source("usb-live.source")
        self.lsblk["blockdevices"] = [
            d for d in self.lsblk["blockdevices"] if d["name"] != "/dev/vda"
        ]
        self.refused("no-candidate-disk", cmdline="maqui.install_target_serial=USBLIVE0001")

    def test_live_disk_serial_never_matches(self):
        self.lsblk = load("usb-live.lsblk.json")
        self.live = source("usb-live.source")
        self.refused("target-identity-mismatch", cmdline="maqui.install_target_serial=USBLIVE0001")

    def test_device_spanning_target_and_live_disk(self):
        self.lsblk = load("usb-live.lsblk.json")
        self.live = source("usb-live.source")
        span = {
            "name": "/dev/mapper/span",
            "pkname": "/dev/vda",
            "type": "dm",
            "ro": False,
            "size": GiB,
            "fstype": None,
            "mountpoints": [],
            "serial": None,
            "pttype": None,
        }
        find(self.lsblk["blockdevices"], "/dev/vda").setdefault("children", []).append(span)
        find(self.lsblk["blockdevices"], "/dev/sda2").setdefault("children", []).append(span)
        self.refused("live-overlap")

    def test_loop_backed_outside_live_mount_is_a_candidate(self):
        self.lsblk["blockdevices"].append(
            {
                "name": "/dev/loop7",
                "pkname": None,
                "type": "loop",
                "ro": False,
                "size": GiB,
                "fstype": None,
                "mountpoints": [],
                "serial": None,
                "pttype": None,
            }
        )
        self.loops["loopdevices"].append({"name": "/dev/loop7", "back-file": "/home/user/disk.img"})
        self.refused("ambiguous-candidates")


class Ambiguity(Base):
    def test_second_blank_disk(self):
        self.add_top(disk("/dev/vdb", "SECONDDISK0001"))
        self.refused("ambiguous-candidates:/dev/vda,/dev/vdb")

    def test_extra_disk_even_if_read_only(self):
        self.add_top(disk("/dev/vdb", "ROFLASH00001", ro=True))
        self.refused("ambiguous-candidates")

    def test_extra_nvme_with_data(self):
        self.add_top(disk("/dev/nvme0n1", "NVME0000001", pttype="gpt", mountpoints=[]))
        self.refused("ambiguous-candidates")

    def test_volume_manager_node_is_a_candidate(self):
        self.add_top(
            {
                "name": "/dev/mapper/vg-root",
                "pkname": None,
                "type": "lvm",
                "ro": False,
                "size": 10 * GiB,
                "fstype": "ext4",
                "mountpoints": [],
                "serial": None,
                "pttype": None,
            }
        )
        self.refused("ambiguous-candidates")

    def test_empty_optical_drive_is_a_candidate(self):
        self.add_top(disk("/dev/sr2", "EMPTYDRIVE001", type="rom", ro=True, size=0))
        self.refused("ambiguous-candidates")


class TargetState(Base):
    def child(self, name, **extra):
        node = {
            "name": name,
            "pkname": "/dev/vda",
            "type": "part",
            "ro": False,
            "size": GiB,
            "fstype": "ext4",
            "mountpoints": [],
            "serial": None,
            "pttype": None,
        }
        node.update(extra)
        self.target().setdefault("children", []).append(node)
        return node

    def test_mounted_descendant(self):
        self.child("/dev/vda1", mountpoints=["/mnt/data"])
        self.refused("target-mounted")

    def test_active_swap_descendant(self):
        self.child("/dev/vda1", fstype="swap", mountpoints=["[SWAP]"])
        self.refused("target-mounted")

    def test_mounted_grandchild_through_mapper(self):
        part = self.child("/dev/vda1", fstype="crypto_LUKS")
        part["children"] = [
            {
                "name": "/dev/mapper/cryptroot",
                "pkname": "/dev/vda1",
                "type": "crypt",
                "ro": False,
                "size": GiB,
                "fstype": "ext4",
                "mountpoints": ["/target"],
                "serial": None,
                "pttype": None,
            }
        ]
        self.refused("ambiguous-candidates:/dev/mapper/cryptroot,/dev/vda")

    def test_existing_partitions(self):
        self.child("/dev/vda1")
        self.refused("target-not-blank")

    def test_existing_partition_table_or_signature(self):
        self.target()["pttype"] = "gpt"
        self.refused("target-not-blank")
        self.target()["pttype"] = None
        self.target()["fstype"] = "ext4"
        self.refused("target-not-blank")

    def test_too_small(self):
        self.target()["size"] = 4 * GiB
        self.refused("target-too-small")

    def test_read_only_target(self):
        self.target()["ro"] = True
        self.refused("target-read-only")

    def test_target_not_a_disk(self):
        self.target()["type"] = "mpath"
        self.refused("target-not-disk")


class Glue(Base):
    def install_fake(self, gs, system):
        calls = {"debug": [], "warning": []}
        module = types.ModuleType("libcalamares")
        module.globalstorage = types.SimpleNamespace(
            contains=lambda key: key in gs, value=lambda key: gs[key]
        )
        module.utils = types.SimpleNamespace(
            debug=calls["debug"].append, warning=calls["warning"].append
        )
        sys.modules["libcalamares"] = module
        self.addCleanup(sys.modules.pop, "libcalamares", None)
        self.original = guard.collect_system
        guard.collect_system = system
        self.addCleanup(setattr, guard, "collect_system", self.original)
        return calls

    def good_system(self):
        return lambda: (CMDLINE, self.lsblk, self.loops, self.live, True)

    def test_run_accepts(self):
        calls = self.install_fake(GS_OK, self.good_system())
        self.assertIsNone(guard.run())
        self.assertEqual(calls["warning"], [])

    def test_run_returns_error_tuple_on_refusal(self):
        gs = copy.deepcopy(GS_OK)
        gs["partitionChoices"] = {"install": "alongside", "swap": "none"}
        calls = self.install_fake(gs, self.good_system())
        result = guard.run()
        self.assertEqual(result[0], "Installation refused")
        self.assertIn("install-choice-not-erase", result[1])
        self.assertTrue(calls["warning"])

    def test_run_refuses_when_inspection_fails(self):
        def boom():
            raise OSError("lsblk missing")

        self.install_fake(GS_OK, boom)
        result = guard.run()
        self.assertIn("inspection-failed:OSError", result[1])

    def test_run_never_leaks_passphrase(self):
        gs = copy.deepcopy(GS_OK)
        gs["luksPassphrase"] = "hunter2-obscured"
        calls = self.install_fake(gs, self.good_system())
        result = guard.run()
        self.assertNotIn("hunter2", result[1] + "".join(calls["warning"]))


if __name__ == "__main__":
    unittest.main(verbosity=2)
