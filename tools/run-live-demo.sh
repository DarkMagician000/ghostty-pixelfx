#!/usr/bin/env bash
# Launch a live Ghostty showcase window cycling through presets (or a specific preset).
# Usage: ./tools/run-live-demo.sh [cozy|storm|arcane|cyber|ghost|player]

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PRESET="${1:-cozy}"

if [[ "$PRESET" != "player" ]]; then
    "$ROOT/bin/pixelfx-term" use "$PRESET"
fi

open -na /Applications/Ghostty.app --args \
    --window-width=96 \
    --window-height=26 \
    --font-size=15 \
    -e "$ROOT/tools/demo-typing.sh" "$PRESET"
