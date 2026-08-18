#!/usr/bin/env python3
"""
07_merge_dashboard.py - Final merge of all data into dashboard
"""

import argparse
import json

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--computers", required=True)
    ap.add_argument("--updates", required=True)
    ap.add_argument("--dashboard", required=True)
    ap.add_argument("--output", required=True)
    args = ap.parse_args()

    # The other scripts already updated the dashboard
    # This script exists for consistency with your AD project pattern
    
    with open(args.dashboard, "r", encoding="utf-8") as f:
        html = f.read()
    
    # Update any remaining placeholders
    with open(args.computers, "r", encoding="utf-8-sig") as f:
        computers = json.loads(f.read().strip()) or []
    
    with open(args.updates, "r", encoding="utf-8-sig") as f:
        updates = json.loads(f.read().strip()) or []
    
    # Update stats if not already updated
    html = html.replace("__TOTAL_COMPUTERS__", str(len(computers)))
    html = html.replace("__TOTAL_UPDATES__", str(len(updates)))
    
    # Count compliant computers
    compliant = sum(1 for c in computers if c.get('compliancePercent', 0) >= 95)
    html = html.replace("__COMPLIANT_COMPUTERS__", str(compliant))
    
    # Count missing updates
    missing = sum(c.get('missingUpdates', 0) for c in computers)
    html = html.replace("__MISSING_UPDATES__", str(missing))
    
    with open(args.output, "w", encoding="utf-8") as f:
        f.write(html)
    
    print("Dashboard merge complete")

if __name__ == "__main__":
    main()