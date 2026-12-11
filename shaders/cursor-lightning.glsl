// Ghostty Pixel-Art Cursor Shader — Electric Storm Arc & Forked Zap (patch-gg/pixelfx PAL.electric)
// Upgraded with:
//   * Jagged pixel-art lightning arc between previous & current cursor
//   * Forked mini-branch & electric shock ring on wide cursor jumps (> 70px)
//   * 8 crisp micro-zap sparks + subtle static crackle along the active focused cursor

const float PX_SIZE  = 3.0;
const float DURATION = 0.32;

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// Exact patch-gg/pixelfx PAL.electric ramp
vec3 electricRamp(float t) {
    if (t > 0.80) return vec3(1.000, 1.000, 1.000); // #ffffff
    if (t > 0.58) return vec3(0.784, 0.941, 1.000); // #c8f0ff
    if (t > 0.36) return vec3(0.486, 0.784, 1.000); // #7cc8ff
    if (t > 0.18) return vec3(0.247, 0.549, 1.000); // #3f8cff
    return vec3(0.145, 0.314, 0.816);               // #2550d0
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 term = texture(iChannel0, uv);

    if (iFocus == 0 || iCursorVisible == 0) {
        fragColor = term;
        return;
    }

    vec2 currCenter = vec2(
        iCurrentCursor.x + iCurrentCursor.z * 0.5,
        iCurrentCursor.y - iCurrentCursor.w * 0.5
    );
    vec2 prevCenter = vec2(
        iPreviousCursor.x + iPreviousCursor.z * 0.5,
        iPreviousCursor.y - iPreviousCursor.w * 0.5
    );

    float dt = iTime - iTimeCursorChange;
    bool activeMove = (dt >= 0.0 && dt <= DURATION);

    bool hasPrev = (iPreviousCursor.z > 0.5 && iPreviousCursor.w > 0.5);
    float moveDist = hasPrev ? length(currCenter - prevCenter) : 0.0;
    bool validArc = activeMove && hasPrev && moveDist > 3.0 && moveDist < length(iResolution.xy) * 0.92;

    // Fast bounding-box early exit (~98% of screen pixels return immediately!)
    float pad = activeMove ? 64.0 : 22.0;
    vec2 bMin = validArc ? min(currCenter, prevCenter) - pad : currCenter - pad;
    vec2 bMax = validArc ? max(currCenter, prevCenter) + pad : currCenter + pad;
    if (fragCoord.x < bMin.x || fragCoord.x > bMax.x || fragCoord.y < bMin.y || fragCoord.y > bMax.y) {
        fragColor = term;
        return;
    }

    vec2 cell = floor(fragCoord / PX_SIZE);
    vec2 p = (cell + 0.5) * PX_SIZE;

    float bgDist = length(term.rgb - iBackgroundColor);
    float isBg = 1.0 - smoothstep(0.03, 0.14, bgDist);
    float textWeight = mix(0.32, 1.0, isBg);

    vec3 outCol = vec3(0.0);
    float hitAlpha = 0.0;

    // 0. Subtle idle static-charge micro-spark right on cursor edge (background pixels only)
    if (!activeMove) {
        float idleTick = floor(iTime * 10.0);
        float trigger = hash12(vec2(idleTick, 91.3));
        if (trigger > 0.72 && isBg > 0.2) {
            float a = hash12(vec2(idleTick, 17.7)) * 6.2831853;
            vec2 sp = currCenter + vec2(cos(a) * (iCurrentCursor.z * 0.8 + 4.0), sin(a) * (iCurrentCursor.w * 0.6 + 3.0));
            vec2 sc = floor(sp / PX_SIZE);
            if (abs(cell.x - sc.x) < 0.5 && abs(cell.y - sc.y) < 0.5) {
                outCol = electricRamp(0.75);
                hitAlpha = 0.65 * isBg;
            }
        }
        vec3 finalIdle = mix(term.rgb, outCol, hitAlpha);
        fragColor = vec4(finalIdle, term.a);
        return;
    }

    float prog = clamp(dt / DURATION, 0.0, 1.0);
    float life = 1.0 - prog;

    // 1. Jagged pixel lightning bolt (+ forked mini-branch on wide jumps!)
    if (validArc) {
        vec2 ab = currCenter - prevCenter;
        float len = max(length(ab), 1.0);
        vec2 dir = ab / len;
        vec2 perp = vec2(-dir.y, dir.x);

        float along = dot(p - prevCenter, dir);
        float t = clamp(along / len, 0.0, 1.0);
        float side = dot(p - prevCenter, perp);

        float tick = floor(iTime * 24.0) + floor(iTimeCursorChange * 30.0);
        float segs = clamp(floor(len / 18.0), 3.0, 14.0);
        float sPos = t * segs;
        float sIdx = floor(sPos);
        float sFrac = fract(sPos);
        float n0 = (hash12(vec2(sIdx, tick)) - 0.5) * 2.0;
        float n1 = (hash12(vec2(sIdx + 1.0, tick)) - 0.5) * 2.0;
        float env = sin(t * 3.14159265);
        float amp = clamp(len * 0.14, 6.0, 24.0) * env;
        float boltOffset = mix(n0, n1, sFrac) * amp;

        float distToBolt = abs(side - boltOffset);

        // Forked mini-branch splitting off midpoint on wide cursor jumps (> 70px)
        float distBranch = 999.0;
        if (len > 70.0 && t >= 0.42 && t <= 0.78) {
            float bt = (t - 0.42) / 0.36;
            float branchDir = (hash12(vec2(tick, 41.0)) > 0.5) ? 1.0 : -1.0;
            float branchOff = boltOffset + branchDir * bt * clamp(len * 0.12, 12.0, 32.0)
                + (hash12(vec2(floor(bt * 4.0), tick + 7.0)) - 0.5) * 8.0 * bt;
            distBranch = abs(side - branchOff) + bt * PX_SIZE * 0.4;
        }

        float dMin = min(distToBolt, distBranch + PX_SIZE * 0.25);
        if (along >= -PX_SIZE && along <= len + PX_SIZE) {
            if (dMin <= PX_SIZE * 0.85) {
                outCol = electricRamp(0.95 * life + 0.15);
                hitAlpha = clamp(life * 1.15, 0.0, 0.96);
            } else if (dMin <= PX_SIZE * 2.15) {
                outCol = electricRamp(0.35 * life);
                hitAlpha = clamp(life * 0.58, 0.0, 0.68);
            }
        }
    }

    // 2. Crisp pixel electric shock ring around landing cursor on wide jumps (> 45px)
    if (moveDist > 45.0) {
        vec2 relC = cell - floor(currCenter / PX_SIZE);
        float distC = length(relC);
        float ringR = mix(2.0, 10.5, prog);
        if (abs(distC - ringR) < 0.72) {
            outCol = electricRamp(0.35 + life * 0.65);
            hitAlpha = max(hitAlpha, life * 0.76);
        }
    }

    // 3. 8 crisp electric micro-zaps radiating around current cursor
    float seed = floor(iTimeCursorChange * 60.0);
    for (int i = 0; i < 8; i++) {
        float fi = float(i);
        float r1 = hash12(vec2(seed + fi * 17.3, fi * 11.1));
        float r2 = hash12(vec2(fi * 23.7, seed + fi * 3.1));
        float ang = r1 * 6.2831853;
        float dist = mix(8.0, 44.0, r2) * (0.22 + 0.78 * prog);
        vec2 zapPos = currCenter + vec2(cos(ang), sin(ang)) * dist;
        vec2 zapCell = floor(zapPos / PX_SIZE);
        vec2 dc = abs(cell - zapCell);
        if (dc.x < 0.5 && dc.y < 0.5) {
            float sl = clamp(1.0 - prog * mix(0.85, 1.35, r2), 0.0, 1.0);
            if (sl > 0.05) {
                outCol = electricRamp(0.35 + sl * 0.65);
                hitAlpha = max(hitAlpha, sl * 0.95);
            }
        }
    }

    // 4. Electric cyan glow flash at cursor head
    float dHead = length(p - currCenter);
    float glowR = max(iCurrentCursor.w * 1.3, 26.0);
    if (dHead < glowR && isBg > 0.01) {
        float g = 1.0 - dHead / glowR;
        term.rgb = min(vec3(1.0), term.rgb + vec3(0.25, 0.65, 1.0) * (g * g * life * 0.28 * isBg));
    }

    vec3 finalRgb = mix(term.rgb, outCol, hitAlpha * textWeight);
    fragColor = vec4(finalRgb, term.a);
}
