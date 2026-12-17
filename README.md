# Vitrea（合并版）

只保留两件事：

1. **制作卡面**（来自 [221121222/vitrea](https://github.com/221121222/vitrea)，MIT）：
   相册选背景、素材、格式·文字，画布 1536×969。
   选照片后用 Facet 的「裁剪与预览」白框裁剪（拖动、双指缩放、Vitrea 样式缩放滑杆、重置裁剪），确认后回编辑器。
2. **更换钱包卡面**（来自 [huami1314/Facet](https://github.com/huami1314/Facet)，GPL-3.0）：
   编辑器点「写入」→ 钱包卡列表选卡更换，写入前自动备份；
   卡详情可还原原始卡面与备份历史；沙盒令牌（blobswap）入口保留在卡列表工具栏。

其余功能（卡面库、键盘、清理、作者、状态栏、图标、角标、相机、系统调整等）全部删除。

## 编译

CircleCI macOS executor（Xcode 27.3）构建未签名 IPA，见 `.circleci/config.yml`。
仓库里的 Bundle ID 是占位值；真实签名 Bundle ID 在打包时注入，不进公开仓库。
重签安装时不要改 Bundle ID。

## 许可

- Facet 部分：GPL-3.0，见 `LICENSE-Facet-GPL-3.0.txt` 与 `THIRD_PARTY_NOTICES.md`
- Vitrea 部分：MIT，见 `LICENSE-Vitrea-MIT.txt`
