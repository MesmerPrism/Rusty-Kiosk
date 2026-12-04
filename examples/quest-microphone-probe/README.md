# Quest microphone probe

Standalone developer diagnostic for Android 14 or later. Open **Quest Mic Probe**
and choose a source to measure up to 16 seconds of headset microphone input.
The Android activity starts a microphone foreground service and the notification
has a Stop action. The service processes PCM in memory and only reports counts,
RMS, peak, recording-policy silence and hardware frame positions. No network
permission or release build is present.

Build from the repository root:

```powershell
.\gradlew.bat -p examples/quest-microphone-probe testDebugUnitTest lintDebug assembleDebug
```

Install the inspected debug APK with QuestIonAble File Manager to one authorized
ADB target. The APK is under `examples/quest-microphone-probe/build/outputs/apk/debug/`.
The operator is available only to the ADB shell and accepts fixed operations.

```powershell
python examples/quest-microphone-probe/probe_cli.py --serial <hardware-serial> pregrant
python examples/quest-microphone-probe/probe_cli.py --serial <hardware-serial> start mic
python examples/quest-microphone-probe/probe_cli.py --serial <hardware-serial> status
python examples/quest-microphone-probe/probe_cli.py --serial <hardware-serial> stop
```

For Wi-Fi ADB, supply the already-connected `--transport <ip:port>` before the
command. Start waits for the probe activity to gain Android window focus. If a
Horizon surface prevents that, the arm expires after 15 seconds. The command's
dispatch receipt precedes app runtime evidence. Select `start voice` to test
Android's `VOICE_RECOGNITION` input.

Compare `eligibleSamples`, `nonzeroSamples`, `silencedReads` and the hardware
frame positions. The `windowNotFocused` bucket measures loss of Android window
focus. For an immersive handoff claim, also verify the other app's XR session
focus and make a fresh sound while it holds focus. Test voice chat separately.
An open recorder or advancing hardware frame count can coexist with policy
silence. Quiet-room noise can establish live signal but cannot qualify spoken
keyword recognition.

## Quest 2 bench result

On one Android 14 Quest 2, both input sources delivered advancing audio frames
and nonzero samples while Meta's VR focus service identified VR Animation Player
as the immersive app and listed it as rendering. The 16-second runs delivered
581,760 and 578,880 unsilenced samples after the probe lost Android window focus,
respectively. This tested quiet-room input without a competing microphone user.
Speech recognition, voice chat contention and long sessions still need trials.
