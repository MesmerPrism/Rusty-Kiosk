import hashlib
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest
from unittest.mock import Mock, patch

from group_test import (
    PACKAGE, band_matches, exact_device_online, exercise, has_direct_ipv4, install,
    nearby_granted_for_primary, p2p_state, pnp_contains,
)


class GroupTest(unittest.TestCase):
    def test_wifi_endpoint_is_not_the_exact_usb_device(self):
        self.assertFalse(exact_device_online("192.0.2.1:5555 device transport_id:2", "PHYSICAL123"))
        self.assertFalse(exact_device_online("PHYSICAL123 unauthorized transport_id:1", "PHYSICAL123"))
        self.assertTrue(exact_device_online("PHYSICAL123 device transport_id:1", "PHYSICAL123"))

    def test_pnp_match_requires_exact_physical_metavendor_device(self):
        devices = ["USB\\VID_2833&PID_5013\\PHYSICAL123", "USB\\VID_A123&PID_0000\\OTHER"]
        self.assertTrue(pnp_contains(devices, "PHYSICAL123"))
        self.assertFalse(pnp_contains(devices, "PHYSICAL12"))
        self.assertFalse(pnp_contains(devices, "OTHER"))

    def test_only_active_group_metadata_is_used(self):
        active = p2p_state(
            "mWifiP2pInfo groupFormed: true isGroupOwner: true groupOwnerAddress: /192.0.2.1\n"
            "mGroup network: DIRECT-KS-lab\n isGO: true\n frequency: 5180\n"
            "mGroups\n network: private-saved\n frequency: 2412"
        )
        self.assertEqual(active, (True, True, "DIRECT-KS-lab", 5180))
        idle = p2p_state(
            "mWifiP2pInfo groupFormed: false isGroupOwner: false groupOwnerAddress: null\nmGroup null"
        )
        self.assertEqual(idle, (False, False, None, None))
        with self.assertRaises(RuntimeError):
            p2p_state("malformed")

    def test_requested_band_and_observed_frequency_remain_distinct(self):
        self.assertTrue(band_matches("2ghz", 2412))
        self.assertFalse(band_matches("2ghz", 5180))
        self.assertTrue(band_matches("5ghz", 5180))
        self.assertFalse(band_matches("5ghz", 2412))
        self.assertFalse(band_matches("auto", None))

    def test_only_a_direct_interface_counts_as_residual(self):
        self.assertFalse(has_direct_ipv4("wlan0 UP 192.0.2.1/24\np2p0 DOWN"))
        self.assertTrue(has_direct_ipv4("wlan0 UP 192.0.2.1/24\np2p-wlan0-0 UP 192.0.2.2/24"))

    def test_only_primary_user_install_and_grant_count(self):
        granted = "      android.permission.NEARBY_WIFI_DEVICES: granted=true, flags=[]"
        self.assertTrue(nearby_granted_for_primary("    User 0: installed=true\n" + granted))
        self.assertFalse(nearby_granted_for_primary("    User 0: installed=false\n" + granted))
        self.assertFalse(nearby_granted_for_primary(
            "    User 0: installed=true\n    User 10: installed=true\n" + granted
        ))

    @patch("group_test.command")
    def test_qfm_install_uses_private_inspected_copy_and_selected_adb(self, runner):
        admitted = b"admitted-apk"
        digest = hashlib.sha256(admitted).hexdigest()
        grant = "    User 0: installed=true\n      android.permission.NEARBY_WIFI_DEVICES: granted=true"
        base_apk = f"/data/app/~~test==/{PACKAGE}-test==/base.apk"
        fixture = Mock(serial="physical-serial", adb="selected-adb")
        fixture.run.side_effect = [SimpleNamespace(stdout=""), SimpleNamespace(stdout="package:" + base_apk)]
        fixture.shell.side_effect = [f"{digest}  {base_apk}", grant]
        with TemporaryDirectory() as folder:
            apk = Path(folder) / "mutable.apk"
            apk.write_bytes(admitted)
            args = SimpleNamespace(qfm="qfm", apk=apk, receipt=Path(folder) / "receipt.json", apk_sha256=digest)

            def execute(*words, **kwargs):
                staged = Path(words[words.index("--file") + 1])
                self.assertNotEqual(staged, apk)
                self.assertEqual(staged.read_bytes(), admitted)
                self.assertEqual(words[words.index("--adb") + 1], "selected-adb")
                if words[2] == "inspect":
                    apk.write_bytes(b"replacement")
                    return SimpleNamespace(stdout=json.dumps({
                        "Sha256": digest, "Identity": {"PackageName": PACKAGE, "SplitName": None},
                    }))
                return SimpleNamespace(returncode=0)

            runner.side_effect = execute
            install(fixture, args, {})
        self.assertEqual(runner.call_count, 2)
        fixture.run.assert_any_call("shell", "pm", "path", "--user", "0", PACKAGE, check=False)

    @patch("group_test.command")
    def test_split_cannot_reach_install(self, runner):
        digest = hashlib.sha256(b"split-apk").hexdigest()
        runner.return_value = SimpleNamespace(stdout=json.dumps({
            "Sha256": digest, "Identity": {"PackageName": PACKAGE, "SplitName": "configuration"},
        }))
        fixture = Mock(serial="physical-serial", adb="selected-adb")
        with TemporaryDirectory() as folder:
            apk = Path(folder) / "split.apk"
            apk.write_bytes(b"split-apk")
            args = SimpleNamespace(qfm="qfm", apk=apk, receipt=Path(folder) / "receipt.json", apk_sha256=digest)
            with self.assertRaises(RuntimeError):
                install(fixture, args, {})
        runner.assert_called_once()
        fixture.run.assert_not_called()

    @patch("group_test.time.sleep")
    def test_group_matching_and_cleanup_require_joined_app_and_system_evidence(self, pause):
        run = "0123456789abcdef"
        fixture = Mock()
        fixture.verify_usb.return_value = "same-boot"
        fixture.ssid.return_value = "same-router"
        fixture.run.side_effect = lambda *args, **kwargs: SimpleNamespace(
            returncode=0, stdout="Status: ok" if "start" in args else "",
        )
        clear = (False, False, None, None)
        fixture.group.side_effect = [clear, (True, True, "DIRECT-KS-" + run, 5180), clear]
        fixture.shell.return_value = ""
        observed = {"status": "group_observed", "terminal": None, "frequency_mhz": 5180}
        removed = {"status": "group_removed", "terminal": "returned_group_clear"}
        fixture.receipt_rows.side_effect = [[observed], [observed, removed]]
        receipt = {"run_id": run}
        with TemporaryDirectory() as folder:
            args = SimpleNamespace(band="5ghz", expected_frequency_mhz=5180, receipt=Path(folder) / "run.json")
            exercise(fixture, args, receipt, "same-boot", "same-router")
        fixture.run.assert_any_call(
            "shell", "am", "start", "--user", "0", "-W", "-n", PACKAGE + "/.GroupActivity",
            "--es", "run_id", run, "--es", "band", "5ghz", timeout=12, check=False,
        )
        self.assertTrue(receipt["cleanup_verified"])
        self.assertTrue(receipt["group_observation"]["router_preserved_while_group_active"])
        fixture.shell.assert_any_call("am", "force-stop", "--user", "0", "io.github.mesmerprism.questwifidirectgrouptest")
        pause.assert_called_once()

    def test_pending_app_cleanup_does_not_stop_the_package_even_when_system_is_idle(self):
        fixture = Mock()
        fixture.verify_usb.return_value = "same-boot"
        fixture.ssid.return_value = "same-router"
        fixture.group.return_value = (False, False, None, None)
        fixture.shell.return_value = ""
        fixture.run.return_value = SimpleNamespace(returncode=0, stdout="")
        fixture.receipt_rows.return_value = [
            {"status": "cleanup_pending_timeout", "terminal": "returned", "creation_dispatched": True},
        ]
        receipt = {"run_id": "0123456789abcdef"}
        with TemporaryDirectory() as folder:
            args = SimpleNamespace(band="auto", expected_frequency_mhz=None, receipt=Path(folder) / "run.json")
            with self.assertRaises(RuntimeError):
                exercise(fixture, args, receipt, "same-boot", "same-router")
        self.assertFalse(receipt.get("cleanup_verified"))
        self.assertFalse(any("force-stop" in call.args for call in fixture.shell.call_args_list))


if __name__ == "__main__":
    unittest.main()
