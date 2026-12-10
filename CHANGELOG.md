# 更新日志 (Changelog)

## v1.0.1-luo-v4 (Build `20261129.4`) - 2026-11-29

### 新增与变更
- 基于原作者 [@CH3COOOHH](https://github.com/CH3COOOHH) 的 [Visual-Maimai-Release](https://github.com/CH3COOOHH/Visual-Maimai-Release) 制作非官方 iOS 适配版。
- 发布带适配署名（`ios 版本 适配 by luo`）的未签名 ARM64 IPA：`VisualMaimai-iOS-luo-v4-unsigned.ipa`。
- 更新应用显示名称为 `Visual Maimai`，Bundle ID 为 `com.luo.visualmaimai`，最低系统要求 iOS 15.0。
- 开启 `UIFileSharingEnabled` 与 `LSSupportsOpeningDocumentsInPlace`，支持通过系统「文件」App 访问应用文档与日志。

### 底层修复（继承自 v3 FilesFix）
- 统一将 `NativeFileSO` 接入 iOS 原生文档选择器后端，修复音频、谱面、封面与 ZIP 导入导出入口。
- 音频与压缩包改用路径传递并在后台队列执行原生文件复制，降低内存峰值。
- 保留诊断启动器（`StartupMain.mm`）与无裁剪构建参数（`COPY_PHASE_STRIP=NO` / `STRIP_INSTALLED_PRODUCT=NO`），`__LINKEDIT` 全段对齐校验通过。
