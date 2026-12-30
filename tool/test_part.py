#!/usr/bin/env python3
"""Prints the test files of one part of all the app's tests, so that several
computers can each run a part at the same time.

    python3 tool/test_part.py 2 6      the second of six parts

GitHub runs them that way (.github/workflows/checks.yml). Every test file is
in exactly one part, and the parts take about as long: the longest files are
dealt out first, each to the part that has the least so far. How long a file
takes is guessed from its lines, and those of what it uses from its own folder.

Not `flutter test --total-shards`: that loads every test file on every
computer, which takes longer than running a part of them.
"""

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def lines(file: Path) -> int:
    text = file.read_text(encoding='utf-8')
    beside = re.findall(r"^import '(\w+\.dart)';", text, re.MULTILINE)
    return text.count('\n') + sum(
        (file.parent / name).read_text(encoding='utf-8').count('\n')
        for name in beside
    )


def parts(count: int) -> list[list[str]]:
    files = {
        file.relative_to(ROOT).as_posix(): lines(file)
        for file in (ROOT / 'test').rglob('*_test.dart')
    }
    dealt: list[list[str]] = [[] for _ in range(count)]
    size = [0] * count
    for file in sorted(files, key=lambda file: (-files[file], file)):
        least = size.index(min(size))
        dealt[least].append(file)
        size[least] += files[file]
    return dealt


if __name__ == '__main__':
    part, count = int(sys.argv[1]), int(sys.argv[2])
    if not 1 <= part <= count:
        sys.exit(f'There is no part {part} of {count}.')
    print('\n'.join(sorted(parts(count)[part - 1])))
