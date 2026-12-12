#!/usr/bin/env python3
"""Match changed file paths against a GitHub push ruleset.

Mirrors the `file_path_restriction` rule type: a path is rejected if it
matches any `restricted_file_paths` pattern unless it also matches an
`ignored_file_paths` pattern.
"""
import fnmatch
import json
import sys


def patterns(ruleset_file):
    with open(ruleset_file, encoding="utf-8") as fh:
        ruleset = json.load(fh)
    restricted, ignored = [], []
    for rule in ruleset.get("rules", []):
        if rule.get("type") != "file_path_restriction":
            continue
        params = rule.get("parameters", {})
        restricted.extend(params.get("restricted_file_paths", []))
        ignored.extend(params.get("ignored_file_paths", []))
    return restricted, ignored


def main():
    if len(sys.argv) != 3:
        print("usage: path_guard.py <ruleset.json> <paths.txt>", file=sys.stderr)
        return 2
    restricted, ignored = patterns(sys.argv[1])
    with open(sys.argv[2], encoding="utf-8") as fh:
        paths = [line.strip() for line in fh if line.strip()]

    hits = []
    for path in paths:
        if any(fnmatch.fnmatch(path, pat) for pat in ignored):
            continue
        if any(fnmatch.fnmatch(path, pat) for pat in restricted):
            hits.append(path)

    if hits:
        print("GH013: Repository rule violations found", file=sys.stderr)
        for path in hits:
            print(f"  - changes to restricted path: {path}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
