#!/usr/bin/env bash
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
PRESET="${1:-zenitsu}"
./tools/demo-typing.sh "$PRESET"
printf '\n\033[1;33m  ⚡ Ghostty PixelFX đang chạy trực tiếp bằng Metal GPU (%s)!\033[0m\n' "$PRESET"
printf '  • Không gõ >2.2s: Zenitsu ngủ yên.\n'
printf '  • Gõ phím: Zenitsu vào thế tụ Hơi Thở Sấm Sét!\n'
printf '  • Bấm Enter / Ctrl+A / Ctrl+E: Phích Lịch Nhất Thiểm + Tia sét vàng!\n\n'
printf '  Đổi preset nhanh (sau đó bấm \033[1mCmd + Shift + ,\033[0m để reload):\n'
printf '    \033[1;33m./bin/pixelfx-term use zenitsu\033[0m       # Mây bão + Gió anime + Zenitsu + Sét vàng\n'
printf '    \033[1;33m./bin/pixelfx-term use zenitsu-calm\033[0m  # Chỉ Zenitsu + Sét vàng (không mưa)\n'
printf '    \033[1;33m./bin/pixelfx-term use storm\033[0m         # Bão + Plasma Ball\n'
printf '    \033[1;33m./bin/pixelfx-term use tesla\033[0m         # Bão + Tesla Coil\n'
printf '    \033[1;33m./bin/pixelfx-term use cozy\033[0m          # Campfire + Lửa\n'
printf '    \033[1;33m./bin/pixelfx-term off\033[0m               # Tắt shader\n\n'
exec "${SHELL:-/bin/zsh}" -i
