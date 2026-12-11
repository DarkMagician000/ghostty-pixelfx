# Ghostty PixelFX ⚡

Ultra-lightweight **GPU pixel-art animations & interactive anime character shaders** (featuring **Zenitsu Agatsuma — Thunder Breathing**) for the [Ghostty](https://ghostty.org) terminal on macOS Metal, bundled with a zero-dependency C11 CLI switcher and native animation player that works in **both Ghostty and Kitty**.

Inspired by and compiled from [`patch-gg/pixelfx`](https://github.com/patch-gg/pixelfx).

---

## Highlights

* **Zero background CPU / Zero runtime JS:** Procedural pixel effects are baked once at build time into zero-array `uvec4` switch GLSL fragment shaders (100% Apple Silicon Metal safe) with ~95–97% early-exit bounding boxes.
* **Text-safe compositing (`iBackgroundColor`):** Rain, storm clouds, lightning, anime wind, and corner sprites automatically yield to foreground text so your code always stays razor-sharp.
* **Interactive Zenitsu Agatsuma (Thunder Breathing):**
  * Launches straight into a crouched **Thunder Breathing** ready stance wielding a **long glowing Nichirin katana** crackling with gold-cyan lightning.
  * Press **`Enter`** to unleash **First Form: Thunderclap and Flash** (supersonic horizontal dash, 3 golden afterimages, razor-sharp golden slash beam, and twisting lightning arcs).
  * Optional `--all-forms` build cycles across all **5 Thunder Breathing forms** (*Thunderclap & Flash*, *Eightfold*, *Rice Spirit*, *Rumble & Flash*, *Flaming Thunder God*).
* **Cinematic Pixel Storm + Gentle Anime Breeze:** Churning Bayer-dithered storm clouds with internal sheet lightning, forked sky-to-floor lightning bolts, flash-lit 3-layer parallax rain, puddle ripples & crown splashes, and an occasional sweeping anime spiral wind ribbon.
* **~35 KB Native C11 CLI & Player (`bin/pixelfx-term`):** Sub-2ms startup, one-command Ghostty preset switching, and direct `.pfx` animation playback in **both Ghostty and Kitty**.

---

## Demo Videos (60 FPS HD)

Pre-rendered 60 FPS HD demos executing the exact unmodified `.glsl` shaders from this repository on Apple Silicon GPU:

* [`demo/zenitsu-demo.mp4`](demo/zenitsu-demo.mp4) — Zenitsu Long Nichirin Katana + 5 Thunder Breathing Forms + Storm & Anime Breeze
* [`demo/storm-demo.mp4`](demo/storm-demo.mp4) — `storm` (Plasma Ball) & `tesla` (Tesla Coil) + Forked Lightning & Gentle Anime Wind
* [`demo/ghostty-pixelfx-demo.mp4`](demo/ghostty-pixelfx-demo.mp4) — Multi-preset showcase (`cozy`, `storm`, `arcane`, `cyber`, `ghost`)

---

## 1. Prerequisites

* **Required to use the pre-built shaders:**
  * **macOS** + **Ghostty 1.4.0+** (Metal renderer).
  * C compiler & `make` (`xcode-select --install`).
* **Optional** *(only needed if you want to bake additional effects from the 244 `patch-gg/pixelfx` library or rebuild character sprites)*:
  * **Node.js ≥ 18** (`tools/bake-shader.mjs`, `tools/bake-character.mjs`).
  * **`ffmpeg` & `ffprobe`** (only required when baking character sprite sheets from PNG/WebP).

---

## 2. Quick Start (30 Seconds)

```bash
# 1. Clone the repository
git clone https://github.com/DarkMagician000/ghostty-pixelfx.git
cd ghostty-pixelfx

# 2. Build the native C11 CLI (~35 KB)
make

# 3. Activate the default Zenitsu preset for Ghostty
./bin/pixelfx-term use zenitsu
```

After step 3:
* If **Ghostty is already open**, press **`Cmd + Shift + ,`** to hot-reload immediately.
* From now on, **every normal Ghostty launch** (from Dock, Spotlight, or Applications) automatically loads your active preset.

> **Optional global command:** Symlink the binary into your `PATH` so you can run `pixelfx-term` from any directory:
> ```bash
> sudo ln -sf "$(pwd)/bin/pixelfx-term" /usr/local/bin/pixelfx-term
> ```

---

## 3. Everyday Usage

### 3.1. List all presets, stackable shaders, and playable assets

```bash
./bin/pixelfx-term list
```

### 3.2. Switch presets in one command

Run any command below, then press **`Cmd + Shift + ,`** inside Ghostty to hot-reload:

| Command | Effect |
| :--- | :--- |
| `./bin/pixelfx-term use zenitsu` | **Recommended default:** Storm Clouds + Gentle Anime Breeze + Zenitsu (Long Katana & First Form on Enter) + Golden Bolt Cursor |
| `./bin/pixelfx-term use zenitsu-calm` | Zenitsu + Golden Bolt Cursor only (no storm/rain) |
| `./bin/pixelfx-term use storm` | Storm Clouds + Forked Lightning + Anime Breeze + Plasma Ball + Electric Cursor |
| `./bin/pixelfx-term use tesla` | Storm Clouds + Forked Lightning + Anime Breeze + Copper Tesla Coil + Electric Cursor |
| `./bin/pixelfx-term use cozy` | Crackling Campfire + Fire Ember Cursor |
| `./bin/pixelfx-term use arcane` | Swirling Arcane Portal + Arcane Starburst Cursor |
| `./bin/pixelfx-term use cyber` | Neon Energy Core + Cyan/Magenta Scanline Glitch Cursor |
| `./bin/pixelfx-term use ghost` | Pixel Ghost Buddy + Drifting Fireflies + Arcane Cursor |
| `./bin/pixelfx-term use frost` | Spinning Ice Crystal + Electric Cursor |
| `./bin/pixelfx-term use void` | Spinning Black Hole + Arcane Cursor |
| `./bin/pixelfx-term use candle` | Cozy Wax Candle + Drifting Fireflies + Fire Ember Cursor |
| `./bin/pixelfx-term use slime` | Hopping Slime Buddy + Cyber Glitch Cursor |
| `./bin/pixelfx-term use rain` | Subtle Night Rain + Electric Cursor (no corner sprite) |
| `./bin/pixelfx-term use minimal` | Minimalist Fire Ember Cursor only |

### 3.3. Stack individual shaders freely

Ghostty executes stacked shaders in order (recommended order: ambient background → corner sprite/character → cursor VFX):

```bash
./bin/pixelfx-term use ambient-fireflies spirit-flame cursor-arcane
./bin/pixelfx-term use ambient-rain slime cursor-cyber
./bin/pixelfx-term use ambient-storm black-hole cursor-lightning
```

### 3.4. Animation loop mode, status check, and clean disable

```bash
# Show currently active Ghostty shaders
./bin/pixelfx-term status

# Configure Ghostty's custom-shader-animation setting
./bin/pixelfx-term use zenitsu --anim true     # Animate only while focused (recommended, battery-friendly)
./bin/pixelfx-term use zenitsu --anim always   # Keep animating even when unfocused
./bin/pixelfx-term use zenitsu --anim false    # Re-render only when terminal content updates

# Target a custom Ghostty config file path
./bin/pixelfx-term --config ~/.config/ghostty/config use zenitsu

# Cleanly disable all Ghostty PixelFX shaders without touching your other settings
./bin/pixelfx-term off
```

> `pixelfx-term` only writes inside a dedicated `# >>> pixelfx-ghostty >>> ... # <<< pixelfx-ghostty <<<` block, leaving all of your existing Ghostty fonts, themes, and keybinds untouched.

---

## 4. Interacting with Zenitsu & Customizing Forms

With `zenitsu` or `zenitsu-calm` active:
* **Ready / Typing state:** Zenitsu holds his crouched **Thunder Breathing** battle stance with a **long glowing Nichirin katana** crackling with gold-cyan sparks.
* **Pressing `Enter`** *(new line or scrolling back to prompt at the bottom row)*: Zenitsu unleashes **First Form: Thunderclap and Flash** — dashing horizontally across the lower terminal with 3 golden afterimages, a long razor-sharp golden slash beam, and twisting lightning arcs.

### Optional: Cycle through all 5 Thunder Breathing forms

To cycle through all 5 forms (*Thunderclap & Flash*, *Eightfold*, *Rice Spirit*, *Rumble & Flash*, *Flaming Thunder God*) on every `Enter`:

```bash
# 1. Fetch the source Zenitsu sprite sheet (one-time, personal non-commercial use)
mkdir -p vendor/zenitsu
curl -sL https://raw.githubusercontent.com/legeling/awesome-codex-pet/main/pets/zenitsu-agatsuma--wangfan002/spritesheet.webp \
  -o vendor/zenitsu/spritesheet.webp

# 2. Bake the 5-form variant (requires Node.js + ffmpeg)
make zenitsu-all

# Or switch back to First Form only:
make zenitsu
```

Then press **`Cmd + Shift + ,`** in Ghostty to reload.

---

## 5. Native Terminal Pixel-Art Player (Ghostty & Kitty)

`bin/pixelfx-term play` reads compact `.pfx` binary assets (4.8–27 KB) directly in C with zero Node/Python runtime and works in **both Ghostty and Kitty**:

```bash
# Unicode Half-Block 24-bit TrueColor mode (works in any TrueColor terminal)
./bin/pixelfx-term play campfire
./bin/pixelfx-term play zenitsu --fps 10

# Native Kitty Graphics Protocol mode (crisp 1:1 pixels in both Ghostty and Kitty)
./bin/pixelfx-term play zenitsu --kitty --scale 4
./bin/pixelfx-term play ghost --kitty --scale 4 --loops 3
```

Press **`Ctrl + C`** to exit cleanly (cursor visibility and colors are restored automatically).

---

## 6. Bake Any of the 244 `patch-gg/pixelfx` Effects

Compile any effect from [`patch-gg/pixelfx`](https://github.com/patch-gg/pixelfx) into a new Ghostty GPU shader (`.glsl`) and native player asset (`.pfx`):

```bash
# 1. Shallow-clone patch-gg/pixelfx into vendor/pixelfx (one-time)
make setup

# 2. Browse all 244 effects and 27 built-in palettes
./bin/pixelfx-term bake --list
./bin/pixelfx-term bake --palettes

# 3. Bake a custom shader
./bin/pixelfx-term bake critters/butterfly --out-name butterfly --palette cyber --scale 3
./bin/pixelfx-term bake fire/torch --out-name torch --pos bl --scale 3
./bin/pixelfx-term bake melee/sword-slash --out-name cursor-slash --mode cursor --scale 2

# 4. Activate it immediately
./bin/pixelfx-term use ambient-fireflies butterfly cursor-cyber
```

### Common `bake` flags
* `--out-name <name>`: output slug (`shaders/<name>.glsl` and `assets/<name>.pfx`)
* `--mode <corner|cursor|center>`: place in a corner, trigger at the cursor on movement, or center on screen
* `--pos <br|bl|tr|tl>`: corner anchor (`br` bottom-right, `bl` bottom-left, `tr` top-right, `tl` top-left)
* `--scale <N>`: pixel scale factor (default `3`; try `4` on large Retina displays)
* `--palette <name>`: recolor with any `pixelfx` ramp (`fire`, `ice`, `electric`, `volt`, `arcane`, `cyber`, `neon`, `matrix`, `shadow`, `holy`, etc.)
* `--glow <0..1>` / `--alpha <0..1>`: tune ambient halo strength and opacity
* `--margin-x <px>` / `--margin-y <px>`: adjust corner offset from window edges

---

## 7. Troubleshooting

* **Ran `use` but an existing Ghostty window didn't update:**
  Press **`Cmd + Shift + ,`** inside that Ghostty window to hot-reload, or open a new Ghostty window.
* **Which Ghostty config file is used on macOS?**
  Ghostty 1.3+/1.4+ on macOS prioritizes `~/Library/Application Support/com.mitchellh.ghostty/config.ghostty` (and also supports `~/.config/ghostty/config`). `pixelfx-term` detects the highest-precedence config automatically; inspect active config anytime via `./bin/pixelfx-term status` or `ghostty +show-config --changes-only`.
* **Verify shaders loaded cleanly on Apple Metal:**
  ```bash
  log show --predicate 'subsystem == "com.mitchellh.ghostty"' --info --last 1m --style compact | grep -i shader
  ```
  You should see `shadertoy: loaded custom shader path=...` with zero compile errors.
* **Completely remove shaders from Ghostty:**
  ```bash
  ./bin/pixelfx-term off
  ```
  Then press **`Cmd + Shift + ,`** in Ghostty.

---

## Repository Layout

```text
ghostty-pixelfx/
├── shaders/          # 24 Ghostty GLSL fragment shaders (calibrated for macOS Metal Y-down)
├── assets/           # 17 compact .pfx binary sprite animations (4.8–27 KB) for native playback
├── src/
│   └── pixelfx_term.c  # Zero-dependency C11 CLI switcher & Ghostty/Kitty animation player
├── tools/
│   ├── bake-shader.mjs     # Compiles patch-gg/pixelfx effects -> GLSL + .pfx
│   ├── bake-character.mjs  # Compiles character sprite sheets -> interactive GPU shaders
│   ├── bake-pack.mjs       # Re-bakes the default curated shader pack
│   ├── render-demo.m       # Offscreen OpenGL + CoreText 60 FPS HD demo video renderer
│   └── live-showcase.sh    # Interactive live Ghostty showcase launcher
├── demo/             # Pre-rendered 60 FPS HD demo videos
├── Makefile
├── LICENSE
└── README.md
```

---

## Credits & Licensing

* Original code, custom GLSL shaders, and tooling in this repository are licensed under the **MIT License** (see [`LICENSE`](LICENSE)).
* Baked VFX shaders and `.pfx` assets derive from [`patch-gg/pixelfx`](https://github.com/patch-gg/pixelfx) (MIT License).
* The Zenitsu Agatsuma chibi sprite frames baked into `shaders/zenitsu.glsl` and `assets/zenitsu.pfx` originate from `zenitsu-agatsuma--wangfan002` in [`legeling/awesome-codex-pet`](https://github.com/legeling/awesome-codex-pet) by `wangfan002` — **personal, non-commercial fan use only**. *Demon Slayer: Kimetsu no Yaiba* and its characters belong to their respective copyright holders.
