// Ghostty Pixel-Art Cursor Shader — Arcane Starburst & Motes (patch-gg/pixelfx PAL.arcane)
// Crisp violet/white diamond sparkles, expanding pixel ring & orbiting arcane motes.

const float PX_SIZE  = 3.0;
const float DURATION = 0.42;

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// Exact patch-gg/pixelfx PAL.arcane ramp
vec3 arcaneRamp(float t) {
    if (t > 0.85) return vec3(1.000, 1.000, 1.000); // #ffffff
    if (t > 0.68) return vec3(0.925, 0.784, 1.000); // #ecc8ff
    if (t > 0.50) return vec3(0.776, 0.518, 1.000); // #c684ff
    if (t > 0.32) return vec3(0.604, 0.282, 0.925); // #9a48ec
    if (t > 0.16) return vec3(0.420, 0.173, 0.753); // #6b2cc0
    return vec3(0.282, 0.110, 0.533);               // #481c88
}

float sdSegment(vec2 p, vec2 a, vec2 b, out float projT) {
    vec2 pa = p - a;
    vec2 ba = b - a;
    float denom = max(dot(ba, ba), 0.0001);
    projT = clamp(dot(pa, ba) / denom, 0.0, 1.0);
    return length(pa - ba * projT);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 term = texture(iChannel0, uv);

    if (iFocus == 0 || iCursorVisible == 0) {
        fragColor = term;
        return;
    }

    float dt = iTime - iTimeCursorChange;
    if (dt < 0.0 || dt > DURATION) {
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

    bool hasPrev = (iPreviousCursor.z > 0.5 && iPreviousCursor.w > 0.5);
    float moveDist = hasPrev ? length(currCenter - prevCenter) : 0.0;
    bool validTrail = hasPrev && moveDist > 2.0 && moveDist < length(iResolution.xy) * 0.92;

    float pad = 54.0;
    vec2 bMin = validTrail ? min(currCenter, prevCenter) - pad : currCenter - pad;
    vec2 bMax = validTrail ? max(currCenter, prevCenter) + pad : currCenter + pad;
    if (fragCoord.x < bMin.x || fragCoord.x > bMax.x || fragCoord.y < bMin.y || fragCoord.y > bMax.y) {
        fragColor = term;
        return;
    }

    vec2 cell = floor(fragCoord / PX_SIZE);
    vec2 p = (cell + 0.5) * PX_SIZE;

    float prog = clamp(dt / DURATION, 0.0, 1.0);
    float life = 1.0 - prog;

    float bgDist = length(term.rgb - iBackgroundColor);
    float isBg = 1.0 - smoothstep(0.03, 0.14, bgDist);
    float textWeight = mix(0.30, 1.0, isBg);

    vec3 outCol = vec3(0.0);
    float hitAlpha = 0.0;

    // 1. Subtle glittering pixel ribbon along jump path
    if (validTrail) {
        float segT = 0.0;
        float dist = sdSegment(p, prevCenter, currCenter, segT);
        float w = mix(PX_SIZE * 0.4, PX_SIZE * 1.15, segT * life);
        // Dithered pixel dust trail (Bayer-style checkerboard)
        float checker = mod(cell.x + cell.y, 2.0);
        if (dist < w && (segT > 0.55 || checker > 0.5)) {
            outCol = arcaneRamp(0.35 + segT * 0.55 * life);
            hitAlpha = life * 0.72 * (0.35 + 0.65 * segT);
        }
    }

    // 2. Crisp 4-point pixel diamond pulse expanding around cursor on big moves (> 1 cell)
    vec2 relCell = cell - floor(currCenter / PX_SIZE);
    float manhattan = abs(relCell.x) + abs(relCell.y);
    float ringR = mix(2.0, 9.0, prog);
    if (moveDist > iCurrentCursor.z * 1.5 && abs(manhattan - ringR) < 0.7) {
        outCol = arcaneRamp(0.3 + life * 0.7);
        hitAlpha = max(hitAlpha, life * 0.8);
    }

    // 3. Swirling pixel arcane motes spiraling gently out
    float seed = floor(iTimeCursorChange * 60.0);
    for (int i = 0; i < 7; i++) {
        float fi = float(i);
        float r1 = hash12(vec2(seed + fi * 9.7, fi * 14.3));
        float r2 = hash12(vec2(fi * 27.1, seed + fi * 8.3));
        float ang = r1 * 6.2831853 + prog * mix(1.4, 3.0, r2);
        float rad = mix(6.0, 34.0, r2) * sqrt(prog);
        vec2 motePos = currCenter + vec2(cos(ang), sin(ang)) * rad;
        vec2 moteCell = floor(motePos / PX_SIZE);
        vec2 dc = abs(cell - moteCell);
        if (dc.x < 0.5 && dc.y < 0.5) {
            float ml = clamp(1.0 - prog * mix(0.8, 1.35, r2), 0.0, 1.0);
            if (ml > 0.05) {
                // Twinkle peak
                float tw = 0.5 + 0.5 * sin(iTime * 28.0 + fi * 2.3);
                outCol = arcaneRamp(mix(0.35, 1.0, ml * (0.6 + 0.4 * tw)));
                hitAlpha = max(hitAlpha, ml * 0.92);
            }
        }
    }

    float dHead = length(p - currCenter);
    float glowR = max(iCurrentCursor.w * 1.25, 24.0);
    if (dHead < glowR && isBg > 0.01) {
        float g = 1.0 - dHead / glowR;
        term.rgb = min(vec3(1.0), term.rgb + vec3(0.60, 0.28, 0.93) * (g * g * life * 0.24 * isBg));
    }

    vec3 finalRgb = mix(term.rgb, outCol, hitAlpha * textWeight);
    fragColor = vec4(finalRgb, term.a);
}
