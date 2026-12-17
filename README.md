# Dimension

Facet 全部原生功能 + Vitrea「制作卡面」入口：

1. **Facet 工具箱**（来自 [huami1314/Facet](https://github.com/huami1314/Facet)，GPL-3.0）：
   工具 / 备份 / 关于底栏；钱包卡面、相机、状态栏、系统调整、AI 整理桌面、
   应用红点角标、自定义应用图标、通话录音提示音、控制中心 Widget 等全部保留。
2. **制作卡面**（来自 [221121222/vitrea](https://github.com/221121222/vitrea)，MIT）：
   工具页钱包区入口。相册选背景后用 Facet「裁剪与预览」白框裁剪（1536×969），
   加素材（含白色版）与文字，点「写入」选钱包卡更换，写入前自动备份，详情可还原。

## 编译

CircleCI macOS executor（Xcode 27.3）构建未签名 IPA，见 `.circleci/config.yml`。
图标与通话提示音以 base64 文本入仓，CI 解码。
仓库里的 Bundle ID 是占位值；真实签名 Bundle ID 在打包时注入，不进公开仓库。
重签安装时不要改 Bundle ID。

## 许可

- Facet 部分：GPL-3.0，见 `LICENSE-Facet-GPL-3.0.txt` 与 `THIRD_PARTY_NOTICES.md`
- Vitrea 部分：MIT，见 `LICENSE-Vitrea-MIT.txt`
