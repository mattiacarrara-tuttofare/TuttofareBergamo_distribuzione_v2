#!/usr/bin/env python3
"""Require real successful XCTest results, including the macOS Keychain tests."""
from pathlib import Path
import argparse
import sys
import xml.etree.ElementTree as ET


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("report", type=Path)
    parser.add_argument("--suite", choices=("package", "offline-vault"), default="package")
    arguments = parser.parse_args()
    root = ET.parse(arguments.report).getroot()
    cases = list(root.iter("testcase"))
    if not cases:
        raise ValueError("No executed test cases in the result file.")
    for suite in root.iter():
        if suite.tag in ("testsuites", "testsuite"):
            for key in ("failures", "errors", "skipped"):
                if int(suite.get(key, "0")) != 0:
                    raise ValueError("The test report contains unsuccessful or skipped tests.")
    if any(case.find(tag) is not None for case in cases for tag in ("failure", "error", "skipped")):
        raise ValueError("A package test failed, errored or was skipped.")
    names = [case.get("classname", "") + "." + case.get("name", "") for case in cases]
    if arguments.suite == "package" and sum("MacAuthStorageTests" in name for name in names) < 4:
        raise ValueError("The four macOS Keychain tests were not all executed.")
    if arguments.suite == "offline-vault" and len({name for name in names if "OfflineVaultRegressionTests" in name}) < 8:
        raise ValueError("The eight offline archive regression tests were not all executed.")
    groups = ("BackupTests", "CloudContractTests") if arguments.suite == "package" else ("OfflineVaultRegressionTests",)
    for group in groups:
        if not any(group in name for name in names):
            raise ValueError("Required package test group not executed: " + group)
    print(arguments.suite + " test report verified: " + str(len(cases)) + " passed; required test groups included.")


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, ET.ParseError) as error:
        print("TEST VERIFICATION FAILED: " + str(error), file=sys.stderr)
        sys.exit(1)
