# Quest microphone probe

Standalone developer diagnostic for Android 14 or later. Open **Quest Mic Probe**
and choose a source to measure up to 16 seconds of headset microphone input.
The Android activity starts a microphone foreground service and the notification
has a Stop action. The service processes PCM in memory and only reports counts,
RMS, peak, recording-policy silence and hardware frame positions. The optional
keyword build also reports detection counts and timing. No network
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
command. The CLI pins the endpoint's current ADB transport ID. Start waits for
the probe activity to gain Android window focus. If a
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
Voice chat contention and longer sessions still need trials.

## Offline keyword test

The developer build listens for **“Hello world”** for up to 45 seconds. It uses
the already-tested `MIC` source. The offline detector receives only unsilenced
audio and discards partial phrases across a change in window focus or input
eligibility. A match updates the count and latest elapsed time in the relevant
window bucket. This is a diagnostic event with no app launch attached.

Prepare the pinned model and ARM64 runtime, then build. The optional fixture
flag uses the local Windows speech synthesizer to generate matching and
nonmatching audio for the on-headset self-test. Without the build property,
Gradle builds the capture-only probe.

```powershell
python examples/quest-microphone-probe/tools/prepare_keyword_assets.py --with-fixtures
.\gradlew.bat -p examples/quest-microphone-probe -PkioskKeywordProbe=true testDebugUnitTest lintDebug assembleDebug
```

On an already authorized ADB route, use the same serial and transport arguments
as above.

```powershell
python examples/quest-microphone-probe/probe_cli.py --serial <hardware-serial> keyword-self-test
python examples/quest-microphone-probe/probe_cli.py --serial <hardware-serial> start keyword
python examples/quest-microphone-probe/probe_cli.py --serial <hardware-serial> status
```

On Quest 2, the synthetic self-test passed with one positive match and zero
negative matches. A separate 45-second live run received unsilenced input during
VR Animation Player and reported zero detections in the quiet room. A later
attended test registered one spoken match with the probe visible, and one in a
fresh run while VR Animation Player held immersive focus and was rendering.
Android reported no silenced reads in either attended run. The detector
reported an event; the test was scoped to detection and service cleanup.

The self-test must report one detection for the synthetic **“Hello world”** and
zero for **“The elevator is ready.”** The live test is separate.

1. Verify the receipt is running with `keywordModelLoaded: true` and that
   eligible sample counts advance. Say the control phrase once, pause for a
   second, then say **“Hello world”** and pause again. Expect one match in
   `windowFocused`.
2. Start a new run, switch to VR Animation Player, and verify that the player is
   immersive and rendering before speaking. Repeat both phrases and look for
   one fresh increment in `windowNotFocused`.
3. Exercise active voice chat separately and inspect `silencedReads`. Android
   can leave the recording open while withholding audio. Stop the diagnostic or
   let the finite session expire and verify service closure.

The model and runtime are fetched into ignored local staging and pinned by
SHA-256. The APK, model files and synthetic audio are developer test artifacts.
The model is identified as Apache 2.0 in the upstream model archive. This
repository distributes source for the keyword variant. Review the exact
native runtime notices and model distribution terms before shipping its APK.
[sherpa-onnx keyword documentation](https://k2-fsa.github.io/sherpa/onnx/kws/index.html) ·
[Runtime release](https://github.com/k2-fsa/sherpa-onnx/releases/tag/v2.0.2) ·
[ONNX Runtime license](https://github.com/Microsoft/onnxruntime/blob/main/LICENSE)
