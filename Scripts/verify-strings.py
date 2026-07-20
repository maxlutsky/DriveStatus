#!/usr/bin/env python3
"""Check that every user-facing string lives in a String Catalog.

Builds with SWIFT_EMIT_LOC_STRINGS=YES so the Swift compiler reports which
strings it considers localizable, then compares that against the catalogs
checked into the repo.

A string the compiler extracts but the catalog lacks would ship untranslatable.
A key in the catalog that nothing extracts is dead weight left behind by a
rename. Both are reported, and either fails the check.

Usage:  python3 Scripts/verify-strings.py [--no-build]
"""

from __future__ import annotations

import json
import pathlib
import re
import subprocess
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent

CATALOGS = {
    "App": REPO / "DriveStatus/Localizable.xcstrings",
    "DriveHealthKit": REPO / "DriveHealthKit/Sources/DriveHealthKit/Resources/Localizable.xcstrings",
}

# Extracted strings are attributed to a catalog by the path of the source file
# they came from.
PACKAGE_MARKER = "DriveHealthKit"


def build() -> None:
    subprocess.run(
        [
            "xcodebuild",
            "-project", str(REPO / "DriveStatus.xcodeproj"),
            "-scheme", "DriveStatus",
            "-destination", "platform=macOS",
            "SWIFT_EMIT_LOC_STRINGS=YES",
            "build",
        ],
        check=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def objroot() -> pathlib.Path:
    output = subprocess.run(
        [
            "xcodebuild",
            "-project", str(REPO / "DriveStatus.xcodeproj"),
            "-scheme", "DriveStatus",
            "-destination", "platform=macOS",
            "-showBuildSettings",
        ],
        check=True,
        capture_output=True,
        text=True,
    ).stdout
    for line in output.splitlines():
        if " OBJROOT = " in line:
            return pathlib.Path(line.split(" = ", 1)[1].strip())
    raise SystemExit("could not determine OBJROOT from xcodebuild")


def extracted_keys(root: pathlib.Path) -> dict[str, set[str]]:
    keys: dict[str, set[str]] = {name: set() for name in CATALOGS}
    for path in root.rglob("*.stringsdata"):
        try:
            data = json.loads(path.read_text())
        except (ValueError, OSError):
            continue
        source = data.get("source", "")
        bucket = PACKAGE_MARKER if PACKAGE_MARKER in source else "App"
        for entries in data.get("tables", {}).values():
            for entry in entries:
                if entry.get("key"):
                    keys[bucket].add(entry["key"])
    return keys


def package_lookups_missing_module_bundle() -> list[str]:
    """Find package strings looked up without `bundle: .module`.

    A package lookup that omits the bundle resolves against the main bundle,
    finds nothing, and falls back to the key. In English the result looks
    correct, so the key-set comparison below cannot see it — the string is still
    extracted under the same key either way. Only the call site reveals it.
    """
    offenders: list[str] = []
    package_sources = REPO / "DriveHealthKit/Sources"

    for path in package_sources.rglob("*.swift"):
        text = path.read_text()
        for match in re.finditer(r"String\(\s*localized:|LocalizedStringResource\(", text):
            start = match.start()
            # Walk to the matching close paren so the check covers the whole call.
            depth = 0
            index = text.index("(", start)
            for position in range(index, len(text)):
                if text[position] == "(":
                    depth += 1
                elif text[position] == ")":
                    depth -= 1
                    if depth == 0:
                        break
            call = text[start:position + 1]
            if "bundle: .module" not in call:
                line = text.count("\n", 0, start) + 1
                offenders.append(f"{path.relative_to(REPO)}:{line}")
    return offenders


def main() -> int:
    if "--no-build" not in sys.argv:
        build()

    found = extracted_keys(objroot())
    failed = False

    for name, catalog_path in CATALOGS.items():
        catalog = set(json.loads(catalog_path.read_text())["strings"].keys())
        compiler = found[name]

        missing = sorted(compiler - catalog)
        stale = sorted(catalog - compiler)

        print(f"{name}: {len(compiler)} extracted, {len(catalog)} in catalog")
        for key in missing:
            failed = True
            print(f"  MISSING  {key!r} is used in code but absent from {catalog_path.name}")
        for key in stale:
            failed = True
            print(f"  STALE    {key!r} is in {catalog_path.name} but no longer used")
        if not missing and not stale:
            print("  ok")

    offenders = package_lookups_missing_module_bundle()
    print(f"\nDriveHealthKit bundle: .module — {len(offenders)} missing")
    for offender in offenders:
        failed = True
        print(f"  MISSING  {offender} looks up a string without `bundle: .module`")
    if not offenders:
        print("  ok")

    if failed:
        print("\nString Catalogs are out of sync. Open the catalog in Xcode to sync, "
              "or edit the .xcstrings directly.")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
