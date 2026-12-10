"""流式校验 IPA 包完整性、符号导出与版本差分，避免解压出完整副本。"""
import argparse
import hashlib
import json
import plistlib
import struct
import zipfile
from pathlib import Path


def digest(stream):
    return hashlib.file_digest(stream, "sha256").hexdigest()


def file_hash(path):
    with path.open("rb") as stream:
        return digest(stream)


def entry_hash(archive, name):
    with archive.open(name) as stream:
        return digest(stream)


def check_binary(archive, name):
    with archive.open(name) as stream:
        header = struct.unpack("<8I", stream.read(32))
        assert header[0] == 0xFEEDFACF and header[1] == 0x0100000C, name
        commands = stream.read(header[5])
        offset = 0
        result = {"arm64": True, "signed": False}
        for _ in range(header[4]):
            command, size = struct.unpack_from("<2I", commands, offset)
            assert size >= 8 and offset + size <= len(commands)
            if command == 2:
                symoff, count, stroff, strsize = struct.unpack_from("<4I", commands, offset + 8)
                assert symoff % 8 == 0 and stroff % 8 == 0
                assert stroff + strsize <= archive.getinfo(name).file_size
                stream.seek(stroff)
                strings = stream.read(strsize)
                result["string_pool_aligned"] = True
                if name.endswith("/UnityFramework"):
                    for symbol in (b"_VMOpenDocuments", b"_VMExportDocument", b"_VMLogDocumentEvent"):
                        assert symbol + b"\0" in strings, symbol
                    result["file_bridge_symbols"] = True
            if command == 0x1D:
                result["signed"] = True
            offset += size
        assert offset == len(commands) and result.get("string_pool_aligned")
        return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--ipa", required=True, type=Path, help="待校验的新 IPA 路径")
    parser.add_argument("--old-ipa", required=True, type=Path, help="用于差分比对的基准 IPA 路径")
    parser.add_argument("--xcode-dir", required=True, type=Path, help="对应的 Xcode 导出目录")
    parser.add_argument("--native-dir", type=Path, default=Path(__file__).resolve().parent.parent / "native", help="原生源码目录")
    parser.add_argument("--output", type=Path, default=None, help="可选：输出 JSON 报告路径")
    args = parser.parse_args()

    ipa_path, old_path, xcode_dir = args.ipa, args.old_ipa, args.xcode_dir
    with zipfile.ZipFile(ipa_path) as current, zipfile.ZipFile(old_path) as previous:
        paths = {i.filename for i in current.infolist() if not i.is_dir()}
        old_paths = {i.filename for i in previous.infolist() if not i.is_dir()}
        assert len(current.namelist()) == len(set(current.namelist())), "重复归档条目"
        assert paths == old_paths, {"added": sorted(paths-old_paths), "missing": sorted(old_paths-paths)}
        hashes = {name: entry_hash(current, name) for name in sorted(paths)}
        changed = [name for name in sorted(paths) if hashes[name] != entry_hash(previous, name)]
        app = next(name[:-len("Info.plist")] for name in paths if name.endswith(".app/Info.plist"))
        plist = plistlib.loads(current.read(app + "Info.plist"))
        assert plist.get("UIFileSharingEnabled") and plist.get("LSSupportsOpeningDocumentsInPlace")
        metadata = next(name for name in paths if name.endswith("/Metadata/global-metadata.dat"))
        assert hashes[metadata] == file_hash(xcode_dir / "Data" / "Managed" / "Metadata" / "global-metadata.dat")
        framework_name = app + "Frameworks/UnityFramework.framework/UnityFramework"
        executable = app + plist["CFBundleExecutable"]
        allowed = {executable, framework_name, metadata, app+"Info.plist", app+"Data/boot.config"}
        unexpected = set(changed) - allowed
        assert not unexpected, {"需复核的资源变化": sorted(unexpected)}
        source_plugin = args.native_dir / "VisualMaimaiFiles.mm"
        assert file_hash(source_plugin) == file_hash(xcode_dir / "Libraries/Plugins/iOS/VisualMaimaiFiles.mm")
        assert file_hash(args.native_dir / "StartupMain.mm") == file_hash(xcode_dir / "MainApp/main.mm")
        result = {
            "ipa": ipa_path.name, "bytes": ipa_path.stat().st_size, "sha256": file_hash(ipa_path),
            "all_entries_crc_readable": True, "entry_count": len(paths),
            "no_entries_missing": True, "changed_entries": changed,
            "metadata_matches_export": True, "other_resources_unchanged": True,
            "name": plist.get("CFBundleDisplayName"), "build": plist.get("CFBundleVersion"),
            "main": check_binary(current, executable),
            "framework": check_binary(current, framework_name),
        }
    if args.output:
        args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")
    print(json.dumps(result, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
