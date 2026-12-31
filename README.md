# VisualMaimai-iOS

Visual Maimai 的**非官方 iOS 移植适配版**（`ios 版本 适配 by luo`），基于原作者 [@CH3COOOHH](https://github.com/CH3COOOHH) 开发的 **[Visual Maimai](https://github.com/CH3COOOHH/Visual-Maimai-Release)** 进行 iOS 平台适配（Unity 6000.0.85f2 导出，统一接入 iOS 原生文档选择器与文件共享），提供纯净未签名 ARM64 IPA 与配套原生桥接代码、构建及 Mach-O 校验脚本。

> - **原作者与原项目**：[@CH3COOOHH](https://github.com/CH3COOOHH) / [CH3COOOHH/Visual-Maimai-Release](https://github.com/CH3COOOHH/Visual-Maimai-Release)
> - **iOS 安装包下载**：请前往本仓库的 **[Releases](https://github.com/luojiayiainioooo/VisualMaimai-iOS/releases)** 页面。

---

## 版本信息

| 项目 | 详情 |
| :--- | :--- |
| 显示名称 | `Visual Maimai` |
| Bundle Identifier | `com.luo.visualmaimai` |
| 版本号 / 构建号 | `1.0.1` (`20261230.5` / `luo-v10`) |
| 最低系统要求 | iOS 15.0+（ARM64，已适配 iPad 大屏与窗口模式） |
| 签名状态 | 未签名（`CODE_SIGNING_ALLOWED=NO`，需自签或通过容器运行） |
| 适配署名 | `ios 适配 by luo · 资助: 宿-ほしくぼ` |
| 文件共享 | 已开启 `UIFileSharingEnabled` 与 `LSSupportsOpeningDocumentsInPlace` |

---

## 主要适配与修复内容

1. **统一 iOS 原生文件选择与导出（`native/VisualMaimaiFiles.mm`）**
   - 将原工程中通用 `NativeFileSO` 统一接入 iOS `UIDocumentPickerViewController` 后端，覆盖音频、谱面文本、封面与 ZIP 的导入及保存入口。
   - 音频与压缩包按路径传递并在后台队列完成原生文件复制，避免一次性读入托管字节数组导致内存飙升。
   - 导出 `maidata.txt` 与谱面 ZIP 后自动唤起系统保存弹窗；取消选择时正确触发回调并释放代理，支持反复重新打开。
2. **诊断启动器（`native/StartupMain.mm`）**
   - 替换默认入口记录启动与 `UnityFramework` 加载阶段，实时输出日志到应用沙盒 `Documents/startup-log.txt`，便于排查真机启动或文件选择器异常。
3. **无裁剪构建与 `__LINKEDIT` 对齐校验**
   - 保持 `COPY_PHASE_STRIP=NO` 与 `STRIP_INSTALLED_PRODUCT=NO`，避免交叉工具链裁剪导致 `UnityFramework` 字符串表未对齐问题。
   - 使用 `scripts/audit_linkedit.py` 验证主程序与 `UnityFramework` 均为 ARM64、无嵌入签名且 `__LINKEDIT` 全段对齐。

---

## 安装与使用说明

本仓库 Release 提供的 IPA 为**未签名版本**，请根据设备环境自行选择安装方式：

- **TrollStore（巨魔）**：直接导入 IPA 即可永久安装使用。
- **SideStore / AltStore / Sideloadly / 爱思助手等自签工具**：导入 IPA 并使用个人 Apple ID 或开发者证书签名安装。
- **LiveContainer**：直接导入未签名 IPA 到容器中运行。**注意：请勿在 LiveContainer 中开启多任务模式（Multitask Mode）启动 Visual Maimai**，否则可能出现异常。

### 推荐首次验证步骤

1. 安装并启动应用，确认版本名称与界面显示正常。
2. 点击音频导入按钮：先点「取消」，再重新点击一次，确认原生文件选择器可重复正常弹出。
3. 导入音频、谱面（`maidata.txt`）、封面或 ZIP 压缩包，检查播放、波形与谱面加载。
4. 测试导出 `maidata.txt` / 谱面 ZIP，确认系统保存窗口弹出且导出文件完整。
5. 如遇到文件选择器不弹窗或启动异常，请立即在「文件」App 中进入本应用目录取出 `Documents/startup-log.txt` 用于定位（注意：重启应用会覆盖该日志）。

---

## 完整性校验

下载 Release 中的 `VisualMaimai-iOS-luo-v10-20261230.5-unsigned.ipa` 后，可通过以下 SHA-256 校验文件完整性：

```text
63a859e404ca8a024bb2e99ea1c2e558b05c14c679c9283861c501b5d1a4fa5e  VisualMaimai-iOS-luo-v10-20261230.5-unsigned.ipa
```

- **Windows (PowerShell)**:
  ```powershell
  Get-FileHash -Algorithm SHA256 -LiteralPath .\VisualMaimai-iOS-luo-v10-20261230.5-unsigned.ipa
  ```
- **macOS / Linux**:
  ```bash
  shasum -a 256 VisualMaimai-iOS-luo-v10-20261230.5-unsigned.ipa
  ```

---

## 仓库目录说明

```text
VisualMaimai-iOS/
├── native/
│   ├── StartupMain.mm              # iOS 诊断启动器源码
│   └── VisualMaimaiFiles.mm        # iOS 原生文档选择器与文件导出桥接插件
├── scripts/
│   ├── audit_linkedit.py           # IPA Mach-O __LINKEDIT 对齐与签名状态校验脚本
│   ├── build-nostrip.ps1           # 无裁剪未签名 IPA 构建脚本模板（KXBuild）
│   ├── prepare_filesfix_export.py  # Xcode 导出后注入启动器/插件与 Info.plist 脚本
│   └── verify_filesfix.py          # IPA 条目 CRC 与版本差分流式校验脚本
├── docs/
│   ├── filesfix-v3-notes.md        # 文件导入导出适配技术说明
│   └── archive-notes.md            # 构建环境与工程恢复说明
├── CHANGELOG.md                    # 版本更新记录
└── SHA256SUMS.txt                  # Release 附件校验和
```

---

## 开源协议、致谢与声明

- **开源协议**：本仓库中的原创 iOS 适配源码（`native/`）与构建校验脚本（`scripts/`）采用 **[GNU General Public License v3.0 (GPL-3.0)](LICENSE)** 协议开源；Release 中的 IPA 涉及原软件资产与二进制，不包含在 GPL-3.0 授权范围内。
- **致谢原作者**：感谢 [@CH3COOOHH](https://github.com/CH3COOOHH) 创作并维护优秀的 maimai 可视化制谱工具 [Visual Maimai](https://github.com/CH3COOOHH/Visual-Maimai-Release)。本项目为社区非官方 iOS 适配版本，原软件的核心设计、资源与版权均归原作者所有。如原作者认为本仓库存在任何不妥或需要下架，请通过 Issue 联系，我将第一时间配合处理。
- 本仓库仅包含 iOS 移植适配所需的原生桥接代码、构建校验脚本、说明文档以及通过 GitHub Release 发布的未签名 IPA 安装包。
- 不保证在所有 iOS 版本或第三方容器（如 LiveContainer / SideStore）下的全部功能表现一致，使用前请做好个人谱面数据备份。
