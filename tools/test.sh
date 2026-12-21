#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d /tmp/brick-test.XXXXXXXX)"
trap 'rm -rf -- "$tmp"' EXIT
export BRICK_TEST=1
for name in "${@:-all}"; do
    if [[ "$name" == all ]]; then tests=(tests/*_test.gd); else tests=("tests/${name}_test.gd"); fi
    for testcase in "${tests[@]}"; do
        echo "$testcase"
        # Each game session can auto-save. A model picked by one test must
        # not become the next test's starter or populate its version history.
        save_dir="$(mktemp -d "$tmp/profile.XXXXXXXX")"
        XDG_DATA_HOME="$save_dir" timeout 150 godot --headless --path . -s "res://$testcase" 2>&1 | tee "$tmp/run.log"
        if grep -qE '^(SCRIPT ERROR|ERROR):' "$tmp/run.log"; then exit 1; fi
    done
done
