#!/usr/bin/env bash
# Run the release gates with the project's pinned standard Godot editor.
set -euo pipefail

if [[ $# -gt 1 ]]; then
    echo "Usage: GODOT_BIN=/path/to/godot $0 [log-directory]" >&2
    exit 2
fi

repo_dir=$(cd "$(dirname "$0")/.." && pwd)
project_dir="$repo_dir/game"
log_dir=${1:-"$repo_dir/build/game-smoke"}
godot_bin=${GODOT_BIN:-godot}
expected_version=$(cat "$repo_dir/.godot-version")
mkdir -p "$log_dir"
log_dir=$(cd "$log_dir" && pwd)
# A rejected version or import must not leave results from an earlier run on display.
for stage in import task_link village_hub book_progress web_field_entry; do
    echo "Not run" > "$log_dir/$stage.log"
done

if ! "$godot_bin" --version > "$log_dir/godot-version.log" 2>&1; then
    cat "$log_dir/godot-version.log" >&2
    echo "Could not run $godot_bin --version" >&2
    exit 1
fi
version=$(tr -d '\r' < "$log_dir/godot-version.log")
case "$version" in
    *.mono.*) echo "Use the standard Godot editor, found $version" >&2; exit 1 ;;
    "$expected_version".stable|"$expected_version".stable.*) ;;
    *) echo "Expected Godot $expected_version stable, found $version" >&2; exit 1 ;;
esac
echo "Godot $version · logs in $log_dir"

run_stage() {
    local name=$1 pass_marker=$2
    shift 2
    local log="$log_dir/$name.log" status=0
    echo "Running $name"
    "$godot_bin" --headless --path "$project_dir" "$@" > "$log" 2>&1 || status=$?
    if (( status != 0 )); then
        echo "$name exited with $status · $log" >&2
        tail -n 30 "$log" >&2
        return "$status"
    fi

    # Godot may continue after a script error and still print the test's PASS.
    # The tests already silence their intentional invalid-rule and failed-write fixtures.
    if ! awk -v marker="$pass_marker" '
        {
            gsub(/\033\[[0-9;]*m/, "")
            sub(/\r$/, "")
            if ($0 ~ /^[[:space:]]*((SCRIPT |USER |FATAL )?ERROR|Parse Error|Compile Error):/) {
                errors++
                if (errors <= 10) print NR ": " $0
            }
            if (marker != "" && index($0, marker) == 1) passed = 1
        }
        END {
            if (marker != "" && !passed) print "Missing suite result: " marker
            exit (errors || (marker != "" && !passed)) ? 1 : 0
        }
    ' "$log" >&2; then
        echo "$name failed · $log" >&2
        return 1
    fi
    echo "Passed $name"
}

run_stage import "" --editor --import
result=0
run_stage task_link "PASS: task packages," --script res://tests/task_link_test.gd || result=1
run_stage village_hub "PASS: book, full-screen panorama" --script res://tests/village_hub_test.gd || result=1
run_stage book_progress "PASS: cover progression," --script res://tests/book_progress_test.gd || result=1
run_stage web_field_entry "PASS: Web desk volumes," --script res://tests/web_field_entry_test.gd || result=1
exit "$result"
