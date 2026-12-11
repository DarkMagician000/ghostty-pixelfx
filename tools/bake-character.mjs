#!/usr/bin/env node
// Compile a multi-state pixel-art character spritesheet (PNG/WebP) into:
//   1. An interactive Ghostty Metal GPU shader (Idle / Typing-Charge / 5 Thunder Breathing Forms!)
//      featuring an extended pixel-art Nichirin katana, afterimage dash, and all 5 iconic forms:
//        Form 0: First Form — Thunderclap and Flash (supersonic horizontal dash + afterimages + long slash)
//        Form 1: First Form: Sixfold / Eightfold (6-hit zigzag lightning web ricochet)
//        Form 2: Second Form — Rice Spirit (5 simultaneous massive curved golden crescent slashes)
//        Form 3: Sixth Form — Rumble and Flash (8-way radial golden lightning barrage + electric dome)
//        Form 4: Seventh Form — Flaming Thunder God (roaring pixel-art golden thunder dragon!)
//   2. A compact .pfx binary animation for the native C player (Ghostty & Kitty).

import { execFileSync } from "node:child_process";
import { mkdirSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const THIS_DIR = dirname(fileURLToPath(import.meta.url));
const PROJECT_ROOT = resolve(THIS_DIR, "..");

function colorDist2(a, b) {
  const dr = a[0] - b[0];
  const dg = a[1] - b[1];
  const db = a[2] - b[2];
  return dr * dr * 0.299 + dg * dg * 0.587 + db * db * 0.114;
}

function quantizePalette(colorCounts, maxColors = 15, pinnedColors = []) {
  const entries = [];
  for (const [key, count] of colorCounts.entries()) {
    entries.push([key & 255, (key >> 8) & 255, (key >> 16) & 255, count]);
  }
  if (entries.length <= maxColors) {
    return entries
      .map(([r, g, b]) => [r, g, b])
      .sort((a, b) => (a[0] * 0.3 + a[1] * 0.59 + a[2] * 0.11) - (b[0] * 0.3 + b[1] * 0.59 + b[2] * 0.11));
  }

  const lum = (e) => e[0] * 0.299 + e[1] * 0.587 + e[2] * 0.114;
  let brightest = entries[0], darkest = entries[0], dominant = entries[0];
  for (const e of entries) {
    if (lum(e) > lum(brightest)) brightest = e;
    if (lum(e) < lum(darkest)) darkest = e;
    if (e[3] > dominant[3]) dominant = e;
  }

  const centers = [];
  const addCenter = (rgb) => {
    const c = [rgb[0], rgb[1], rgb[2]];
    if (!centers.some((x) => colorDist2(x, c) < 16)) centers.push(c);
  };
  for (const p of pinnedColors) addCenter(p);
  addCenter(darkest);
  addCenter(brightest);
  addCenter(dominant);

  while (centers.length < maxColors) {
    let best = null;
    let bestScore = -1;
    for (const e of entries) {
      let minD = Infinity;
      for (const c of centers) {
        const d = colorDist2(e, c);
        if (d < minD) minD = d;
      }
      const score = minD * Math.pow(e[3], 0.32);
      if (score > bestScore) {
        bestScore = score;
        best = e;
      }
    }
    if (!best || bestScore <= 0) break;
    addCenter(best);
  }

  const k = centers.length;
  for (let iter = 0; iter < 16; iter++) {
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
      bestIdx = i + 1;
    }
  }
  return bestIdx;
}

function fmt(v) {
  const s = Number(v).toFixed(4);
  return s.includes(".") ? s : s + ".0";
}

function decodeImageRgba(imagePath) {
  const ffprobe = process.env.FFPROBE_BIN || "ffprobe";
  const ffmpeg = process.env.FFMPEG_BIN || "ffmpeg";
  const probe = execFileSync(
    ffprobe,
    ["-v", "error", "-select_streams", "v:0", "-show_entries", "stream=width,height", "-of", "csv=p=0:s=x", imagePath],
    { encoding: "utf8" }
  ).trim();
  const [w, h] = probe.split("x").map(Number);
  const raw = execFileSync(
    ffmpeg,
    ["-v", "error", "-i", imagePath, "-f", "rawvideo", "-pix_fmt", "rgba", "-"],
    { maxBuffer: 64 * 1024 * 1024 }
  );
  return { w, h, raw };
}

function generateInteractiveZenitsuGlsl(spec) {
  const {
    name,
    sourceLabel,
    w,
    h,
    scale,
    marginX,
    marginY,
    idleCount,
    idleFps,
    chargeCount,
    chargeFps,
    burstCount,
    burstFps,
    palette,
    indices,
  } = spec;

  const numFrames = idleCount + chargeCount + burstCount;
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
`uvec4 chF${fi}(int c) {
    switch (c) {
${cases.join("\n")}
        default: return uvec4(0u);
    }
}`
    );
  }

  const dispatchCases = Array.from({ length: numFrames }, (_, fi) =>
    `        case ${fi}: return chF${fi}(c);`
  ).join("\n");

  const paletteCases = palette
    .map((rgb, i) => `    if (idx == ${i + 1}u) return vec3(${fmt(rgb[0] / 255)}, ${fmt(rgb[1] / 255)}, ${fmt(rgb[2] / 255)});`)
    .join("\n");

  return `// Ghostty Interactive Anime Character GPU Shader — ${name}
// Source sprite: ${sourceLabel} (personal non-commercial use)
// Calibrated for Ghostty macOS Metal (Y-down, ${nonEmptyChunks} non-empty uvec4 chunks, zero arrays).
//
// Interactive States (driven live by Ghostty cursor uniforms):
//   * IDLE   (dt > 2.4s): Peaceful sleeping Zenitsu with katana on lap
//   * CHARGE (typing):    Thunder Breathing crouch + LONG glowing Nichirin katana & crackling arcs
//   * BURST  (Enter / line jump / wide jump): Cycles through 5 ICONIC THUNDER BREATHING FORMS:
//       0: First Form  — Thunderclap & Flash (supersonic horizontal dash + afterimages + long cut!)
//       1: First Form  — Eightfold (6-hit zigzag golden lightning ricochet web!)
//       2: Second Form — Rice Spirit (5 massive curved golden Nichirin crescent slashes!)
//       3: Sixth Form  — Rumble & Flash (8-way radial golden-cyan lightning storm + shock dome!)
//       4: Seventh Form — Flaming Thunder God (roaring pixel-art golden thunder dragon!)

const int   CH_W          = ${w};
const int   CH_H          = ${h};
const int   CH_CHUNKS_X   = ${chunksX};
const float CH_SCALE      = ${fmt(scale)};
const float CH_MARGIN_X   = ${fmt(marginX)};
const float CH_MARGIN_Y   = ${fmt(marginY)};

const int   IDLE_START    = 0;
const int   IDLE_COUNT    = ${idleCount};
const float IDLE_FPS      = ${fmt(idleFps)};

const int   CHARGE_START  = ${idleCount};
const int   CHARGE_COUNT  = ${chargeCount};
const float CHARGE_FPS    = ${fmt(chargeFps)};

const int   BURST_START   = ${idleCount + chargeCount};
const int   BURST_COUNT   = ${burstCount};
const float BURST_FPS     = ${fmt(burstFps)};
const float BURST_DUR     = 0.9200;
const float ACTIVE_HOLD   = 2.4000;

const vec3  COL_WHITE     = vec3(1.000, 1.000, 0.960);
const vec3  COL_GOLD_HI   = vec3(1.000, 0.945, 0.560);
const vec3  COL_GOLD      = vec3(1.000, 0.800, 0.200);
const vec3  COL_AMBER     = vec3(0.920, 0.480, 0.100);
const vec3  COL_CYAN      = vec3(0.360, 0.780, 1.000);
const vec3  COL_STEEL     = vec3(0.760, 0.820, 0.900);
const vec3  COL_BLADE_DK  = vec3(0.160, 0.180, 0.250);

float chHash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float chHash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// Distance to a jagged pixel-art lightning segment from A to B (in sprite-pixel space)
float sdLightningSeg(vec2 p, vec2 a, vec2 b, float amp, float segs, float seed, out float alongU) {
    vec2 ab = b - a;
    float len = max(length(ab), 0.001);
    vec2 dir = ab / len;
    vec2 perp = vec2(-dir.y, dir.x);
    float along = dot(p - a, dir);
    alongU = along / len;
    if (along < -2.0 || along > len + 2.0) return 999.0;
    float side = dot(p - a, perp);
    float u = clamp(alongU, 0.0, 1.0);
    float pos = u * segs;
    float idx = floor(pos);
    float frc = fract(pos);
    float n0 = (chHash12(vec2(idx, seed)) - 0.5) * 2.0;
    float n1 = (chHash12(vec2(idx + 1.0, seed)) - 0.5) * 2.0;
    float env = sin(u * 3.14159265);
    float jag = mix(n0, n1, frc) * amp * env;
    return abs(side - jag);
}

${frameFns.join("\n\n")}

uvec4 chChunk(int f, int c) {
    switch (f) {
${dispatchCases}
        default: return uvec4(0u);
    }
}

vec3 chPalette(uint idx) {
${paletteCases}
    return vec3(0.0);
}

// Sample Zenitsu sprite pixel at a given sprite-pixel coordinate (returns color idx 0..15)
uint sampleZenitsu(int frameIdx, int sx, int sy) {
    if (sx < 0 || sx >= CH_W || sy < 0 || sy >= CH_H) return 0u;
    int colChunk = sx >> 5;
    int inChunk = sx & 31;
    uvec4 ch = chChunk(frameIdx, sy * CH_CHUNKS_X + colChunk);
    int wordSlot = inChunk >> 3;
    uint word = (wordSlot == 0) ? ch.x : (wordSlot == 1) ? ch.y : (wordSlot == 2) ? ch.z : ch.w;
    return (word >> (uint(inChunk & 7) << 2u)) & 15u;
}

// Draw Zenitsu's LONG razor-sharp Nichirin Katana (dark spine, gleaming silver edge, golden thunder pattern!)
void drawLongKatana(vec2 pCell, vec2 hilt, vec2 tip, float chargeEnergy, float timeTick, inout vec3 col, inout float alpha) {
    vec2 ab = tip - hilt;
    float len = max(length(ab), 1.0);
    vec2 dir = ab / len;
    vec2 perp = vec2(-dir.y, dir.x);

    float along = dot(pCell - hilt, dir);
    float side  = dot(pCell - hilt, perp);
    float u = along / len;

    // Crossguard (Tsuba) at hilt
    if (abs(along) < 1.2 && abs(side) < 3.2) {
        col = COL_GOLD;
        alpha = max(alpha, 0.96);
        return;
    }

    if (u >= 0.0 && u <= 1.0) {
        // Taper sharply at the kissaki (katana tip)
        float halfThick = (u > 0.86) ? mix(1.25, 0.25, (u - 0.86) / 0.14) : 1.25;
        // Slight katana sori (authentic curved blade!)
        float curve = -sin(u * 3.14159) * 1.4;
        float s = side - curve;

        if (abs(s) <= halfThick) {
            if (s > 0.25) {
                // Gleaming razor cutting edge + moving light glint
                float glint = smoothstep(0.08, 0.0, abs(u - fract(iTime * 1.1)));
                col = mix(COL_STEEL, COL_WHITE, 0.45 + 0.55 * glint);
            } else if (s < -0.35) {
                // Dark tempered katana spine
                col = COL_BLADE_DK;
            } else {
                // Iconic golden lightning pattern running down Zenitsu's Nichirin blade!
                float zig = sin(u * 34.0 + iTime * 16.0);
                col = (zig > 0.15) ? mix(COL_GOLD, COL_WHITE, chargeEnergy * 0.65) : COL_BLADE_DK;
            }
            alpha = max(alpha, 0.96);
        } else if (chargeEnergy > 0.05 && abs(s) <= halfThick + 2.8) {
            // Crackling golden-cyan lightning crawling along the long blade while charging!
            float jag = (chHash12(vec2(floor(u * 12.0), timeTick)) - 0.5) * 4.5;
            if (abs(s - jag) < 0.72) {
                col = (chHash12(vec2(floor(u * 9.0), timeTick + 3.0)) > 0.28) ? COL_GOLD_HI : COL_CYAN;
                alpha = max(alpha, 0.85 * chargeEnergy);
            }
        }
    }
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 term = texture(iChannel0, uv);

    vec2 sprSizePx = vec2(float(CH_W), float(CH_H)) * CH_SCALE;
    vec2 baseOrigin = floor(vec2(
        iResolution.x - sprSizePx.x - CH_MARGIN_X,
        iResolution.y - sprSizePx.y - CH_MARGIN_Y
    ));

    // Determine interactive state from Ghostty cursor uniforms
    float dt = iTime - iTimeCursorChange;
    bool hasPrev = (iPreviousCursor.z > 0.5 && iPreviousCursor.w > 0.5);
    vec2 currC = vec2(iCurrentCursor.x + iCurrentCursor.z * 0.5, iCurrentCursor.y - iCurrentCursor.w * 0.5);
    vec2 prevC = vec2(iPreviousCursor.x + iPreviousCursor.z * 0.5, iPreviousCursor.y - iPreviousCursor.w * 0.5);
    float moveDy = hasPrev ? abs(currC.y - prevC.y) : 0.0;
    float snapLeft = hasPrev ? (prevC.x - currC.x) : 0.0;
    // Triggers on Enter (new line OR scrolling bottom line snapping back left to prompt)
    bool isEnterAction = hasPrev && (moveDy > max(iCurrentCursor.w * 0.72, 12.0) || snapLeft > max(iCurrentCursor.z * 3.0, 36.0));

    int state = 1; // Always ready in State 1 (Thunder Breathing crouch + long katana), never switches to sleep/calm!
    int frameIdx = CHARGE_START + min(int(floor(mod(iTime * CHARGE_FPS, float(CHARGE_COUNT)))), CHARGE_COUNT - 1);
    float burstProg = 0.0;
    int formId = 0; // Locked to Form 0: First Form — Thunderclap & Flash (Phich Lich Nhat Thiem)

    if (iFocus > 0 && iTimeCursorChange > 0.001 && dt >= 0.0 && dt < BURST_DUR && isEnterAction) {
        state = 2;
        burstProg = clamp(dt / BURST_DUR, 0.0, 1.0);
        frameIdx = BURST_START + min(int(floor(dt * BURST_FPS)), BURST_COUNT - 1);
        formId = ${spec.allForms ? "int(mod(floor(iTimeCursorChange * 0.95), 5.0))" : "0"};
    }

    // Dynamic Early-Exit Bounding Box:
    //   Idle   -> tiny corner box (~96% screen exits immediately!)
    //   Charge -> Zenitsu + extended long katana (~92% screen exits immediately!)
    //   Burst  -> large bottom-right Thunder Breathing arena (~560x380px)
    float padLeft  = (state == 2) ? 460.0 : (state == 1) ? 165.0 : 56.0;
    float padTop   = (state == 2) ? 260.0 : (state == 1) ? 105.0 : 56.0;
    float padRight = (state == 2) ?  70.0 : 52.0;
    float padBot   = 44.0;

    if (fragCoord.x < baseOrigin.x - padLeft || fragCoord.x > baseOrigin.x + sprSizePx.x + padRight ||
        fragCoord.y < baseOrigin.y - padTop  || fragCoord.y > baseOrigin.y + sprSizePx.y + padBot) {
        fragColor = term;
        return;
    }

    // Text-safe compositing via Ghostty's iBackgroundColor: code ALWAYS stays readable!
    float bgDist = length(term.rgb - iBackgroundColor);
    float isBg = 1.0 - smoothstep(0.03, 0.14, bgDist);
    float textSafeSpr = mix(0.18, 0.96, isBg);
    float textSafeVfx = mix(0.14, 0.94, isBg);

    vec3 outRgb = term.rgb;
    vec2 pCell = floor(fragCoord / CH_SCALE);
    vec2 baseCell = floor(baseOrigin / CH_SCALE);
    vec2 zenCenter = baseCell + vec2(float(CH_W) * 0.50, float(CH_H) * 0.56);
    float tick = floor(iTime * 22.0);
    float burstSeed = floor(iTimeCursorChange * 30.0);

    // -------------------------------------------------------------------------
    // 1. Subtle Ambient Aura behind Zenitsu (background-only)
    // -------------------------------------------------------------------------
    if (isBg > 0.01) {
        vec2 rel = (pCell - zenCenter) / vec2(float(CH_W) * 0.85, float(CH_H) * 0.72);
        float d2 = dot(rel, rel);
        if (d2 < 1.0) {
            float glowStr = (state == 2) ? 0.52 : (state == 1) ? 0.30 : 0.13;
            float flick = (state == 0) ? (0.90 + 0.10 * sin(iTime * 2.4)) : (0.82 + 0.18 * sin(iTime * 26.0));
            outRgb = min(vec3(1.0), outRgb + COL_GOLD * ((1.0 - d2) * (1.0 - d2) * glowStr * flick * isBg));
        }
    }

    // -------------------------------------------------------------------------
    // 2. THUNDER BREATHING TECHNIQUES (5 Full-Scale Pixel-Art Forms in State 2!)
    // -------------------------------------------------------------------------
    vec3 vfxCol = vec3(0.0);
    float vfxAlpha = 0.0;
    vec2 zenDashOffset = vec2(0.0); // In sprite pixels!

    if (state == 2) {
        float bLife = 1.0 - burstProg;

        // =====================================================================
        // FORM 0: FIRST FORM — THUNDERCLAP AND FLASH (Phich Lich Nhat Thiem!)
        // Supersonic 120-cell horizontal lightning dash + long razor cut + arcs
        // =====================================================================
        if (formId == 0) {
            // Zenitsu crouches (0..0.14), shoots 115px-cells LEFT (0.14..0.52), snaps back (0.52..0.90)
            float dashU = 0.0;
            if (burstProg >= 0.14 && burstProg < 0.56) {
                dashU = sin(((burstProg - 0.14) / 0.42) * 3.14159265);
                dashU = pow(dashU, 0.55);
            } else if (burstProg >= 0.56) {
                dashU = 0.0;
            }
            zenDashOffset = vec2(-dashU * 115.0, 0.0);

            // Long razor-sharp horizontal golden slash beam across 145 sprite cells (~435px!)
            if (burstProg >= 0.12 && burstProg <= 0.86) {
                float sProg = (burstProg - 0.12) / 0.74;
                float sLife = 1.0 - sProg;
                float headX = zenCenter.x - smoothstep(0.0, 0.30, sProg) * 145.0;
                float tailX = zenCenter.x + 14.0 - smoothstep(0.45, 1.0, sProg) * 140.0;
                float slashY = zenCenter.y + 4.0;

                if (pCell.x >= headX && pCell.x <= tailX) {
                    float along = clamp((tailX - pCell.x) / max(tailX - headX, 1.0), 0.0, 1.0);
                    float dy = abs(pCell.y - slashY);
                    // Razor-thin core with wider golden-white flash peak
                    float bladeH = mix(1.0, 4.2, sLife * sLife) * (0.35 + 0.65 * sin(along * 3.14159));
                    if (dy <= bladeH * 0.48) {
                        vfxCol = COL_WHITE;
                        vfxAlpha = max(vfxAlpha, clamp(sLife * 1.25, 0.0, 0.98));
                    } else if (dy <= bladeH) {
                        vfxCol = mix(COL_GOLD, COL_GOLD_HI, sLife);
                        vfxAlpha = max(vfxAlpha, sLife * 0.85);
                    }
                    // 2 twisting jagged golden-cyan lightning ribbons wrapping the dash path!
                    float uA = 0.0, uB = 0.0;
                    vec2 pA = vec2(tailX, slashY), pB = vec2(headX, slashY);
                    float dL1 = sdLightningSeg(pCell, pA, pB, 11.0, 12.0, burstSeed + tick * 0.11, uA);
                    float dL2 = sdLightningSeg(pCell, pA, pB, 14.0, 10.0, burstSeed + 41.0 + tick * 0.13, uB);
                    if (dL1 < 1.15) {
                        vfxCol = (dL1 < 0.6) ? COL_WHITE : COL_GOLD_HI;
                        vfxAlpha = max(vfxAlpha, sLife * 0.95);
                    } else if (dL2 < 1.05) {
                        vfxCol = COL_CYAN;
                        vfxAlpha = max(vfxAlpha, sLife * 0.78);
                    }
                }
            }
        }

        // =====================================================================
        // FORM 1: FIRST FORM: EIGHTFOLD / SIXFOLD (Luc Lien / Bat Lien!)
        // 6 rapid crisscrossing golden lightning dash slashes in a web!
        // =====================================================================
        else if (formId == 1) {
            // 6 dramatic zigzag waypoints across the bottom-right arena (relative to zenCenter)
            vec2 wp0 = zenCenter + vec2(   0.0,   4.0);
            vec2 wp1 = zenCenter + vec2(-128.0, -24.0);
            vec2 wp2 = zenCenter + vec2( -22.0, -72.0);
            vec2 wp3 = zenCenter + vec2(-136.0, -64.0);
            vec2 wp4 = zenCenter + vec2( -54.0,  10.0);
            vec2 wp5 = zenCenter + vec2(-108.0, -82.0);
            vec2 wp6 = zenCenter + vec2(   2.0,   0.0);

            for (int seg = 0; seg < 6; seg++) {
                float tStart = float(seg) * 0.085;
                float tAge = burstProg - tStart;
                if (tAge < 0.0 || tAge > 0.44) continue;
                float segLife = 1.0 - tAge / 0.44;
                vec2 a = (seg == 0) ? wp0 : (seg == 1) ? wp1 : (seg == 2) ? wp2 : (seg == 3) ? wp3 : (seg == 4) ? wp4 : wp5;
                vec2 b = (seg == 0) ? wp1 : (seg == 1) ? wp2 : (seg == 2) ? wp3 : (seg == 3) ? wp4 : (seg == 4) ? wp5 : wp6;

                float uSeg = 0.0;
                float dL = sdLightningSeg(pCell, a, b, 6.5, 8.0, burstSeed + float(seg) * 19.3 + tick * 0.05, uSeg);
                float drawTip = clamp(tAge / 0.07, 0.0, 1.0);
                if (uSeg >= 0.0 && uSeg <= drawTip) {
                    if (dL < 0.95) {
                        vfxCol = (segLife > 0.45) ? COL_WHITE : COL_GOLD_HI;
                        vfxAlpha = max(vfxAlpha, clamp(segLife * 1.15, 0.0, 0.96));
                    } else if (dL < 2.2) {
                        vfxCol = (mod(float(seg), 2.0) < 0.5) ? COL_GOLD : COL_CYAN;
                        vfxAlpha = max(vfxAlpha, segLife * 0.62);
                    }
                }
                // Crisp impact flash star at each ricochet corner!
                float dCorner = length(pCell - b);
                if (tAge > 0.05 && tAge < 0.22 && dCorner < 5.5) {
                    float cf = (1.0 - (tAge - 0.05) / 0.17) * (1.0 - dCorner / 5.5);
                    vfxCol = COL_WHITE;
                    vfxAlpha = max(vfxAlpha, cf * 0.9);
                }
            }
            // Brief electric jitter recoil on Zenitsu during Eightfold
            if (burstProg < 0.55) {
                zenDashOffset = vec2((chHash11(tick + 1.0) - 0.5) * 18.0 - 16.0, -4.0);
            }
        }

        // =====================================================================
        // FORM 2: SECOND FORM — RICE SPIRIT (Dao Hon!)
        // 5 simultaneous HUGE curved golden Nichirin crescent slashes!
        // =====================================================================
        else if (formId == 2) {
            vec2 arcOrigin = zenCenter + vec2(-6.0, 4.0);
            vec2 rel = pCell - arcOrigin;
            float r = length(rel);
            float ang = atan(rel.y, rel.x); // -PI..PI; left-up quadrant is -PI .. -PI/6

            for (int k = 0; k < 5; k++) {
                float fk = float(k);
                float delay = fk * 0.055;
                float aProg = clamp((burstProg - delay) / 0.55, 0.0, 1.0);
                if (aProg <= 0.0 || aProg >= 1.0) continue;
                float aLife = 1.0 - aProg;

                // Huge sweeping crescent radii: 34 .. 78 sprite cells (100 .. 234px!)
                float rad = mix(24.0 + fk * 9.0, 42.0 + fk * 12.0, sqrt(aProg));
                float sweepCenter = mix(-2.75, -0.75, fk / 4.0);
                float halfSpan = mix(0.62, 0.98, aLife);
                float dAng = abs(atan(sin(ang - sweepCenter), cos(ang - sweepCenter)));

                if (dAng < halfSpan) {
                    float tipTaper = 1.0 - (dAng / halfSpan) * (dAng / halfSpan);
                    float bladeW = mix(1.2, 4.6, tipTaper * aLife);
                    float dr = abs(r - rad);
                    if (dr < bladeW * 0.45) {
                        vfxCol = COL_WHITE;
                        vfxAlpha = max(vfxAlpha, clamp(aLife * 1.2 * tipTaper, 0.0, 0.96));
                    } else if (dr < bladeW) {
                        vfxCol = (k == 1 || k == 3) ? mix(COL_GOLD_HI, COL_CYAN, 0.35) : COL_GOLD;
                        vfxAlpha = max(vfxAlpha, aLife * 0.82 * tipTaper);
                    }
                    // Jagged lightning edge crackling along the outer slash rim
                    float rimNoise = (chHash12(vec2(floor(ang * 14.0), tick + fk * 7.0)) - 0.5) * 4.2;
                    if (abs(r - (rad + bladeW + rimNoise)) < 0.72) {
                        vfxCol = (mod(fk, 2.0) < 0.5) ? COL_GOLD_HI : COL_CYAN;
                        vfxAlpha = max(vfxAlpha, aLife * 0.85 * tipTaper);
                    }
                }
            }
        }

        // =====================================================================
        // FORM 3: SIXTH FORM — RUMBLE AND FLASH (Dien Oanh Loi Oanh!)
        // 8-way radial golden-cyan lightning storm barrage + electric dome!
        // =====================================================================
        else if (formId == 3) {
            vec2 dp = pCell - zenCenter;
            float r = length(dp);
            float maxR = mix(18.0, 88.0, sqrt(burstProg));

            // Expanding twin golden & cyan electric shockwave domes
            if (abs(r - maxR) < 1.25 && bLife > 0.08) {
                vfxCol = (bLife > 0.5) ? COL_WHITE : COL_GOLD;
                vfxAlpha = max(vfxAlpha, bLife * 0.88);
            }
            float innerR = maxR * 0.62;
            if (abs(r - innerR) < 0.95 && bLife > 0.12) {
                vfxCol = COL_CYAN;
                vfxAlpha = max(vfxAlpha, bLife * 0.72);
            }

            // 8 long jagged radial golden-white lightning bolts bursting outward!
            for (int b = 0; b < 8; b++) {
                float fb = float(b);
                float bAng = -3.14159 + (fb / 7.0) * 3.55 + (chHash11(burstSeed + fb * 11.3) - 0.5) * 0.25;
                vec2 endPt = zenCenter + vec2(cos(bAng), sin(bAng)) * (maxR * 1.15);
                float uB = 0.0;
                float dBolt = sdLightningSeg(pCell, zenCenter, endPt, 7.5, 7.0, burstSeed + fb * 23.1 + tick * 0.08, uB);
                if (uB > 0.08 && uB < 1.0) {
                    if (dBolt < 0.95) {
                        vfxCol = (bLife > 0.45) ? COL_WHITE : COL_GOLD_HI;
                        vfxAlpha = max(vfxAlpha, clamp(bLife * 1.15, 0.0, 0.96));
                    } else if (dBolt < 2.25) {
                        vfxCol = (mod(fb, 3.0) < 0.5) ? COL_CYAN : COL_GOLD;
                        vfxAlpha = max(vfxAlpha, bLife * 0.68);
                    }
                }
            }
        }

        // =====================================================================
        // FORM 4: SEVENTH FORM — FLAMING THUNDER GOD (Hoa Loi Than!)
        // Roaring pixel-art Golden Thunder Dragon surging diagonally skyward!
        // =====================================================================
        else {
            // Dragon path surges diagonally up-left across 145 sprite cells (~435px!)
            vec2 startPt = zenCenter + vec2(4.0, 2.0);
            vec2 endPt   = zenCenter + vec2(-132.0, -76.0);
            vec2 dir     = normalize(endPt - startPt);
            vec2 perp    = vec2(-dir.y, dir.x);
            float pathLen = length(endPt - startPt);

            float headU = smoothstep(0.0, 0.58, burstProg);
            float tailU = smoothstep(0.28, 1.0, burstProg);

            float along = dot(pCell - startPt, dir);
            float side  = dot(pCell - startPt, perp);
            float u = along / pathLen;

            if (u >= tailU && u <= headU + 0.08 && u >= 0.0 && u <= 1.05) {
                // Undulating serpentine dragon body wave
                float wave = sin(u * 13.5 - iTime * 22.0) * mix(3.5, 9.0, sin(u * 3.14159));
                float dBody = abs(side - wave);
                float headDist = abs(u - headU);
                // Thick dragon head tapering into sleek serpentine lightning tail
                float bodyW = (headDist < 0.11)
                    ? mix(9.5, 4.5, headDist / 0.11)
                    : mix(2.2, 6.2, smoothstep(tailU, headU, u));

                float segFade = smoothstep(tailU, tailU + 0.10, u) * bLife;
                float edgeNoise = (chHash12(vec2(floor(u * 24.0), floor(side) + tick)) - 0.5) * 2.2;

                if (dBody + edgeNoise < bodyW * 0.42) {
                    // Blinding white-gold dragon core + fierce glowing eye at the dragon head!
                    bool isEye = (headDist < 0.045 && abs(side - wave + 2.2) < 1.3);
                    vfxCol = isEye ? COL_CYAN : COL_WHITE;
                    vfxAlpha = max(vfxAlpha, clamp(segFade * 1.35, 0.0, 0.98));
                } else if (dBody + edgeNoise < bodyW) {
                    vfxCol = mix(COL_GOLD, COL_GOLD_HI, smoothstep(tailU, headU, u));
                    vfxAlpha = max(vfxAlpha, clamp(segFade * 1.05, 0.0, 0.92));
                } else if (dBody < bodyW + 3.8) {
                    // Crackling blue-gold lightning dorsal spines & whiskers along the dragon!
                    float spine = sin(u * 48.0 - iTime * 30.0);
                    if (spine > 0.35) {
                        vfxCol = (spine > 0.72) ? COL_CYAN : COL_AMBER;
                        vfxAlpha = max(vfxAlpha, segFade * 0.78);
                    }
                }
            }
            zenDashOffset = vec2(-smoothstep(0.0, 0.35, burstProg) * (1.0 - burstProg) * 24.0, 0.0);
        }

        // Universal radial electric sparks bursting around Zenitsu in State 2
        for (int spI = 0; spI < 8; spI++) {
            float fi = float(spI);
            float r1 = chHash12(vec2(burstSeed + fi * 13.7, fi * 7.3));
            float r2 = chHash12(vec2(fi * 19.1, burstSeed + fi * 5.1));
            float ang = r1 * 6.2831853;
            float rad = mix(14.0, 72.0, sqrt(burstProg) * (0.4 + 0.6 * r2));
            vec2 sp = zenCenter + zenDashOffset + floor(vec2(cos(ang) * rad, sin(ang) * rad * 0.85));
            if (abs(pCell.x - sp.x) < 0.5 && abs(pCell.y - sp.y) < 0.5) {
                vfxCol = (mod(fi, 3.0) < 0.5) ? COL_CYAN : ((bLife > 0.5) ? COL_WHITE : COL_GOLD_HI);
                vfxAlpha = max(vfxAlpha, bLife * 0.94);
            }
        }
    }

    // Apply background Thunder Breathing VFX (text-safe!)
    if (vfxAlpha > 0.01) {
        outRgb = mix(outRgb, vfxCol, vfxAlpha * textSafeVfx);
    }

    // -------------------------------------------------------------------------
    // 3. Golden Afterimage Ghosts during Form 0 (Thunderclap & Flash) Dash!
    // -------------------------------------------------------------------------
    if (state == 2 && formId == 0 && length(zenDashOffset) > 12.0 && isBg > 0.05) {
        for (int g = 1; g <= 3; g++) {
            vec2 gOff = zenDashOffset * (1.0 - float(g) * 0.27);
            vec2 gLocal = pCell - (baseCell + floor(gOff));
            uint gColIdx = sampleZenitsu(frameIdx, int(gLocal.x), int(gLocal.y));
            if (gColIdx > 0u) {
                float ga = (0.48 - float(g) * 0.12) * (1.0 - burstProg * 0.5) * isBg;
                vec3 ghostCol = mix(COL_GOLD, COL_WHITE, 0.35);
                outRgb = mix(outRgb, ghostCol, clamp(ga, 0.0, 0.55));
            }
        }
    }

    // -------------------------------------------------------------------------
    // 4. Crisp Zenitsu Character Sprite + LONG Nichirin Katana Extension!
    // -------------------------------------------------------------------------
    vec2 sprOriginCell = baseCell + floor(zenDashOffset);
    vec2 local = pCell - sprOriginCell;
    uint colIdx = sampleZenitsu(frameIdx, int(local.x), int(local.y));

    bool drewSprite = false;
    if (colIdx > 0u) {
        vec3 sprCol = chPalette(colIdx);
        if (state == 2 && burstProg > 0.14 && burstProg < 0.30) {
            sprCol = mix(sprCol, COL_WHITE, 0.28);
        }
        outRgb = mix(outRgb, sprCol, textSafeSpr);
        drewSprite = true;
    }

    // Draw Zenitsu's LONG Nichirin Katana (~38 sprite cells = ~114px!) extending cleanly from his hands!
    if (state == 1 || state == 2) {
        vec2 hiltPos = sprOriginCell + vec2(18.0, 42.0);
        vec2 bladeTip;
        float bladeEnergy = (state == 2) ? 1.0 : 0.72;

        if (state == 1) {
            // Iconic low iaijutsu battle stance: long blade angled sharply forward-left, breathing slightly
            float sway = sin(iTime * 6.0) * 1.8;
            bladeTip = hiltPos + vec2(-36.0, -14.0 + sway);
        } else {
            // Dynamic slash swing angle during Thunder Breathing Forms!
            float swingAng = mix(-2.85, -0.55, smoothstep(0.08, 0.52, burstProg));
            bladeTip = hiltPos + vec2(cos(swingAng), sin(swingAng)) * 42.0;
        }

        vec3 kCol = vec3(0.0);
        float kAlpha = 0.0;
        drawLongKatana(pCell, hiltPos, bladeTip, bladeEnergy, tick, kCol, kAlpha);
        if (kAlpha > 0.01) {
            outRgb = mix(outRgb, kCol, kAlpha * textSafeSpr);
        }
    }

    // -------------------------------------------------------------------------
    // 5. Crackling Charging Sparks around Zenitsu while typing (State 1)
    // -------------------------------------------------------------------------
    if (state == 1 && isBg > 0.05 && !drewSprite) {
        float cTick = floor(iTime * 14.0);
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float r1 = chHash12(vec2(cTick + fi * 13.7, fi * 7.3));
            float r2 = chHash12(vec2(fi * 19.1, cTick + fi * 5.1));
            float ang = r1 * 6.2831853;
            float rad = mix(16.0, 34.0, r2);
            vec2 sp = zenCenter + floor(vec2(cos(ang) * rad, sin(ang) * rad * 0.9));
            if (abs(pCell.x - sp.x) < 0.5 && abs(pCell.y - sp.y) < 0.5) {
                vec3 sc = (mod(fi, 3.0) < 0.5) ? COL_CYAN : COL_GOLD_HI;
                outRgb = mix(outRgb, sc, (0.55 + 0.40 * r1) * isBg);
            }
        }
    }

    fragColor = vec4(outRgb, term.a);
}
`;
}

function writePfxBinary(outPath, spec) {
  const { w, h, numFrames, fps, palette, indices } = spec;
  const numPixels = w * h * numFrames;
  const packedBytes = Math.ceil(numPixels / 2);
  const buf = Buffer.alloc(16 + 48 + packedBytes);
  buf.write("PFX1", 0, 4, "ascii");
  buf.writeUInt16LE(w, 4);
  buf.writeUInt16LE(h, 6);
  buf.writeUInt16LE(numFrames, 8);
  buf.writeUInt16LE(Math.round(fps * 10), 10);
  buf.writeUInt8(palette.length, 12);
  buf.writeUInt8(1, 13);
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

function bakeZenitsu() {
  const sheetPath = join(PROJECT_ROOT, "vendor", "zenitsu", "spritesheet.webp");
  const { w: imgW, h: imgH, raw } = decodeImageRgba(sheetPath);
  const cols = 8, rows = 9;
  const cw = Math.floor(imgW / cols);
  const ch = Math.floor(imgH / rows);

  const idlePicks   = [[6, 0], [6, 2], [6, 4], [6, 6]];
  const chargePicks = [[4, 0], [4, 1], [3, 2], [4, 5], [4, 6], [4, 7]];
  const burstPicks  = [[7, 2], [3, 3], [7, 3], [7, 4], [3, 5], [7, 5], [7, 6], [7, 7]];
  const allPicks = [...idlePicks, ...chargePicks, ...burstPicks];

  let minX = cw, maxX = -1, minY = ch, maxY = -1;
  for (const [r, c] of allPicks) {
    for (let y = 0; y < ch; y++) {
      for (let x = 0; x < cw; x++) {
        const a = raw[((r * ch + y) * imgW + (c * cw + x)) * 4 + 3];
        if (a >= 110) {
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }
  }
  minX = Math.max(0, minX - 2);
  minY = Math.max(0, minY - 2);
  maxX = Math.min(cw - 1, maxX + 2);
  maxY = Math.min(ch - 1, maxY + 2);
  const cropW = maxX - minX + 1;
  const cropH = maxY - minY + 1;

  const dstW = 48;
  const dstH = Math.round((cropH * dstW) / cropW);

  const sampledFrames = [];
  const colorCounts = new Map();

  for (const [row, col] of allPicks) {
    const out = new Int32Array(dstW * dstH).fill(-1);
    for (let dy = 0; dy < dstH; dy++) {
      const sy0 = minY + Math.floor((dy * cropH) / dstH);
      const sy1 = Math.max(sy0 + 1, minY + Math.floor(((dy + 1) * cropH) / dstH));
      for (let dx = 0; dx < dstW; dx++) {
        const sx0 = minX + Math.floor((dx * cropW) / dstW);
        const sx1 = Math.max(sx0 + 1, minX + Math.floor(((dx + 1) * cropW) / dstW));

        const midX = Math.floor((sx0 + sx1) * 0.5);
        const midY = Math.floor((sy0 + sy1) * 0.5);
        const mo = ((row * ch + midY) * imgW + (col * cw + midX)) * 4;

        let chosen = -1;
        if (raw[mo + 3] >= 128) {
          chosen = raw[mo] | (raw[mo + 1] << 8) | (raw[mo + 2] << 16);
        } else {
          let opaque = 0;
          let bestCol = -1;
          let bestScore = -1;
          const total = (sx1 - sx0) * (sy1 - sy0);
          for (let sy = sy0; sy < sy1; sy++) {
            for (let sx = sx0; sx < sx1; sx++) {
              const o = ((row * ch + sy) * imgW + (col * cw + sx)) * 4;
              if (raw[o + 3] < 128) continue;
              opaque++;
              const r = raw[o], g = raw[o + 1], b = raw[o + 2];
              const lum = r * 0.299 + g * 0.587 + b * 0.114;
              const score = lum > 200 ? lum + 150 : 255 - lum * 0.3;
              if (score > bestScore) {
                bestScore = score;
                bestCol = r | (g << 8) | (b << 16);
              }
            }
          }
          if (bestCol !== -1) {
            const r = bestCol & 255, g = (bestCol >> 8) & 255, b = (bestCol >> 16) & 255;
            const lum = r * 0.299 + g * 0.587 + b * 0.114;
            if (opaque * 3 >= total || lum >= 210) chosen = bestCol;
          }
        }

        if (chosen !== -1) {
          out[dy * dstW + dx] = chosen;
          colorCounts.set(chosen, (colorCounts.get(chosen) ?? 0) + 1);
        }
      }
    }
    sampledFrames.push(out);
  }

  const pinned = [
    [24, 16, 22],
    [46, 36, 38],
    [248, 206, 168],
    [252, 202, 46],
    [234, 134, 24],
    [255, 255, 255],
  ];
  const palette = quantizePalette(colorCounts, 15, pinned);

  const numFrames = sampledFrames.length;
  const indices = new Uint8Array(dstW * dstH * numFrames);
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
      indices[ptr++] = cIdx;
    }
  }

  const allForms = process.argv.includes("--all-forms");
  const spec = {
    name: allForms
      ? "Zenitsu Agatsuma — 5 Thunder Breathing Forms + Long Nichirin Katana"
      : "Zenitsu Agatsuma — First Form: Thunderclap & Flash + Long Nichirin Katana",
    sourceLabel: "legeling/awesome-codex-pet (wangfan002)",
    w: dstW,
    h: dstH,
    scale: 3.0,
    marginX: 28.0,
    marginY: 20.0,
    idleCount: idlePicks.length,
    idleFps: 3.2,
    chargeCount: chargePicks.length,
    chargeFps: 9.0,
    burstCount: burstPicks.length,
    burstFps: 9.5,
    allForms,
    palette,
    indices,
    numFrames,
    fps: 9.0,
  };

  const glsl = generateInteractiveZenitsuGlsl(spec);
  const glslPath = join(PROJECT_ROOT, "shaders", "zenitsu.glsl");
  mkdirSync(dirname(glslPath), { recursive: true });
  writeFileSync(glslPath, glsl, "utf8");

  const pfxPath = join(PROJECT_ROOT, "assets", "zenitsu.pfx");
  const pfxBytes = writePfxBinary(pfxPath, spec);

  console.log(
    `Baked Zenitsu (5 Forms + Long Katana) -> zenitsu.glsl (${dstW}x${dstH}, ${numFrames}f, ${palette.length} colors, ${(Buffer.byteLength(glsl) / 1024).toFixed(1)} KB) | asset: zenitsu.pfx (${(pfxBytes / 1024).toFixed(1)} KB)`
  );
}

bakeZenitsu();
