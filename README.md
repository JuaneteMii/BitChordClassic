# BitChord Classic (iOS 8.0 – 11.4, armv7 + arm64)

A lightweight, pure **Objective-C + UIKit** music streaming client inspired by **BitChord** and classic **Apple Music (iOS 8.4 / iOS 9)** — engineered specifically for 32-bit (`armv7`) and 64-bit (`arm64`) legacy iPhones and iPads such as **iPhone 4S (iOS 8.4.1)**, **iPhone 5 / 5c (iOS 8.4.1 / 10.3.3)**, **iPhone 5s / 6**, and **iPad 2 / 3 / 4 / Air**.

## Features
- **True 32-bit (`armv7`) + 64-bit (`arm64`) Universal Binary:** Runs natively on iOS 8.0 through iOS 11.4+.
- **100% Serverless Local Audio Proxy (`127.0.0.1`):** Embedded in-app HTTP Range proxy fetches YouTube Music audio in fast 512 KB chunks so `AVPlayer` starts quickly and plays smoothly without 1-minute cutoffs.
- **Built-in JioSaavn 320 kbps AAC Addon:** Automatically upgrades matching songs to 320 kbps AAC with a per-song *Use Original YouTube Audio* toggle.
- **Classic Apple Music iOS 8.4 / 9 UI:** Crisp white or Dark Mode UI, frosted `UIVisualEffectView` MiniPlayer, persistent last-played track, lock-screen controls (`MPNowPlayingInfoCenter`), LRCLIB lyrics, and RAM-only bounded artwork cache (14 MB max) tuned for 512 MB RAM devices.
- **Bilingual:** English & Español.

## Tip for iOS 8 / iOS 9 Devices
For smooth HTTPS connections to YouTube Music and LRCLIB on iOS 8–9, make sure modern root certificates (such as **ISRG Root X1** and **DigiCert Global Root G2**) are installed from `http://tlsroot.litten.ca`.
