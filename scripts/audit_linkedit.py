"""Read LINKEDIT layout from the app and UnityFramework in an IPA."""

import argparse
import hashlib
import struct
import zipfile
from pathlib import Path


LINKEDIT_COMMANDS = {
    0x1D: ("code signature", 16),
    0x26: ("function starts", 8),
    0x29: ("data-in-code", 8),
    0x2B: ("dylib code signing DRs", 8),
    0x2E: ("linker optimization hints", 8),
    0x33: ("export trie", 8),
    0x34: ("chained fixups", 8),
}


def digest_entry(archive, info):
    with archive.open(info) as entry:
        return hashlib.file_digest(entry, "sha256").hexdigest()


def compare_archives(first, second):
    with zipfile.ZipFile(first) as left, zipfile.ZipFile(second) as right:
        left_paths = set(left.namelist())
        right_paths = set(right.namelist())
        for name in sorted(left_paths - right_paths):
            print(f"Only {first.name}: {name}")
        for name in sorted(right_paths - left_paths):
            print(f"Only {second.name}: {name}")
        for name in sorted(left_paths & right_paths):
            left_info = left.getinfo(name)
            right_info = right.getinfo(name)
            if (left_info.file_size != right_info.file_size
                    or digest_entry(left, left_info) != digest_entry(right, right_info)):
                print(f"Entry differs: {name}")


def inspect_macho(archive, info):
    with archive.open(info) as entry:
        header = entry.read(32)
        magic, cputype, _, filetype, command_count, commands_size, _, _ = struct.unpack("<8I", header)
        if magic != 0xFEEDFACF or cputype != 0x0100000C:
            raise ValueError(f"Expected a thin little-endian arm64 Mach-O: {info.filename}")
        commands = entry.read(commands_size)

    print(f"{info.filename} ({info.file_size:#x} bytes, Mach-O filetype {filetype})")
    chunks = []
    linkedit = None
    has_signature = False
    position = 0
    for _ in range(command_count):
        command, command_size = struct.unpack_from("<2I", commands, position)
        command &= 0x7FFFFFFF
        if command_size < 8 or position + command_size > commands_size:
            raise ValueError(f"Invalid load command at {position + 32:#x}")
        payload = position + 8
        if command == 0x19:
            name, vmaddr, vmsize, fileoff, filesize = struct.unpack_from("<16s4Q", commands, payload)
            if name.rstrip(b"\0") == b"__LINKEDIT":
                linkedit = (fileoff, fileoff + filesize)
                print(f"  __LINKEDIT load command {position + 32:#x}  "
                      f"file {fileoff:#x}-{fileoff + filesize:#x}, "
                      f"VM {vmaddr:#x}-{vmaddr + vmsize:#x}")
        elif command == 2:
            symoff, symbols, stroff, strsize = struct.unpack_from("<4I", commands, payload)
            print(f"  LC_SYMTAB load command {position + 32:#x}, stroff field {position + 48:#x}")
            chunks.extend([("symbol table", symoff, 16 * symbols, 8),
                           ("string pool", stroff, strsize, 8)])
        elif command == 0xB:
            fields = struct.unpack_from("<18I", commands, payload)
            print(f"  LC_DYSYMTAB has {fields[13]} indirect symbols")
            for label, index, item_size, alignment in (
                ("table of contents", 6, 8, 4),
                ("module table", 8, 56, 8),
                ("external references", 10, 4, 4),
                ("indirect symbols", 12, 4, 4),
                ("external relocations", 14, 8, 4),
                ("local relocations", 16, 8, 4),
            ):
                chunks.append((label, fields[index], fields[index + 1] * item_size, alignment))
        elif command == 0x22:
            fields = struct.unpack_from("<10I", commands, payload)
            for index, label in enumerate(("rebase", "bind", "weak bind", "lazy bind", "exports")):
                chunks.append((label, *fields[2 * index:2 * index + 2], 8))
        elif command in LINKEDIT_COMMANDS:
            label, alignment = LINKEDIT_COMMANDS[command]
            fileoff, filesize = struct.unpack_from("<2I", commands, payload)
            chunks.append((label, fileoff, filesize, alignment))
            has_signature |= command == 0x1D
        position += command_size

    if position != commands_size or linkedit is None:
        raise ValueError("Inconsistent load commands or missing __LINKEDIT")
    print(f"  LC_CODE_SIGNATURE present: {has_signature}")
    previous_end, linkedit_end = linkedit
    for label, start, size, alignment in sorted(chunks, key=lambda chunk: chunk[1]):
        if size == 0:
            continue
        end = start + size
        issues = []
        if start < previous_end:
            issues.append("overlapping or before __LINKEDIT")
        if end > linkedit_end:
            issues.append("past __LINKEDIT")
        if start % alignment:
            issues.append(f"misaligned for {alignment} bytes")
        if start > previous_end:
            issues.append(f"{start - previous_end} bytes of preceding padding")
        layout = ", ".join(issues) if issues else "aligned"
        print(f"  {label:24} {start:#010x}-{end:#010x}  {layout}")
        previous_end = end


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("ipa", nargs="+", type=Path)
    parser.add_argument("--compare", action="store_true", help="Compare entry hashes against the first IPA")
    args = parser.parse_args()
    for path in args.ipa:
        print(f"\n{path.name}")
        with zipfile.ZipFile(path) as archive:
            for suffix in (".app/VisualMaimaiMobile", ".framework/UnityFramework"):
                entry, = (info for info in archive.infolist() if info.filename.endswith(suffix))
                inspect_macho(archive, entry)
        if args.compare and path != args.ipa[0]:
            compare_archives(args.ipa[0], path)


if __name__ == "__main__":
    main()
