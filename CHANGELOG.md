# 更新日志 (Changelog)

## v1.0.1-luo-v10 (Build `20261230.5`) - 2026-12-30

### 新增与适配
- **最左侧独立触控栏**：自动为编辑区左侧预留 `72px` 不压轨道，提供 `▲ 上滚` / `▼ 下滚`（支持高速连发）、`▶ 播放 / ❚❚ 暂停` 与三合一 `右键`（放置 Hold/Slide/TouchHold 时一键取消、短按锁定右键模式、左手按住临时右键修饰键）。
- **三合一谱面导入（LiveContainer 兼容）**：点击「打开谱面」支持在谱面目录内多选全选文件、直接选 `.zip` 压缩包或单选 `.mp3`/`.ogg`，自动识别并整套加载音频、`bg` 背景、`pv.mp4`、`maidata.txt`/`chart.json`；高优先级单次拷贝 + 同卷 Move 避免大文件 PV 二次复制卡顿，并增加导入状态横幅提示。
- **平板与窗口模式适配**：统一启用 `ScaleWithScreenSize` 与 `Screen.safeArea` 避让，大屏顶部保底避让 iPadOS 状态栏与窗口三色交通灯，移除非 Windows 桌面窗口按钮与 `user32.dll`/`winmm.dll` 调用。
- **署名与图标**：右下角新增不挡触控的小字署名（`ios 适配 by luo · 资助: 宿-ほしくぼ`），替换为原版高清全套 AppIcon。

### 核心渲染与交互修复
- 重写失效的 `breakshine.shader`（修复绝赞不显示）与 `Custom_SprFill.shader`（修复 Touch Hold 扇形进度圈）。
- 替换失效的 `SoftMask` 为 Unity 原生 Stencil `Mask`，恢复预览框原版圆形背景遮罩。
- 修复触屏单点放置 Touch/Tap 被吞、底部快进/快退按钮无响应、右键删 Note 被拖拽框选拦截等问题，并支持触屏长按 0.55 秒删 Note。

---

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
