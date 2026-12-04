"""Operate only the standalone debug microphone probe over authorized ADB."""

import argparse
import json
import re
import subprocess
import sys
import time

PACKAGE = "io.github.mesmerprism.questmicprobe"
URI = f"content://{PACKAGE}.operator"
PERMISSIONS = ("android.permission.RECORD_AUDIO", "android.permission.POST_NOTIFICATIONS")


def run(argv):
    result = subprocess.run(argv, capture_output=True, text=True, timeout=15, check=False)
    if result.returncode:
        raise RuntimeError(result.stderr.strip() or result.stdout.strip() or "ADB command failed")
    return result.stdout.strip()


def resolve_transport(rows, endpoint):
    devices = [line.split() for line in rows.splitlines() if line.strip()]
    matches = [row for row in devices if row[0] == endpoint]
    if len(matches) != 1 or matches[0][1:2] != ["device"]:
        raise RuntimeError("The ADB endpoint is absent, offline, or ambiguous")
    ids = [field.partition(":")[2] for field in matches[0][2:] if field.startswith("transport_id:")]
    if (len(ids) != 1 or not re.fullmatch(r"[1-9][0-9]{0,19}", ids[0])
            or int(ids[0]) > (1 << 64) - 1):
        raise RuntimeError("The ADB endpoint has no valid transport ID")
    marker = f"transport_id:{ids[0]}"
    if sum(row[2:].count(marker) for row in devices) != 1:
        raise RuntimeError("The ADB transport ID is ambiguous")
    return ids[0]


def execute(args):
    if args.transport and args.transport != args.serial:
        rows = run([args.adb, "devices", "-l"])
        transport = [args.adb, "-t", resolve_transport(rows, args.transport)]
    else:
        transport = [args.adb, "-s", args.serial]
    if run(transport + ["shell", "getprop", "ro.serialno"]) != args.serial:
        raise RuntimeError("The ADB transport does not match the requested headset")
    installed = run(transport + ["shell", "pm", "path", PACKAGE])
    if not installed.startswith("package:"):
        raise RuntimeError("Install the standalone debug probe APK first")

    def call(method):
        reply = run(transport + ["shell", "content", "call", "--uri", URI, "--method", method])
        if not reply.startswith("Result: Bundle[{"):
            raise RuntimeError(reply or "No response from the probe operator")
        return reply

    def receipt(method):
        match = re.fullmatch(r"Result: Bundle\[\{receipt=(\{.*\})\}\]", call(method))
        if match is None:
            raise RuntimeError("Unrecognized probe status response")
        return json.loads(match[1])

    if args.command == "status":
        print(json.dumps(receipt("status"), indent=2))
    elif args.command == "keyword-self-test":
        if call("keyword-self-test") != "Result: Bundle[{started=true}]":
            raise RuntimeError("Offline keyword build required, or an earlier self-test is still running")
        deadline = time.monotonic() + 15
        while time.monotonic() < deadline:
            result = receipt("keyword-self-test-status")
            if result["state"] != "running":
                print(json.dumps(result, indent=2))
                if result["state"] != "pass":
                    raise RuntimeError("Keyword self-test did not pass")
                return
            time.sleep(0.3)
        raise RuntimeError("Keyword self-test timed out")
    elif args.command == "pregrant":
        call("status")
        for permission in PERMISSIONS:
            run(transport + ["shell", "pm", "grant", PACKAGE, permission])
        details = run(transport + ["shell", "dumpsys", "package", PACKAGE])
        for permission in PERMISSIONS:
            if f"{permission}: granted=true" not in details:
                raise RuntimeError(f"Android did not confirm {permission}")
        print(json.dumps({"granted": PERMISSIONS}))
    elif args.command == "start":
        if call(f"arm-{args.source}") != "Result: Bundle[{armed=true}]":
            raise RuntimeError("Probe busy or offline keyword assets unavailable")
        component = f"{PACKAGE}/.ProbeActivity"
        launched = run(transport + ["shell", "am", "start", "-W", "-n", component])
        if not re.search(r"^Status: ok\s*$", launched, re.MULTILINE):
            raise RuntimeError(launched)
        print(json.dumps({"state": "start-requested", "source": args.source}))
    elif args.command == "stop":
        print(call("stop"))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb", default="adb")
    parser.add_argument("--serial", required=True, help="physical serial from ro.serialno")
    parser.add_argument("--transport", help="already-connected Wi-Fi ADB address")
    commands = parser.add_subparsers(dest="command", required=True)
    for command in ("status", "pregrant", "stop", "keyword-self-test"):
        commands.add_parser(command)
    start = commands.add_parser("start")
    start.add_argument("source", choices=("mic", "voice", "keyword"))
    args = parser.parse_args()
    try:
        execute(args)
    except (RuntimeError, ValueError, OSError, subprocess.TimeoutExpired) as error:
        print(str(error), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
