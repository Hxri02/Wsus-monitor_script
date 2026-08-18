#!/usr/bin/env python3
"""
04_merge_computers.py - Takes wsus-computers.json and merges into dashboard's
wsusComputers array.

USAGE:
    python 04_merge_computers.py --json "C:\\Temp\\WSUSExport\\wsus-computers.json" \
        --dashboard "..\\dashboard\\WSUS_Dashboard.html" \
        --output "..\\dashboard\\WSUS_Dashboard.html"
"""

import argparse
import json

def js_string(s):
    return json.dumps(s if s is not None else "", ensure_ascii=False)

def find_array_bounds(html, var_name):
    marker = f"const {var_name} = ["
    start = html.find(marker)
    if start == -1:
        raise ValueError(f"Could not find 'const {var_name} = [' in dashboard")
    bracket_start = start + len(marker) - 1
    depth = 0
    i = bracket_start
    in_string = False
    string_char = ""
    escape = False
    while i < len(html):
        ch = html[i]
        if in_string:
            if escape:
                escape = False
            elif ch == "\\":
                escape = True
            elif ch == string_char:
                in_string = False
        else:
            if ch in ("'", '"', "`"):
                in_string = True
                string_char = ch
            elif ch == "[":
                depth += 1
            elif ch == "]":
                depth -= 1
                if depth == 0:
                    return bracket_start, i
        i += 1
    raise ValueError(f"Could not find matching closing bracket for {var_name}")

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--json", required=True, help="Path to wsus-computers.json")
    ap.add_argument("--dashboard", required=True, help="Path to dashboard HTML")
    ap.add_argument("--output", required=True, help="Output HTML path")
    args = ap.parse_args()

    with open(args.json, "r", encoding="utf-8-sig") as f:
        computers = json.loads(f.read().strip()) or []

    with open(args.dashboard, "r", encoding="utf-8") as f:
        html = f.read()

    # Build computer objects
    objects = []
    for c in computers:
        compliance = c.get('compliancePercent', 0)
        status = "Compliant" if compliance >= 95 else "Needs Updates" if c.get('missingUpdates', 0) > 0 else "Up to Date"
        obj = (
            "  {\n"
            f"    hostname:{js_string(c.get('hostname', ''))},\n"
            f"    os:{js_string(c.get('os', ''))},\n"
            f"    installed:{c.get('installedUpdates', 0)},\n"
            f"    missing:{c.get('missingUpdates', 0)},\n"
            f"    criticalMissing:{c.get('criticalMissing', 0)},\n"
            f"    compliance:{compliance},\n"
            f"    status:{js_string(status)},\n"
            f"    failed:{c.get('failedUpdates', 0)},\n"
            f"    pendingReboot:{c.get('isRebootRequired', False)}\n"
            "  }"
        )
        objects.append(obj)

    start, end = find_array_bounds(html, "wsusComputers")
    new_array = "[\n" + ",\n".join(objects) + "\n]" if objects else "[]"
    html = html[:start] + new_array + html[end + 1:]

    with open(args.output, "w", encoding="utf-8") as f:
        f.write(html)

    print(f"Merged {len(computers)} computers into dashboard")
    print(f"Wrote: {args.output}")

if __name__ == "__main__":
    main()