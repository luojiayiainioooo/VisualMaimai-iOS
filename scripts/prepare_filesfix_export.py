"""增量导出后恢复诊断启动器与原生文件插件，并配置 Info.plist。"""
import argparse
import plistlib
from pathlib import Path


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--xcode-dir", required=True, type=Path, help="Unity 导出的 Xcode 工程根目录")
    parser.add_argument("--native-dir", type=Path, default=Path(__file__).resolve().parent.parent / "native", help="包含 StartupMain.mm 与 VisualMaimaiFiles.mm 的目录")
    parser.add_argument("--display-name", default="Visual Maimai", help="CFBundleDisplayName")
    parser.add_argument("--build-version", default="20261129.4", help="CFBundleVersion")
    args = parser.parse_args()

    root = args.xcode_dir
    diagnostic = args.native_dir / "StartupMain.mm"
    plugin = args.native_dir / "VisualMaimaiFiles.mm"
    project = root / "Unity-iPhone.xcodeproj" / "project.pbxproj"
    if not project.is_file() or not diagnostic.is_file() or not plugin.is_file():
        raise RuntimeError("缺少现有导出目录、诊断启动器或原生文件插件，未修改。")

    project_text = project.read_text(encoding="utf-8")
    old_flags = 'COMPILER_FLAGS = "-fobjc-arc";'
    new_flags = 'COMPILER_FLAGS = "-fobjc-arc -fobjc-exceptions";'
    if old_flags not in project_text and new_flags not in project_text:
        raise RuntimeError("未找到文件插件的编译选项，未修改。")
    project_text = project_text.replace(old_flags, new_flags)
    project.write_text(project_text, encoding="utf-8")

    (root / "Libraries" / "Plugins" / "iOS" / "VisualMaimaiFiles.mm").write_bytes(plugin.read_bytes())
    (root / "MainApp" / "main.mm").write_bytes(diagnostic.read_bytes())

    plist_path = root / "Info.plist"
    with plist_path.open("rb") as stream:
        plist = plistlib.load(stream)
    plist["CFBundleDisplayName"] = args.display_name
    plist["CFBundleVersion"] = args.build_version
    plist["UIFileSharingEnabled"] = True
    plist["LSSupportsOpeningDocumentsInPlace"] = True
    with plist_path.open("wb") as stream:
        plistlib.dump(plist, stream, sort_keys=False)
    print(f"Restored diagnostic startup launcher; file-sharing enabled; build {args.build_version}")


if __name__ == "__main__":
    main()
