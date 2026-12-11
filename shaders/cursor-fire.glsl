// Ghostty Pixel-Art Cursor Shader — Fire & Embers (patch-gg/pixelfx PAL.fire)
// Pure procedural GPU pixel art: ~0% overhead outside the tiny cursor bounding box.

const float PX_SIZE  = 3.0;   // Crisp pixel-art block size (Retina px)
const float DURATION = 0.38;  // Burst & trail lifetime in seconds

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

// Exact patch-gg/pixelfx PAL.fire ramp (hot white -> gold -> orange -> crimson -> ember)
vec3 fireRamp(float t) {
    if (t > 0.86) return vec3(1.000, 0.973, 0.839); // #fff8d6
    if (t > 0.70) return vec3(1.000, 0.886, 0.478); // #ffe27a
    if (t > 0.52) return vec3(1.000, 0.682, 0.208); // #ffae35
    if (t > 0.34) return vec3(0.949, 0.439, 0.122); // #f2701f
    if (t > 0.18) return vec3(0.800, 0.227, 0.102); // #cc3a1a
    return vec3(0.549, 0.114, 0.110);               // #8c1d1c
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

    // Fast bounding-box early exit (~98% of screen pixels return immediately!)
    float pad = 54.0;
    vec2 bMin = validTrail ? min(currCenter, prevCenter) - pad : currCenter - pad;
    vec2 bMax = validTrail ? max(currCenter, prevCenter) + pad : currCenter + pad;
    if (fragCoord.x < bMin.x || fragCoord.x > bMax.x || fragCoord.y < bMin.y || fragCoord.y > bMax.y) {
        fragColor = term;
        return;
    }

    // Snap fragment to crisp pixel-art grid
    vec2 cell = floor(fragCoord / PX_SIZE);
    vec2 p = (cell + 0.5) * PX_SIZE;

    float prog = clamp(dt / DURATION, 0.0, 1.0);
    float life = 1.0 - prog;

    // Preserve text legibility over foreground characters
    float bgDist = length(term.rgb - iBackgroundColor);
    float isBg = 1.0 - smoothstep(0.03, 0.14, bgDist);
    float textWeight = mix(0.32, 1.0, isBg);

    vec3 addCol = vec3(0.0);
    float hitAlpha = 0.0;

    // 1. Pixel-snapped fire ribbon connecting previous -> current cursor
    if (validTrail) {
        float segT = 0.0;
        float dist = sdSegment(p, prevCenter, currCenter, segT);
        // Trail fades from tail (segT=0) toward head (segT=1)
        float heat = clamp(segT * 0.65 + life * 0.55 - (1.0 - segT) * prog * 0.9, 0.0, 1.0);
        float halfWidth = mix(PX_SIZE * 0.55, max(iCurrentCursor.w * 0.30, PX_SIZE * 1.4), heat * life);
        // Subtle flame flicker offset
        float flick = (hash12(cell + floor(iTime * 18.0)) - 0.5) * PX_SIZE * 0.9;
        if (dist + flick < halfWidth && heat > 0.12) {
            float core = clamp(1.0 - dist / max(halfWidth, 0.001), 0.0, 1.0);
            float temp = clamp(heat * 0.75 + core * 0.35, 0.0, 1.0);
            addCol = fireRamp(temp);
            hitAlpha = clamp(life * 0.85 * (0.45 + 0.55 * segT), 0.0, 0.9);
        }
    }

    // 2. Deterministic pixel-art ember sparks bursting from the cursor with upward buoyancy/gravity
    float seed = floor(iTimeCursorChange * 60.0);
    for (int i = 0; i < 8; i++) {
        float fi = float(i);
        float r1 = hash12(vec2(seed + fi * 13.7, fi * 7.3));
        float r2 = hash12(vec2(fi * 19.1, seed + fi * 5.9));
        float ang = r1 * 6.2831853;
        float spd = mix(22.0, 68.0, r2) + min(moveDist * 0.25, 40.0);

        // Emit slightly along movement vector if jumping, else around current cursor
        vec2 emitOrigin = validTrail ? mix(prevCenter, currCenter, fract(r1 * 3.17)) : currCenter;
        vec2 vel = vec2(cos(ang), sin(ang)) * spd;
        // Embers rise upward (-Y in Ghostty Metal Y-down space) after initial burst
        vec2 sparkPos = emitOrigin + vel * dt + vec2(0.0, -38.0 * dt * dt);
        vec2 sparkCell = floor(sparkPos / PX_SIZE);

        vec2 dCell = abs(cell - sparkCell);
        if (dCell.x < 0.5 && dCell.y < 0.5) {
            float sparkLife = clamp(1.0 - prog * mix(0.85, 1.45, r2), 0.0, 1.0);
            if (sparkLife > 0.05) {
                addCol = fireRamp(sparkLife);
                hitAlpha = max(hitAlpha, sparkLife * 0.95);
            }
        }
    }

    // 3. Tiny warm pixel glow right around cursor head during movement
    float dHead = length(p - currCenter);
    float glowRadius = max(iCurrentCursor.w * 1.15, 22.0);
    if (dHead < glowRadius && isBg > 0.01) {
        float g = (1.0 - dHead / glowRadius);
        term.rgb = min(vec3(1.0), term.rgb + vec3(0.95, 0.42, 0.12) * (g * g * life * 0.22 * isBg));
    }

    vec3 finalRgb = mix(term.rgb, addCol, hitAlpha * textWeight);
    fragColor = vec4(finalRgb, term.a);
}
