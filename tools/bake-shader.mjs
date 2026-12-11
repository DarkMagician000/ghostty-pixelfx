#!/usr/bin/env node
// Compile any patch-gg/pixelfx procedural animation into:
//   1. An ultra-light O(1)-lookup Ghostty GLSL GPU shader (4-bit packed, early-exit, Metal/SPIR-V safe)
//   2. A compact .pfx binary sprite asset for the native C terminal player (Ghostty & Kitty)

import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const THIS_DIR = dirname(fileURLToPath(import.meta.url));
const PROJECT_ROOT = resolve(THIS_DIR, "..");
const PIXELFX_LIB = join(PROJECT_ROOT, "vendor", "pixelfx", "tools", "lib", "fxlib.mjs");
const PIXELFX_COLOR = join(PROJECT_ROOT, "vendor", "pixelfx", "src", "core", "color.js");

const { loadEffect, renderFrames, allIds } = await import(PIXELFX_LIB);
const { PAL } = await import(PIXELFX_COLOR);

function parseArgs(argv) {
  const opts = {
    effect: null,
    outName: null,
    mode: null,       // corner | cursor | center
    pos: "br",        // br | bl | tr | tl
    scale: 3,         // Retina px per sprite pixel (e.g. 3 -> crisp chunky pixel art)
    maxDim: 42,       // Max sprite width/height after tight crop
    fps: 10,          // Crisp retro pixel-art framerate
    maxFrames: 24,    // Keeps GLSL constant array compact for instant Metal compilation
    palette: null,    // Name in PAL or JSON array
    alpha: 0.94,
    glow: 0.22,
    marginX: 36,
    marginY: 32,
    seed: 1,
    noPfx: false,
    outShaderDir: join(PROJECT_ROOT, "shaders"),
    outAssetDir: join(PROJECT_ROOT, "assets"),
  };

  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (!a.startsWith("--") && !opts.effect) {
      opts.effect = a;
    } else if (a === "--out-name") opts.outName = argv[++i];
    else if (a === "--mode") opts.mode = argv[++i];
    else if (a === "--pos") opts.pos = argv[++i];
    else if (a === "--scale") opts.scale = Number(argv[++i]);
    else if (a === "--max-dim") opts.maxDim = Number(argv[++i]);
    else if (a === "--fps") opts.fps = Number(argv[++i]);
    else if (a === "--max-frames") opts.maxFrames = Number(argv[++i]);
    else if (a === "--palette") opts.palette = argv[++i];
    else if (a === "--alpha") opts.alpha = Number(argv[++i]);
    else if (a === "--glow") opts.glow = Number(argv[++i]);
    else if (a === "--margin-x") opts.marginX = Number(argv[++i]);
    else if (a === "--margin-y") opts.marginY = Number(argv[++i]);
    else if (a === "--seed") opts.seed = Number(argv[++i]);
    else if (a === "--no-pfx") opts.noPfx = true;
    else if (a === "--list") {
      console.log(allIds().join("\n"));
      process.exit(0);
    } else if (a === "--palettes") {
      console.log(Object.keys(PAL).join(", "));
      process.exit(0);
    } else if (a === "--help" || a === "-h") {
      console.log(`Usage: node tools/bake-shader.mjs <effect-id> [options]
Options:
  --out-name <name>       Output file basename (default: effect slug)
  --mode <corner|cursor|center>
  --pos <br|bl|tr|tl>     Corner position (default: br)
  --scale <N>             Screen pixels per sprite pixel (default: 3)
  --max-dim <N>           Max cropped sprite dimension (default: 44)
  --fps <N>               Target FPS (default: 10)
  --max-frames <N>        Max baked frames (default: 18)
  --palette <name|json>   Recolor with pixelfx palette (e.g. fire, ice, arcane, cyber, neon)
  --alpha <0..1>          Opacity over background (default: 0.94)
  --glow <0..1>           Subtle ambient halo strength (default: 0.22)
  --margin-x <px>         Horizontal margin in px (default: 36)
  --margin-y <px>         Vertical margin in px (default: 32)
  --seed <N>              Random seed (default: 1)
  --list                  List all 244 pixelfx effects
  --palettes              List all 27 built-in palettes`);
      process.exit(0);
    }
  }
  return opts;
}

// Perceptual squared distance between two [r,g,b] colors
function colorDist2(a, b) {
  const dr = a[0] - b[0];
  const dg = a[1] - b[1];
  const db = a[2] - b[2];
  return dr * dr * 0.299 + dg * dg * 0.587 + db * db * 0.114;
}

// Quantize a list of [r,g,b,count] weighted unique colors into <= maxColors palette entries
function quantizePalette(colorCounts, maxColors = 15) {
  const entries = [];
  for (const [key, count] of colorCounts.entries()) {
    entries.push([key & 255, (key >> 8) & 255, (key >> 16) & 255, count]);
  }
  if (entries.length <= maxColors) {
    // Sort dark to bright for clean readability
    return entries
      .map(([r, g, b]) => [r, g, b])
      .sort((a, b) => (a[0] * 0.3 + a[1] * 0.59 + a[2] * 0.11) - (b[0] * 0.3 + b[1] * 0.59 + b[2] * 0.11));
  }

  // Deterministic seed centers: brightest pixel, darkest pixel, most frequent pixel, then farthest-point sampling
  const lum = (e) => e[0] * 0.299 + e[1] * 0.587 + e[2] * 0.114;
  let brightest = entries[0], darkest = entries[0], dominant = entries[0];
  for (const e of entries) {
    if (lum(e) > lum(brightest)) brightest = e;
    if (lum(e) < lum(darkest)) darkest = e;
    if (e[3] > dominant[3]) dominant = e;
  }

  const centers = [];
  const addCenter = (e) => {
    const c = [e[0], e[1], e[2]];
    if (!centers.some((x) => x[0] === c[0] && x[1] === c[1] && x[2] === c[2])) {
      centers.push(c);
    }
  };
  addCenter(darkest);
  addCenter(brightest);
  addCenter(dominant);

  // Weighted farthest-point initialization so rare bright sparks keep their own palette slot!
  while (centers.length < maxColors) {
    let best = null;
    let bestScore = -1;
    for (const e of entries) {
      let minD = Infinity;
      for (const c of centers) {
        const d = colorDist2(e, c);
        if (d < minD) minD = d;
      }
      const score = minD * Math.pow(e[3], 0.25);
      if (score > bestScore) {
        bestScore = score;
        best = e;
      }
    }
    if (!best || bestScore <= 0) break;
    addCenter(best);
  }

  // 12 iterations of weighted k-means refinement
  const k = centers.length;
  for (let iter = 0; iter < 12; iter++) {
    const sumR = new Float64Array(k);
    const sumG = new Float64Array(k);
    const sumB = new Float64Array(k);
    const sumW = new Float64Array(k);
    for (const e of entries) {
      let bi = 0, bd = Infinity;
      for (let j = 0; j < k; j++) {
        const d = colorDist2(e, centers[j]);
        if (d < bd) { bd = d; bi = j; }
      }
      const w = e[3];
      sumR[bi] += e[0] * w;
      sumG[bi] += e[1] * w;
      sumB[bi] += e[2] * w;
      sumW[bi] += w;
    }
    for (let j = 0; j < k; j++) {
      if (sumW[j] > 0) {
        centers[j][0] = Math.round(sumR[j] / sumW[j]);
        centers[j][1] = Math.round(sumG[j] / sumW[j]);
        centers[j][2] = Math.round(sumB[j] / sumW[j]);
      }
    }
  }

  return centers.sort((a, b) => (a[0] * 0.3 + a[1] * 0.59 + a[2] * 0.11) - (b[0] * 0.3 + b[1] * 0.59 + b[2] * 0.11));
}

function nearestColorIndex(r, g, b, palette) {
  let bestIdx = 1;
  let bestDist = Infinity;
  const rgb = [r, g, b];
  for (let i = 0; i < palette.length; i++) {
    const d = colorDist2(rgb, palette[i]);
    if (d < bestDist) {
      bestDist = d;
      bestIdx = i + 1; // 0 is reserved for transparent
    }
  }
  return bestIdx;
}

function formatFloat(v) {
  const s = Number(v).toFixed(4);
  return s.includes(".") ? s : s + ".0";
}

function generateGlsl(spec) {
  const {
    effectId,
    outName,
    mode,
    pos,
    w,
    h,
    numFrames,
    fps,
    loop,
    scale,
    alpha,
    glow,
    marginX,
    marginY,
    palette,
    indices,
    glowColor,
  } = spec;

  const paletteCases = palette
    .map((rgb, i) => {
      const idx = i + 1;
      const r = formatFloat(rgb[0] / 255);
      const g = formatFloat(rgb[1] / 255);
      const b = formatFloat(rgb[2] / 255);
      return `    if (idx == ${idx}u) return vec3(${r}, ${g}, ${b});`;
    })
    .join("\n");

  // Pack each frame row into 32-pixel uvec4 chunks (4 uints * 8 4-bit pixels = 32 px/chunk).
  // Uses pure per-frame switch functions (ZERO large const arrays) for 100% Apple Metal & OpenGL reliability!
  const chunksX = Math.ceil(w / 32);
  const frameFns = [];
  let nonEmptyChunks = 0;

  for (let fi = 0; fi < numFrames; fi++) {
    const cases = [];
    for (let y = 0; y < h; y++) {
      for (let cx = 0; cx < chunksX; cx++) {
        const w0 = [0, 0, 0, 0];
        for (let k = 0; k < 32; k++) {
          const x = cx * 32 + k;
          if (x >= w) break;
          const cIdx = indices[(fi * h + y) * w + x] & 0x0f;
          if (cIdx !== 0) {
            const wi = k >> 3;
            const sh = (k & 7) << 2;
            w0[wi] = (w0[wi] | (cIdx << sh)) >>> 0;
          }
        }
        if ((w0[0] | w0[1] | w0[2] | w0[3]) !== 0) {
          const cid = y * chunksX + cx;
          const hx = (v) => "0x" + (v >>> 0).toString(16).padStart(8, "0") + "u";
          cases.push(`        case ${cid}: return uvec4(${hx(w0[0])}, ${hx(w0[1])}, ${hx(w0[2])}, ${hx(w0[3])});`);
          nonEmptyChunks++;
        }
      }
    }
    frameFns.push(
`uvec4 sprF${fi}(int c) {
    switch (c) {
${cases.join("\n")}
        default: return uvec4(0u);
    }
}`
    );
  }

  const dispatchCases = Array.from({ length: numFrames }, (_, fi) =>
    `        case ${fi}: return sprF${fi}(c);`
  ).join("\n");

  const glowR = formatFloat(glowColor[0] / 255);
  const glowG = formatFloat(glowColor[1] / 255);
  const glowB = formatFloat(glowColor[2] / 255);
  const duration = formatFloat(numFrames / fps);

  let originCalc = "";
  let timeLogic = "";

  if (mode === "cursor") {
    originCalc = `
    if (iFocus == 0 || iCursorVisible == 0) {
        fragColor = term;
        return;
    }
    // Center sprite on the current terminal cursor (iCurrentCursor.xy is top-left in Y-up coords)
    vec2 cursorCenter = vec2(
        iCurrentCursor.x + iCurrentCursor.z * 0.5,
        iCurrentCursor.y - iCurrentCursor.w * 0.5
    );
    vec2 origin = floor(cursorCenter - vec2(float(SPR_W), float(SPR_H)) * SPR_SCALE * 0.5);`;
    timeLogic = `
    float elapsed = iTime - iTimeCursorChange;
    if (elapsed < 0.0 || elapsed >= SPR_DURATION) {
        fragColor = term;
        return;
    }
    int frameIdx = min(int(floor(elapsed * SPR_FPS)), SPR_FRAMES - 1);`;
  } else if (mode === "center") {
    originCalc = `
    vec2 origin = floor((iResolution.xy - vec2(float(SPR_W), float(SPR_H)) * SPR_SCALE) * 0.5);`;
    timeLogic = `
    float animT = mod(iTime, SPR_DURATION);
    int frameIdx = min(int(floor(animT * SPR_FPS)), SPR_FRAMES - 1);`;
  } else {
    // Ghostty macOS Metal uses Y-down (fragCoord.y = 0 at TOP, iResolution.y at BOTTOM)
    const xExpr = pos.endsWith("r")
      ? `iResolution.x - float(SPR_W) * SPR_SCALE - ${formatFloat(marginX)}`
      : `${formatFloat(marginX)}`;
    const yExpr = pos.startsWith("t")
      ? `${formatFloat(marginY)}`
      : `iResolution.y - float(SPR_H) * SPR_SCALE - ${formatFloat(marginY)}`;
    originCalc = `
    vec2 origin = floor(vec2(${xExpr}, ${yExpr}));`;
    timeLogic = loop
      ? `
    float animT = mod(iTime, SPR_DURATION);
    int frameIdx = min(int(floor(animT * SPR_FPS)), SPR_FRAMES - 1);`
      : `
    float animT = mod(iTime, SPR_DURATION + 0.6);
    if (animT >= SPR_DURATION) {
        fragColor = term;
        return;
    }
    int frameIdx = min(int(floor(animT * SPR_FPS)), SPR_FRAMES - 1);`;
  }

  return `// Ghostty Pixel-Art GPU Shader — baked from patch-gg/pixelfx (${effectId})
// Ultra-lightweight O(1) switch-packed uvec4 lookup (${nonEmptyChunks} non-empty chunks, zero arrays).
// Early-exit bounding box (~97% screen skip) + text-safe iBackgroundColor compositing.
// Generated by customize_terminal/tools/bake-shader.mjs (preset: ${outName})

const int   SPR_W        = ${w};
const int   SPR_H        = ${h};
const int   SPR_CHUNKS_X = ${chunksX};
const int   SPR_FRAMES   = ${numFrames};
const float SPR_FPS      = ${formatFloat(fps)};
const float SPR_DURATION = ${duration};
const float SPR_SCALE    = ${formatFloat(scale)};
const float SPR_ALPHA    = ${formatFloat(alpha)};
const float SPR_GLOW     = ${formatFloat(glow)};
const vec3  SPR_GLOW_COL = vec3(${glowR}, ${glowG}, ${glowB});

${frameFns.join("\n\n")}

uvec4 sprChunk(int f, int c) {
    switch (f) {
${dispatchCases}
        default: return uvec4(0u);
    }
}

vec3 sprPalette(uint idx) {
${paletteCases}
    return vec3(0.0);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 term = texture(iChannel0, uv);
${originCalc}

    vec2 sprSizePx = vec2(float(SPR_W), float(SPR_H)) * SPR_SCALE;
    float glowPad = SPR_GLOW > 0.001 ? max(sprSizePx.x, sprSizePx.y) * 0.45 : 0.0;

    // FAST EARLY EXIT: ~97% of terminal pixels skip all sprite work in 2 comparisons!
    if (fragCoord.x < origin.x - glowPad || fragCoord.x > origin.x + sprSizePx.x + glowPad ||
        fragCoord.y < origin.y - glowPad || fragCoord.y > origin.y + sprSizePx.y + glowPad) {
        fragColor = term;
        return;
    }
${timeLogic}

    // Detect whether this terminal pixel is background vs text/UI using Ghostty's iBackgroundColor
    float bgDist = length(term.rgb - iBackgroundColor);
    float isBg = 1.0 - smoothstep(0.03, 0.14, bgDist);
    float textSafeAlpha = mix(0.14, SPR_ALPHA, isBg);

    vec3 outRgb = term.rgb;

    // Subtle warm/magical pixel-art glow halo on background pixels only
    if (SPR_GLOW > 0.001 && isBg > 0.01) {
        vec2 center = origin + sprSizePx * vec2(0.5, 0.58);
        vec2 rel = (fragCoord - center) / (max(sprSizePx.x, sprSizePx.y) * 0.72);
        float d2 = dot(rel, rel);
        if (d2 < 1.0) {
            float pulse = 0.88 + 0.12 * sin(iTime * 5.2 + float(frameIdx) * 0.7);
            float halo = (1.0 - d2) * (1.0 - d2) * SPR_GLOW * pulse * isBg;
            outRgb = min(vec3(1.0), outRgb + SPR_GLOW_COL * halo);
        }
    }

    // Crisp nearest-neighbor sprite lookup (Metal Y-down: local.y=0 is top of sprite, SPR_H-1 is bottom)
    vec2 local = floor((fragCoord - origin) / SPR_SCALE);
    int sx = int(local.x);
    int syTop = int(local.y);

    if (sx >= 0 && sx < SPR_W && syTop >= 0 && syTop < SPR_H) {
        int colChunk = sx >> 5;
        int inChunk = sx & 31;
        uvec4 ch = sprChunk(frameIdx, syTop * SPR_CHUNKS_X + colChunk);
        int wordSlot = inChunk >> 3;
        uint word = (wordSlot == 0) ? ch.x : (wordSlot == 1) ? ch.y : (wordSlot == 2) ? ch.z : ch.w;
        uint colIdx = (word >> (uint(inChunk & 7) << 2u)) & 15u;
        if (colIdx > 0u) {
            vec3 sprCol = sprPalette(colIdx);
            outRgb = mix(outRgb, sprCol, textSafeAlpha);
        }
    }

    fragColor = vec4(outRgb, term.a);
}
`;
}

function writePfxBinary(outPath, spec) {
  const { w, h, numFrames, fps, loop, palette, indices } = spec;
  const numPixels = w * h * numFrames;
  const packedBytes = Math.ceil(numPixels / 2);
  // Header: 4 (magic) + 2(w) + 2(h) + 2(frames) + 2(fps*10) + 1(numColors) + 1(loop) + 2(pad) = 16 bytes
  // Palette: 16 * 3 = 48 bytes
  const buf = Buffer.alloc(16 + 48 + packedBytes);
  buf.write("PFX1", 0, 4, "ascii");
  buf.writeUInt16LE(w, 4);
  buf.writeUInt16LE(h, 6);
  buf.writeUInt16LE(numFrames, 8);
  buf.writeUInt16LE(Math.round(fps * 10), 10);
  buf.writeUInt8(palette.length, 12);
  buf.writeUInt8(loop ? 1 : 0, 13);
  buf.writeUInt16LE(0, 14);

  for (let i = 0; i < palette.length && i < 15; i++) {
    const off = 16 + (i + 1) * 3;
    buf[off] = palette[i][0];
    buf[off + 1] = palette[i][1];
    buf[off + 2] = palette[i][2];
  }

  const dataOff = 16 + 48;
  for (let i = 0; i < numPixels; i++) {
    const v = indices[i] & 0x0f;
    const byteIdx = dataOff + (i >> 1);
    if ((i & 1) === 0) buf[byteIdx] |= v;
    else buf[byteIdx] |= v << 4;
  }

  mkdirSync(dirname(outPath), { recursive: true });
  writeFileSync(outPath, buf);
  return buf.length;
}

async function main() {
  const opts = parseArgs(process.argv.slice(2));
  if (!opts.effect) {
    console.error("Error: missing <effect-id>. Try: node tools/bake-shader.mjs fire/campfire");
    process.exit(1);
  }

  const fx = await loadEffect(opts.effect);
  const mode = opts.mode ?? (fx.meta.loop ? "corner" : "cursor");
  const outName = opts.outName ?? opts.effect.split("/")[1];

  // Resolve optional palette override
  const fxOptions = {};
  if (opts.palette) {
    if (PAL[opts.palette]) {
      fxOptions.palette = PAL[opts.palette];
    } else if (opts.palette.startsWith("[")) {
      fxOptions.palette = JSON.parse(opts.palette);
    } else {
      throw new Error(`Unknown palette '${opts.palette}'. Available: ${Object.keys(PAL).join(", ")}`);
    }
  }

  // Pick a clean FPS that keeps frames <= maxFrames while preserving seamless loop timing
  let bakeFps = opts.fps;
  const rawCountAtFps = Math.round(fx.meta.duration * bakeFps);
  if (rawCountAtFps > opts.maxFrames) {
    bakeFps = Math.max(4, opts.maxFrames / fx.meta.duration);
  }

  const rendered = renderFrames(fx, {
    fps: bakeFps,
    seed: opts.seed,
    bg: "none",
    actor: false,
    options: fxOptions,
  });

  // Extract crisp RGBA + additive light on visible pixels, and find tight bounding box
  const { w: rw, h: rh, frames } = rendered;
  const frameRgba = [];
  let minX = rw, maxX = -1, minY = rh, maxY = -1;

  for (const f of frames) {
    const rgba = new Uint8Array(rw * rh * 4);
    for (let y = 0; y < rh; y++) {
      for (let x = 0; x < rw; x++) {
        const idx = y * rw + x;
        const c = f.raw[idx];
        const a = (c >>> 24) & 255;
        const l = f.light[idx];
        const lr = l & 255, lg = (l >>> 8) & 255, lb = (l >>> 16) & 255;
        const lightMag = Math.max(lr, lg, lb);

        if (a >= 96) {
          // Opaque/semi-opaque pixel art cell, boosted slightly by its additive light
          const r = Math.min(255, (c & 255) + Math.round(lr * 0.45));
          const g = Math.min(255, ((c >>> 8) & 255) + Math.round(lg * 0.45));
          const b = Math.min(255, ((c >>> 16) & 255) + Math.round(lb * 0.45));
          const o = idx * 4;
          rgba[o] = r; rgba[o + 1] = g; rgba[o + 2] = b; rgba[o + 3] = 255;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        } else if (lightMag >= 135) {
          // Pure bright spark/light-only highlights (keeps magic glints and lightning tips crisp!)
          const o = idx * 4;
          rgba[o] = lr; rgba[o + 1] = lg; rgba[o + 2] = lb; rgba[o + 3] = 255;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }
    frameRgba.push(rgba);
  }

  if (maxX < minX || maxY < minY) {
    throw new Error(`Effect '${opts.effect}' rendered empty frames.`);
  }

  const cropW = maxX - minX + 1;
  const cropH = maxY - minY + 1;

  // Determine target dimensions (preserve exact aspect ratio, never upscale)
  const maxSrc = Math.max(cropW, cropH);
  const ratio = maxSrc > opts.maxDim ? opts.maxDim / maxSrc : 1;
  const dstW = Math.max(1, Math.round(cropW * ratio));
  const dstH = Math.max(1, Math.round(cropH * ratio));

  // Sample cropped frames into dstW x dstH using pixel-art highlight-preserving cell picking
  const sampledFrames = [];
  const colorCounts = new Map();

  for (const rgba of frameRgba) {
    const out = new Int32Array(dstW * dstH).fill(-1);
    for (let dy = 0; dy < dstH; dy++) {
      const sy0 = minY + Math.floor((dy * cropH) / dstH);
      const sy1 = Math.max(sy0 + 1, minY + Math.floor(((dy + 1) * cropH) / dstH));
      for (let dx = 0; dx < dstW; dx++) {
        const sx0 = minX + Math.floor((dx * cropW) / dstW);
        const sx1 = Math.max(sx0 + 1, minX + Math.floor(((dx + 1) * cropW) / dstW));

        // Pick the most representative opaque pixel in the block (favoring center, then vibrant/bright sparks)
        let bestCol = -1;
        let bestScore = -1;
        const cx = (sx0 + sx1 - 1) * 0.5;
        const cy = (sy0 + sy1 - 1) * 0.5;
        let opaqueCount = 0;
        const blockPixels = (sx1 - sx0) * (sy1 - sy0);

        for (let sy = sy0; sy < sy1 && sy < rh; sy++) {
          for (let sx = sx0; sx < sx1 && sx < rw; sx++) {
            const o = (sy * rw + sx) * 4;
            if (rgba[o + 3] === 0) continue;
            opaqueCount++;
            const r = rgba[o], g = rgba[o + 1], b = rgba[o + 2];
            const lum = r * 0.299 + g * 0.587 + b * 0.114;
            const sat = Math.max(r, g, b) - Math.min(r, g, b);
            const distCenter = Math.abs(sx - cx) + Math.abs(sy - cy);
            const score = lum * 0.55 + sat * 0.45 - distCenter * 12;
            if (score > bestScore) {
              bestScore = score;
              bestCol = r | (g << 8) | (b << 16);
            }
          }
        }
        // Keep bright 1px sparks even if only 1 pixel in block, otherwise require >=25% coverage
        if (bestCol !== -1) {
          const r = bestCol & 255, g = (bestCol >> 8) & 255, b = (bestCol >> 16) & 255;
          const lum = r * 0.299 + g * 0.587 + b * 0.114;
          if (opaqueCount * 4 >= blockPixels || lum >= 170) {
            out[dy * dstW + dx] = bestCol;
            colorCounts.set(bestCol, (colorCounts.get(bestCol) ?? 0) + 1);
          }
        }
      }
    }
    sampledFrames.push(out);
  }

  // Quantize to <= 15 crisp pixel-art colors
  const palette = quantizePalette(colorCounts, 15);

  // Pick a vibrant mid-bright palette color for the subtle GPU ambient glow
  let glowColor = palette[palette.length - 1] ?? [255, 160, 64];
  let bestGlowScore = -1;
  for (const c of palette) {
    const sat = Math.max(c[0], c[1], c[2]) - Math.min(c[0], c[1], c[2]);
    const lum = c[0] * 0.299 + c[1] * 0.587 + c[2] * 0.114;
    const score = sat * 1.4 + lum * 0.6;
    if (score > bestGlowScore) {
      bestGlowScore = score;
      glowColor = c;
    }
  }

  // Map every pixel to palette index 0..15 and bit-pack 8 pixels per uint32
  const numFrames = sampledFrames.length;
  const totalPixels = dstW * dstH * numFrames;
  const indices = new Uint8Array(totalPixels);
  const numWords = Math.ceil(totalPixels / 8);
  const words = new Uint32Array(numWords);

  const cache = new Map();
  let ptr = 0;
  for (let fi = 0; fi < numFrames; fi++) {
    const frm = sampledFrames[fi];
    for (let i = 0; i < frm.length; i++) {
      const col = frm[i];
      let cIdx = 0;
      if (col !== -1) {
        cIdx = cache.get(col);
        if (cIdx === undefined) {
          cIdx = nearestColorIndex(col & 255, (col >> 8) & 255, (col >> 16) & 255, palette);
          cache.set(col, cIdx);
        }
      }
      indices[ptr] = cIdx;
      words[ptr >> 3] = (words[ptr >> 3] | ((cIdx & 0x0f) << ((ptr & 7) << 2))) >>> 0;
      ptr++;
    }
  }

  const spec = {
    effectId: opts.effect,
    outName,
    mode,
    pos: opts.pos,
    w: dstW,
    h: dstH,
    numFrames,
    fps: rendered.fps,
    loop: fx.meta.loop,
    scale: opts.scale,
    alpha: opts.alpha,
    glow: opts.glow,
    marginX: opts.marginX,
    marginY: opts.marginY,
    palette,
    words,
    indices,
    glowColor,
  };

  mkdirSync(opts.outShaderDir, { recursive: true });
  const glslPath = join(opts.outShaderDir, `${outName}.glsl`);
  const glsl = generateGlsl(spec);
  writeFileSync(glslPath, glsl, "utf8");

  let pfxInfo = "";
  if (!opts.noPfx) {
    const pfxPath = join(opts.outAssetDir, `${outName}.pfx`);
    const pfxBytes = writePfxBinary(pfxPath, spec);
    pfxInfo = ` | asset: ${outName}.pfx (${(pfxBytes / 1024).toFixed(1)} KB)`;
  }

  console.log(
    `Baked ${opts.effect} -> ${outName}.glsl (${dstW}x${dstH}, ${numFrames}f @${rendered.fps.toFixed(1)}fps, ${palette.length} colors, ${numWords} uints, ${(Buffer.byteLength(glsl) / 1024).toFixed(1)} KB, mode=${mode})${pfxInfo}`
  );
}

main().catch((err) => {
  console.error(err.stack ?? err);
  process.exit(1);
});
