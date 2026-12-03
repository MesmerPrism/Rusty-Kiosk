#!/usr/bin/env python3
"""Operate the standalone Quest status and audio developer example."""

import argparse
import base64
import binascii
import hashlib
import json
from pathlib import Path
import re
import secrets
import shutil
import subprocess
import tempfile
import time


PACKAGE = "io.github.mesmerprism.queststatusaudioexample"
URI = f"content://{PACKAGE}.developer"
COMPONENT = f"{PACKAGE}/.CompanionActivity"
PERMISSIONS = {
    "bluetooth-connect": "android.permission.BLUETOOTH_CONNECT",
    "bluetooth-advertise": "android.permission.BLUETOOTH_ADVERTISE",
    "notifications": "android.permission.POST_NOTIFICATIONS",
}
AUDIO_OPCODES = {"identify": 2, "stop-playback": 3, "receipt": 4}
READ_ONLY = {"status", "pairing-status", "receipt"}
PENDING_ERRORS = {"operation-timeout", "outcome-unknown"}
ID = re.compile(r"[0-9a-f]{32}")
DIGEST = re.compile(r"[0-9a-f]{64}")
SERIAL = re.compile(r"[A-Za-z0-9][A-Za-z0-9._-]{0,127}")
TRANSPORT = re.compile(r"[A-Za-z0-9\[][A-Za-z0-9._:%\[\]-]{0,254}")
BUNDLE = re.compile(r"Result: Bundle\[\{([^{}\r\n]+)\}\]")
REMOTE_APK = re.compile(r"/data/app/[A-Za-z0-9_./~+=-]+/base\.apk")


class CommandError(Exception):
    def __init__(self, code, outcome="rejected", data=None):
        super().__init__(code)
        self.code = code
        self.outcome = outcome
        self.data = data


def run_process(argv, timeout):
    try:
        return subprocess.run(argv, capture_output=True, text=True, encoding="utf-8",
                              errors="replace", timeout=timeout, check=False)
    except subprocess.TimeoutExpired as error:
        raise CommandError("command-timeout") from error
    except OSError as error:
        raise CommandError("command-unavailable") from error


def unique_object(pairs):
    result = dict(pairs)
    if len(result) != len(pairs):
        raise ValueError("JSON contains duplicate fields")
    return result


def provider_receipt(stdout):
    match = BUNDLE.fullmatch(stdout.strip())
    if not match:
        raise ValueError("Expected one provider receipt")
    entries = [field.partition("=") for field in match[1].split(", ")]
    fields = {key: value for key, separator, value in entries if separator}
    if len(entries) != 2 or set(fields) != {"ok", "payload_b64"} or fields["ok"] not in {"true", "false"}:
        raise ValueError("Invalid provider receipt fields")
    encoded = fields["payload_b64"]
    if len(encoded) > 16000:
        raise ValueError("Provider receipt too large")
    body = json.loads(base64.b64decode(encoded, validate=True), object_pairs_hook=unique_object)
    if not isinstance(body, dict):
        raise ValueError("Expected provider receipt object")
    return fields["ok"] == "true", body


class Target:
    def __init__(self, adb, serial, transport):
        self.adb = adb
        self.serial = serial
        self.transport = transport or serial
        self.transport_id = None
        self.user = None

    def adb_call(self, *args, timeout=7):
        if self.transport == self.serial:
            target = ("-s", self.serial)
        elif self.transport_id is not None:
            target = ("-t", self.transport_id)
        else:
            raise CommandError("transport-pin-unconfirmed")
        return run_process([self.adb, *target, *args], timeout)

    def pin_transport(self):
        listed = run_process([self.adb, "devices", "-l"], 7)
        rows = [line.split() for line in listed.stdout.splitlines() if line.strip()]
        matches = [row for row in rows if row[0] == self.transport]
        if listed.returncode or len(matches) != 1 or matches[0][1:2] != ["device"]:
            raise CommandError("transport-pin-unconfirmed")
        ids = [field.partition(":")[2] for field in matches[0][2:] if field.startswith("transport_id:")]
        if (len(ids) != 1 or not re.fullmatch(r"[1-9][0-9]{0,19}", ids[0])
                or int(ids[0]) > (1 << 64) - 1):
            raise CommandError("transport-pin-unconfirmed")
        marker = f"transport_id:{ids[0]}"
        if sum(row[2:].count(marker) for row in rows) != 1:
            raise CommandError("transport-pin-unconfirmed")
        self.transport_id = ids[0]

    def verify(self):
        if self.transport != self.serial and self.transport_id is None:
            self.pin_transport()
        state = self.adb_call("get-state")
        if state.returncode or state.stdout.strip() != "device":
            raise CommandError("transport-not-ready")
        identity = self.adb_call("shell", "getprop", "ro.serialno")
        if identity.returncode or identity.stdout.strip() != self.serial:
            raise CommandError("target-identity-mismatch")

    def current_user(self):
        if self.user is None:
            owner = self.adb_call("shell", "am", "get-current-user")
            user = owner.stdout.strip()
            if owner.returncode or not re.fullmatch(r"(?:0|[1-9][0-9]{0,5})", user):
                raise CommandError("current-user-unconfirmed")
            self.user = user
        return self.user

    def provider(self, method, arg=None, timeout=7):
        argv = ["shell", "content", "call", "--user", self.current_user(), "--uri", URI, "--method", method]
        if arg is not None:
            argv += ["--arg", arg]
        mutation = method not in READ_ONLY
        try:
            result = self.adb_call(*argv, timeout=timeout)
        except CommandError as error:
            if mutation and error.code == "command-timeout":
                raise CommandError("provider-outcome-unknown", "pending") from error
            raise
        if result.returncode:
            # The bridge cannot establish whether the Android owner applied a mutation.
            raise CommandError("provider-call-failed", "pending" if mutation else "rejected")
        try:
            ok, payload = provider_receipt(result.stdout)
        except (ValueError, UnicodeError, binascii.Error) as error:
            raise CommandError("malformed-provider-receipt", "pending" if mutation else "rejected") from error
        if not ok:
            code = payload.get("error")
            if not isinstance(code, str) or not re.fullmatch(r"[a-z][a-z-]{0,47}", code):
                raise CommandError("malformed-provider-receipt", "pending" if mutation else "rejected")
            raise CommandError(code, "pending" if code in PENDING_ERRORS else "rejected")
        return payload

    def status(self, timeout=7):
        payload = self.provider("status", timeout=timeout)
        if type(payload.get("active")) is not bool or type(payload.get("ready")) is not bool:
            raise CommandError("malformed-provider-status")
        if payload["ready"] and not payload["active"]:
            raise CommandError("malformed-provider-status")
        return payload

    def launch(self):
        result = self.adb_call("shell", "am", "start", "-W", "--user", self.current_user(),
                               "-n", COMPONENT, timeout=12)
        if result.returncode or not re.search(r"(?m)^Status: ok\r?$", result.stdout):
            raise CommandError("activity-launch-unconfirmed")
        return {"component": COMPONENT}

    def start(self):
        status = self.status()
        if status["ready"]:
            return status
        if not status["active"]:
            self.launch()
            self.provider("start")
        deadline = time.monotonic() + 10
        while (remaining := deadline - time.monotonic()) > 0:
            try:
                status = self.status(timeout=min(remaining, 6))
            except CommandError as error:
                raise CommandError("session-readiness-unknown", "pending") from error
            if status["ready"]:
                return status
            time.sleep(min(max(deadline - time.monotonic(), 0), 0.3))
        raise CommandError("session-readiness-pending", "pending", status)

    def pregrant(self, choices):
        self.status()
        user = self.current_user()
        version = self.adb_call("shell", "getprop", "ro.build.version.sdk")
        sdk_text = version.stdout.strip()
        if version.returncode or not re.fullmatch(r"[1-9][0-9]{0,2}", sdk_text):
            raise CommandError("android-sdk-unconfirmed")
        sdk = int(sdk_text)
        if sdk < 31:
            raise CommandError("android-sdk-unsupported")
        permission_results = {
            PERMISSIONS[name]: {"applicable": name != "notifications" or sdk >= 33,
                                "dispatched": False, "granted": None}
            for name in (choices or PERMISSIONS)
        }
        data = {"user": int(user), "android_sdk": sdk, "permissions": permission_results}
        if choices and "notifications" in choices and sdk < 33:
            raise CommandError("notifications-permission-not-applicable", data=data)
        developer = self.adb_call("shell", "run-as", PACKAGE, "--user", user, "/system/bin/id", "-u")
        uid = developer.stdout.strip()
        if developer.returncode or not re.fullmatch(r"[0-9]{5,10}", uid) or int(uid) // 100000 != int(user):
            raise CommandError("installed-developer-package-unconfirmed")
        applicable = {permission: result for permission, result in permission_results.items() if result["applicable"]}
        for permission, result in applicable.items():
            try:
                grant = self.adb_call("shell", "pm", "grant", "--user", user, PACKAGE, permission)
                result["dispatched"] = grant.returncode == 0
            except CommandError:
                pass
        try:
            readback = self.adb_call("shell", "dumpsys", "package", PACKAGE)
        except CommandError as error:
            raise CommandError("permission-readback-unavailable", "pending", data) from error
        observed = permission_readback(readback.stdout, user) if readback.returncode == 0 else {}
        for permission, result in applicable.items():
            result["granted"] = observed.get(permission)
        if not all(permission["granted"] is True for permission in applicable.values()):
            raise CommandError("permission-grants-incomplete", "partial", data)
        return data

    def install(self, qfm, apk, digest, replace):
        try:
            workspace = tempfile.TemporaryDirectory(prefix="quest-companion-", ignore_cleanup_errors=True)
        except OSError as error:
            raise CommandError("apk-staging-unavailable") from error
        with workspace as folder:
            staged = str(Path(folder) / "companion.apk")
            try:
                shutil.copyfile(apk, staged)
                checksum = hashlib.sha256()
                with Path(staged).open("rb") as artifact:
                    for block in iter(lambda: artifact.read(1024 * 1024), b""):
                        checksum.update(block)
            except OSError as error:
                raise CommandError("apk-unavailable") from error
            actual = checksum.hexdigest()
            if actual != digest:
                raise CommandError("apk-digest-mismatch")
            return self.install_staged(qfm, staged, digest, replace)

    def install_staged(self, qfm, staged, digest, replace):
        inspect = run_process([qfm, "apk", "inspect", "--file", staged, "--json"], 15)
        try:
            identity = json.loads(inspect.stdout, object_pairs_hook=unique_object)
            if (inspect.returncode or identity["Sha256"] != digest or
                    identity["Identity"]["PackageName"] != PACKAGE or identity["Identity"]["SplitName"] is not None):
                raise ValueError("The selected APK is not the exact standalone companion")
        except (ValueError, TypeError, KeyError) as error:
            raise CommandError("apk-inspection-unconfirmed") from error

        # Recheck the selected device through the same transport pin before dispatch.
        self.verify()
        user = self.current_user()
        dispatched = False
        try:
            if self.transport_id is not None:
                # Package Manager defaults to replacement. Require -R for a fresh install.
                result = self.adb_call("install", "--user", user, "-r" if replace else "-R", staged, timeout=120)
            else:
                requested = [qfm, "apk", "install", "--serial", self.serial, "--file", staged,
                             "--json", "--adb", self.adb]
                if not replace:
                    requested.append("--no-replace")
                result = run_process(requested, 120)
            dispatched = result.returncode == 0
        except CommandError:
            pass
        try:
            paths = self.adb_call("shell", "pm", "path", "--user", user, PACKAGE)
            found = paths.stdout.strip().removeprefix("package:")
            if paths.returncode or not paths.stdout.startswith("package:") or not REMOTE_APK.fullmatch(found):
                raise CommandError("installed-apk-path-unconfirmed", "pending")
            checksum = self.adb_call("shell", "sha256sum", found)
            tokens = checksum.stdout.split()
            if checksum.returncode or len(tokens) != 2 or tokens != [digest, found]:
                raise CommandError("installed-apk-digest-unconfirmed", "pending")
            self.status()
        except CommandError as error:
            raise CommandError(error.code, "pending", {"install_dispatched": dispatched}) from error
        return {"sha256": digest, "package": PACKAGE, "install_dispatched": dispatched}

    def audio(self, method, request_id):
        encoded = self.provider(method, request_id).get("result")
        if not isinstance(encoded, str) or not re.fullmatch(r"01[0-9a-f]{38}", encoded):
            raise CommandError("malformed-effect-receipt", "pending" if method != "receipt" else "rejected")
        frame = bytes.fromhex(encoded)
        opcode, result, playback = frame[1:4]
        allowed = {2, 3, 4} if method == "receipt" else {AUDIO_OPCODES[method]}
        if (opcode not in allowed or result > 3 or playback > 4 or frame[4:].hex() != request_id
                or opcode == AUDIO_OPCODES["receipt"] and result != 2):
            raise CommandError("malformed-effect-receipt", "pending" if method != "receipt" else "rejected")
        data = {"opcode": opcode, "result": result, "playback": playback}
        if result == 2:
            raise CommandError("effect-outcome-unknown", "pending", data)
        if result != 0:
            raise CommandError("effect-rejected" if result == 1 else "effect-failed", data=data)
        return data


def permission_readback(stdout, current_user):
    selected = False
    runtime = False
    observed = {}
    for raw in stdout.splitlines():
        line = raw.strip()
        user = re.match(r"User ([0-9]+):", line)
        if user:
            selected = user[1] == current_user
            runtime = False
        elif selected and line == "runtime permissions:":
            runtime = True
        elif runtime:
            match = re.match(r"(android\.permission\.[A-Z_]+): granted=(true|false)(?:,.*)?$", line)
            if match:
                observed[match[1]] = match[2] == "true"
            elif line:
                runtime = False
    return observed


def typed(pattern, name, require_nonzero=False):
    def validate(value):
        if not pattern.fullmatch(value) or require_nonzero and value == "0" * len(value):
            raise argparse.ArgumentTypeError(f"invalid {name}")
        return value
    return validate


def parser():
    commands = argparse.ArgumentParser(description=__doc__)
    commands.add_argument("--adb", default="adb", help="Path to the authorized host ADB client")
    commands.add_argument("--serial", required=True, type=typed(SERIAL, "hardware serial"))
    commands.add_argument("-t", "--transport", type=typed(TRANSPORT, "ADB transport name"),
                          help="ADB alias if different from the hardware serial")
    commands.add_argument("--json", action="store_true", help="Emit JSON receipts (default)")
    sub = commands.add_subparsers(dest="action", required=True)
    for name in ("status", "start", "stop-session", "launch", "pairing-status"):
        sub.add_parser(name)
    request_id = typed(ID, "request ID", require_nonzero=True)
    for name in AUDIO_OPCODES:
        sub.add_parser(name).add_argument("--request-id", type=request_id, required=name == "receipt")
    approve = sub.add_parser("pairing-approve")
    approve.add_argument("--pairing-id", type=typed(ID, "pairing ID"), required=True)
    approve.add_argument("--comparison-digits", type=typed(re.compile(r"[0-9]{6}"), "comparison digits"), required=True)
    sub.add_parser("pairing-reject").add_argument("--pairing-id", type=typed(ID, "pairing ID"), required=True)
    sub.add_parser("forget-browser").add_argument("--controller-id", type=typed(ID, "controller ID"),
                                                  required=True)
    sub.add_parser("forget-browsers").add_argument("--all", action="store_true", required=True)
    sub.add_parser("pregrant").add_argument("--permission", choices=PERMISSIONS, action="append",
                                         help="Repeat to select permissions. Default grants all applicable permissions.")
    install = sub.add_parser("install")
    install.add_argument("--qfm", required=True)
    install.add_argument("--apk", required=True)
    install.add_argument("--sha256", type=typed(DIGEST, "APK SHA-256"), required=True)
    install.add_argument("--replace", action="store_true")
    return commands


def execute(args, target, request_id):
    action = args.action
    if action in AUDIO_OPCODES:
        return target.audio(action, request_id)
    if action == "install":
        return target.install(args.qfm, args.apk, args.sha256, args.replace)
    if action == "pregrant":
        return target.pregrant(args.permission)
    if action == "launch":
        return target.launch()
    if action == "start":
        return target.start()
    if action == "status":
        return target.status()
    if action == "pairing-approve":
        return target.provider(action, f"{args.pairing_id}:{args.comparison_digits}")
    if action == "pairing-reject":
        return target.provider(action, args.pairing_id)
    if action == "forget-browser":
        return target.provider(action, args.controller_id)
    if action == "forget-browsers":
        return target.provider(action, "all")
    return target.provider(action)


def main(argv=None):
    args = parser().parse_args(argv)
    target = Target(args.adb, args.serial, args.transport)
    receipt = {"command": args.action}
    request_id = None
    if args.action in AUDIO_OPCODES:
        request_id = args.request_id or secrets.token_hex(16)
        receipt["request_id"] = request_id
    try:
        target.verify()
        data = execute(args, target, request_id)
        receipt.update(outcome="dispatched" if args.action == "launch" else "confirmed", data=data)
        code = 0
    except CommandError as error:
        receipt.update(outcome=error.outcome, error=error.code)
        if error.data is not None:
            receipt["data"] = error.data
        code = 3 if error.outcome == "pending" else 1
    print(json.dumps(receipt, sort_keys=True))
    return code


if __name__ == "__main__":
    raise SystemExit(main())
