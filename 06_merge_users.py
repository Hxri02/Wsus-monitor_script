#!/usr/bin/env python3
"""
06_merge_users.py - Merges wsus-users.json into dashboard
"""

import argparse
import json

def js_string(s):
    return json.dumps(s if s is not None else "", ensure_ascii=False)

def find_array_bounds(html, var_name):
    marker = f"const {var_name} = ["
    start = html.find(marker)
    if start == -1:
        raise ValueError(f"Could not find 'const {var_name} = ['")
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
    ap = argparse.ArgumentParser()
    ap.add_argument("--json", required=True)
    ap.add_argument("--dashboard", required=True)
    ap.add_argument("--output", required=True)
    args = ap.parse_args()

    with open(args.json, "r", encoding="utf-8-sig") as f:
        users = json.loads(f.read().strip()) or []

    with open(args.dashboard, "r", encoding="utf-8") as f:
        html = f.read()

    # Build user objects
    objects = []
    for u in users:
        obj = (
            "  {\n"
            f"    name:{js_string(u.get('name', ''))},\n"
            f"    department:{js_string(u.get('department', ''))},\n"
            f"    title:{js_string(u.get('title', ''))},\n"
            f"    primaryComputer:{js_string(u.get('primaryComputer', ''))},\n"
            f"    computerStatus:{js_string(u.get('computerStatus', 'Unknown'))},\n"
            f"    missingUpdates:{u.get('missingUpdates', 0)}\n"
            "  }"
        )
        objects.append(obj)

    start, end = find_array_bounds(html, "wsusUsers")
    new_array = "[\n" + ",\n".join(objects) + "\n]" if objects else "[]"
    html = html[:start] + new_array + html[end + 1:]

    with open(args.output, "w", encoding="utf-8") as f:
        f.write(html)

    print(f"Merged {len(users)} users into dashboard")

if __name__ == "__main__":
    main()