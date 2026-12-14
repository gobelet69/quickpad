#!/bin/bash
set -euo pipefail

suite="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$suite/../.." && pwd)"
mode="${1:-edit}"
revision="${2:-}"
run="$(mktemp -d /tmp/quickpad-refinement.XXXXXX)"
printf 'Evidence directory %s\n' "$run"
mkdir -p "$run/Sources" "$run/profile" "$run/results"
if [[ -n "$revision" ]]; then
    git -C "$repo" archive "$revision" Sources/QuickPad | tar -xf - -C "$run"
else
    cp -R "$repo/Sources/QuickPad" "$run/Sources/"
fi
python3 "$suite/prepare.py" "$run/Sources/QuickPad" "$run/fixtures"
cd "$run"
sources=()
while IFS= read -r -d '' file; do sources+=("$file"); done < <(find "$run/Sources/QuickPad" -name "*.swift" ! -name main.swift -print0)
swiftc -O -g -whole-module-optimization -target arm64-apple-macos13.0 -framework AppKit -framework WebKit \
    "$suite/Metrics.swift" "${sources[@]}" "$suite/main.swift" -o "$run/Probe"
export CFFIXED_USER_HOME="$run/profile" QUICKPAD_PROBE_PROFILE="$run/profile"
if [[ "$mode" == retry ]]; then export QUICKPAD_PROBE_RETRY=1; fi
if [[ "$mode" == interruption ]]; then
    "$run/Probe" "$run/fixtures" "$run/results" "$mode" > "$run/results/child.log" 2>&1 &
    pid=$!
    for _ in {1..100}; do
        [[ ! -f "$run/results/ready" ]] || break
        kill -0 "$pid" 2>/dev/null || break
        sleep 0.1
    done
    if [[ ! -f "$run/results/ready" ]]; then
        kill "$pid" 2>/dev/null || :
        wait "$pid" || :
        cat "$run/results/child.log"
        exit 1
    fi
    kill -KILL "$pid"
    wait "$pid" || :
    "$run/Probe" "$run/fixtures" "$run/results" recover | tee "$run/results/stages.log"
else
    "$run/Probe" "$run/fixtures" "$run/results" "$mode" | tee "$run/results/stages.log"
fi
