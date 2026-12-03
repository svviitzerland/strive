<p align="center">
  <img src="docs/strive-icon.png" width="128" alt="Strive">
</p>

<h1 align="center">Strive</h1>

<p align="center">
  <b>A Huawei Health alternative for iPhone.</b><br>
  Your Huawei watch, your health and your own watch apps, from one simple app.
</p>

---

Huawei Health on iPhone keeps your watch closed. Strive talks to the watch directly over Bluetooth, so you get
your health data in a clean dashboard **and** can build and install your own apps on the watch, with no Android
phone involved.

## Features

- **Today:** readiness, strain and sleep from your watch, plus heart rate, blood oxygen and steps
- **Fitness and nutrition:** your training program, a workout logger, meals and supplements
- **Your own watch apps:** write them in JavaScript, install them from the iPhone, and let them talk to the phone
- **Watch faces:** any photo or `.hwt` face
- **Music:** songs on the watch, the iPhone's audio on the watch speaker, and Spotify
- **Navigation:** share a place from Apple Maps to Strive and the turns show up on your wrist

Tested on a HUAWEI WATCH GT 6 Pro; other Huawei *lite wearable* watches (GT 3–7, Watch Fit 4) use the same protocol.

## Getting started

You need a Mac with Xcode 16+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) and an iPhone on iOS 17+.

```bash
cp config/local.env.example config/local.env   # your team ID and bundle ID
make install DEVICE=<iPhone UDID>              # or: make project, then run from Xcode
```

Open Strive, go to **Watch → Find watch → Pair**.

Training and nutrition data are optional and come from your own [Supabase](https://supabase.com) project: run
[`supabase/schema.sql`](supabase/schema.sql) and put its URL and publishable key in `config/local.env`.

## Build your own watch app

```bash
make watch-apps
```

The guide covers signing, writing an app and messaging the phone: [docs/watch-apps.md](docs/watch-apps.md).
For pairing and watch troubleshooting, see [docs/watch.md](docs/watch.md).

## Credits

Strive is built on [HuaSideload](https://github.com/burak4arslan/huawei-watch-sideload-ios) by Burak Arslan,
and its Huawei protocol comes from [Gadgetbridge](https://codeberg.org/Freeyourgadget/Gadgetbridge).

Licensed under [AGPL-3.0](LICENSE). Not affiliated with Huawei.
