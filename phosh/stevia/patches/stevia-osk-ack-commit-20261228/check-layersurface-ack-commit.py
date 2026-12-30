#!/usr/bin/env python3
"""Static check: layer_surface_configure() acks a configure and then commits.

Exit 0 when the configure handler acks the configure and sends the state-only
commit after the ack (and doesn't attach a buffer); exit 1 otherwise.
"""

import re
import sys

ACK = "zwlr_layer_surface_v1_ack_configure (surface, serial);"
COMMIT = "phosh_layer_surface_wl_surface_commit (self);"


def strip_comments(text):
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"//[^\n]*", "", text)
    return text


def extract_function(text, name):
    match = re.search(r"^\s*" + re.escape(name) + r"\s*\([^;]*\)\s*\{", text, flags=re.M)
    if not match:
        return None
    start = match.end() - 1
    depth = 0
    for index in range(start, len(text)):
        if text[index] == "{":
            depth += 1
        elif text[index] == "}":
            depth -= 1
            if depth == 0:
                return text[start + 1:index]
    return None


def check(path):
    try:
        with open(path, encoding="utf-8") as handle:
            text = strip_comments(handle.read())
    except OSError as error:
        return False, [f"cannot read {path}: {error}"]

    body = extract_function(text, "layer_surface_configure")
    if body is None:
        return False, ["layer_surface_configure() not found"]

    errors = []
    ack_at = body.find(ACK)
    commit_at = body.find(COMMIT)
    if ack_at < 0:
        errors.append("ack_configure call missing")
    if commit_at < 0:
        errors.append("phosh_layer_surface_wl_surface_commit call missing")
    if ack_at >= 0 and commit_at >= 0 and commit_at < ack_at:
        errors.append("commit is before ack_configure")
    if re.search(r"wl_surface_attach\s*\(", body):
        errors.append("handler attaches a buffer")

    if errors:
        return False, errors
    return True, ["ack_configure followed by state-only commit, no attach"]


def main():
    if len(sys.argv) != 2:
        print(f"usage: {sys.argv[0]} <layersurface.c>", file=sys.stderr)
        return 2
    ok, messages = check(sys.argv[1])
    print(("PASS" if ok else "FAIL") + f" {sys.argv[1]}: " + "; ".join(messages))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
