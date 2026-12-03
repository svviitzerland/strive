# Watch apps

How to build, sign and install the watch apps in [`watch/`](../watch), write new ones, and connect them to the
iPhone app. The watch runs HarmonyOS *lite wearable* JS apps; the phone does everything that needs the internet.

## Contents
1. [Requirements](#1-requirements)
2. [Signing (once)](#2-signing-once)
3. [Build and install](#3-build-and-install)
4. [A new watch app](#4-a-new-watch-app)
5. [Talking to the phone](#5-talking-to-the-phone)
6. [Things to know](#6-things-to-know)
7. [Troubleshooting](#7-troubleshooting)

---

## 1. Requirements

| | What for | How |
|---|---|---|
| **Huawei developer account** | signing watch apps | free, [developer.huawei.com](https://developer.huawei.com) |
| **OpenHarmony SDK (API 9)** | compiling | DevEco Studio 3.1 → Settings → SDK → OpenHarmony API 9 (`js` and `toolchains`). Default: `~/Library/Huawei/Sdk/openharmony/9` |
| **Node.js 16** | the compiler (ace-loader) | the Node DevEco installs, or `nvm install 16`. Newer versions don't work |
| **Java 11+** | packing and signing | `brew install openjdk@17` |
| Python 3 | package check, icons | comes with macOS |

Elsewhere? Set `OHOS_SDK=/path` or `NODE16=/path/to/node`.

## 2. Signing (once)

The watch only installs apps signed with a Huawei debug profile that **contains your watch's UDID**.

**a) Key and CSR** (signing tool from the SDK):
```bash
SDK=~/Library/Huawei/Sdk/openharmony/9
cd signing
java -jar $SDK/toolchains/lib/hap-sign-tool.jar generate-keypair \
  -keyAlias mykey -keyAlg ECC -keySize NIST-P-256 \
  -keystoreFile mykey.p12 -keyPwd YOURPASSWORD -keystorePwd YOURPASSWORD
java -jar $SDK/toolchains/lib/hap-sign-tool.jar generate-csr \
  -keyAlias mykey -keyPwd YOURPASSWORD -keystoreFile mykey.p12 -keystorePwd YOURPASSWORD \
  -subject "C=US,O=Your Name,OU=Your Name,CN=mykey" -signAlg SHA256withECDSA -outFile mykey.csr
echo -n YOURPASSWORD > password.txt
```

**b) AppGallery Connect** ([developer.huawei.com](https://developer.huawei.com) → AppGallery Connect):
1. **Certificates → New:** type **Debug**, upload `mykey.csr`, save the `.cer` as `signing/mykey-debug.cer`.
2. **Devices → Add:** type **Sports watch**, paste the UDID from Strive (**Watch** → tap the watch).
   On HarmonyOS 6 watches use the **Developer UDID** (see [HUASIDELOAD.md](HUASIDELOAD.md)).
3. **My projects → Add app:** HarmonyOS app, device **Sports watch**, the app's package name
   (`bundleName` in its `entry/src/main/config.json`). No capabilities or permissions.
4. **Profiles → Add:** that app, type **Debug**, your certificate and watch. Save the `.p7b` as
   `signing/profiles/<package>.p7b`.

Steps 3 and 4 again for every new app. Then copy `signing/signing.env.example` to `signing/signing.env`.
Nothing in `signing/` except the example and README is committed.

## 3. Build and install

```bash
make watch-apps                              # every app in watch/ → build/watch/<app_name>.bin
scripts/build-watch-app.sh watch/spotify     # or one app
make install DEVICE=<iPhone UDID>            # the iPhone app bundles everything in build/watch/
```

Then **Watch → Apps → Install**. A `.bin` can also be sent to the iPhone (AirDrop, Files) and
installed with **Install from Files**, without rebuilding the iPhone app.

The build script replaces `__STRIVE_PHONE_PACKAGE__` in the app's JS with `STRIVE_BUNDLE_ID` from
`config/local.env`: watch apps only accept messages from that iPhone app. At the end it checks the package against
the watch installer's rules (`scripts/check-watch-bin.py`); "WILL NOT INSTALL" comes with the reason.

**Updating:** increase `version.code` in `config.json` (the watch refuses the same or a lower version).

## 4. A new watch app

Copy an existing app (`cp -R watch/navigation watch/my-app`) and change:
- `entry/src/main/config.json`: `bundleName` (your package) and `version`.
- `entry/src/main/resources/base/element/string.json`: `app_name`, the name on the watch (≤ 30 characters).
- `resources/base/media/icon.png` (114×114) and `icon_small.png` (41×41).

## 5. Talking to the phone

On the watch, `common/bridge.js`:
```js
import bridge from '../../common/bridge.js';
bridge.listen(function (message) { /* from the phone: {"t": ..., ...} */ });
bridge.start();
bridge.send({ t: 'hello' }, function (ok) { /* delivered? */ });
```

On the iPhone, a `WatchIntegration` (`Strive/Core/Watch/WatchIntegration.swift`), placed in
`Strive/Integrations/<Name>/` and added to `WatchIntegrations.all()`:
```swift
@MainActor
final class MyIntegration: WatchIntegration {
    private weak var host: WatchIntegrationHost?
    var watchPackages: [String] { ["com.yourname.watch.myapp"] }
    func attach(to host: WatchIntegrationHost) { self.host = host }
    func handle(_ message: [String: Any], from package: String) async -> Bool {
        guard message["t"] as? String == "hello" else { return false }
        host?.bridge(for: package)?.send(["t": "hello", "s": "Hi!"])
        return true
    }
}
```
Its settings go in `sections()` and appear on the **Watch** tab (see `WatchView`). The host also offers notifications,
the watch's music screen and the watch speaker (`WatchSpeaker`: `onPlaying`, `onEnded`, `ring()`,
`onVolumeGesture`).

## 6. Things to know

Found by testing on the watch; most give no error at all, just "103", a black screen or a frozen watch.
For **103**, the last percent in the log tells which check failed: right after 10% the signature or profile was
refused, after 50% the package content was.

| Symptom | Cause | Fix |
|---|---|---|
| **103** right after 10% | watch UDID not in the profile / wrong package name / wrong certificate | section 2; `scripts/check-watch-bin.py` |
| **103** after 50% | no `icon_small` | add `icon_small.png` (41×41) |
| **103** after 50% | `version.code` not higher than installed | increase it |
| **103** after 50% | installed copy signed with another certificate | remove it first |
| **Black screen** at launch | `import x from '@system.wearengine'` | `requireModule('@system.wearengine')` in try/catch (as `bridge.js` does) |
| Watch **freezes** at launch | connecting to the phone on the first page | a plain splash page + `router.replace`, connect there |
| Watch **freezes** at launch | `module.metaData.supportLists` in `config.json` | leave it out |
| Memory fills | the lite `canvas` has no `clearRect` | swap between two canvases with `if` |
| `fillText` draws nothing | the canvas font needs a family name | use a `<text>` on top |
| Messages don't arrive | messages over ~1 KB | split them (`WatchAppBridge.sendBatch`) |

Also: keep the screen on with `requireModule('@system.brightness').setKeepScreenOn({ keepScreenOn: true })`; the
JS engine (JerryScript) is small and slow, so write short code with `var` and plain objects; each Bluetooth message
takes ~0.3 s round trip.

## 7. Troubleshooting

- **App on the watch but not listed:** **Remove by package name…** under Apps & watch faces.
- **"Could not reach the phone":** Strive must be running and connected (background is fine, force-quit is not).
- **Live log on a Mac** (iPhone unlocked):
  ```bash
  xcrun devicectl list devices
  xcrun devicectl device process launch --device <UDID> --console <your bundle ID>
  ```
  Add `-e '{"STRIVE_DIAG":"1"}'` to also ask the watch for its supported commands and capabilities.
- Pairing and watch faces: [HUASIDELOAD.md](HUASIDELOAD.md).
