"""Attended Quest Wi-Fi Direct group creation and cleanup over exact USB ADB."""

import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import subprocess
from tempfile import TemporaryDirectory
import time

PACKAGE = "io.github.mesmerprism.questwifidirectgrouptest"
SCHEMA = "quest-helper.wifi-direct-group-test.v1"
TAG = "QuestWifiDirectGroupTest"
PRIMARY_USER = "0"


def exact_device_online(devices, serial):
    rows = [line.split() for line in devices.splitlines()]
    return sum(row[:2] == [serial, "device"] for row in rows) == 1


def pnp_contains(devices, serial):
    pattern = r"USB\\VID_2833&PID_[0-9A-F]{4}\\" + re.escape(serial)
    return sum(bool(re.fullmatch(pattern, item.strip(), re.IGNORECASE)) for item in devices) == 1


def p2p_state(raw):
    info = re.findall(r"^mWifiP2pInfo groupFormed: (true|false) isGroupOwner: (true|false)\b", raw, re.MULTILINE)
    if len(info) != 1:
        raise RuntimeError("The Android Direct group flag is absent or ambiguous")
    formed, owner = (value == "true" for value in info[0])
    groups = re.findall(r"^mGroup network: ([^\r\n]+)(.*?)(?=^m[A-Z]|\Z)", raw, re.MULTILINE | re.DOTALL)
    if not formed and not owner and not groups and re.search(r"^mGroup null\s*$", raw, re.MULTILINE):
        return False, False, None, None
    if formed and len(groups) == 1:
        network, details = groups[0]
        observed = re.search(r"^\s*frequency:\s*(\d+)", details, re.MULTILINE | re.IGNORECASE)
        return True, owner, network.strip(), int(observed[1]) if observed else None
    raise RuntimeError("The Android Direct group details disagree")


def band_matches(band, frequency):
    if type(frequency) is not int:
        return False
    return (
        (band in ("auto", "2ghz") and 2412 <= frequency <= 2484)
        or (band in ("auto", "5ghz") and 5000 <= frequency < 5925)
        or (band == "auto" and 5925 <= frequency <= 7125)
    )


def has_direct_ipv4(raw):
    return any(re.match(r"^p2p[\w-]*(?:@\S+)?\s+\S+\s+\d+(?:\.\d+){3}/\d+\b", line)
               for line in raw.splitlines())


def nearby_granted_for_primary(raw):
    profile = re.findall(r"^[ \t]*User 0:([^\r\n]*)(.*?)(?=^[ \t]*User \d+:|\Z)",
                         raw, re.MULTILINE | re.DOTALL)
    if len(profile) != 1:
        return False
    header, body = profile[0]
    return bool(re.search(r"\binstalled=true\b", header) and re.search(
        r"^[ \t]*android\.permission\.NEARBY_WIFI_DEVICES: granted=true\b", body, re.MULTILINE,
    ))


def command(*args, timeout=8, check=True):
    result = subprocess.run(
        list(map(str, args)), text=True, capture_output=True, encoding="utf-8", errors="replace",
        timeout=timeout, creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
    )
    if check and result.returncode:
        raise RuntimeError(f"Command failed: {Path(args[0]).name} ({result.returncode})")
    return result


class Device:
    def __init__(self, adb, serial, pwsh):
        self.adb = adb
        self.serial = serial
        self.pwsh = pwsh

    def run(self, *args, **kwargs):
        return command(self.adb, "-s", self.serial, *args, **kwargs)

    def shell(self, *args):
        return self.run("shell", *args).stdout.strip()

    def require_primary_user(self):
        if self.shell("am", "get-current-user") != PRIMARY_USER:
            raise RuntimeError("The headset must be running under primary Android user 0")

    def verify_usb(self):
        # Windows platform-tools may report "unknown" for a real USB transport.
        # An independently matched, currently present Meta USB parent is mandatory.
        if not exact_device_online(command(self.adb, "devices", "-l").stdout, self.serial):
            raise RuntimeError("The exact physical serial is absent or unauthorized on ADB")
        query = "(Get-PnpDevice -PresentOnly | Where-Object Status -eq 'OK').InstanceId"
        parents = command(self.pwsh, "-NoProfile", "-Command", query).stdout.splitlines()
        if not pnp_contains(parents, self.serial):
            raise RuntimeError("Windows did not report the same serial on a present Meta USB device")
        path = self.run("get-devpath").stdout.strip()
        if path != "unknown" and not path.startswith("usb:"):
            raise RuntimeError("ADB selected a transport other than USB")
        if self.shell("getprop", "ro.serialno") != self.serial:
            raise RuntimeError("The headset reported a different physical serial")
        boot = self.shell("cat", "/proc/sys/kernel/random/boot_id")
        if not re.fullmatch(r"[a-f\d-]{36}", boot):
            raise RuntimeError("The headset did not report a valid boot identity")
        self.require_primary_user()
        return boot

    def ssid(self):
        wifi = self.shell("cmd", "wifi", "status")
        matched = re.search(r'^Wifi is connected to "([^\r\n]+)"\s*$', wifi, re.MULTILINE)
        enabled = re.search(r"^Wifi is enabled\s*$", wifi, re.MULTILINE)
        return matched[1] if matched and enabled else None

    def group(self):
        return p2p_state(self.shell("dumpsys", "wifip2p"))

    def receipt_rows(self, run_id):
        logs = self.run("logcat", "-d", "-s", TAG + ":I", "*:S").stdout
        rows = []
        for line in logs.splitlines():
            try:
                body = json.loads(line[line.index("{"):])
            except ValueError:
                continue
            if isinstance(body, dict) and body.get("schema") == SCHEMA and body.get("run_id") == run_id:
                rows.append(body)
        return rows


def install(device, args, receipt):
    def primary_package_paths():
        return device.run("shell", "pm", "path", "--user", PRIMARY_USER, PACKAGE, check=False).stdout.splitlines()

    with TemporaryDirectory(prefix="quest-direct-apk-", dir=args.receipt.parent) as stage_dir:
        staged = Path(stage_dir) / "base.apk"
        with args.apk.open("rb") as source, staged.open("xb") as destination:
            shutil.copyfileobj(source, destination)
        with staged.open("rb") as stream:
            digest = hashlib.file_digest(stream, "sha256").hexdigest()
        if digest != args.apk_sha256:
            raise RuntimeError("The staged APK did not match the pinned digest")
        inspection = json.loads(command(args.qfm, "apk", "inspect", "--file", staged,
                                        "--adb", device.adb, "--json", timeout=30).stdout)
        identity = inspection["Identity"]
        if (digest != inspection["Sha256"].lower() or identity["PackageName"] != PACKAGE
                or "SplitName" not in identity or identity["SplitName"] not in (None, "")):
            raise RuntimeError("The inspected APK did not match the pinned base package")
        device.require_primary_user()
        paths = primary_package_paths()
        if not paths:
            with staged.open("rb") as stream:
                if hashlib.file_digest(stream, "sha256").hexdigest() != digest:
                    raise RuntimeError("The staged APK changed after inspection")
            device.require_primary_user()
            result = command(args.qfm, "apk", "install", "--serial", device.serial, "--file", staged,
                             "--adb", device.adb, "--no-replace", "--grant-runtime-permissions",
                             "--json", timeout=60, check=False)
            receipt["qfm_install_exit"] = result.returncode
            paths = primary_package_paths()
    if len(paths) != 1 or not re.fullmatch(r"package:/data/app/[\w~=-]+/[\w.~=-]+/base\.apk", paths[0]):
        raise RuntimeError("Expected one installed base APK for the selected package")
    installed = device.shell("sha256sum", paths[0].removeprefix("package:")).split()
    if not installed or installed[0].lower() != digest:
        raise RuntimeError("Installed APK differs from the inspected APK")
    receipt["installed_apk_sha256"] = installed[0].lower()
    if not nearby_granted_for_primary(device.shell("dumpsys", "package", PACKAGE)):
        raise RuntimeError("Nearby Devices grant for the fixture was not observed under user 0")


def save_receipt(path, receipt):
    scratch = path.with_suffix(path.suffix + ".tmp")
    scratch.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    scratch.replace(path)


def exercise(device, args, receipt, boot, ssid):
    network = "DIRECT-KS-" + receipt["run_id"]
    if device.verify_usb() != boot or device.group()[0] or device.ssid() != ssid or has_direct_ipv4(
        device.shell("ip", "-brief", "-4", "addr")
    ):
        raise RuntimeError("Headset, boot, router, or group changed before the active call")
    if device.run("shell", "pidof", PACKAGE, check=False).stdout.strip():
        raise RuntimeError("A previous fixture process is still running")
    receipt["dispatch_attempted"] = True
    save_receipt(args.receipt, receipt)
    try:
        launch = device.run("shell", "am", "start", "--user", PRIMARY_USER, "-W", "-n", PACKAGE + "/.GroupActivity",
                            "--es", "run_id", receipt["run_id"], "--es", "band", args.band,
                            timeout=12, check=False)
        receipt["launch_confirmed"] = launch.returncode == 0 and "Status: ok" in launch.stdout
    except subprocess.TimeoutExpired:
        # A timed-out dispatch can still have reached Android. Keep observing it.
        receipt["launch_confirmed"] = False

    terminal = None
    deadline = time.monotonic() + 55
    while time.monotonic() < deadline:
        rows = device.receipt_rows(receipt["run_id"])
        receipt["app_events"] = rows
        terminal = next((row for row in rows if row.get("terminal") is not None), None)
        if terminal:
            break
        if "group_observation" not in receipt and any(row["status"] == "group_observed" for row in rows):
            try:
                formed, owner, group, frequency = device.group()
                if formed and owner and group == network:
                    receipt["group_observation"] = {
                        "system_exact_owned_group": True,
                        "system_frequency_mhz": frequency,
                        "router_preserved_while_group_active": device.ssid() == ssid,
                    }
                    save_receipt(args.receipt, receipt)
            except RuntimeError as error:
                receipt["group_observation_readback_error"] = str(error)
        time.sleep(0.25)

    if device.verify_usb() != boot:
        raise RuntimeError("Headset boot changed during the active call")
    receipt["router_preserved_after"] = device.ssid() == ssid
    receipt["system_group_clear_after"] = device.group() == (False, False, None, None)
    receipt["system_direct_ipv4_clear_after"] = not has_direct_ipv4(device.shell("ip", "-brief", "-4", "addr"))
    app_clear = terminal and (terminal["terminal"] == "returned_group_clear"
                              or (terminal.get("creation_dispatched") is False
                                  and terminal["terminal"] in ("returned", "not_open")))
    if app_clear and receipt["system_group_clear_after"] and receipt["system_direct_ipv4_clear_after"]:
        device.shell("am", "force-stop", "--user", PRIMARY_USER, PACKAGE)
        receipt["fixture_stopped"] = not device.run("shell", "pidof", PACKAGE, check=False).stdout.strip()
        receipt["cleanup_verified"] = receipt["fixture_stopped"]

    observed = next((row for row in receipt["app_events"] if row["status"] == "group_observed"), None)
    evidenced = receipt.get("group_observation", {})
    app_freq = observed.get("frequency_mhz") if observed else None
    system_freq = evidenced.get("system_frequency_mhz")
    if (terminal and terminal["status"] == "group_removed" and receipt.get("cleanup_verified")
            and receipt["router_preserved_after"] and evidenced.get("router_preserved_while_group_active")
            and band_matches(args.band, app_freq) and system_freq in (None, app_freq)
            and args.expected_frequency_mhz in (None, app_freq)):
        return
    raise RuntimeError("Active group verification failed or cleanup is pending; inspect the saved receipt")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--usb-serial", required=True, help="physical Quest serial, never a Wi-Fi endpoint")
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--pwsh", default="pwsh")
    parser.add_argument("--band", choices=("auto", "2ghz", "5ghz"), default="auto")
    parser.add_argument("--expected-frequency-mhz", type=int, help="measurement gate only")
    parser.add_argument("--execute", action="store_true", help="explicitly authorize bounded group creation")
    parser.add_argument("--apk", type=Path)
    parser.add_argument("--apk-sha256")
    parser.add_argument("--qfm", type=Path)
    parser.add_argument("--agent-board", type=Path, help="Agent Board PowerShell wrapper")
    parser.add_argument("--receipt", type=Path)
    args = parser.parse_args()
    if os.name != "nt" or not re.fullmatch(r"[A-Za-z0-9]{6,32}", args.usb_serial):
        parser.error("This runner requires Windows and one physical Quest USB serial")
    if args.expected_frequency_mhz is not None and not band_matches(args.band, args.expected_frequency_mhz):
        parser.error("Expected frequency must be within the selected band")
    if args.execute and (not all((args.apk, args.qfm, args.agent_board, args.receipt))
                         or not re.fullmatch(r"[a-f\d]{64}", args.apk_sha256 or "")):
        parser.error("--execute requires --apk, --apk-sha256, --qfm, --agent-board and --receipt")

    adb = shutil.which(args.adb)
    if not adb:
        parser.error("The selected ADB executable was not found")
    device = Device(adb, args.usb_serial, args.pwsh)
    receipt = {"schema": SCHEMA, "run_id": secrets.token_hex(8), "band_requested": args.band,
               "expected_frequency_mhz": args.expected_frequency_mhz, "dispatch_attempted": False}
    lease = None
    receipt_created = False
    try:
        boot = device.verify_usb()
        ssid = device.ssid()
        if not ssid:
            raise RuntimeError("Original router association could not be established")
        if device.group()[0] or has_direct_ipv4(device.shell("ip", "-brief", "-4", "addr")):
            raise RuntimeError("An existing group or Direct IPv4 route is active")
        receipt["usb_and_idle_preflight"] = True
        if not args.execute:
            print(json.dumps(receipt, indent=2))
            return
        with args.receipt.open("x", encoding="utf-8") as file:
            json.dump(receipt, file, indent=2)
        receipt_created = True
        board = (args.pwsh, "-NoProfile", "-File", args.agent_board)
        command(*board, "status")
        reserved = command(*board, "reserve", "quest:" + device.serial, "--duration", "10m",
                           "--task", "Attended temporary Wi-Fi Direct group").stdout
        lease_match = re.search(r"Lease ID: ([a-f\d-]{36})", reserved)
        if not lease_match:
            raise RuntimeError("Agent Board did not return a readable lease ID")
        lease = lease_match[1]
        receipt["lease"] = lease
        if device.verify_usb() != boot:
            raise RuntimeError("Quest boot changed before fixture install")
        install(device, args, receipt)
        exercise(device, args, receipt, boot, ssid)
        receipt["qualified"] = True
    except (OSError, ValueError, RuntimeError, subprocess.TimeoutExpired) as error:
        receipt["error"] = str(error)
        raise SystemExit(str(error))
    finally:
        if lease and (not receipt["dispatch_attempted"] or receipt.get("cleanup_verified")):
            try:
                released = command(*board, "release", lease, "--result", "Group fixture finished",
                                   check=False)
                receipt["lease_released"] = released.returncode == 0
            except (OSError, subprocess.TimeoutExpired):
                receipt["lease_released"] = False
        if receipt_created:
            save_receipt(args.receipt, receipt)
    print(json.dumps(receipt, indent=2))


if __name__ == "__main__":
    main()
