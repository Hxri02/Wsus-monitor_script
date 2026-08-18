#!/usr/bin/env python3
"""
02_merge_updates.py - Takes wsus-updates.json and merges into dashboard's
updateDB array.

USAGE:
    python 02_merge_updates.py --json "C:\\Temp\\WSUSExport\\wsus-updates.json" \
        --summary "C:\\Temp\\WSUSExport\\wsus-summary.json" \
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
    ap.add_argument("--json", required=True, help="Path to wsus-updates.json")
    ap.add_argument("--summary", required=True, help="Path to wsus-summary.json")
    ap.add_argument("--dashboard", required=True, help="Path to dashboard HTML")
    ap.add_argument("--output", required=True, help="Output HTML path")
    args = ap.parse_args()

    with open(args.json, "r", encoding="utf-8-sig") as f:
        updates = json.loads(f.read().strip()) or []
    
    with open(args.summary, "r", encoding="utf-8-sig") as f:
        summary = json.loads(f.read().strip()) or {}

    with open(args.dashboard, "r", encoding="utf-8") as f:
        html = f.read()

    # Replace stats placeholders
    html = html.replace("__TOTAL_UPDATES__", str(summary.get("TotalUpdates", 0)))
    html = html.replace("__APPROVED_UPDATES__", str(summary.get("ApprovedUpdates", 0)))
    html = html.replace("__SECURITY_UPDATES__", str(summary.get("SecurityUpdates", 0)))
    html = html.replace("__CRITICAL_UPDATES__", str(summary.get("CriticalUpdates", 0)))
    html = html.replace("__TOTAL_COMPUTERS__", str(summary.get("TotalComputers", 0)))
    html = html.replace("__COMPLIANT_COMPUTERS__", str(summary.get("ComputersCompliant", 0)))
    html = html.replace("__MISSING_UPDATES__", str(summary.get("TotalMissingUpdates", 0)))
    html = html.replace("__FAILED_UPDATES__", str(summary.get("TotalFailedUpdates", 0)))
    html = html.replace("__LAST_UPDATE__", summary.get("ExportDate", ""))

    # Build update objects (limit to 100 for performance)
    objects = []
    for i, u in enumerate(updates[:100]):
        obj = (
            "  {\n"
            f"    id:{i+1},\n"
            f"    title:{js_string(u.get('Title', ''))},\n"
            f"    kb:{js_string(u.get('KnowledgeBase', ''))},\n"
            f"    product:{js_string(u.get('Product', ''))},\n"
            f"    classification:{js_string(u.get('Classification', ''))},\n"
            f"    severity:{js_string(u.get('Severity', 'Unknown'))},\n"
            f"    status:{js_string(u.get('ApprovalStatus', 'Pending'))},\n"
            f"    releaseDate:{js_string(u.get('ReleaseDate', ''))},\n"
            f"    sizeMB:{u.get('SizeMB', 0)}\n"
            "  }"
        )
        objects.append(obj)

    start, end = find_array_bounds(html, "updateDB")
    new_array = "[\n" + ",\n".join(objects) + "\n]" if objects else "[]"
    html = html[:start] + new_array + html[end + 1:]

    with open(args.output, "w", encoding="utf-8") as f:
        f.write(html)

    print(f"Merged {len(updates)} updates into dashboard")
    print(f"Wrote: {args.output}")

if __name__ == "__main__":
    main()