# The watch

Strive is the watch's only app: it replaces Huawei Health. This part of Strive comes from
[HuaSideload](https://github.com/burak4arslan/huawei-watch-sideload-ios) by Burak Arslan, whose Huawei protocol is a
Swift port of [Gadgetbridge](https://codeberg.org/Freeyourgadget/Gadgetbridge). Your own watch apps:
[watch-apps.md](watch-apps.md).

> Unofficial protocol, not affiliated with Huawei. Developed on a WATCH GT 6 Pro; other Huawei *lite wearable*
> watches (GT 3–7, Watch Fit 4, recent bands) use the same protocol.

## Pairing

**Watch → Find watch**, tap your watch, **Pair** and accept on the watch. Strive sets the watch up after pairing
and reconnects by itself from then on, also in the background (don't swipe it away in the app switcher).

## What's on the Watch tab

| | |
|---|---|
| **Apps** | install the watch apps built into Strive or a signed `.bin` from Files; update and remove them |
| **Watch faces** | a photo on the watch's Gallery face, any `.hwt` from Files, and the faces on the watch |
| **Music** | songs for the watch's own player, the iPhone's audio on the watch speaker |
| **Spotify** | log in once (shown when the Spotify watch app is installed) |
| **The watch itself** | tap it: details, the UDID for signing your own apps, forget the watch |

**Navigation:** in Apple Maps, open a place → **Share → Strive**. The turns go to the watch and Apple Maps starts
the drive on the phone (with the Navigasi watch app installed).

`.bin` and `.hwt` files copied into Strive's folder (Files → On My iPhone → Strive) show up by themselves.

## When something's off

- **Watch not found:** toggle Bluetooth and search again; make sure no other app holds the watch.
- **Pairing fails after a watch reset:** tap the watch → **Forget this watch**, then pair again.
- **Face install fails with 0x222E4:** the watch is full; delete a face under **Watch faces → On the watch**.
- **App install fails with 103:** [watch-apps.md](watch-apps.md#6-things-to-know).
- **Anything else:** **Log → Copy** and keep it with the report.
