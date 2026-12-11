// Ghostty Pixel-Art Ambient Shader — Cinematic Pixel Storm
// Inspired directly by patch-gg/pixelfx weather/storm.js:
//   * Churning Bayer-dithered pixel storm clouds along top edge with internal sheet lightning
//   * Periodic forked sky-to-floor lightning strikes (double-flash flicker + branches + floor sparks)
//   * 3-layer wind-slanted pixel rain dynamically illuminated by lightning flashes
//   * Wet floor splash crowns, expanding pixel ripples & subtle ground mist
// Calibrated for Ghostty macOS Metal (Y-down: fragCoord.y=0 at top, iResolution.y at bottom).
// 100% background-only via iBackgroundColor — terminal text stays razor-sharp!

const float PX_SIZE = 3.0;
const float CYCLE   = 7.4;

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    p *= p + p;
    return fract(p);
}

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// 4x4 ordered Bayer matrix (0..1) for authentic pixel-art dithering
float bayer4(vec2 cell) {
    int x = int(mod(cell.x, 4.0));
    int y = int(mod(cell.y, 4.0));
    int idx = (y << 2) | x;
    if (idx == 0)  return  0.5 / 16.0;
    if (idx == 1)  return  8.5 / 16.0;
    if (idx == 2)  return  2.5 / 16.0;
    if (idx == 3)  return 10.5 / 16.0;
    if (idx == 4)  return 12.5 / 16.0;
    if (idx == 5)  return  4.5 / 16.0;
    if (idx == 6)  return 14.5 / 16.0;
    if (idx == 7)  return  6.5 / 16.0;
    if (idx == 8)  return  3.5 / 16.0;
    if (idx == 9)  return 11.5 / 16.0;
    if (idx == 10) return  1.5 / 16.0;
    if (idx == 11) return  9.5 / 16.0;
    if (idx == 12) return 15.5 / 16.0;
    if (idx == 13) return  7.5 / 16.0;
    if (idx == 14) return 13.5 / 16.0;
    return 5.5 / 16.0;
}

// Double-flash lightning stroke envelope modeled after patch-gg/pixelfx weather/storm.js
float strokeEnvelope(float dt, bool isRestrike) {
    if (dt < 0.0) return 0.0;
    int f = int(floor(dt * 24.0));
    if (!isRestrike) {
        if (f == 0) return 1.00;
        if (f == 1) return 0.58;
        if (f == 2) return 0.94;
        if (f == 3) return 0.42;
        if (f == 4) return 0.68;
        if (f == 5) return 0.24;
        if (f == 6) return 0.10;
        return 0.0;
    } else {
        if (f == 0) return 0.90;
        if (f == 1) return 0.46;
        if (f == 2) return 0.78;
        if (f == 3) return 0.30;
        if (f == 4) return 0.12;
        return 0.0;
    }
}

float sheetEnvelope(float t, float t0) {
    float a = t - t0;
    if (a < 0.0 || a > 0.85) return 0.0;
    float p1 = exp(-pow((a - 0.09) / 0.055, 2.0));
    float p2 = exp(-pow((a - 0.30) / 0.095, 2.0));
    float tail = (a > 0.30) ? exp(-(a - 0.30) * 6.0) * 0.45 : 0.0;
    float flick = (mod(floor(a * 28.0), 3.0) < 0.5) ? 0.76 : 1.0;
    return min(1.0, (0.72 * p1 + p2 + tail) * flick);
}

// Jagged piecewise-linear lightning path X coordinate as a function of normalized height u (0..1)
float boltPathX(float u, float xTop, float xBot, float seed) {
    const float SEGS = 14.0;
    float pos = clamp(u, 0.0, 1.0) * SEGS;
    float idx = floor(pos);
    float frc = fract(pos);
    float n0 = (hash12(vec2(idx, seed)) - 0.5) * 2.0;
    float n1 = (hash12(vec2(idx + 1.0, seed)) - 0.5) * 2.0;
    // Pin endpoints cleanly while letting middle zigzag dramatically
    float env0 = sin((idx / SEGS) * 3.14159265);
    float env1 = sin(((idx + 1.0) / SEGS) * 3.14159265);
    float jag = mix(n0 * env0, n1 * env1, frc) * 22.0;
    return mix(xTop, xBot, u) + jag;
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 term = texture(iChannel0, uv);

    // FAST EARLY EXIT for every text/UI foreground pixel — terminal code stays 100% sharp!
    float bgDist = length(term.rgb - iBackgroundColor);
    if (bgDist > 0.085) {
        fragColor = term;
        return;
    }
    float bgMask = 1.0 - smoothstep(0.02, 0.085, bgDist);

    vec2 cell = floor(fragCoord / PX_SIZE);
    float cols = floor(iResolution.x / PX_SIZE);
    float rows = floor(iResolution.y / PX_SIZE);
    float fromBottom = rows - cell.y;
    float dith = bayer4(cell);

    // Storm event clock
    float cycleId = floor(iTime / CYCLE);
    float ct = mod(iTime, CYCLE);

    // Strike timing inside each 7.4s storm cycle:
    //   [2.05..2.32] stepped leader creeping down
    //   [2.32..2.62] main bolt stroke
    //   [2.64..2.88] restrike echo down the same ionized channel
    //   [4.95..5.80] sheet lightning glowing inside clouds on left/center
    //   [0.55..1.05] distant cloud flicker
    float leaderProg = (ct > 2.05 && ct < 2.34) ? clamp((ct - 2.05) / 0.27, 0.0, 1.0) : 0.0;
    float f1 = strokeEnvelope(ct - 2.32, false);
    float f2 = strokeEnvelope(ct - 2.64, true);
    float strikeFlash = max(f1, f2);
    float sheetFlash  = sheetEnvelope(ct, 4.95);
    float farFlash    = sheetEnvelope(ct, 0.55) * 0.45;
    float totalFlash  = max(strikeFlash, max(sheetFlash * 0.65, farFlash));

    // Strike horizontal anchor (favors right/mid-right open space so left-aligned code stays calm)
    float rPos = hash11(cycleId * 17.31 + 3.7);
    float boltXTop = floor(cols * mix(0.46, 0.84, rPos));
    float boltXBot = boltXTop + floor((hash11(cycleId * 29.1 + 1.1) - 0.5) * 30.0);
    float boltSeed = cycleId * 13.7 + 5.0;
    float sheetX   = floor(cols * mix(0.18, 0.62, hash11(cycleId * 41.9 + 9.2)));

    // Palette colors from patch-gg/pixelfx weather/storm.js
    vec3 colCloudDark  = vec3(0.055, 0.051, 0.110); // #0e0d1c
    vec3 colCloudMid   = vec3(0.130, 0.125, 0.235); // #21203c
    vec3 colCloudLit   = vec3(0.310, 0.365, 0.549); // #4f5d8c
    vec3 colCloudRim   = vec3(0.545, 0.680, 0.920); // #8badeb
    vec3 colBoltHalo   = vec3(0.282, 0.208, 0.761); // #4835c2
    vec3 colBoltBody   = vec3(0.471, 0.722, 1.000); // #78b8ff
    vec3 colBoltCore   = vec3(1.000, 1.000, 1.000); // #ffffff

    vec3 outRgb = term.rgb;

    // -------------------------------------------------------------------------
    // 1. Subtle Atmospheric Sky Flash Glow (background-only, soft & eye-friendly)
    // -------------------------------------------------------------------------
    if (totalFlash > 0.02) {
        float srcX = (strikeFlash >= sheetFlash * 0.65) ? mix(boltXTop, boltXBot, 0.4) : sheetX;
        float dx = abs(cell.x - srcX) / max(cols * 0.65, 1.0);
        float dy = cell.y / max(rows, 1.0);
        float falloff = pow(max(0.0, 1.0 - dx), 1.8) * mix(1.0, 0.45, dy);
        float skyGlow = (strikeFlash * 0.16 + sheetFlash * 0.11 + farFlash * 0.06) * (0.25 + 0.75 * falloff);
        outRgb = min(vec3(1.0), outRgb + vec3(0.36, 0.48, 0.92) * skyGlow * bgMask);
    }

    // -------------------------------------------------------------------------
    // 2. Churning Pixel-Art Storm Cloud Deck along the TOP edge (rows 0..30)
    // -------------------------------------------------------------------------
    if (cell.y < 32.0) {
        float drift1 = iTime * 4.0;
        float drift2 = iTime * 2.2;

        // Two overlapping billowing pixel cloud layers
        float x1 = (cell.x - drift1) * 0.055;
        float billowBack = 15.0
            + 5.5 * sin(x1 * 1.3 + 0.5)
            + 3.5 * sin(x1 * 2.9 - 1.1)
            + 2.0 * cos(x1 * 5.3 + 2.0);

        float x2 = (cell.x - drift2) * 0.075;
        float billowFront = 9.5
            + 4.5 * sin(x2 * 1.1 + 2.4)
            + 3.0 * cos(x2 * 2.6 + 0.7)
            + 1.8 * sin(x2 * 4.8);

        // Local internal cloud illumination from bolt root + sheet lightning
        float dBolt  = length(vec2((cell.x - boltXTop) * 0.8, (cell.y - 8.0) * 1.9)) / 58.0;
        float dSheet = length(vec2((cell.x - sheetX) * 0.7, (cell.y - 10.0) * 1.8)) / 68.0;
        float cloudLit = 0.0;
        if (dBolt < 1.0)  cloudLit += (strikeFlash + leaderProg * 0.35) * (1.0 - dBolt) * (1.0 - dBolt);
        if (dSheet < 1.0) cloudLit += (sheetFlash + farFlash) * (1.0 - dSheet) * (1.0 - dSheet);
        cloudLit = clamp(cloudLit, 0.0, 1.0);

        // Dithered jagged pixel cloud boundary
        float edgeNoise = (hash12(vec2(floor(cell.x * 0.5), floor(cell.y * 0.5))) - 0.5) * 1.8;
        float backDepth  = billowBack  + edgeNoise - cell.y;
        float frontDepth = billowFront + edgeNoise - cell.y;

        if (backDepth > 0.0) {
            float alpha = clamp(backDepth / 5.0, 0.0, 1.0);
            if (alpha > dith * 0.92) {
                bool isRim = (backDepth < 2.2);
                vec3 cCol = (frontDepth > 0.0) ? colCloudDark : colCloudMid;
                if (isRim) cCol = mix(colCloudMid, colCloudLit, 0.55 + cloudLit * 0.45);
                if (cloudLit > 0.06) {
                    // Internal lightning illuminates cloud billows from inside
                    float inner = clamp(cloudLit * (0.65 + 0.35 * sin(cell.x * 0.25 + cell.y * 0.35)), 0.0, 1.0);
                    cCol = mix(cCol, isRim ? colBoltBody : colCloudRim, inner * 0.85);
                }
                float blendK = mix(0.42, 0.76, cloudLit) * bgMask;
                outRgb = mix(outRgb, cCol, blendK);
            }
        }
    }

    // -------------------------------------------------------------------------
    // 3. Forked Pixel-Art Lightning Strike (Sky -> Wet Floor) + Ground Sparks
    // -------------------------------------------------------------------------
    bool boltActive = (strikeFlash > 0.02 || leaderProg > 0.02);
    if (boltActive) {
        float minBx = min(boltXTop, boltXBot) - 42.0;
        float maxBx = max(boltXTop, boltXBot) + 42.0;
        if (cell.x >= minBx && cell.x <= maxBx) {
            float startY = 8.0;
            float endY   = rows - 2.0;
            float u = (cell.y - startY) / max(endY - startY, 1.0);
            float maxU = (strikeFlash > 0.02) ? 1.0 : leaderProg * 0.85;

            if (u >= 0.0 && u <= maxU) {
                // Emerge organically from inside the storm cloud belly instead of a flat top cut
                float cloudFade = smoothstep(0.0, 0.055, u);
                float intensity = ((strikeFlash > 0.02) ? strikeFlash : (0.35 * (0.6 + 0.4 * sin(iTime * 60.0)))) * cloudFade;
                // Slight horizontal channel jitter during flicker frames
                float jSeed = boltSeed + floor(iTime * 24.0) * 0.03;
                float mainX = boltPathX(u, boltXTop, boltXBot, boltSeed) + (hash12(vec2(floor(u * 16.0), jSeed)) - 0.5) * 1.4;
                float dMain = abs(cell.x - mainX);

                // Fork Branch 1 (splits left at u = 0.28..0.64)
                float dBranch = 999.0;
                if (u >= 0.28 && u <= 0.64 && strikeFlash > 0.12) {
                    float bu = (u - 0.28) / 0.36;
                    float rootX = boltPathX(0.28, boltXTop, boltXBot, boltSeed);
                    float bx = rootX - bu * 26.0 + (hash12(vec2(floor(bu * 6.0), boltSeed + 31.0)) - 0.5) * 8.0 * sin(bu * 3.14159);
                    dBranch = min(dBranch, abs(cell.x - bx) + bu * 0.55);
                }
                // Fork Branch 2 (splits right at u = 0.46..0.80)
                if (u >= 0.46 && u <= 0.80 && strikeFlash > 0.18) {
                    float bu = (u - 0.46) / 0.34;
                    float rootX = boltPathX(0.46, boltXTop, boltXBot, boltSeed);
                    float bx = rootX + bu * 22.0 + (hash12(vec2(floor(bu * 6.0), boltSeed + 67.0)) - 0.5) * 7.0 * sin(bu * 3.14159);
                    dBranch = min(dBranch, abs(cell.x - bx) + bu * 0.6);
                }

                float d = min(dMain, dBranch + 0.45);
                float thickness = (strikeFlash > 0.02) ? mix(0.85, 1.45, intensity) : 0.65;

                // Crisp pixel-art Halo -> Body -> White-Hot Core inking!
                if (d < thickness) {
                    outRgb = mix(outRgb, colBoltCore, clamp(intensity * 0.96, 0.0, 0.96) * bgMask);
                } else if (d < thickness + 1.5) {
                    outRgb = mix(outRgb, colBoltBody, clamp(intensity * 0.78, 0.0, 0.82) * bgMask);
                } else if (d < thickness + 4.5) {
                    float h = 1.0 - (d - thickness - 1.5) / 3.0;
                    outRgb = min(vec3(1.0), outRgb + colBoltHalo * (h * intensity * 0.45 * bgMask));
                }
            }
        }
    }

    // Impact sparks & electric ground shockwave at bolt landing point (t in [2.32 .. 3.10])
    float impDt = ct - 2.32;
    if (impDt >= 0.0 && impDt < 0.72 && fromBottom < 26.0 && abs(cell.x - boltXBot) < 42.0) {
        float impLife = 1.0 - impDt / 0.72;
        // Expanding elliptical floor shock ring
        vec2 dp = vec2((cell.x - boltXBot) * 0.42, (fromBottom - 2.0) * 1.5);
        float r = length(dp);
        float ringR = impDt * 24.0;
        if (abs(r - ringR) < 0.85 && impLife > 0.1) {
            vec3 rc = (impLife > 0.55) ? colBoltCore : colBoltBody;
            outRgb = mix(outRgb, rc, impLife * 0.78 * bgMask);
        }
        // Bright impact point flash
        if (impDt < 0.24 && r < 4.5) {
            float fl = (1.0 - impDt / 0.24) * (1.0 - r / 4.5);
            outRgb = min(vec3(1.0), outRgb + colBoltBody * (fl * 0.85 * bgMask));
        }
        // 6 bouncing pixel impact sparks flying up (-Y) with a gentle breeze drift
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float vx = (hash12(vec2(boltSeed, fi * 7.1)) - 0.45) * 42.0;
            float vy = -mix(14.0, 34.0, hash12(vec2(fi * 11.3, boltSeed)));
            vec2 sp = vec2(boltXBot + vx * impDt, (rows - 2.0) + vy * impDt + 48.0 * impDt * impDt);
            vec2 sd = abs(cell - floor(sp));
            if (sd.x < 0.5 && sd.y < 0.5 && sp.y < rows) {
                vec3 sc = (impLife > 0.55) ? colBoltCore : colBoltBody;
                outRgb = mix(outRgb, sc, impLife * 0.92 * bgMask);
            }
        }
    }

    // -------------------------------------------------------------------------
    // 4. Gentle Wind-Slanted Parallax Pixel Rain (3 depths, lit by lightning!)
    // -------------------------------------------------------------------------
    vec3 rainAdd = vec3(0.0);
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer);
        float speed = mix(24.0, 52.0, fl * 0.5);
        float density = mix(0.020, 0.011, fl * 0.5);
        float streakLen = mix(3.0, 7.0, fl * 0.5);
        float slant = 0.28; // calm poetic rain slant

        float sx = floor(cell.x - cell.y * slant + fl * 37.0);
        float sy = cell.y - floor(iTime * speed);

        float slotH = 36.0 + fl * 14.0;
        float slotId = floor(sy / slotH);
        float inSlot = mod(sy, slotH);

        float rnd = hash12(vec2(sx, slotId + fl * 113.0));
        if (rnd < density) {
            float dropStart = floor(hash12(vec2(slotId, sx + fl * 59.0)) * (slotH - streakLen));
            if (inSlot >= dropStart && inSlot < dropStart + streakLen) {
                float head = (inSlot - dropStart + 1.0) / streakLen;
                vec3 baseRain = mix(vec3(0.145, 0.255, 0.455), vec3(0.471, 0.722, 0.960), head);
                if (layer == 2 && head > 0.72) baseRain = vec3(0.769, 0.925, 1.000);
                vec3 litRain = mix(baseRain, vec3(0.85, 0.95, 1.0), totalFlash * 0.72);
                float strength = mix(0.20, 0.46, fl * 0.5) * (0.42 + 0.58 * head) * (1.0 + totalFlash * 0.55);
                rainAdd = max(rainAdd, litRain * strength);
            }
        }
    }

    // -------------------------------------------------------------------------
    // 4b. Occasional Gentle Anime Breeze (sweeping S-ribbon + airy spiral curl)
    //     Appears softly once every ~8.5s for ~2.6s, then leaves the sky calm.
    // -------------------------------------------------------------------------
    const float WIND_CYCLE = 8.5;
    const float WIND_DUR   = 2.6;
    float wCycle = floor((iTime + 6.8) / WIND_CYCLE); // starts gently ~1.7s after opening
    float wT     = mod(iTime + 6.8, WIND_CYCLE);

    if (wT < WIND_DUR) {
        float p = wT / WIND_DUR; // 0..1 lifetime of this single gentle breeze
        // Brush-like anime draw-in (headU) and graceful fade-out (tailU)
        float headU = smoothstep(0.0, 0.68, p);
        float tailU = smoothstep(0.30, 1.0, p);

        // Deterministic soft path across the terminal (changes altitude & curve each breeze)
        float rA = hash11(wCycle * 23.7 + 1.9);
        float rB = hash11(wCycle * 41.3 + 5.7);
        float xStart = floor(cols * mix(0.06, 0.22, rA));
        float xEnd   = floor(cols * mix(0.68, 0.90, rB));
        float spanX  = max(xEnd - xStart, 40.0);
        float baseY  = floor(rows * mix(0.28, 0.72, hash11(wCycle * 13.1 + 9.4)));
        float ampY   = mix(6.0, 12.0, rA) * ((hash11(wCycle * 7.7) > 0.5) ? 1.0 : -1.0);
        float tiltY  = mix(-18.0, -6.0, rB); // gently rises like a light anime breeze

        // Fast Y-band early exit so pixels far from this breeze do zero extra math
        if (cell.y >= baseY - 46.0 && cell.y <= baseY + 34.0) {
            float u = (cell.x - xStart) / spanX;
            vec3 breezeCol = mix(vec3(0.64, 0.80, 0.96), vec3(0.92, 0.97, 1.0), 0.35 + totalFlash * 0.45);
            float breezeAlpha = 0.0;

            // Main sweeping S-curve ribbon (C1 horizontal tangent at u = mainEnd -> seamless spiral join!)
            float mainEnd = 0.80;
            if (u >= 0.0 && u <= mainEnd && u >= tailU && u <= headU) {
                float s = u / mainEnd;
                float yCurve = baseY
                    + (0.5 - 0.5 * cos(s * 3.14159265)) * tiltY
                    + sin(s * 6.2831853) * (1.0 - s) * (1.0 - s) * ampY;
                float dy = abs(cell.y - floor(yCurve + 0.5));
                if (dy < 0.6) {
                    float segFade = smoothstep(tailU, tailU + 0.12, u) * smoothstep(headU, headU - 0.08, u);
                    if (segFade > 0.12 && (segFade > 0.34 || segFade > dith)) {
                        breezeAlpha = max(breezeAlpha, segFade * 0.36);
                    }
                }
            }

            // Delicate companion wisp gliding softly 7px below the main ribbon
            float u2 = u + 0.05;
            if (u2 >= 0.08 && u2 <= 0.68 && u2 >= tailU + 0.05 && u2 <= headU - 0.05) {
                float s2 = u2 / mainEnd;
                float yWisp = baseY + 7.0
                    + (0.5 - 0.5 * cos(s2 * 3.14159265)) * tiltY
                    + sin(s2 * 6.2831853) * (1.0 - s2) * (1.0 - s2) * (ampY * 0.85);
                if (abs(cell.y - floor(yWisp + 0.5)) < 0.6) {
                    float wFade = smoothstep(tailU + 0.05, tailU + 0.18, u2) * smoothstep(headU - 0.05, headU - 0.15, u2);
                    if (wFade > 0.18 && (wFade > 0.42 || wFade > dith)) {
                        breezeAlpha = max(breezeAlpha, wFade * 0.20);
                    }
                }
            }

            // Iconic anime airy spiral curl peeling seamlessly off the horizontal join point (u = 0.80..1.0)
            if (headU > mainEnd && tailU < 0.99) {
                float joinX = xStart + mainEnd * spanX;
                float joinY = baseY + tiltY; // exact value of yCurve at s = 1.0!
                float curlR = 9.5;
                vec2 curlC = vec2(joinX, joinY - curlR);
                vec2 d = cell - curlC;
                float r = length(d);

                if (r >= 1.5 && r <= curlR + 1.5) {
                    float ang = atan(d.x, d.y); // 0 at bottom tangent, +PI/2 at right, PI at top
                    if (ang < 0.0) ang += 6.2831853;

                    const float MAX_THETA = 8.48; // ~1.35 graceful inward turns
                    for (int turn = 0; turn < 2; turn++) {
                        float th = ang + float(turn) * 6.2831853;
                        if (th <= MAX_THETA) {
                            float s = th / MAX_THETA;
                            float uSpiral = mix(mainEnd, 1.0, s);
                            if (uSpiral >= tailU && uSpiral <= headU) {
                                float expectedR = mix(curlR, 2.0, s);
                                if (abs(r - expectedR) < 0.70) {
                                    float cFade = smoothstep(tailU, tailU + 0.09, uSpiral)
                                                * smoothstep(headU, headU - 0.06, uSpiral)
                                                * (1.0 - s * 0.35);
                                    if (cFade > 0.10 && (cFade > 0.30 || cFade > dith)) {
                                        breezeAlpha = max(breezeAlpha, cFade * 0.36);
                                    }
                                }
                            }
                        }
                    }
                }
            }

            if (breezeAlpha > 0.01) {
                rainAdd = max(rainAdd, breezeCol * (breezeAlpha * (1.0 + totalFlash * 0.40)));
            }
        }
    }

    // -------------------------------------------------------------------------
    // 5. Wet Floor Puddle Ripples, Crown Splashes & Subtle Drifting Mist
    // -------------------------------------------------------------------------
    if (fromBottom >= 0.0 && fromBottom < 14.0) {
        // Gentle Bayer-dithered low floor mist
        float mistWave = 0.5 + 0.5 * sin(cell.x * 0.06 - iTime * 1.6 + sin(cell.x * 0.02));
        float mistH = (1.0 - fromBottom / 14.0) * (0.45 + 0.55 * mistWave);
        if (mistH > dith * 1.35) {
            vec3 mistCol = mix(vec3(0.15, 0.20, 0.36), colBoltBody, totalFlash * 0.45);
            rainAdd = max(rainAdd, mistCol * (0.14 + totalFlash * 0.14));
        }

        // Expanding ripples + tiny crown splash beads kicking upward
        float bucket = floor(cell.x / 16.0);
        float phase = iTime * 1.85 + hash12(vec2(bucket, 7.0)) * 5.0;
        float cyc = floor(phase);
        float t = fract(phase);
        float cx = bucket * 16.0 + 3.0 + floor(hash12(vec2(bucket, cyc)) * 10.0);
        float cy = 2.0 + floor(hash12(vec2(cyc, bucket + 3.0)) * 6.0);

        vec2 dp = vec2((cell.x - cx) * 0.55, (fromBottom - cy) * 1.6);
        float r = length(dp);
        float ringR = t * 4.8;
        if (abs(r - ringR) < 0.65 && t < 0.72) {
            float fade = (1.0 - t / 0.72) * (0.50 + totalFlash * 0.35);
            rainAdd = max(rainAdd, mix(vec3(0.471, 0.800, 0.957), colBoltCore, totalFlash * 0.5) * fade);
        }
        if (t < 0.22) {
            float st = t / 0.22;
            float arcY = cy + floor(sin(st * 3.14159) * 3.2);
            float spreadX = floor(1.0 + st * 2.5);
            if (abs(fromBottom - arcY) < 0.5 && (abs(cell.x - (cx - spreadX)) < 0.5 || abs(cell.x - (cx + spreadX)) < 0.5)) {
                rainAdd = max(rainAdd, vec3(0.769, 0.925, 1.000) * (1.0 - st) * 0.85);
            }
        }
    }

    outRgb = min(vec3(1.0), outRgb + rainAdd * bgMask);
    fragColor = vec4(outRgb, term.a);
}
