#!/usr/bin/env python3
"""Reads .github/scan-targets.json and prints the target list as JSON for the workflow matrix."""
import json
import sys

only = (sys.argv[1] if len(sys.argv) > 1 else '').strip()
with open('.github/scan-targets.json', encoding='utf-8') as fh:
    data = json.load(fh)
targets = [t.strip() for t in data.get('targets', []) if str(t).strip()]
if only:
    if only not in targets:
        sys.exit('Refusing to scan %r: it is not in .github/scan-targets.json' % only)
    targets = [only]
print(json.dumps(targets))
