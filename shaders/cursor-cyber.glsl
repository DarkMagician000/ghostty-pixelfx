// Ghostty Pixel-Art Cursor Shader — Cyber Neon Split & Glitch Sparks (patch-gg/pixelfx PAL.cyber + PAL.neon)
// Ultra-crisp twin cyan/magenta pixel afterimages and horizontal scanline sparks.

const float PX_SIZE  = 3.0;
const float DURATION = 0.30;

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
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

    float pad = 48.0;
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
    float textWeight = mix(0.28, 1.0, isBg);

    vec3 cyberCyan = vec3(0.298, 0.910, 0.847);    // #4ce8d8
    vec3 cyberBright = vec3(0.706, 1.000, 0.941);  // #b4fff0
    vec3 neonPink  = vec3(0.961, 0.235, 0.820);    // #f53cd1

    vec3 outCol = vec3(0.0);
    float hitAlpha = 0.0;

    // 1. Twin chromatic-split stepped pixel afterimages along path
    if (validTrail) {
        vec2 halfSize = max(iCurrentCursor.zw * 0.45, vec2(PX_SIZE, PX_SIZE * 2.0));
        for (int s = 1; s <= 4; s++) {
            float t = float(s) / 5.0;
            vec2 ghostPos = mix(prevCenter, currCenter, t);
            float rowJitter = (hash12(vec2(cell.y, floor(iTime * 30.0) + float(s))) - 0.5) * 6.0 * life;

            // Cyan ghost shifted slightly left, magenta shifted right
            vec2 dCyan = abs(p - (ghostPos + vec2(-PX_SIZE + rowJitter, 0.0)));
            vec2 dPink = abs(p - (ghostPos + vec2( PX_SIZE + rowJitter, 0.0)));

            // Scanline mask for authentic retro CRT hologram feel
            float scan = mod(cell.y, 2.0);
            if (dCyan.x < halfSize.x && dCyan.y < halfSize.y && scan < 0.5) {
                outCol = mix(cyberCyan, cyberBright, t);
                hitAlpha = max(hitAlpha, life * t * 0.65);
            }
            if (dPink.x < halfSize.x && dPink.y < halfSize.y && scan >= 0.5) {
                outCol = neonPink;
                hitAlpha = max(hitAlpha, life * t * 0.55);
            }
        }
    }

    // 2. Crisp horizontal data-sliver sparks snapping off cursor
    float seed = floor(iTimeCursorChange * 60.0);
    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float r1 = hash12(vec2(seed + fi * 11.3, fi * 5.7));
        float r2 = hash12(vec2(fi * 17.9, seed + fi * 9.1));
        float dirX = r1 > 0.5 ? 1.0 : -1.0;
        vec2 sparkPos = currCenter + vec2(dirX * mix(6.0, 36.0, r2) * prog, (r1 - 0.5) * 26.0);
        vec2 sc = floor(sparkPos / PX_SIZE);
        // 2-pixel horizontal data dash
        if (abs(cell.y - sc.y) < 0.5 && abs(cell.x - sc.x) <= 1.0) {
            outCol = (mod(fi, 2.0) < 0.5) ? cyberBright : neonPink;
            hitAlpha = max(hitAlpha, life * 0.9);
        }
    }

    vec3 finalRgb = mix(term.rgb, outCol, hitAlpha * textWeight);
    fragColor = vec4(finalRgb, term.a);
}
