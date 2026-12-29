# Third-Party Notices

Facet incorporates ideas, protocols, or code adapted from the following open-source projects:

- **hotd0g** — Copyright (C) 2026 Simon Münch (`lostfnm`), licensed under **GPL-3.0**.
  - https://github.com/lostfnm/hotd0g
- **NeoSpring** — `rooootdev`, `neonmodder123`, `skadz108`, licensed under **GPL-3.0**.
  - https://github.com/rooootdev/neospring
- **AirBeep** — `LinkPass888`, call recording tone paths, silent audio assets, and hotd0g shim structure.
  - https://github.com/LinkPass888/AirBeep
- **Nugget / GoldenNugget** — `leminlimez` / `GoldensHQ`, status bar override structure and preference key references.
  - https://github.com/leminlimez/Nugget
- **ResSet 27** — `Jond-ie`, display-resolution tool adapted and localized (based on ResSet16 / hotd0g), licensed under **GPL-3.0**. Display catalog: hardware identifiers from DeviceKit, pixel dimensions from iOS Resolution.
  - https://github.com/Jond-ie/ResSet27
- **WQManager （应用数据管理）** — `hseons` / 木木， iOS app-data backup/restore and per-app cache cleaning adapted into Dimension as the 应用数据管理 tool (app overview, encrypted backups, restore workbench, cache cleaner, container browser, Wi-Fi share/migration), licensed under **GPL-3.0**. Sandbox access reuses Dimension's existing worse_query channel (Sources/Access) instead of the upstream reimplementation; the upstream WQGrantTable borrow/eviction bookkeeping is retained. The standalone app's AppDelegate/SceneDelegate/main, share extension and assets are not included. Full license text: `LICENSE-WQManager-GPL-3.0.txt`.
  - https://github.com/hseons/WQManager
- **GestaltX (MobileGestalt)** — Copyright (C) 2026 `huamidev` (`huami1314`), on-device MobileGestalt editor, v1.2.0, licensed under **GPL-3.0-only**. Dimension 1.3.1 replaces its previous MobileGestalt page with GestaltX's editor (preset categories, CacheExtra field editor, change review, backups, session log, NeoSpring respring; sources under `Sources/GestaltX/` with per-file SPDX/copyright headers and Dimension adaptation notes). Adaptations: device access reuses Dimension's existing worse_query channel (`GXEntitlementsReader.usableAppGroups()` + `worse_query`) instead of the upstream GXCustomizationAccess multi-route escape; the share-extension import (SharedPlistInbox/SharedAppGroups) is not included, local plist file import with device-ownership verification is kept; Customization/Wallpaper/Dialer/AppAudio/LaunchArtwork/DevicePairing/SystemSettings/SandboxToken/StarPrompt/Welcome/About are not included; the Dynamic Island preset/subtype picker is removed so the island is written only through Dimension's Gester channel card; the Sales Region picker is removed and the sales-region fields are read-only (only the region-code field is written, verified before/after every device write). NeoSpring respring (rooootdev/neonmodder123/skadz108, adapted from Nouvborne/Ketamine, GPL-3.0) attribution is retained in the NeoSpringView file header. Full license text: `LICENSE-GestaltX-GPL-3.0.txt`.
  - https://github.com/huami1314/GestaltX
- **Gester** — Copyright (c) 2026 KAMUI contributors (`sasobhabha`), iOS 27.x sandbox-escape + MobileGestalt editor, licensed under **MIT**. Only its escape engine (`BQCore.h`/`BQCore.m`, `respring.html`, vendored unmodified under `Sources/Gester/`) is included, and Dimension uses it solely for the Dynamic Island toggle/layout on the MobileGestalt page; Gester's own UI, presets, PosterBoard and settings are not included, and its class-2 parent fallback stays off. Full license text: `LICENSE-Gester-MIT.txt`.
  - https://github.com/sasobhabha/Gester
- **GlassForSlabs （直板也要玻璃）** — `VincentGan260`, per-app Liquid Glass toggles adapted into Dimension (ZB*Store data layer for WeChat/QQ/WeCom/X/JD/Weibo/Taobao/Bilibili/Dianping/Xiaohongshu/TikTok, v2.1.1), licensed under **GPL-3.0**. Sandbox access reuses Dimension's existing hotd0g / worse_query channels instead of the upstream IoSBosed routing layer. WeChat module integrates the WCLab experiment-cache engine; Weibo module reuses WBDuoGlass experiment keys.
  - https://github.com/VincentGan260/GlassForSlabs
- **WCLab （微信实验室）** — `huami1314` (`huamidev`), WeChat gray-release experiment switches adapted into Dimension as the 微信实验室 tool (curated experiments, remote catalog sync, config import/export, key explorer, backups, hot update, multi-account/multi-clone, launch artwork, notification sounds, Egg), v2.0.5, licensed under **GPL-3.0**. Sandbox access reuses Dimension's existing hotd0g / worse_query channels (ZBDimensionBridge) instead of the upstream WCHotd0g / worse_query copies; the StarPrompt upsell is not included. Full license text: `LICENSE-WCLab-GPL-3.0.txt`.
  - https://github.com/huami1314/WCLab
- **Locus （虚拟定位）** — `ChrisMack32` and Locus contributors, on-device location simulation (map pin, joystick, routes, GPX, iOS 27 on-device pairing, RPPairing import), v1.0.3, licensed under **MIT**. Engine and UI source adapted into Dimension under `Sources/VirtualLocation/` with Chinese localization; the standalone app entry and Easter egg are not included, and its external LocalDevVPN hand-off is replaced by Dimension's built-in tunnel. Location injection uses the MIT-licensed idevice FFI (`Vendor/idevice/idevice.h` + module map in repo; the 91 MB `libidevice_ffi.a` is not committed — CI downloads it from the upstream v1.0.3 tag and verifies its SHA-256). Full license text: `LICENSE-Locus-MIT.txt`.
  - https://github.com/ChrisMack32/Locus
- **LocalDevVPN （内置隧道）** — SideStore Team, loopback Packet Tunnel. Dimension's built-in tunnel extension (`Sources/DimensionTunnel/`, product name DimensionTunnel) **is based on and uses code from** LocalDevVPN's TunnelProv provider; it is not a redistribution or rebranding of the whole LocalDevVPN project. Licensed under the **StosVPN License**; full license text: `LICENSE-LocalDevVPN-StosVPN.txt`.
  - https://github.com/jkcoxson/LocalDevVPN
- **worse_query** — Copyright (C) 2026 Taj C (`forcequitOS`), sandbox-escape access used by the 应用数据管理 (WQManager), MobileGestalt (GestaltX), GlassForSlabs and WCLab tools, licensed under **GPL-3.0**.
  - https://github.com/forcequitOS/worse_query
- **Terminus** — `Revealer-team` (0xjohnny, ecc521, forcequit, htrowii, weezerOSINT), vendored at commit `ab98ffe002422df52f26d3480f6e839ac982f51f`, licensed under **GPL-3.0**.
  - https://github.com/Revealer-team/Terminus
  - Bundled dependencies: **libgrabkernel2** by Alfie CG (MIT), **partial** by dhinakg (MIT).
  - The vendored copy and its local changes are documented in [`Sources/Terminus/VENDORED.md`](Sources/Terminus/VENDORED.md).
- **lara-f2 / Cyanide-Terminus** — material recipe editing conventions and SpringBoard RemoteCall action recipes adapted for use over the Terminus Duo session, **GPL-3.0**.
- **FilzaJailed27Terminus** — `34306` (Huy Nguyen), licensed under **GPL-3.0**. The in-process sandbox-extension-token escape and the direct `apfs_own` inode ownership primitive (uid/gid rewrite in kernel memory for writing root-owned files) used in `Sources/Core/FacetKRWFile.m`, and the iOS 26/27 kernelcache offset tables, are adapted from this project.
  - https://github.com/34306/FilzaJailed27Terminus

## ZIPFoundation

[ZIPFoundation](https://github.com/weichsel/ZIPFoundation) is used to read keypad theme archives.
The release `0.9.21` source is vendored under `Sources/Vendor/ZIPFoundation` so the
arm64e device build can compile it as part of the app target.

MIT License

Copyright (c) 2017-2026 Thomas Zoechling (https://www.peakstep.com)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
