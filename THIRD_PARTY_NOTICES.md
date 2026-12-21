# Third-Party Notices

Facet incorporates ideas, protocols, or code adapted from the following open-source projects:

- **hotd0g** — Copyright (C) 2026 Simon Münch (`lostfnm`), licensed under **GPL-3.0**.
  - https://github.com/lostfnm/hotd0g
- **NeoSpring** — `rooootdev`, `neonmodder123`, `skadz108`, adapted via GestaltX, licensed under **GPL-3.0**.
  - https://github.com/rooootdev/neospring
- **AirBeep** — `LinkPass888`, call recording tone paths, silent audio assets, and hotd0g shim structure.
  - https://github.com/LinkPass888/AirBeep
- **Nugget / GoldenNugget** — `leminlimez` / `GoldensHQ`, status bar override structure and preference key references.
  - https://github.com/leminlimez/Nugget
- **ResSet 27** — `Jond-ie`, display-resolution tool adapted and localized (based on ResSet16 / hotd0g), licensed under **GPL-3.0**. Display catalog: hardware identifiers from DeviceKit, pixel dimensions from iOS Resolution.
  - https://github.com/Jond-ie/ResSet27
- **GestaltX** — `huamidev` (`huami1314`), MobileGestalt editor adapted into Dimension (presets, CacheExtra field editor, backups, plist import/export), licensed under **GPL-3.0**. Public MobileGestalt key mappings cross-checked against MGKeys, Nugget and mond.
  - https://github.com/huami1314/GestaltX
- **GlassForSlabs （直板也要玻璃）** — `VincentGan260`, per-app Liquid Glass toggles adapted into Dimension (ZB*Store data layer for WeChat/QQ/WeCom/X/JD/Weibo/Taobao/Bilibili/Dianping/Xiaohongshu/TikTok, v2.1.1), licensed under **GPL-3.0**. Sandbox access reuses Dimension's existing hotd0g / worse_query channels instead of the upstream IoSBosed routing layer. WeChat module integrates the WCLab experiment-cache engine; Weibo module reuses WBDuoGlass experiment keys.
  - https://github.com/VincentGan260/GlassForSlabs
- **WCLab （微信实验室）** — `huami1314` (`huamidev`), WeChat gray-release experiment switches adapted into Dimension as the 微信实验室 tool (curated experiments, remote catalog sync, config import/export, key explorer, backups, hot update, multi-account/multi-clone, launch artwork, notification sounds, Egg), v2.0.5, licensed under **GPL-3.0**. Sandbox access reuses Dimension's existing hotd0g / worse_query channels (ZBDimensionBridge) instead of the upstream WCHotd0g / worse_query copies; the StarPrompt upsell is not included. Full license text: `LICENSE-WCLab-GPL-3.0.txt`.
  - https://github.com/huami1314/WCLab
- **iReloc （虚拟定位）** — `copymuse`, standalone virtual-accessory location app, licensed under **AGPL-3.0**. NOT embedded: its MFi-v3 credentials are absent from the open source (source builds need the developer's own Apple-issued certificate/key) and the official IPA carries them in an encrypted, brand-bound vault with anti-tampering integrity checks, so Dimension cannot perform the injection itself. Dimension's 虚拟定位 page is original code that only opens iReloc via its public `ireloc://` URL scheme.
  - https://github.com/copymuse/iReloc
- **worse_query** — Copyright (C) 2026 Taj C (`forcequitOS`), sandbox-escape access used by the MobileGestalt tool, licensed under **GPL-3.0**.
  - https://github.com/forcequitOS/worse_query

## ZIPFoundation

[ZIPFoundation](https://github.com/weichsel/ZIPFoundation) is used to read keypad theme archives.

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
