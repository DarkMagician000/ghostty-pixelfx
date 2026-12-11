#!/usr/bin/env bash
# Interactive-looking typing & cursor movement demo inside Ghostty
# Demonstrates GPU cursor VFX (iCurrentCursor/iPreviousCursor/iTimeCursorChange) + corner pixel art.

set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# Helper: type text character-by-character so Ghostty's cursor shader fires sparks smoothly
type_slow() {
    local text="$1"
    local delay="${2:-0.035}"
    local i
    for ((i = 0; i < ${#text}; i++)); do
        printf '%s' "${text:i:1}"
        sleep "$delay"
    done
}

# Helper: jump cursor around the screen to show dramatic pixel trails / lightning arcs / starbursts
cursor_dance() {
    local title="$1"
    clear
    printf '\033[1;36m  Ghostty PixelFX — Live GPU Pixel-Art Demo\033[0m\n'
    printf '\033[90m  Preset: \033[1;33m%s\033[0m\n\n' "$title"
    printf '  \033[1;32m$\033[0m '
    type_slow "pixelfx-term use $title" 0.045
    printf '\n\n'
    sleep 0.25

    # Simulate typing code & jumping cursor across lines to trigger cursor trails & bursts
    printf '  \033[90m// Real-time Metal GPU shader (0%% CPU background, text-safe):\033[0m\n'
    printf '  '
    type_slow "fn render_pixel_vfx(cursor: Vec2, time: f32) -> Color {" 0.028
    printf '\n    '
    type_slow "let sparks = emit_ember_burst(cursor, PALETTE_FIRE);" 0.028
    printf '\n    '
    type_slow "blend_background_only(sparks, iBackgroundColor)" 0.028
    printf '\n  '
    type_slow "}" 0.04
    printf '\n\n'

    # Dramatic wide multi-line cursor jumps to clearly show forked lightning, shock rings & trails
    local coords=("8 4" "8 78" "11 6" "11 76" "9 38" "13 4" "13 80" "8 12" "14 72" "10 6" "14 4")
    for xy in "${coords[@]}"; do
        local r c
        read -r r c <<< "$xy"
        printf '\033[%d;%dH' "$r" "$c"
        sleep 0.42
    done
    printf '\033[16;1H'
}

MODE="${1:-zenitsu}"
case "$MODE" in
    zenitsu)
        clear
        printf '\033[1;33m  Ghostty PixelFX — Zenitsu: Hơi Thở Của Sấm Sét (5 Chiêu Thức + Kiếm Dài)\033[0m\n'
        printf '\033[90m  [Idle] Ngủ yên -> [Gõ chữ] Tụ điện + Kiếm dài -> [Enter/Nhảy dòng] 5 Chiêu Thức!\033[0m\n\n'
        sleep 1.6
        printf '  \033[1;32m$\033[0m '
        type_slow "./bin/pixelfx-term use zenitsu" 0.04
        printf '\n\n'
        printf '  \033[1;33m1.\033[0m Thức Thứ Nhất: Phích Lịch Nhất Thiểm (Lướt + Dư ảnh + Trảm dài)\n'
        printf '  \033[1;33m2.\033[0m Thức Thứ Nhất · Bát Liên (6 đường sét ziczac đan chéo)\n'
        printf '  \033[1;33m3.\033[0m Thức Thứ Hai: Đạo Hồn (5 lưỡi trảm trăng khuyết khổng lồ)\n'
        printf '  \033[1;33m4.\033[0m Thức Thứ Sáu: Điện Oanh Lôi Oanh (8 tia sét tỏa tròn + vòm xung kích)\n'
        printf '  \033[1;33m5.\033[0m Thức Thứ Bảy: Hỏa Lôi Thần (Rồng Sấm Vàng lao lên trời!)\n\n'
        # Trigger all 5 Thunder Breathing forms one by one (~1.12s apart)
        local zcoords=("6 4" "6 68" "7 4" "7 68" "8 4" "8 68" "9 4" "9 68" "10 4" "10 68")
        for xy in "${zcoords[@]}"; do
            local r c
            read -r r c <<< "$xy"
            printf '\033[%d;%dH' "$r" "$c"
            sleep 1.12
        done
        printf '\033[12;1H'
        sleep 2.5
        ;;
    cozy)
        cursor_dance "cozy  (campfire.glsl + cursor-fire.glsl)"
        sleep 1.4
        ;;
    storm)
        cursor_dance "storm (plasma-ball + ambient-rain + cursor-lightning)"
        sleep 1.4
        ;;
    arcane)
        cursor_dance "arcane (portal.glsl + cursor-arcane.glsl)"
        sleep 1.4
        ;;
    cyber)
        cursor_dance "cyber  (energy-core.glsl + cursor-cyber.glsl)"
        sleep 1.4
        ;;
    player)
        clear
        printf '\033[1;36m  Native arm64 C Player (35 KB) — Works in BOTH Ghostty & Kitty!\033[0m\n'
        printf '  \033[1;32m$\033[0m '
        type_slow "./bin/pixelfx-term play ghost --kitty --scale 4" 0.035
        printf '\n\n'
        ./bin/pixelfx-term play ghost --kitty --scale 4 --loops 2 || ./bin/pixelfx-term play ghost --loops 2
        sleep 0.8
        ;;
esac
