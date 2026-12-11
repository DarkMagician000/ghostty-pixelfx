// Ghostty Pixel-Art Ambient Shader — Drifting Pixel Fireflies (inspired by patch-gg/pixelfx weather/fireflies)
// Ultra-lightweight cell-hashed pixel fireflies: draws ONLY on background cells (0 interference with text!).

const float PX_SIZE = 3.0;

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 term = texture(iChannel0, uv);

    // EARLY EXIT: never touch text or syntax-highlighted UI pixels
    float bgDist = length(term.rgb - iBackgroundColor);
    if (bgDist > 0.08) {
        fragColor = term;
        return;
    }
    float bgMask = 1.0 - smoothstep(0.02, 0.08, bgDist);

    vec2 cell = floor(fragCoord / PX_SIZE);

    // Divide viewport into sparse pixel-art tiles (each tile holds at most 1 drifting firefly)
    const float TILE = 52.0;
    vec2 tileId = floor(cell / TILE);
    vec2 inTile = cell - tileId * TILE;

    vec3 glowAdd = vec3(0.0);

    // Check current tile only (firefly stays comfortably inside [8..TILE-8], so 0 neighbor checks needed!)
    float exists = hash12(tileId + 19.3);
    if (exists > 0.42) {
        float phase = hash12(tileId + 71.7) * 6.2831853;
        float speed = mix(0.45, 0.95, hash12(tileId + 31.1));
        float pulse = 0.5 + 0.5 * sin(iTime * mix(1.4, 2.8, hash12(tileId + 97.5)) + phase);
        // Smooth blink envelope (off half the time like real fireflies!)
        float blink = smoothstep(0.32, 0.92, pulse);

        if (blink > 0.02) {
            vec2 center = vec2(TILE * 0.5) + vec2(
                sin(iTime * speed + phase) * 14.0,
                cos(iTime * speed * 0.77 + phase * 1.3) * 12.0
            );
            vec2 flyCell = floor(center);
            vec2 d = inTile - flyCell;
            float dist2 = dot(d, d);

            // Warm gold-chartreuse firefly palette
            bool isTeal = hash12(tileId + 143.0) > 0.78;
            vec3 coreCol = isTeal ? vec3(0.784, 1.000, 0.880) : vec3(1.000, 0.973, 0.780);
            vec3 haloCol = isTeal ? vec3(0.243, 0.769, 0.580) : vec3(0.880, 0.740, 0.200);

            if (dist2 < 0.5) {
                glowAdd = coreCol * (0.85 * blink);
            } else if (dist2 <= 2.2) {
                // Crisp 1-pixel cross halo
                glowAdd = haloCol * (0.34 * blink);
            } else if (dist2 <= 16.0) {
                // Soft tiny dithered light pool
                float falloff = 1.0 - dist2 / 16.0;
                glowAdd = haloCol * (falloff * falloff * 0.14 * blink);
            }
        }
    }

    vec3 outRgb = min(vec3(1.0), term.rgb + glowAdd * bgMask);
    fragColor = vec4(outRgb, term.a);
}
