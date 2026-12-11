# Ghostty PixelFX ⚡

Bộ **shader pixel art chạy trực tiếp trên GPU** và **nhân vật anime tương tác (Zenitsu — Hơi Thở Của Sấm Sét)** cho terminal [Ghostty](https://ghostty.org) (macOS Metal), kèm trình quản lý & phát animation native bằng C11 chạy mượt trên **cả Ghostty lẫn Kitty**.

Lấy cảm hứng và biên dịch hiệu ứng từ [`patch-gg/pixelfx`](https://github.com/patch-gg/pixelfx).

---

## Tính năng nổi bật

* **Siêu nhẹ, 0% CPU nền, không chạy JS lúc dùng:** Các hiệu ứng pixel art chỉ chạy 1 lần lúc build để nén thành shader GLSL dùng `uvec4` switch (không mảng hằng lớn, tương thích tuyệt đối Apple Silicon Metal) kèm early-exit ~95–97% màn hình.
* **Tự động né chữ (`iBackgroundColor`):** Mưa, mây bão, sét, gió anime và nhân vật đều tự giảm độ đục khi gặp vùng chữ, giúp code luôn sắc nét 100%.
* **Zenitsu Agatsuma tương tác trực tiếp với terminal:**
  * Mở Ghostty lên là vào ngay **thế tụ Hơi Thở Sấm Sét** với **thanh Nhật Luân Kiếm dài** phát tia sét vàng-xanh.
  * Bấm **`Enter`** để tung **Thức Thứ Nhất — Phích Lịch Nhất Thiểm** (lướt ngang tốc độ sấm sét, 3 dư ảnh vàng, đường kiếm khí dài và tia sét quấn quanh).
  * Có tùy chọn bật xoay vòng đủ **5 chiêu thức Hơi Thở Sấm Sét** (*Phích Lịch Nhất Thiểm*, *Bát Liên*, *Đạo Hồn*, *Điện Oanh Lôi Oanh*, *Hỏa Lôi Thần*).
* **Bão pixel điện ảnh + Gió anime thoảng nhẹ:** Tầng mây Bayer-dithered có chớp ngầm trong mây, sét phân nhánh giáng từ mây xuống sàn, mưa 3 lớp lóe sáng theo chớp, vũng nước bắn sóng ở mép đáy và dải gió xoáy anime thỉnh thoảng lướt qua.
* **CLI native C11 chỉ ~35 KB (`bin/pixelfx-term`):** Khởi chạy <2ms, chuyển preset Ghostty bằng 1 lệnh và phát file `.pfx` trực tiếp trên **cả Ghostty & Kitty**.

---

## Video Demo (60 FPS HD)

Các video được render trực tiếp từ chính các file `.glsl` trong repo này trên GPU Apple Silicon:

* [`demo/zenitsu-demo.mp4`](demo/zenitsu-demo.mp4) — Zenitsu kiếm dài + 5 chiêu Hơi Thở Sấm Sét + bão đêm & gió anime
* [`demo/storm-demo.mp4`](demo/storm-demo.mp4) — Preset `storm` (Plasma Ball) & `tesla` (Tesla Coil) + sét giáng & gió anime
* [`demo/ghostty-pixelfx-demo.mp4`](demo/ghostty-pixelfx-demo.mp4) — Tổng hợp 5 preset (`cozy`, `storm`, `arcane`, `cyber`, `ghost`)

---

## 1. Yêu cầu hệ thống

* **Bắt buộc để dùng ngay các shader có sẵn:**
  * **macOS** + **Ghostty 1.4.0+** (Metal renderer).
  * Trình biên dịch C (`clang`/`cc` và `make` — có sẵn khi cài `xcode-select --install`).
* **Tùy chọn** *(chỉ cần nếu bạn muốn tự bake thêm shader mới từ 244 hiệu ứng hoặc chỉnh lại sprite)*:
  * **Node.js ≥ 18** (`tools/bake-shader.mjs`, `tools/bake-character.mjs`).
  * **`ffmpeg` & `ffprobe`** (chỉ cần khi bake lại sprite nhân vật từ ảnh PNG/WebP).

---

## 2. Cài đặt & Chạy nhanh (30 giây)

```bash
# Bước 1: Clone repo
git clone https://github.com/DarkMagician000/ghostty-pixelfx.git
cd ghostty-pixelfx

# Bước 2: Biên dịch CLI native (~35 KB)
make

# Bước 3: Kích hoạt preset Zenitsu làm mặc định cho Ghostty
./bin/pixelfx-term use zenitsu
```

Sau bước 3:
* Nếu **Ghostty đang mở**, bấm **`Cmd + Shift + ,`** để reload ngay lập tức.
* Từ giờ trở đi, **mỗi khi mở Ghostty bình thường** (từ Dock / Spotlight / Applications), terminal sẽ tự động nạp sẵn preset bạn đã chọn.

> **Mẹo dùng ở mọi thư mục:** Bạn có thể tạo symlink vào PATH để gõ `pixelfx-term` ở bất cứ đâu:
> ```bash
> sudo ln -sf "$(pwd)/bin/pixelfx-term" /usr/local/bin/pixelfx-term
> ```

---

## 3. Hướng dẫn sử dụng hằng ngày

### 3.1. Xem danh sách preset, shader lẻ và asset

```bash
./bin/pixelfx-term list
```

### 3.2. Đổi preset nhanh (Combo có sẵn)

Chạy lệnh rồi bấm **`Cmd + Shift + ,`** trong Ghostty để thấy hiệu ứng đổi tức thì:

| Lệnh | Hiệu ứng |
| :--- | :--- |
| `./bin/pixelfx-term use zenitsu` | **Mặc định đề xuất:** Mây bão + Gió anime + Zenitsu (kiếm dài & Thức Thứ Nhất khi bấm Enter) + Sét con trỏ vàng |
| `./bin/pixelfx-term use zenitsu-calm` | Chỉ Zenitsu + Sét con trỏ vàng (không mưa bão) |
| `./bin/pixelfx-term use storm` | Mây bão + Sét giáng phân nhánh + Gió anime + Plasma Ball + Sét con trỏ xanh |
| `./bin/pixelfx-term use tesla` | Mây bão + Sét giáng + Gió anime + Cuộn Tesla + Sét con trỏ xanh |
| `./bin/pixelfx-term use cozy` | Lửa trại Campfire góc dưới-phải + Dải lửa & tàn tro con trỏ |
| `./bin/pixelfx-term use arcane` | Cổng phép xoáy tím + Vòng kim cương & đốm sáng con trỏ |
| `./bin/pixelfx-term use cyber` | Lõi năng lượng neon + Dư ảnh scanline cyan/magenta |
| `./bin/pixelfx-term use ghost` | Bé ma pixel + Đom đóm nền + Tia phép con trỏ |
| `./bin/pixelfx-term use frost` | Tinh thể băng xoay + Tia sét điện con trỏ |
| `./bin/pixelfx-term use void` | Hố đen xoay + Tia phép con trỏ |
| `./bin/pixelfx-term use candle` | Nến ấm + Đom đóm nền + Tàn lửa con trỏ |
| `./bin/pixelfx-term use slime` | Slime nhảy + Glitch cyber con trỏ |
| `./bin/pixelfx-term use rain` | Mưa đêm nhẹ + Tia sét con trỏ (không có nhân vật/vật thể góc) |
| `./bin/pixelfx-term use minimal` | Siêu tối giản: chỉ tia lửa theo con trỏ |

### 3.3. Tự ghép (stack) nhiều shader lẻ theo ý thích

Ghostty hỗ trợ chạy nối tiếp nhiều shader theo đúng thứ tự bạn truyền vào (nên đặt shader nền trước, nhân vật/vật thể ở giữa, con trỏ sau cùng):

```bash
./bin/pixelfx-term use ambient-fireflies spirit-flame cursor-arcane
./bin/pixelfx-term use ambient-rain slime cursor-cyber
./bin/pixelfx-term use ambient-storm black-hole cursor-lightning
```

### 3.4. Chế độ animation, kiểm tra trạng thái & tắt shader

```bash
# Kiểm tra shader đang bật trong file config của Ghostty
./bin/pixelfx-term status

# Chỉnh chế độ vòng lặp animation (mặc định: true = chỉ chạy khi cửa sổ đang focus)
./bin/pixelfx-term use zenitsu --anim true     # Tối ưu pin & GPU (khuyên dùng)
./bin/pixelfx-term use zenitsu --anim always   # Chạy liên tục cả khi không focus cửa sổ
./bin/pixelfx-term use zenitsu --anim false    # Chỉ vẽ lại khi có chữ mới

# Chỉ định file config Ghostty thủ công (nếu bạn lưu config ở đường dẫn riêng)
./bin/pixelfx-term --config ~/.config/ghostty/config use zenitsu

# Tắt sạch toàn bộ shader (giữ nguyên 100% các cấu hình Ghostty khác của bạn)
./bin/pixelfx-term off
```

> `pixelfx-term` chỉ ghi trong khối đánh dấu `# >>> pixelfx-ghostty >>> ... # <<< pixelfx-ghostty <<<`, **không bao giờ ghi đè** font, theme hay phím tắt sẵn có của bạn.

---

## 4. Tương tác với Zenitsu & Tùy chỉnh chiêu thức

Khi dùng preset `zenitsu` hoặc `zenitsu-calm`:
* **Trạng thái mặc định & đang gõ phím:** Zenitsu luôn ở thế tụ Hơi Thở Sấm Sét với **thanh Nhật Luân Kiếm dài** phát tia điện vàng-xanh.
* **Khi bấm `Enter`** *(xuống dòng mới hoặc cuộn dòng cuối về đầu prompt)*: Zenitsu lập tức tung **Thức Thứ Nhất — Phích Lịch Nhất Thiểm** (lướt ngang + 3 dư ảnh vàng + luồng kiếm khí dài quấn sét).

### Bật xoay vòng cả 5 chiêu thức Hơi Thở Sấm Sét

Nếu muốn mỗi lần bấm `Enter` xoay vòng lần lượt cả 5 chiêu (*Phích Lịch Nhất Thiểm*, *Bát Liên*, *Đạo Hồn*, *Điện Oanh Lôi Oanh*, *Hỏa Lôi Thần*):

```bash
# 1. Tải sprite gốc Zenitsu (chỉ cần 1 lần, dùng cá nhân phi thương mại)
mkdir -p vendor/zenitsu
curl -sL https://raw.githubusercontent.com/legeling/awesome-codex-pet/main/pets/zenitsu-agatsuma--wangfan002/spritesheet.webp \
  -o vendor/zenitsu/spritesheet.webp

# 2. Bake bản đủ 5 chiêu thức (cần Node.js + ffmpeg)
make zenitsu-all

# Hoặc quay lại bản mặc định chỉ dùng Thức Thứ Nhất:
make zenitsu
```

Sau đó bấm **`Cmd + Shift + ,`** trong Ghostty để áp dụng.

---

## 5. Phát Pixel Art trực tiếp trong Ghostty & Kitty (`play`)

Binary `bin/pixelfx-term` đọc trực tiếp file nhị phân `.pfx` (5–27 KB) không cần Node/Python, chạy được trên **cả Ghostty lẫn Kitty**:

```bash
# Chế độ Unicode Half-Block TrueColor (chạy trên mọi terminal hỗ trợ 24-bit color)
./bin/pixelfx-term play campfire
./bin/pixelfx-term play zenitsu --fps 10

# Chế độ Kitty Graphics Protocol siêu nét 1:1 (hỗ trợ cả Ghostty & Kitty)
./bin/pixelfx-term play zenitsu --kitty --scale 4
./bin/pixelfx-term play ghost --kitty --scale 4 --loops 3
```

Nhấn **`Ctrl + C`** để dừng (con trỏ và màu terminal tự khôi phục sạch sẽ).

---

## 6. Tự biên dịch thêm từ 244 hiệu ứng `patch-gg/pixelfx` (`bake`)

Bạn có thể biến **bất kỳ hiệu ứng nào trong 244 hiệu ứng** của `patch-gg/pixelfx` thành shader GPU `.glsl` + file `.pfx` mới:

```bash
# Bước 1: Clone thư viện patch-gg/pixelfx vào vendor/pixelfx (1 lần duy nhất)
make setup

# Bước 2: Xem danh sách 244 hiệu ứng và 27 bảng màu có sẵn
./bin/pixelfx-term bake --list
./bin/pixelfx-term bake --palettes

# Bước 3: Bake hiệu ứng mới theo ý muốn
./bin/pixelfx-term bake critters/butterfly --out-name butterfly --palette cyber --scale 3
./bin/pixelfx-term bake fire/torch --out-name torch --pos bl --scale 3
./bin/pixelfx-term bake melee/sword-slash --out-name cursor-slash --mode cursor --scale 2

# Bước 4: Kích hoạt ngay shader vừa bake
./bin/pixelfx-term use ambient-fireflies butterfly cursor-cyber
```

### Các tùy chọn hay dùng của `bake`:
* `--out-name <tên>`: tên file output trong `shaders/<tên>.glsl` và `assets/<tên>.pfx`
* `--mode <corner|cursor|center>`: đặt ở góc màn hình, bung tại con trỏ khi gõ, hoặc giữa màn hình
* `--pos <br|bl|tr|tl>`: chọn góc (`br` dưới-phải, `bl` dưới-trái, `tr` trên-phải, `tl` trên-trái)
* `--scale <N>`: độ phóng đại pixel (mặc định `3`, màn Retina có thể tăng `4` cho to hơn)
* `--palette <tên>`: đổi bảng màu (`fire`, `ice`, `electric`, `volt`, `arcane`, `cyber`, `neon`, `matrix`, `shadow`, `holy`...)
* `--glow <0..1>` / `--alpha <0..1>`: chỉnh độ sáng hào quang và độ mờ
* `--margin-x <px>` / `--margin-y <px>`: chỉnh khoảng cách so với mép cửa sổ

---

## 7. Xử lý sự cố thường gặp (Troubleshooting)

* **Chạy `use` xong nhưng cửa sổ Ghostty cũ chưa thay đổi:**
  Bấm **`Cmd + Shift + ,`** trong cửa sổ Ghostty đó để hot-reload, hoặc mở cửa sổ Ghostty mới.
* **Ghostty trên macOS đọc file config nào?**
  Ghostty 1.3+/1.4+ trên macOS ưu tiên `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty` (và cũng hỗ trợ `~/.config/ghostty/config`). `pixelfx-term` tự động dò đúng file có ưu tiên cao nhất; bạn có thể kiểm tra bằng `./bin/pixelfx-term status` hoặc `ghostty +show-config --changes-only`.
* **Kiểm tra xem shader đã nạp sạch lỗi trên Apple Metal chưa:**
  ```bash
  log show --predicate 'subsystem == "com.mitchellh.ghostty"' --info --last 1m --style compact | grep -i shader
  ```
  Nếu thấy các dòng `shadertoy: loaded custom shader path=...` không kèm lỗi là shader đã chạy thành công trên Metal GPU.
* **Muốn gỡ bỏ hoàn toàn hiệu ứng:**
  ```bash
  ./bin/pixelfx-term off
  ```
  Sau đó bấm **`Cmd + Shift + ,`** trong Ghostty.

---

## Cấu trúc thư mục

```text
ghostty-pixelfx/
├── shaders/          # 24 GPU GLSL fragment shaders (đã chuẩn hóa trục Y-down cho macOS Metal)
├── assets/           # 17 file pixel art nhị phân .pfx (4.8–27 KB) cho trình phát native
├── src/
│   └── pixelfx_term.c  # Mã nguồn C11 của CLI switcher & Ghostty/Kitty animation player
├── tools/
│   ├── bake-shader.mjs     # Trình biên dịch patch-gg/pixelfx -> GLSL + .pfx
│   ├── bake-character.mjs  # Trình biên dịch sprite nhân vật -> shader GPU tương tác
│   ├── bake-pack.mjs       # Script bake lại toàn bộ pack shader mặc định
│   ├── render-demo.m       # Trình render video demo 60 FPS HD bằng OpenGL + CoreText
│   └── live-showcase.sh    # Script mở cửa sổ Ghostty chạy demo tương tác
├── demo/             # Các video demo 60 FPS HD
├── Makefile
├── LICENSE
└── README.md
```

---

## Nguồn tham khảo & Bản quyền (Credits & License)

* Mã nguồn, shader GLSL tự viết và công cụ trong repo này phát hành theo giấy phép **MIT** (xem [`LICENSE`](LICENSE)).
* Các shader hiệu ứng VFX và file `.pfx` được biên dịch từ [`patch-gg/pixelfx`](https://github.com/patch-gg/pixelfx) (MIT License).
* Sprite nhân vật Zenitsu Agatsuma trong `shaders/zenitsu.glsl` và `assets/zenitsu.pfx` bắt nguồn từ asset cộng đồng `zenitsu-agatsuma--wangfan002` thuộc [`legeling/awesome-codex-pet`](https://github.com/legeling/awesome-codex-pet) (tác giả `wangfan002`) — **chỉ dành cho mục đích sử dụng cá nhân, phi thương mại**. Nhân vật thuộc bản quyền của tác giả *Demon Slayer: Kimetsu no Yaiba* (Koyoharu Gotouge / Shueisha / ufotable).
