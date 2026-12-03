import base64
import contextlib
import hashlib
import io
import json
from pathlib import Path
import subprocess
import tempfile
import unittest
from unittest.mock import patch

import companion_cli as cli


HARDWARE = "QUESTEXAMPLE001"
TRANSPORT = "192.0.2.42:5555"
TRANSPORT_ID = "17"
ID = "12" * 16


def response(payload, ok=True, order="normal"):
    encoded = base64.b64encode(json.dumps(payload).encode()).decode()
    flag = str(ok).lower()
    fields = f"ok={flag}, payload_b64={encoded}" if order == "normal" else f"payload_b64={encoded}, ok={flag}"
    return f"Result: Bundle[{{{fields}}}]\n"


class CliTest(unittest.TestCase):
    def invoke(self, actions, handler, *, current_user="0", sdk="34"):
        commands = []

        def run(args, **kwargs):
            commands.append(tuple(args))
            if args == ["adb", "devices", "-l"]:
                return subprocess.CompletedProcess(args, 0,
                                                   f"List of devices attached\n{TRANSPORT} device transport_id:{TRANSPORT_ID}\n",
                                                   "")
            adb, flag, target, *request = args
            self.assertEqual((adb, flag, target), ("adb", "-t", TRANSPORT_ID))
            if request == ["get-state"]:
                return subprocess.CompletedProcess(args, 0, "device\n", "")
            if request == ["shell", "getprop", "ro.serialno"]:
                return subprocess.CompletedProcess(args, 0, HARDWARE + "\n", "")
            if request == ["shell", "am", "get-current-user"]:
                return subprocess.CompletedProcess(args, 0, current_user + "\n", "")
            if request == ["shell", "getprop", "ro.build.version.sdk"]:
                return subprocess.CompletedProcess(args, 0, sdk + "\n", "")
            code, out, err = handler(request)
            return subprocess.CompletedProcess(args, code, out, err)

        out = io.StringIO()
        with patch.object(cli.subprocess, "run", side_effect=run), contextlib.redirect_stdout(out):
            rc = cli.main(["--adb", "adb", "--serial", HARDWARE, "--transport", TRANSPORT, *actions])
        return rc, json.loads(out.getvalue()), commands

    def test_device_identity_mismatch_never_reaches_a_mutation(self):
        def run(args, **kwargs):
            if args == ["adb", "devices", "-l"]:
                return subprocess.CompletedProcess(args, 0, f"{TRANSPORT} device transport_id:{TRANSPORT_ID}\n", "")
            self.assertEqual(args[:3], ["adb", "-t", TRANSPORT_ID])
            request = args[3:]
            if request == ["get-state"]:
                return subprocess.CompletedProcess(args, 0, "device\n", "")
            self.assertEqual(request, ["shell", "getprop", "ro.serialno"])
            return subprocess.CompletedProcess(args, 0, "OTHEREXAMPLE031\n", "")

        out = io.StringIO()
        with patch.object(cli.subprocess, "run", side_effect=run), contextlib.redirect_stdout(out):
            rc = cli.main(["--adb", "adb", "--serial", HARDWARE, "--transport", TRANSPORT, "stop-session"])
        self.assertNotEqual(rc, 0)
        self.assertEqual(json.loads(out.getvalue())["error"], "target-identity-mismatch")

    def test_unqualified_transport_pins_fail_before_device_dispatch(self):
        samples = (
            f"{TRANSPORT} offline transport_id:17",
            f"{TRANSPORT} device transport_id:0",
            f"{TRANSPORT} device",
            f"{TRANSPORT} device transport_id:17 transport_id:18",
            f"{TRANSPORT} device transport_id:17\n{TRANSPORT} device transport_id:18",
            f"{TRANSPORT} device transport_id:17\nother device transport_id:17",
        )
        for sample in samples:
            with self.subTest(sample=sample):
                def run(args, **kwargs):
                    self.assertEqual(args, ["adb", "devices", "-l"])
                    return subprocess.CompletedProcess(args, 0, sample, "")

                out = io.StringIO()
                with patch.object(cli.subprocess, "run", side_effect=run), contextlib.redirect_stdout(out):
                    rc = cli.main(["--adb", "adb", "--serial", HARDWARE, "--transport", TRANSPORT, "stop-session"])
                self.assertEqual(rc, 1)
                self.assertEqual(json.loads(out.getvalue())["error"], "transport-pin-unconfirmed")

    def test_provider_fields_may_arrive_in_either_order(self):
        def run(request):
            self.assertEqual(request, ["shell", "content", "call", "--user", "10",
                                       "--uri", cli.URI, "--method", "status"])
            return 0, response({"active": False, "ready": False}, order="reversed"), ""

        rc, result, _ = self.invoke(["status"], run, current_user="10")
        self.assertEqual(rc, 0)
        self.assertFalse(result["data"]["ready"])

    def test_android_user_readback_must_be_only_a_bounded_numeric_id(self):
        def unexpected(request):
            self.fail(f"Invalid user must not reach an Android operation: {request!r}")

        for invalid in ("current", "10 ; arbitrary", "-1", "1000000"):
            with self.subTest(user=invalid):
                rc, result, _ = self.invoke(["stop-session"], unexpected, current_user=invalid)
                self.assertEqual(rc, 1)
                self.assertEqual(result["error"], "current-user-unconfirmed")

    def test_malformed_provider_data_never_echoes_raw_payload(self):
        def run(request):
            return 0, "Result: Bundle[{ok=true, payload_b64=SECRET-UNRECOGNIZED}]\n", ""

        rc, result, _ = self.invoke(["status"], run)
        self.assertNotEqual(rc, 0)
        self.assertEqual(result["error"], "malformed-provider-receipt")
        self.assertNotIn("SECRET", repr(result))

    def test_partial_permission_grants_are_verified_for_current_user(self):
        permissions = list(cli.PERMISSIONS.values())

        def run(request):
            if request[1:3] == ["content", "call"]:
                self.assertEqual(request[3:5], ["--user", "10"])
                return 0, response({"active": False, "ready": False}), ""
            if request == ["shell", "run-as", cli.PACKAGE, "--user", "10", "/system/bin/id", "-u"]:
                return 0, "1010012\n", ""
            if request[1:3] == ["pm", "grant"]:
                self.assertEqual(request[3:6], ["--user", "10", cli.PACKAGE])
                self.assertIn(request[6], permissions)
                return (1, "", "private denial") if request[6] == permissions[1] else (0, "", "")
            self.assertEqual(request, ["shell", "dumpsys", "package", cli.PACKAGE])
            output = f"""Package [{cli.PACKAGE}]
    User 0: installed=true
      runtime permissions:
        {permissions[1]}: granted=true, flags=[ USER_SET ]
    User 10: installed=true
      runtime permissions:
        {permissions[0]}: granted=true, flags=[ USER_SET ]
        {permissions[1]}: granted=false, flags=[ ]
        {permissions[2]}: granted=true, flags=[ USER_SET ]
"""
            return 0, output, ""

        rc, result, commands = self.invoke(["pregrant"], run, current_user="10")
        self.assertNotEqual(rc, 0)
        self.assertEqual(result["outcome"], "partial")
        self.assertEqual(sum(call[4:6] == ("pm", "grant") for call in commands), 3)
        self.assertEqual({name: row["granted"] for name, row in result["data"]["permissions"].items()},
                         {permissions[0]: True, permissions[1]: False, permissions[2]: True})
        self.assertNotIn("private denial", repr(result))

    def test_pregrant_rejects_an_installed_nondeveloper_package(self):
        def run(request):
            if request[1:3] == ["content", "call"]:
                return 0, response({"active": False, "ready": False}), ""
            self.assertEqual(request, ["shell", "run-as", cli.PACKAGE, "--user", "0", "/system/bin/id", "-u"])
            return 1, "", "package not debuggable"

        rc, result, commands = self.invoke(["pregrant"], run)
        self.assertNotEqual(rc, 0)
        self.assertEqual(result["error"], "installed-developer-package-unconfirmed")
        self.assertFalse(any(call[4:6] == ("pm", "grant") for call in commands))

    def test_api_32_default_pregrant_skips_notifications_with_an_explicit_record(self):
        connect = cli.PERMISSIONS["bluetooth-connect"]
        advertise = cli.PERMISSIONS["bluetooth-advertise"]
        notifications = cli.PERMISSIONS["notifications"]

        def run(request):
            if request[1:3] == ["content", "call"]:
                return 0, response({"active": False, "ready": False}), ""
            if request[1:2] == ["run-as"]:
                return 0, "10100\n", ""
            if request[1:3] == ["pm", "grant"]:
                self.assertIn(request[6], {connect, advertise})
                return 0, "", ""
            self.assertEqual(request, ["shell", "dumpsys", "package", cli.PACKAGE])
            return 0, (f"User 0: installed=true\n  runtime permissions:\n"
                       f"    {connect}: granted=true, flags=[ ]\n"
                       f"    {advertise}: granted=true, flags=[ ]\n"), ""

        for sdk in ("31", "32"):
            with self.subTest(sdk=sdk):
                rc, result, commands = self.invoke(["pregrant"], run, sdk=sdk)
                self.assertEqual(rc, 0)
                self.assertEqual(result["data"]["android_sdk"], int(sdk))
                self.assertEqual(result["data"]["permissions"][notifications],
                                 {"applicable": False, "dispatched": False, "granted": None})
                self.assertEqual(sum(call[4:6] == ("pm", "grant") for call in commands), 2)

    def test_explicit_unsupported_notification_requests_are_rejected_without_grants(self):
        def run(request):
            self.assertEqual(request[-2:], ["--method", "status"])
            return 0, response({"active": False, "ready": False}), ""

        rc, result, commands = self.invoke(["pregrant", "--permission", "notifications",
                                            "--permission", "bluetooth-connect"], run, sdk="32")
        self.assertEqual(rc, 1)
        self.assertEqual(result["error"], "notifications-permission-not-applicable")
        self.assertFalse(any(call[4:6] == ("pm", "grant") for call in commands))

    def test_pregrant_fails_closed_when_android_sdk_cannot_be_read(self):
        def run(request):
            self.assertEqual(request[-2:], ["--method", "status"])
            return 0, response({"active": False, "ready": False}), ""

        for sdk in ("", "unknown", "34 35"):
            with self.subTest(sdk=sdk):
                rc, result, commands = self.invoke(["pregrant"], run, sdk=sdk)
                self.assertEqual(rc, 1)
                self.assertEqual(result["error"], "android-sdk-unconfirmed")
                self.assertFalse(any(call[4:6] == ("pm", "grant") for call in commands))

    def test_an_ambiguous_audio_request_reports_the_id_without_a_retry(self):
        def run(request):
            self.assertEqual(request[-4:], ["--method", "identify", "--arg", ID])
            return 0, "Result: lost", ""

        rc, result, commands = self.invoke(["identify", "--request-id", ID], run)
        self.assertNotEqual(rc, 0)
        self.assertEqual(result["outcome"], "pending")
        self.assertEqual(result["request_id"], ID)
        self.assertEqual(sum("--method" in call for call in commands), 1)

    def test_receipt_requires_matching_request_id(self):
        def run(request):
            self.assertEqual(request[-4:], ["--method", "receipt", "--arg", ID])
            mismatched = "01020001" + "43" * 16
            return 0, response({"result": mismatched}), ""

        rc, result, _ = self.invoke(["receipt", "--request-id", ID], run)
        self.assertNotEqual(rc, 0)
        self.assertEqual(result["error"], "malformed-effect-receipt")

    def test_selective_forget_sends_only_one_controller_id(self):
        def run(request):
            self.assertEqual(request[-4:], ["--method", "forget-browser", "--arg", ID])
            return 0, response({"revoked": True}), ""

        rc, result, _ = self.invoke(["forget-browser", "--controller-id", ID], run)
        self.assertEqual(rc, 0)
        self.assertTrue(result["data"]["revoked"])

    def test_install_checks_exact_bytes_even_when_qfm_reports_success(self):
        data = b"standalone candidate bytes"
        digest = hashlib.sha256(data).hexdigest()
        observed = "0" * 64
        path = "/data/app/~~example==/companion-example==/base.apk"
        with tempfile.TemporaryDirectory() as work:
            apk = Path(work) / "Quest Status.apk"
            apk.write_bytes(data)
            calls = []
            staged = None

            def run(args, **kwargs):
                nonlocal staged
                calls.append(args)
                if args[:3] == ["qfm", "apk", "inspect"]:
                    self.assertEqual(args[3], "--file")
                    self.assertEqual(args[5:], ["--json"])
                    staged = Path(args[4])
                    self.assertNotEqual(staged, apk)
                    self.assertEqual(staged.read_bytes(), data)
                    apk.write_bytes(b"replaced after inspection")
                    out = json.dumps({"Sha256": digest, "Identity": {"PackageName": cli.PACKAGE, "SplitName": None}})
                elif args[:3] == ["qfm", "apk", "install"]:
                    self.assertIn("--no-replace", args)
                    self.assertEqual(args[args.index("--serial") + 1], HARDWARE)
                    self.assertEqual(Path(args[args.index("--file") + 1]), staged)
                    self.assertEqual(staged.read_bytes(), data)
                    out = '{"success":true}'
                else:
                    self.assertEqual(args[:3], ["adb", "-s", HARDWARE])
                    request = args[3:]
                    if request == ["get-state"]:
                        out = "device\n"
                    elif request == ["shell", "getprop", "ro.serialno"]:
                        out = HARDWARE + "\n"
                    elif request == ["shell", "am", "get-current-user"]:
                        out = "10\n"
                    elif request == ["shell", "pm", "path", "--user", "10", cli.PACKAGE]:
                        out = f"package:{path}\n"
                    else:
                        self.assertEqual(request, ["shell", "sha256sum", path])
                        out = f"{observed}  {path}\n"
                return subprocess.CompletedProcess(args, 0, out, "")

            out = io.StringIO()
            with patch.object(cli.subprocess, "run", side_effect=run), contextlib.redirect_stdout(out):
                rc = cli.main(["--adb", "adb", "--serial", HARDWARE, "install",
                               "--qfm", "qfm", "--apk", str(apk), "--sha256", digest])
        self.assertEqual(rc, 3)
        self.assertEqual(json.loads(out.getvalue())["error"], "installed-apk-digest-unconfirmed")
        self.assertEqual(sum(call[:3] == ["qfm", "apk", "install"] for call in calls), 1)
        self.assertFalse(staged.exists())

    def test_wifi_install_inspects_with_qfm_and_dispatches_pinned_adb_only(self):
        data = b"standalone candidate bytes"
        digest = hashlib.sha256(data).hexdigest()
        path = "/data/app/~~example==/companion-example==/base.apk"
        for replace in (False, True):
            with self.subTest(replace=replace), tempfile.TemporaryDirectory() as work:
                apk = Path(work) / "Quest Status.apk"
                apk.write_bytes(data)
                calls = []
                staged = None

                def run(args, **kwargs):
                    nonlocal staged
                    calls.append(args)
                    if args == ["adb", "devices", "-l"]:
                        out = f"{TRANSPORT} device transport_id:{TRANSPORT_ID}\n"
                    elif args[:3] == ["qfm", "apk", "inspect"]:
                        staged = args[4]
                        self.assertEqual(Path(staged).read_bytes(), data)
                        out = json.dumps({"Sha256": digest, "Identity": {"PackageName": cli.PACKAGE, "SplitName": None}})
                    else:
                        self.assertEqual(args[:3], ["adb", "-t", TRANSPORT_ID])
                        request = args[3:]
                        if request == ["get-state"]:
                            out = "device\n"
                        elif request == ["shell", "getprop", "ro.serialno"]:
                            out = HARDWARE + "\n"
                        elif request == ["shell", "am", "get-current-user"]:
                            out = "10\n"
                        elif request[0] == "install":
                            self.assertEqual(request, ["install", "--user", "10", "-r" if replace else "-R", staged])
                            out = "Success\n"
                        elif request == ["shell", "pm", "path", "--user", "10", cli.PACKAGE]:
                            out = f"package:{path}\n"
                        elif request == ["shell", "sha256sum", path]:
                            out = f"{digest}  {path}\n"
                        else:
                            self.assertEqual(request[-2:], ["--method", "status"])
                            out = response({"active": False, "ready": False})
                    return subprocess.CompletedProcess(args, 0, out, "")

                options = ["--adb", "adb", "--serial", HARDWARE, "--transport", TRANSPORT, "install",
                           "--qfm", "qfm", "--apk", str(apk), "--sha256", digest]
                if replace:
                    options.append("--replace")
                out = io.StringIO()
                with patch.object(cli.subprocess, "run", side_effect=run), contextlib.redirect_stdout(out):
                    rc = cli.main(options)
                self.assertEqual(rc, 0)
                self.assertEqual(json.loads(out.getvalue())["data"]["sha256"], digest)
                self.assertEqual(calls.count(["adb", "devices", "-l"]), 1)

    def test_start_dispatch_is_single_and_readiness_uses_status(self):
        statuses = iter([{"active": False, "ready": False}, {"active": True, "ready": False},
                         {"active": True, "ready": True}])

        def run(request):
            if request[-2:] == ["--method", "status"]:
                return 0, response(next(statuses)), ""
            if request[-2:] == ["--method", "start"]:
                return 0, response({"dispatched": True}), ""
            self.assertEqual(request, ["shell", "am", "start", "-W", "--user", "0",
                                       "-n", cli.COMPONENT])
            return 0, "Starting\nStatus: ok\n", ""

        rc, result, commands = self.invoke(["start"], run)
        self.assertEqual(rc, 0)
        self.assertTrue(result["data"]["ready"])
        self.assertEqual(sum(call[-2:] == ("--method", "start") for call in commands), 1)


if __name__ == "__main__":
    unittest.main()
