#!/usr/bin/env python3
"""Lists the Android libraries that the app's packages bring along, with their
versions, in android/libraries.txt, for known_weaknesses.py to ask about.

    JAVA_HOME=<Android Studio's jbr folder> python3 tool/android_libraries.py

Run it whenever pubspec.lock changes: known_weaknesses.py fails until then. It
asks Gradle, which only knows the libraries once the app was built for Android.
GitHub doesn't build the app, so it reads the list instead.
"""

import hashlib
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
LIST = ROOT / 'android/libraries.txt'


def libraries(tree):
    """The libraries in Gradle's [tree], as group:name:version."""
    for line in tree.splitlines():
        found = re.search(
            r'[+\\]--- ([\w.-]+):([\w.-]+)(?::(?:\{strictly )?([^\s{}]+)\}?)?(?: -> ([\w.+-]+)(?!\S))?',
            line,
        )
        # Flutter's own come with it, and aren't in the lists of weaknesses.
        if found and found[1] != 'io.flutter':
            yield f'{found[1]}:{found[2]}:{found[4] or found[3]}'


def main():
    gradle = subprocess.run(
        ['./gradlew', '-q', '--offline', ':app:dependencies',
         '--configuration', 'releaseRuntimeClasspath'],
        cwd=ROOT / 'android', capture_output=True, text=True, check=False)
    found = sorted(set(libraries(gradle.stdout)))
    if gradle.returncode or len(found) < 50:
        sys.exit(f'Gradle found {len(found)} libraries.\n{gradle.stderr[-2000:]}')
    packages = hashlib.sha256((ROOT / 'pubspec.lock').read_bytes()).hexdigest()
    LIST.write_text(
        "# The Android libraries the app's packages bring along. Made by\n"
        '# tool/android_libraries.py, for the pubspec.lock with this fingerprint:\n'
        f'# {packages}\n' + '\n'.join(found) + '\n',
        encoding='utf-8')
    print(f'{len(found)} libraries, in {LIST.relative_to(ROOT)}')


if __name__ == '__main__':
    main()
