#!/usr/bin/env python3
"""Build a native ad-hoc-signed iPhone IPA using Zig and minimal public API stubs."""
import argparse
import importlib.util
import hashlib
import plistlib
import struct
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
LIBRARIES = {
    "UIKit": "UIApplication UIBezierPath UIButton UIColor UIFont UIImage UILabel UIResponder UIScreen UIViewController UIWindow",
    "AVFoundation": "AVSpeechSynthesisVoice AVSpeechSynthesizer AVSpeechUtterance",
    "QuartzCore": "CAShapeLayer CATransaction",
    "Foundation": "NSString NSTimer NSUserDefaults",
    "CoreFoundation": "",
    "objc": "",
    "System": "",
}
SYMBOLS = {
    "UIKit": "_OBJC_METACLASS_$_UIResponder _UIApplicationMain",
    "QuartzCore": "_CACurrentMediaTime",
    "Foundation": "_OBJC_METACLASS_$_NSObject",
    "CoreFoundation": "___CFConstantStringClassReference",
    "objc": "__objc_empty_cache _objc_alloc _objc_autoreleasePoolPop _objc_autoreleasePoolPush _objc_msgSend _objc_retain _objc_setProperty_nonatomic",
    "System": "dyld_stub_binder ___stack_chk_guard ___stack_chk_fail _memcpy _memset",
}


def run(*args):
    subprocess.run([str(x) for x in args], cwd=ROOT, check=True)


def verify_signature(binary):
    """Check that the ad hoc CodeDirectory covers every executable page."""
    data = binary.read_bytes()
    assert data[:8] == bytes.fromhex("cffaedfe0c000001")
    ncmds = struct.unpack_from("<I", data, 16)[0]
    offset = 32
    signature = None
    for _ in range(ncmds):
        cmd, size = struct.unpack_from("<II", data, offset)
        if cmd == 0x1D:
            start, length = struct.unpack_from("<II", data, offset + 8)
            assert start + length == len(data)
            signature = data[start:start + length]
        offset += size
    assert signature, "Missing LC_CODE_SIGNATURE"
    magic, length, count = struct.unpack_from(">III", signature)
    assert magic == 0xFADE0CC0 and length <= len(signature)
    for i in range(count):
        kind, pos = struct.unpack_from(">II", signature, 12 + i * 8)
        if kind != 0:
            continue
        (magic, length, version, flags, hashes, ident, special, pages,
         limit, hashsize, hashtype, platform, pageshift) = struct.unpack_from(
            ">9I4B", signature, pos)
        assert magic == 0xFADE0C02 and flags & 2 and hashtype == 2
        assert hashsize == 32 and limit == start
        page_size = 1 << pageshift
        assert pages == (limit + page_size - 1) // page_size
        for page in range(pages):
            expected = hashlib.sha256(
                data[page * page_size:min((page + 1) * page_size, limit)]).digest()
            at = pos + hashes + page * hashsize
            assert signature[at:at + hashsize] == expected
        print(f"Verified ad hoc SHA-256 signature ({pages} pages)")
        return
    raise AssertionError("Missing CodeDirectory")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--zig", type=Path, help="Path to Zig 0.13.0")
    parser.add_argument("--output", type=Path, default=ROOT / "Dragtimer.ipa")
    args = parser.parse_args()
    zig = args.zig
    if zig is None:
        spec = importlib.util.find_spec("ziglang")
        if not spec or not spec.submodule_search_locations:
            parser.error("Install ziglang==0.13.0 or specify --zig")
        zig = Path(next(iter(spec.submodule_search_locations))) / "zig"
    zig = zig.resolve()
    output = args.output.resolve()
    with tempfile.TemporaryDirectory(prefix="dragtimer-ios-") as directory:
        work = Path(directory)
        sdk = work / "sdk"
        libdir = sdk / "usr/lib"
        libdir.mkdir(parents=True)
        app = work / "Payload/Dragtimer.app"
        app.mkdir(parents=True)
        run(os.environ.get("CC", "cc"), "-Wall", "-Wextra", "-Werror",
            ROOT / "test.c", "-o", work / "test")
        run(work / "test")
        for library, classes in LIBRARIES.items():
            install_name = {
                "objc": "/usr/lib/libobjc.A.dylib",
                "System": "/usr/lib/libSystem.B.dylib",
            }.get(library, f"/System/Library/Frameworks/{library}.framework/{library}")
            names = ["_OBJC_CLASS_$_" + cls for cls in classes.split()]
            names += SYMBOLS.get(library, "").split()
            (libdir / f"lib{library}.tbd").write_text(
                "--- !tapi-tbd\ntbd-version: 4\ntargets: [ arm64-ios ]\n"
                f"install-name: '{install_name}'\nexports:\n  - targets: [ arm64-ios ]\n"
                f"    symbols: [ {', '.join(names)} ]\n...\n"
            )
        obj = work / "main.o"
        run(zig, "clang", "-target", "arm64-apple-ios16.0", "-O2",
            "-DCROSS_BUILD", "-c", ROOT / "main.m", "-o", obj)
        binary = app / "Dragtimer"
        # Empty entitlements are intentional. SideStore supplies the user's
        # actual team, app identifier, profile, and entitlements when signing.
        entitlements = work / "Entitlements.plist"
        entitlements.write_bytes(plistlib.dumps({}))
        run(zig, "build-exe", obj, "-target", "aarch64-ios.16.0",
            f"-femit-bin={binary}", "-fno-compiler-rt", f"-L{libdir}",
            "--sysroot", sdk, "-O", "ReleaseFast", "--entitlements", entitlements,
            *[f"-l{lib}" for lib in LIBRARIES if lib != "System"])
        verify_signature(binary)
        for file in [ROOT / "Info.plist", *ROOT.glob("Icon*.png")]:
            shutil.copy2(file, app)
        output.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(output, "w", zipfile.ZIP_DEFLATED) as archive:
            for file in sorted(app.iterdir()):
                archive.write(file, file.relative_to(work))
        with zipfile.ZipFile(output) as archive:
            assert archive.testzip() is None
        print(output)


if __name__ == "__main__":
    main()
