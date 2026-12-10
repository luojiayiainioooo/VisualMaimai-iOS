# 文件导入修复测试包 v3

日期：2026 年 11 月 29 日。

## 安装包

- 文件：`VisualMaimai-iOS-FilesFix-v3-unsigned.ipa`
- 界面名称：`Visual Maimai Files Test`
- 构建号：`20261129.3`
- 大小：111,453,557 字节，约 106.3 MiB。
- SHA256：`c4e5e42201ebeb7caa8600eface5c7b9370ded572309809576c4abf0821af121`
- ARM64、未签名，可交由用户自行签名。是否能在具体设备及容器内正常完成操作，仍需实测。

## 本次修复

代码检查发现：此前仅移动界面的两个按钮接入 iOS 文件选择器，通用 NativeFileSO 仍使用 Windows 后端；其非 Windows 分支不显示选择器。本轮统一接入 iOS 后端，覆盖使用该接口的音频、谱面、封面和 ZIP 导入入口，以及保存入口。

桌面音频导入会把所选音频复制到应用可写的 Charts 目录，继续使用原来的桌面谱面初始化流程。音频和压缩包按路径传递，避免立即把整个文件读入托管字节数组。原生文件复制放到后台队列。

导出 maidata.txt 成功写入后会请求原生保存窗口。ZIP 导出的原有保存接口也会使用 iOS 后端。取消选择会回调，并释放原生代理，允许再次打开。

保留已验证可启动版本的诊断启动器以及禁止裁剪框架的构建设置。本次启用文件插件单独需要的 Objective-C 异常编译选项。

## 电脑上的验证结果

- Unity 6000.0.85f2 导出成功。
- KXBuild 最终构建成功，日志为 `build-filesfix-final.log`。
- 98 个归档文件均经完整流式读取，CRC 校验未报错；条目清单与上一版 NoStrip 一致。
- 主程序与 UnityFramework 均为 ARM64，均没有嵌入代码签名。
- LINKEDIT 检查未发现重叠、越界或未对齐；此前出错的框架字符串表满足 8 字节对齐。
- 新增文件桥接函数符号存在；包内元数据与本轮 Unity 导出文件一致。
- 与上一版相比，仅 UnityFramework、global-metadata.dat、boot.config 和 Info.plist 内容变化。主程序和其余资源内容保持一致。
- 校验报告为 `verification-filesfix.json`，对齐报告为 `audit-filesfix.log`。校验脚本不解压出整份副本。

上述结果不能替代真机启动和操作测试，也不能证明原版所有功能均已复原。

## 真机测试顺序

1. 保留原来已能启动的 NoStrip 包和重要谱面数据。在 LiveContainer 中导入本次测试包，确认显示名称和构建号，避免打开旧版本。
2. 打开软件，点击平时使用的音频导入按钮。先取消，再点击一次，确认两次均能弹出选择窗口。
3. 选择一个小 MP3，检查音频、波形和播放。之后测试谱面文本和封面等对应导入入口。
4. 导出 maidata.txt 与谱面 ZIP，确认保存窗口出现，并检查实际保存的文件内容。
5. 如仍不弹窗，点击一次故障按钮后，立即从该应用数据目录取出 `Documents/startup-log.txt`。取日志前不要退出重启应用，启动器会重置日志。

新增日志阶段包括 Managed OpenFile、Native open、Presenting document picker、presentation completed、选择/取消和 Managed document callback，可据此判断调用中断的位置。

本包尚待真机结果；暂不保证 iPhone 17 / iOS 27、LiveContainer 或 SideStore 的全部功能可用。
