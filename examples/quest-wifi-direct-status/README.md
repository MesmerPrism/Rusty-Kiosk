# Quest Wi-Fi Direct status probe

This standalone developer APK observes the app's Android Wi-Fi Direct state.
Opening the activity runs a single four-second query. It opens a
`WifiP2pManager.Channel`, requests P2P state, group info, and connection info,
then closes its channel after the three replies, timeout, or activity stop.
It has no network listener, peer discovery, or group and router controls.

The visible activity and the `QuestWifiDirectStatus` log tag emit the same
structured receipt. Missing replies or payloads are explicit. An observed null
group sets `group_present` to false. An unanswered group request leaves that
field null. The receipt contains no addresses, network names, or credentials.

## Build and run

Use the repository's Gradle wrapper from its root and Android API 34.

```powershell
.\gradlew.bat -p examples/quest-wifi-direct-status testDebugUnitTest assembleDebug
```

Inspect and sideload the debug APK on the exact authorized Quest through
QuestIonAble File Manager. The APK is
`examples/quest-wifi-direct-status/build/outputs/apk/debug/QuestWifiDirectStatus-debug.apk`.
Grant this debug package's declared Nearby Devices permission at install or
through Android settings. Confirm installed bytes against the inspected APK.
Open **Quest Wi-Fi Direct Status** or use its exact component when the typed
launcher cannot dispatch.

```powershell
adb -s $questAdbTarget shell am start -W -n io.github.mesmerprism.questwifidirectstatus/.StatusActivity
adb -s $questAdbTarget logcat -d -s QuestWifiDirectStatus:I '*:S'
```

Match a fresh terminal receipt. `status: complete` means all three callbacks
arrived. `channel_close: returned` means the close call returned. Use separate
system readback for router association and radio state. Stop the diagnostic
package after collecting the receipt if the operator session requires cleanup.

## Verified on Quest 2

On the December 4 Android 14 test over the existing Wi-Fi ADB link, all three
callbacks arrived in 36 ms. The P2P manager reported state 2 (enabled), an empty
group result and no formed connection. The channel close returned. After the
probe stopped, independent system readback showed the router still associated
at 5180 MHz, both Direct interfaces down and the P2P service idle. The router
frequency is independent of the Direct group frequency.

This qualifies app-context status only. Active formation and removal, peer
discovery, frequency selection, and router-disconnect cleanup are separate
tests. This app supports developer sideloading and builds a debug APK only.

The [attended group test](group-test/README.md) provides the separate debug
fixture and USB-gated runner for one temporary group.

[Android Wi-Fi Direct manager](https://developer.android.com/reference/android/net/wifi/p2p/WifiP2pManager)
