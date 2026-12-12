#!/usr/bin/env python3
"""Reads .github/scan-targets.json and prints the target list as JSON for the workflow matrix."""
import json
import re
import sys

only = (sys.argv[1] if len(sys.argv) > 1 else '').strip()
with open('.github/scan-targets.json', encoding='utf-8') as fh:
    data = json.load(fh)
targets = [t.strip() for t in data.get('targets', []) if str(t).strip()]
if only:
    # A manual run may name any public http(s) site: the site's deep-scan
    # endpoint already checked the authorization declaration, the code and the
    # address. Scheduled runs stay limited to the file.
    if re.match(r'^https?://', only, re.I):
        targets = [only]
    elif only in targets:
        targets = [only]
    else:
        sys.exit('Refusing to scan %r: it is not in .github/scan-targets.json' % only)
print(json.dumps(targets))
