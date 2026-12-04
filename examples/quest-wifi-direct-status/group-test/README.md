# Attended Quest Wi-Fi Direct group test

This separate debug fixture creates one temporary peerless group while the
headset remains connected to its saved router. The Windows runner verifies
that the same physical Meta USB device is present and authorized in ADB.
Run it first without `--execute` for the status-only USB and radio check.

The fixture checks both app group and connection status before it requests
creation. A per-run group name identifies its temporary group, and its
passphrase stays inside the app. It reports formation only after reading an
exact local-owned group and formed connection. It holds that group for 12
seconds. Cleanup checks the exact local-owned group before asking Android to
remove its current group, then confirms the group and connection are clear.
Android's removal API takes no group identity, so the read and removal are
separate operations. Keep the headset exclusive to this test and close any
other P2P controls or apps that could change group state. The fixture admits
one trial per process and retains admission while cleanup is unresolved.
The host checks the saved router before, during, and after the trial. It
checks system P2P state while the group is active and both group state and
Direct IPv4 route clearance afterward.

## Build and host checks

From the Kiosk repository root, using Android API 34 and Python 3.11 or later:

```powershell
.\gradlew.bat -p examples/quest-wifi-direct-status/group-test testDebugUnitTest lintDebug assembleDebug
python -B -m unittest discover -s examples/quest-wifi-direct-status/group-test
```

The debug APK is under `group-test/build/outputs/apk/debug/`. Its activity
requires the caller to hold Android's `DUMP` permission. This fixture uses
the public Wi-Fi Direct API and declares the Nearby Devices runtime
permission. The runner inspects and installs the same private, digest-pinned
base APK copy through the selected ADB executable. An installed fixture with
a different digest requires a separate inspected uninstall. The runner checks
the current primary Android user (0), installed APK digest, and Nearby Devices
grant for user 0 before dispatch. The package is for attended developer
sideload only.

## Run on one Quest

Connect the Quest to the Windows host using USB and approve debugging on the
headset if prompted. Keep the headset awake on its existing router. Set the
variables below to the exact physical serial, the pinned APK digest and file,
the inspected QFM CLI, the Agent Board PowerShell wrapper, and a fresh private
receipt path. From this directory:

```powershell
python group_test.py --usb-serial $questPhysicalSerial
python group_test.py --usb-serial $questPhysicalSerial --execute --band auto `
  --apk $verifiedApk --apk-sha256 $verifiedApkSha256 --qfm $qfmExe `
  --agent-board $agentBoardWrapper --receipt $privateReceipt
```

The runner reserves and releases the exact headset through Agent Board.
While cleanup is pending, it retains the reservation until it expires and
leaves the fixture available for diagnosis. Inspect the receipt and use USB
system readback before another trial. The local APK remains installed for
reuse and the runner stops its package after verified cleanup.

Start with `auto`. Once it passes, run the same test with `2ghz` or `5ghz`
and a new receipt path. The band selects a range. `--expected-frequency-mhz`
adds a measurement gate for a specific observed channel. The runner records
the system frequency where Android reports one and checks that it agrees
with the app's readback.

For two-headset validation, use the existing Stereo Body Swap owner and
client fixtures with separate USB routes. Record both observed frequencies
before traffic and again before cleanup. Peer discovery, bilateral channel
agreement, streaming, and router-disconnect cleanup are separate tests.

## Qualification

The debug build and host tests passed. The runner was also exercised against
the current Wi-Fi-only Quest 2 and refused dispatch because there was no
authorized USB route.

An attended USB trial of the preceding APK on one Quest 2 passed in all three
modes. The app and system reported the same frequency for each group.

| Requested band | Observed Direct frequency |
| --- | --- |
| Automatic | 2412 MHz |
| 2.4 GHz | 2437 MHz |
| 5 GHz | 5805 MHz |

The same router stayed associated during and after each run. Each temporary
group and Direct IPv4 route cleared and the fixture stopped. A later idle
check also confirmed the original Wi-Fi ADB route still responded. This
qualifies single-device group ownership and cleanup. Peer discovery and
streaming need a separate bilateral trial.
