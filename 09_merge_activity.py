#!/usr/bin/env python3
"""
09_merge_activity.py - Merges activity-log.json into dashboard's activityLog array

USAGE:
    python 09_merge_activity.py --json "C:\\Temp\\WSUSExport\\activity-log.json" \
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

def