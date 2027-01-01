#!/usr/bin/env bash
# tests/coverage.sh — run every offline suite under coverage and enforce the threshold.
#
# Usage: tests/coverage.sh [--min PERCENT]   (default 80, for Python and for shell separately)
#
# Python: coverage.py (`python3 -m pip install coverage`). Shell: kcov
# (https://github.com/SimonKagstrom/kcov). Both must be installed; a missing tool is an error, not
# a pass.
#
# How it works: a directory with two wrappers goes first in PATH. `python3` starts coverage.py in
# every interpreter the suites spawn. `bash` runs a measured script through kcov and any other
# script with plain bash. The suites themselves are not changed and do not know they are measured.
#
# Measured: every tracked script that runs on an operator's machine. Not measured:
#   - tests/ and test-*.sh — the tests themselves;
#   - tools/port-run/lib/ — a helper that only the tests source. tests/scripts/run.sh tests it, but
#     kcov does not follow a file that is sourced from an unmeasured script;
#   - docs/history/ — archived v1 files, nothing calls them (docs/port/PLAN.md, P9);
#   - plugin/evals/ — fixtures for `claude plugin eval`, which needs a live Claude;
#   - Python in a shell heredoc (tools/port-run/ledger-check.sh, scripts/lint-prompts.sh): kcov
#     counts the shell lines around it only.
# A measured script that no suite runs is reported and fails the check.
#
# Exit: 0 at or above the threshold · 1 below it, or a suite failed · 2 usage or missing tool.
set -uo pipefail

MIN=80
case "${1:-}" in
    "") ;;
    --min) MIN="${2:-}"; [[ $MIN =~ ^[0-9]+$ ]] || { echo "coverage: --min needs a number" >&2; exit 2; } ;;
    *) echo "usage: tests/coverage.sh [--min PERCENT]" >&2; exit 2 ;;
esac

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO" || exit 2
PY=$(command -v python3) || { echo "coverage: python3 not found" >&2; exit 2; }
BASH_BIN=$(command -v bash)
"$PY" -c 'import coverage' 2>/dev/null || { echo "coverage: coverage.py not found — python3 -m pip install coverage" >&2; exit 2; }
KCOV=$(command -v kcov) || { echo "coverage: kcov not found — https://github.com/SimonKagstrom/kcov" >&2; exit 2; }

OUT="$REPO/.port-run/coverage"
rm -rf "$REPO/.port-run/coverage"
mkdir -p "$OUT/bin" "$OUT/kcov"

git ls-files '*.sh' | grep -vE '^(tests|docs/history|plugin/evals|tools/port-run/lib)/|(^|/)test-[^/]*$' > "$OUT/shell.txt"
# Python: *.py files and files without an extension that start with a python3 line.
{ git ls-files '*.py'; git grep -lIE '^#!.*python3' | grep -vE '\.[a-z]+$'; } | grep -vE '^(tests|docs/history)/' | sort -u > "$OUT/python.txt"

{
    printf '[run]\nparallel = true\nbranch = true\ndata_file = %s/.coverage\npatch = _exit\ninclude =\n' "$OUT"
    sed "s|^|    $REPO/|" "$OUT/python.txt"
} > "$OUT/coveragerc"

cat > "$OUT/bin/python3" <<WRAP
#!/bin/sh
COVERAGE_PROCESS_START="$OUT/coveragerc"
export COVERAGE_PROCESS_START
exec "$PY" "\$@"
WRAP
cat > "$OUT/bin/bash" <<WRAP
#!/bin/sh
# Builtins only: a suite may run a script with a PATH that holds nothing but fakes. A copy of a
# measured script (<temp dir>/tools/...) counts as the script. kcov must get the real bash, or this
# wrapper would call itself. The list is read on descriptor 3, because stdin belongs to the script.
case "\${1:-}" in
    ""|-*) exec "$BASH_BIN" "\$@" ;;
esac
case "\$1" in
    /*) abs=\$1 ;;
    *) abs=\$PWD/\$1 ;;
esac
while read -r path <&3; do
    case "\$abs" in
        */"\$path") exec "$KCOV" --bash-parser="$BASH_BIN" --include-path="\$abs" "$OUT/kcov/\$\$" "\$@" 3<&- ;;
    esac
done 3< "$OUT/shell.txt"
exec "$BASH_BIN" "\$@"
WRAP
chmod +x "$OUT/bin/python3" "$OUT/bin/bash"

SUITES=(
    tests/scripts/run.sh
    tests/config/run.sh
    tests/setup/run.sh
    plugin/scripts/test-commit-msg-check.sh
    bootstrap/scripts/test-mini-preflight.sh
    tests/jev/run.sh
)
# The suites share nothing but the repository, which they only read, so they run side by side.
# The last one measures time against a limit, so it waits for the others.
pids=()
for suite in "${SUITES[@]}"; do
    [ "$suite" != tests/jev/run.sh ] || while [ -n "$(jobs -pr)" ]; do sleep 0.2; done
    PATH="$OUT/bin:$PATH" "$BASH_BIN" "$suite" > "$OUT/${suite//\//-}.log" 2>&1 &
    pids+=("$!")
done
failed=0
for i in "${!SUITES[@]}"; do
    if wait "${pids[$i]}"; then
        echo "  ok   ${SUITES[$i]}"
    else
        echo "  FAIL ${SUITES[$i]}"; failed=1
        grep -E 'FAIL|✗' "$OUT/${SUITES[$i]//\//-}.log" | head -20
    fi
done

"$PY" -m coverage combine -q --rcfile="$OUT/coveragerc" "$OUT" || exit 1
"$PY" -m coverage report --rcfile="$OUT/coveragerc" --show-missing --skip-empty --fail-under="$MIN" || failed=1
# coverage.py says nothing about a file that never ran.
"$PY" - "$OUT" "$REPO" <<'PY' || failed=1
import sys
from coverage import CoverageData
out, repo = sys.argv[1:]
data = CoverageData(f"{out}/.coverage")
data.read()
ran = {name.removeprefix(repo + "/") for name in data.measured_files()}
missing = [path for path in open(f"{out}/python.txt").read().split() if path not in ran]
for path in missing:
    print(f"coverage: no suite runs {path}")
sys.exit(1 if missing else 0)
PY

"$PY" - "$OUT" "$MIN" <<'PY' || failed=1
import glob, json, sys
out, minimum = sys.argv[1], int(sys.argv[2])
scripts = open(f"{out}/shell.txt").read().split()
hits = {}
for name in glob.glob(f"{out}/kcov/*/*/codecov.json"):
    for path, lines in json.load(open(name))["coverage"].items():
        into = hits.setdefault(next(s for s in scripts if path.endswith("/" + s)), {})
        for line, count in lines.items():
            into[int(line)] = into.get(int(line), 0) + int(str(count).split("/")[0])
total = covered = missing_scripts = 0
print(f"\n{'Shell script':<52}{'Lines':>6}{'Miss':>6}{'Cover':>7}   Missing")
for path in scripts:
    if path not in hits:
        print(f"{path:<52}{'no suite runs it':>19}")
        missing_scripts += 1
        continue
    miss = sorted(n for n, c in hits[path].items() if not c)
    n = len(hits[path])
    total, covered = total + n, covered + n - len(miss)
    print(f"{path:<52}{n:>6}{len(miss):>6}{100 * (n - len(miss)) // n:>6}%   {', '.join(map(str, miss))}")
percent = 100 * covered / total if total else 0
print(f"{'TOTAL':<52}{total:>6}{total - covered:>6}{percent:>6.0f}%")
if percent < minimum or missing_scripts:
    print(f"coverage: shell {percent:.1f}%, required {minimum}%, scripts without a suite: {missing_scripts}")
    sys.exit(1)
PY
exit "$failed"
