# Visual Maimai iOS v3 已验证版本归档

用户于 2026 年 11 月 29 日确认此版本通过测试。本目录用于保留该版本；后续修改请在解压后的工作副本中进行。

## 文件用途

- `VisualMaimai-iOS-FilesFix-v3-unsigned.ipa`：通过测试的原始未签名 IPA，直接复制保留，没有重新打包或修改。
- `VisualMaimai-Xcode-v3.zip`：实际生成该 IPA 的 Xcode 导出工程完整压缩包，包含 Unity-iPhone.xcodeproj、原生插件、诊断启动器、数据、IL2CPP 生成代码和随导出的库。
- `VisualMaimai-Unity-6000.0.85f2.zip`：对应 Unity 工程，包含 Assets、资源 .meta、Packages、ProjectSettings、Skins、UserSettings 和已有的禁用源码备份目录。Unity 版本为 6000.0.85f2，修订号 b028303d8e7d。
- 两份 `文件清单.json`：工程中每个文件的相对路径、字节数和 SHA256。
- `归档校验报告.json`：归档完成后的文件数量、压缩包大小与校验结果。
- `SHA256SUMS.txt`：IPA、工程压缩包及清单的整体 SHA256。
- `构建与校验记录`：本次构建日志、原包校验结果和使用过的辅助脚本。

Unity 的 Library、Logs、Temp、Obj、.vs、.git 等缓存或工作目录不纳入工程压缩包。项目设置、代码、素材和 .meta 均保留；原始目录没有删除。Packages 中的依赖均来自 Unity 内置模块。

## 恢复工程

将 Unity 压缩包解压到空间充足的位置，在 Unity Hub 添加解压后的 `VisualMaimai-Unity` 文件夹，选择 Unity 6000.0.85f2。首次打开会重新生成 Library 缓存；导出 iOS 还需要相应版本的 iOS Build Support。

将 Xcode 压缩包解压后，工程位于 `VisualMaimai-Xcode/Unity-iPhone.xcodeproj`。Windows 上的既有 KXBuild 工具链不包含在归档中；Mac 上编译需要另行配置 Xcode 和签名环境。

构建应继续保留 `COPY_PHASE_STRIP=NO` 与 `STRIP_INSTALLED_PRODUCT=NO`，以避免本次 Windows 工具链裁剪造成的框架字符串表错位。该归档 IPA 使用 `CODE_SIGNING_ALLOWED=NO`，留给用户自行签名。

历史辅助脚本保留了当时 C 盘、D 盘的绝对路径。恢复到其他位置时，应先修改路径再使用。Xcode 工程归档已经包含本次实际编译的原生插件与启动器，不需要为了打开归档重新运行那些脚本。

## 完整性核对

归档脚本完整读取每个压缩条目进行 CRC 和 SHA256 校验，并再次核对源文件 SHA256。最终结果以 `归档校验报告.json` 为准；仅出现 `.partial` 的文件表示归档尚未完成，不应使用。

复制至其他磁盘后，可用 PowerShell 的 `Get-FileHash -Algorithm SHA256 -LiteralPath '文件完整路径'` 计算校验值，与 `SHA256SUMS.txt` 对照。匹配代表文件与本次校验完成时内容一致。

通过测试的 IPA SHA256：

`c4e5e42201ebeb7caa8600eface5c7b9370ded572309809576c4abf0821af121`


## 有 luo 移植标的适配版

新增文件 `有luo移植标的适配版.ipa`，构建号 `20261129.4`，署名为“ios 版本 适配 by luo”。此 IPA 是从署名版构建产物复制并逐字节 SHA256 核对的独立副本，IPA 内 CRC 检查通过。署名版本身仍需真机确认显示位置和启动情况。

SHA256：`a6ed71c8b555a4d6f79020c5a5eeff968882ea519ff4145839da348a15132cde`。
