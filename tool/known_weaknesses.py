#!/usr/bin/env python3
"""Asks osv.dev, the free and open list of known weaknesses in software,
about every package the app and its server use, in the versions their lock
files name. Fails if one has a weakness that isn't in KNOWN below.

    python3 tool/known_weaknesses.py

GitHub runs it with every push and once a week (.github/workflows/checks.yml).
When it finds one: upgrade the package. If there's no fixed version yet, or
the weakness is in something the app doesn't use, add it to KNOWN with why.

It only knows packages, and the Android libraries they bring along, which
android_libraries.py lists. PDFium comes inside a package (pdfium_dart), so its
version is checked by hand: see docs/SECURITY.md.
"""

import hashlib
import json
import re
import sys
import time
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

# The weakness's ID, and why it does no harm here.
KNOWN: dict[str, str] = {
    'GHSA-xxph-c9ww-hj94':
        "Guava's maps can take all memory when they're made from an object somebody sent. Only "
        'other apps can send one, and MainActivity.kt reads what they send without any classes '
        "but Android's own.",
    'GHSA-3cqm-mf7h-prrj':
        'OkHttp can take a certificate with odd letters in its name for another website. Only '
        "Google's handwriting library uses it, to get languages from Google, and nobody gives out "
        'such certificates.',
    'GHSA-w33c-445m-f8w7':
        "Okio can fail on a damaged answer. Only Google's handwriting library uses it, for "
        "Google's own answers.",
}


def app_packages():
    """Each hosted package in pubspec.lock, with its version."""
    lock = (ROOT / 'pubspec.lock').read_text(encoding='utf-8')
    for entry in re.split(r'\n  (?=\w+:\n)', lock)[1:]:
        source = re.search(r'\n    source: (\w+)', entry)
        version = re.search(r'\n    version: "([^"]+)"', entry)
        if source and version and source[1] == 'hosted':
            yield 'Pub', entry.split(':', 1)[0], version[1]


def android_libraries():
    """Each Android library the app's packages bring, with its version."""
    listed = (ROOT / 'android/libraries.txt').read_text(encoding='utf-8')
    if hashlib.sha256((ROOT / 'pubspec.lock').read_bytes()).hexdigest() not in listed:
        sys.exit('The packages changed: run tool/android_libraries.py and commit its list.')
    for line in listed.splitlines():
        if not line.startswith('#'):
            group, name, version = line.split(':')
            yield 'Maven', f'{group}:{name}', version


def server_packages():
    """Each package in the server's package-lock.json, with its version."""
    lock = json.loads((ROOT / 'server/ai/package-lock.json').read_text(encoding='utf-8'))
    for path, package in lock['packages'].items():
        if path:
            yield 'npm', path.split('node_modules/')[-1], package['version']


def ask(url, body=None):
    """What osv.dev answers, trying again if the network fails."""
    data = None if body is None else json.dumps(body).encode()
    request = urllib.request.Request(url, data, {'Content-Type': 'application/json'})
    for wait in (2, 5, 10, None):
        try:
            with urllib.request.urlopen(request, timeout=30) as answer:
                return json.load(answer)
        except OSError as error:
            if wait is None:
                sys.exit(f"Couldn't ask osv.dev: {error}")
            time.sleep(wait)


def main():
    packages = [*app_packages(), *android_libraries(), *server_packages()]
    if len(packages) < 300:
        sys.exit(f'Only {len(packages)} packages read: has a lock file changed its form?')
    answers = ask('https://api.osv.dev/v1/querybatch', {
        'queries': [
            {'package': {'ecosystem': ecosystem, 'name': name}, 'version': version}
            for ecosystem, name, version in packages
        ],
    })['results']
    if len(answers) != len(packages):
        sys.exit("osv.dev didn't answer about every package.")
    new = 0
    for (_, name, version), answer in zip(packages, answers):
        for weakness in answer.get('vulns', []):
            if (known := weakness['id']) in KNOWN:
                print(f'{name} {version}: {known}, known: {KNOWN[known]}')
                continue
            new += 1
            details = ask(f'https://api.osv.dev/v1/vulns/{known}')
            print(f"::error title={name} {version}::{details.get('summary', known)} "
                  f'https://osv.dev/vulnerability/{known}')
    print(f'{len(packages)} packages, {new} with a weakness to look at.')
    sys.exit(1 if new else 0)


if __name__ == '__main__':
    main()
