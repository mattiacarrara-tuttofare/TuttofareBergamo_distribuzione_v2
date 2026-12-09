#!/usr/bin/env python3
"""Read-only preflight for Tuttofare; never prints credential values.

This verifies source/configuration, not compilation, signing or App Review.
Only Python's standard library is required.
"""
import argparse
import json
import os
from pathlib import Path
import plistlib
import re
import struct
import sys
import urllib.parse
import xml.etree.ElementTree as ET

BUNDLE = "com.tuttofarebergamosrl.gestione"
TEAM = "H92BC87XXV"
LEGACY_TEAM = "M3UJ4M4WNH"
SCHEME = "Tuttofare-Distribuzione"
MIN_CLOUD_BUILD = 34  # 33 is reserved for the first local candidate.


def require(condition, message):
    if not condition:
        raise ValueError(message)


def parse_project(text):
    """Parse the OpenStep dictionaries/arrays/strings used by an Xcode project.

    No execution or plist conversion tools are involved. Comments and layout are
    ignored, so a normal Xcode save does not break the preflight.
    """
    lexer = re.compile(r'\s+|//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|[{}()=;,]|[^\s{}()=;,"\x00]+', re.S)
    tokens = []
    position = 0
    while position < len(text):
        match = lexer.match(text, position)
        require(match is not None, "Unrecognized syntax in the Xcode project.")
        token = match.group()
        position = match.end()
        if token.isspace() or token.startswith(("//", "/*")):
            continue
        tokens.append(token)
    offset = 0

    def consume(expected=None):
        nonlocal offset
        require(offset < len(tokens), "Incomplete Xcode project.")
        token = tokens[offset]
        offset += 1
        require(expected is None or token == expected, "Invalid Xcode project structure.")
        return token

    def string(token):
        if not token.startswith('"'):
            require(token not in "{}()=;,", "Expected a project string.")
            return token
        def unescape(match):
            value = match.group(1)
            if value[0] in "Uu" and len(value) == 5:
                return chr(int(value[1:], 16))
            if value[0] in "01234567":
                return chr(int(value, 8))
            return {"n": "\n", "r": "\r", "t": "\t"}.get(value, value)
        return re.sub(r'\\([Uu][0-9a-fA-F]{4}|[0-7]{1,3}|.)', unescape, token[1:-1])

    def value(depth=0):
        require(depth < 100, "Xcode project nesting is excessive.")
        token = consume()
        if token == "{":
            result = {}
            while offset < len(tokens) and tokens[offset] != "}":
                key = string(consume())
                require(key not in result, "Duplicate key in the Xcode project.")
                consume("=")
                result[key] = value(depth + 1)
                consume(";")
            consume("}")
            return result
        if token == "(":
            result = []
            while offset < len(tokens) and tokens[offset] != ")":
                result.append(value(depth + 1))
                if offset < len(tokens) and tokens[offset] == ",":
                    consume(",")
                else:
                    break
            consume(")")
            return result
        return string(token)

    result = value()
    require(offset == len(tokens) and isinstance(result, dict), "Invalid top-level Xcode project.")
    return result


def build_configurations(project):
    return [(identifier, item.get("name"),
             {key: " ".join(value) if isinstance(value, list) else value
              for key, value in item.get("buildSettings", {}).items()})
            for identifier, item in project["objects"].items()
            if item.get("isa") == "XCBuildConfiguration"]


def public_cloud_configuration(root):
    value = json.loads((root / "App/Cloud.json").read_text())
    require(set(value) == {"projectURL", "publishableKey"}, "Cloud.json: unexpected fields; review privately.")
    url = urllib.parse.urlsplit(value["projectURL"])
    require(url.scheme == "https" and url.hostname == "xrdarqwbhayjfjbshcal.supabase.co"
            and url.path in ("", "/") and not url.query and not url.fragment
            and not url.username and not url.password,
            "Cloud.json no longer points to the original approved backend.")
    key = value.get("publishableKey", "")
    require(isinstance(key, str) and len(key) >= 20, "Cloud.json: invalid public client key.")
    require(key.startswith("sb_publishable_"),
            "Cloud.json: only the public client key format supported by the app is accepted.")


def check_source_tree(root):
    required = ["Package.swift", "Package.resolved", "App/Info.plist", "App/Mac.entitlements",
                "App/PrivacyInfo.xcprivacy", "App/Cloud.json", "Sources/TuttofareCore",
                "Sources/TuttofareCloud", "Tests/TuttofareCoreTests", "Tests/TuttofareCloudTests"]
    for name in required:
        require((root / name).exists(), "Missing required source: " + name)
    text = (root / "Tuttofare.xcodeproj/project.pbxproj").read_text()
    project = parse_project(text)
    objects = project["objects"]
    refs = [item["path"] for item in objects.values()
            if item.get("isa") == "PBXFileReference" and item.get("sourceTree") == "SOURCE_ROOT"]
    require(len(refs) >= 51, "The Xcode source/resource list unexpectedly changed.")
    for path in refs:
        resolved = (root / path).resolve()
        require(root in resolved.parents, "Project reference leaves the source directory.")
        require(resolved.exists(), "Missing Xcode reference: " + path)
    require(any(item.get("isa") == "XCLocalSwiftPackageReference" and item.get("relativePath") == "."
                for item in objects.values()), "Local Swift package location changed.")
    configs = build_configurations(project)
    for name in ("Debug", "Release"):
        matches = [s for _, n, s in configs if n == name and "PRODUCT_BUNDLE_IDENTIFIER" in s]
        require(len(matches) == 1, "Expected one original " + name + " target configuration.")
        settings = matches[0]
        require(settings.get("DEVELOPMENT_TEAM") == LEGACY_TEAM and settings.get("PRODUCT_BUNDLE_IDENTIFIER") == BUNDLE,
                "Original " + name + " identity changed.")
        require(settings.get("MARKETING_VERSION") == "0.19.0" and settings.get("CURRENT_PROJECT_VERSION") == "32",
                "Original " + name + " version/build changed.")
    store = [(i, s) for i, n, s in configs if n == "AppStore" and "PRODUCT_BUNDLE_IDENTIFIER" in s]
    require(len(store) == 1, "Expected one AppStore target configuration.")
    identifier, settings = store[0]
    expected = {"PRODUCT_BUNDLE_IDENTIFIER": BUNDLE, "DEVELOPMENT_TEAM": TEAM,
                "MARKETING_VERSION": "1.0", "CURRENT_PROJECT_VERSION": "33",
                "CODE_SIGN_STYLE": "Automatic", "SUPPORTED_PLATFORMS": "iphoneos iphonesimulator macosx",
                "ONLY_ACTIVE_ARCH": "NO", "ARCHS[sdk=macosx*]": "arm64 x86_64"}
    for key, value in expected.items():
        require(settings.get(key) == value, "AppStore build setting mismatch: " + key)
    require("PUSH_ENABLED" not in settings.get("SWIFT_ACTIVE_COMPILATION_CONDITIONS", "").split(),
            "Remote push cannot be enabled before sender qualification.")
    target = objects["0E8A3AD980EC179856012B7E"]
    require(identifier in objects[target["buildConfigurationList"]]["buildConfigurations"],
            "AppStore is not attached to its target configuration list.")
    root_project = objects[project["rootObject"]]
    require(any(objects[entry].get("name") == "AppStore"
                for entry in objects[root_project["buildConfigurationList"]]["buildConfigurations"]),
            "AppStore is not attached to its project configuration list.")
    require(len([n for _, n, _ in configs if n == "AppStore"]) == 2,
            "AppStore configuration is required on both project and target.")
    scheme_file = root / ("Tuttofare.xcodeproj/xcshareddata/xcschemes/" + SCHEME + ".xcscheme")
    scheme = ET.parse(scheme_file).getroot()
    require(scheme.find("ArchiveAction").get("buildConfiguration") == "AppStore", "Distribution archive uses the wrong configuration.")
    require(any(x.get("buildForArchiving") == "YES" for x in scheme.findall(".//BuildActionEntry")), "Archive action is disabled.")
    for ref in scheme.findall(".//BuildableReference"):
        require(ref.get("ReferencedContainer") == "container:Tuttofare.xcodeproj"
                and ref.get("BlueprintIdentifier") == "0E8A3AD980EC179856012B7E", "Distribution scheme points to another target.")
    for name in ("App/Info.plist", "App/Mac.entitlements", "App/PrivacyInfo.xcprivacy"):
        require(isinstance(plistlib.loads((root / name).read_bytes()), dict), "Invalid plist: " + name)
    lock_names = ["Package.resolved", "Tuttofare.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved"]
    pins = []
    for name in lock_names:
        pins.append({p["identity"]: p["state"] for p in json.loads((root / name).read_text())["pins"]})
    require(pins[0] == pins[1], "The SwiftPM and Xcode dependency locks disagree.")
    for name in re.findall(r'\.copy\("([^"]+)"\)', (root / "Package.swift").read_text()):
        require((root / "Tests/TuttofareCoreTests" / name).is_file(), "Missing package test resource: " + name)
    icon_count = 0
    for contents in (root / "App/Assets.xcassets").rglob("Contents.json"):
        for item in json.loads(contents.read_text()).get("images", []):
            if not item.get("filename"):
                continue
            asset = contents.parent / item["filename"]
            require(asset.is_file(), "Missing asset: " + str(asset.relative_to(root)))
            if contents.parent.name != "AppIcon.appiconset":
                continue
            header = asset.read_bytes()[:33]
            require(header[:8] == b"\x89PNG\r\n\x1a\n" and header[12:16] == b"IHDR", "Invalid PNG app icon.")
            width, height = struct.unpack(">II", header[16:24])
            size = item["size"].split("x")
            scale = int(item.get("scale", "1x").rstrip("x"))
            require((width, height) == (int(size[0]) * scale, int(size[1]) * scale), "Wrong app icon dimensions: " + asset.name)
            if item.get("platform") == "ios":
                require(header[25] in (0, 2), "iOS app icon must have no alpha channel.")
            icon_count += 1
    public_cloud_configuration(root)
    # High-signal checks only: this is not a guarantee that every secret is detectable.
    secret_names = {".p8", ".p12", ".pfx", ".mobileprovision", ".provisionprofile"}
    excluded = {".git", ".build", ".swiftpm", "xcuserdata", "output-rilascio", "__MACOSX"}
    signatures = [re.compile(rb"-----BEGIN (?:EC |RSA |OPENSSH )?PRIVATE KEY-----"),
                  re.compile(rb"\bAKIA[0-9A-Z]{16}\b"),
                  re.compile(rb"\bgh[pousr]_[A-Za-z0-9]{30,}\b"),
                  re.compile(rb"\bsb_secret_[A-Za-z0-9_-]{20,}\b")]
    for directory, dirs, names in os.walk(root):
        dirs[:] = [d for d in dirs if d not in excluded and not d.startswith("DerivedData") and not d.endswith((".xcarchive", ".xcresult"))]
        for name in names:
            path = Path(directory) / name
            relative = str(path.relative_to(root))
            require(not path.is_symlink(), "Symlink requires review: " + relative)
            require(path.suffix.lower() not in secret_names, "Signing/private credential file must not be distributed: " + relative)
            require(name not in {"id_rsa", "id_ecdsa", "id_ed25519", "id_dsa"}, "SSH private key file must not be distributed: " + relative)
            require(not (name == ".env" or name.startswith(".env.") and not name.endswith(".example")), "Environment credential file requires review: " + relative)
            if path.suffix.lower() in {".swift", ".json", ".plist", ".sh", ".command", ".py", ".md", ".pbxproj", ".xcconfig", ".pem", ".key", ".crt"}:
                data = path.read_bytes()
                require(not any(pattern.search(data) for pattern in signatures), "Possible private credential in: " + relative)
    return {"source_references": len(refs), "icons": icon_count, "locked_dependencies": len(pins[0]),
            "bundle_id": BUNDLE, "distribution_team": TEAM, "local_candidate": "1.0 (33)",
            "remote_push_compiled": False, "compiled_or_signed": False}


def check_cloud_environment():
    require(os.environ.get("CI_XCODE_CLOUD", "").lower() == "true", "This check requires Xcode Cloud.")
    number = os.environ.get("CI_BUILD_NUMBER", "")
    require(number.isascii() and number.isdigit() and int(number) >= MIN_CLOUD_BUILD,
            "Set Xcode Cloud Next Build Number to at least 34 in App Store Connect. Build 33 is reserved for the local candidate.")
    require(os.environ.get("CI_BUNDLE_ID") == BUNDLE, "Xcode Cloud uses the wrong app product.")
    require(os.environ.get("CI_TEAM_ID") == TEAM, "Xcode Cloud uses the wrong development team.")
    require(os.environ.get("CI_XCODE_SCHEME") == SCHEME, "Select scheme Tuttofare-Distribuzione in Xcode Cloud.")
    require(os.environ.get("CI_XCODEBUILD_ACTION") in {"archive", "build", "analyze"},
            "Use archive/build/analyze. Package tests are executed by ci_post_clone; the Xcode TestAction is empty.")
    return int(number)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--root", type=Path, default=Path(__file__).resolve().parents[1])
    parser.add_argument("--cloud", action="store_true", help="Require the correct Xcode Cloud product, scheme and build number.")
    arguments = parser.parse_args()
    try:
        summary = check_source_tree(arguments.root.resolve())
        if arguments.cloud:
            summary["cloud_build_number"] = check_cloud_environment()
        print(json.dumps({"static_preflight": "passed", **summary}, indent=2))
        return 0
    except (ValueError, KeyError, OSError, ET.ParseError, plistlib.InvalidFileException, TypeError) as error:
        print("PREFLIGHT FAILED: " + str(error), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
