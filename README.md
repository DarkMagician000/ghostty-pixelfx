# Ghostty PixelFX

Ultra-lightweight **GPU pixel-art animations & interactive anime character shaders** for the [Ghostty](https://ghostty.org) terminal (macOS Metal), plus a zero-dependency native C11 terminal player that works in **both Ghostty and Kitty**.

Inspired by and compiled from [`patch-gg/pixelfx`](https://github.com/patch-gg/pixelfx).

## Highlights

* **Zero background CPU / Zero runtime JS:** Procedural pixel effects are baked once at build time into zero-array `uvec4` switch GLSL fragment shaders with ~95–97% early-exit bounding boxes.
* **Text-safe compositing:** Uses Ghostty 1.4+'s `iBackgroundColor` uniform so rain, clouds, lightning, sprites, and anime slashes stay behind text and keep your code 100% readable.
* **Interactive Zenitsu Agatsuma (Thunder Breathing):**
  * Always ready in a crouched **Thunder Breathing** stance with a **long glowing Nichirin katana** crackling with gold-cyan lightning.
  * Press **`Enter`** to unleash **First Form: Thunderclap and Flash** (supersonic horizontal dash, 3 golden afterimages, razor-sharp golden slash beam, and twisting lightning arcs).
  * Optional `--all-forms` mode cycles through all 5 Thunder Breathing forms (*Thunderclap & Flash*, *Eightfold*, *Rice Spirit*, *Rumble & Flash*, *Flaming Thunder God*).
* **Cinematic Pixel Storm + Gentle Anime Breeze:** Churning Bayer-dithered storm clouds with internal sheet lightning, forked sky-to-floor lightning bolts, flash-lit 3-layer parallax rain, puddle splashes, and an occasional delicate anime spiral wind ribbon.
* **35 KB Native C11 CLI & Player (`pixelfx-term`):** Manages Ghostty shader presets in 1 command and plays compact `.pfx` animations directly in **Ghostty & Kitty** (Unicode TrueColor half-blocks + Kitty Graphics Protocol).

## Quick Start (macOS / Ghostty 1.4+)

```bash
git clone https://github.com/DarkMagician000/ghostty-pixelfx.git
cd ghostty-pixelfx
make

# Activate the Zenitsu + Storm + Golden Lightning preset (default)
./bin/pixelfx-term use zenitsu
```

Then press **`Cmd + Shift + ,`** inside Ghostty (or open a new Ghostty window) to hot-reload immediately!

## Presets & Commands

```bash
# List all combo presets, individual stackable shaders, and playable .pfx assets
./bin/pixelfx-term list

# Switch presets (then press Cmd + Shift + , in Ghostty)
./bin/pixelfx-term use zenitsu       # Storm + Anime Breeze + Zenitsu (Long Katana + 1st Form) + Golden Bolt
./bin/pixelfx-term use zenitsu-calm  # Zenitsu + Golden Bolt only (no rain)
./bin/pixelfx-term use storm         # Storm Clouds + Forked Lightning + Anime Breeze + Plasma Ball
./bin/pixelfx-term use tesla         # Storm + Copper Tesla Coil + Electric Cursor
./bin/pixelfx-term use cozy          # Campfire + Fire Ember Cursor
./bin/pixelfx-term use arcane        # Arcane Portal + Arcane Starburst Cursor
./bin/pixelfx-term use cyber         # Energy Core + Cyber Neon Glitch Cursor
./bin/pixelfx-term use ghost         # Pixel Ghost + Drifting Fireflies + Arcane Cursor
./bin/pixelfx-term use frost         # Ice Crystal + Electric Cursor
./bin/pixelfx-term use candle        # Cozy Candle + Fireflies + Fire Cursor
./bin/pixelfx-term use minimal       # Fire Ember Cursor only

# Stack any individual shaders manually
./bin/pixelfx-term use ambient-storm slime cursor-cyber

# Check active shaders or disable cleanly
./bin/pixelfx-term status
./bin/pixelfx-term off

# Play baked .pfx pixel animations natively in Ghostty or Kitty
./bin/pixelfx-term play campfire
./bin/pixelfx-term play ghost --kitty --scale 4
```

### Bake Any of the 244 `patch-gg/pixelfx` Effects

```bash
make setup   # Shallow-clones patch-gg/pixelfx into vendor/pixelfx
./bin/pixelfx-term bake --list
./bin/pixelfx-term bake critters/butterfly --out-name butterfly --palette cyber --scale 3
./bin/pixelfx-term bake fire/torch --out-name torch --pos bl --scale 3
```

### Enable All 5 Zenitsu Thunder Breathing Forms

```bash
# Requires vendor/zenitsu/spritesheet.webp (see Credits below)
make zenitsu-all   # Cycles all 5 forms on Enter/jump
make zenitsu       # Locks back to First Form: Thunderclap & Flash only
```

## Demo Videos

Pre-rendered 60 FPS HD demos executing the unmodified `.glsl` shaders directly on Apple Silicon GPU:

* [`demo/zenitsu-demo.mp4`](demo/zenitsu-demo.mp4) — Zenitsu Long Nichirin Katana + 5 Thunder Breathing Forms + Storm & Anime Breeze
* [`demo/storm-demo.mp4`](demo/storm-demo.mp4) — Cinematic Storm (`storm` & `tesla`) + Forked Lightning + Gentle Anime Wind
* [`demo/ghostty-pixelfx-demo.mp4`](demo/ghostty-pixelfx-demo.mp4) — Multi-preset showcase (`cozy`, `storm`, `arcane`, `cyber`, `ghost`)

## Repository Layout

* `shaders/` — 24 ready-to-use Ghostty GLSL fragment shaders (calibrated for macOS Metal Y-down)
* `assets/` — Compact `.pfx` binary sprite animations (4.8–27 KB) for the native terminal player
* `src/pixelfx_term.c` — Zero-dependency C11 CLI shader switcher & Ghostty/Kitty animation player
* `tools/bake-shader.mjs` — Compiles any `patch-gg/pixelfx` effect into a zero-array `uvec4` Ghostty shader + `.pfx`
* `tools/bake-character.mjs` — Compiles multi-state character sprite sheets into interactive GPU shaders
* `tools/render-demo.m` — Offscreen OpenGL + CoreText 60 FPS HD demo video renderer
* `demo/` — Rendered 60 FPS HD demo videos

## Credits & Licensing

* Original code, GLSL shaders, and tooling in this repository are released under the **MIT License** (see [`LICENSE`](LICENSE)).
* Baked VFX shaders & `.pfx` assets derive from [`patch-gg/pixelfx`](https://github.com/patch-gg/pixelfx) (MIT License).
* The Zenitsu Agatsuma pixel sprite frames baked into `shaders/zenitsu.glsl` and `assets/zenitsu.pfx` originate from the community pet asset `zenitsu-agatsuma--wangfan002` in [`legeling/awesome-codex-pet`](https://github.com/legeling/awesome-codex-pet) by `wangfan002` — **personal, non-commercial fan use only**. *Demon Slayer: Kimetsu no Yaiba* and its characters belong to their respective copyright holders.
