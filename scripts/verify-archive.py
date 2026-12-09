#!/usr/bin/env python3
"""Validate a local candidate archive without installing or exporting it."""
import json
from pathlib import Path
import plistlib
import re
import subprocess
import sys


def require(condition, message):
    if not condition:
        raise ValueError(message)


def main():
    require(len(sys.argv) == 3 and sys.argv[2] in {"ios", "macos"},
            "Usage: verify-archive.py PATH.xcarchive ios|macos")
    archive = Path(sys.argv[1]).resolve()
    platform = sys.argv[2]
    app = archive / "Products/Applications/Tuttofare.app"
    require(app.is_dir(), "The archive has no Tuttofare application product.")
    contents = app / "Contents" if platform == "macos" else app
    info = plistlib.loads((contents / "Info.plist").read_bytes())
    expected = {"CFBundleIdentifier": "com.tuttofarebergamosrl.gestione",
                "CFBundleShortVersionString": "1.0", "CFBundleVersion": "33",
                "DTPlatformName": "macosx" if platform == "macos" else "iphoneos"}
    for key, value in expected.items():
        require(str(info.get(key)) == value, "Archive identity/version/platform mismatch: " + key)
    result = subprocess.run(["/usr/bin/codesign", "--verify", "--deep", "--strict", str(app)], capture_output=True, text=True)
    require(result.returncode == 0, "The archive code signature did not verify; inspect Xcode signing before continuing.")
    result = subprocess.run(["/usr/bin/codesign", "--display", "--verbose=4", str(app)], capture_output=True, text=True)
    require(result.returncode == 0, "Cannot read archive signing identity.")
    team = re.search(r"^TeamIdentifier=(.+)$", result.stderr + result.stdout, re.MULTILINE)
    require(team is not None and team.group(1).strip() == "H92BC87XXV", "Archive is not signed by the company team.")
    executable = info["CFBundleExecutable"]
    require(isinstance(executable, str) and executable == Path(executable).name, "Invalid executable path.")
    binary = contents / "MacOS" / executable if platform == "macos" else app / executable
    result = subprocess.run(["/usr/bin/lipo", "-archs", str(binary)], capture_output=True, text=True)
    require(result.returncode == 0, "Cannot verify archive architectures.")
    archs = set(result.stdout.split())
    require(({"arm64", "x86_64"} if platform == "macos" else {"arm64"}).issubset(archs), "Archive is missing a required architecture.")
    print(json.dumps({"local_archive_verification": "passed", "platform": platform,
                      "bundle_id": info["CFBundleIdentifier"], "version": "1.0", "build": "33",
                      "signing_team": "H92BC87XXV", "architectures": sorted(archs),
                      "uploaded": False, "installed": False, "store_validation": "not performed"}, indent=2))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, KeyError, OSError, plistlib.InvalidFileException) as error:
        print("ARCHIVE VERIFICATION FAILED: " + str(error), file=sys.stderr)
        sys.exit(1)
