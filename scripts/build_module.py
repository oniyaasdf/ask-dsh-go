#!/usr/bin/env python3
"""Package a Magisk module directory into an installable zip.

Usage:
    python scripts/build_module.py <module_dir> <output.zip>

Shell scripts (.sh) get executable permissions in the zip. Magisk modules are
plain zip archives containing module.prop and optional scripts/files.
"""

import os
import sys
import time
import zipfile


def build(module_dir: str, out_path: str) -> None:
    module_dir = os.path.abspath(module_dir)
    if not os.path.isfile(os.path.join(module_dir, "module.prop")):
        raise SystemExit(f"module.prop not found in {module_dir}")

    out_dir = os.path.dirname(os.path.abspath(out_path))
    if out_dir:
        os.makedirs(out_dir, exist_ok=True)

    files = []
    for root, _, names in os.walk(module_dir):
        for name in names:
            full = os.path.join(root, name)
            rel = os.path.relpath(full, module_dir).replace(os.sep, "/")
            files.append((rel, full))
    files.sort()

    with zipfile.ZipFile(out_path, "w", zipfile.ZIP_DEFLATED) as zf:
        for rel, full in files:
            mode = 0o100755 if rel.endswith(".sh") else 0o100644
            info = zipfile.ZipInfo(rel, time.localtime(time.time())[:6])
            info.create_system = 3  # Unix, so external_attr permissions are honored
            info.external_attr = mode << 16
            info.compress_type = zipfile.ZIP_DEFLATED
            with open(full, "rb") as fh:
                zf.writestr(info, fh.read())

    print(f"Built {out_path} ({len(files)} files)")


def main() -> None:
    if len(sys.argv) != 3:
        raise SystemExit("usage: build_module.py <module_dir> <output.zip>")
    build(sys.argv[1], sys.argv[2])


if __name__ == "__main__":
    main()
