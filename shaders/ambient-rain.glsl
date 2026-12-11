// Ghostty Pixel-Art Ambient Shader — Night Rain & Puddles (inspired by patch-gg/pixelfx weather/rain)
// Calibrated for Ghostty macOS Metal (Y-down: fragCoord.y=0 at top, iResolution.y at bottom).
// Draws ONLY on background cells (never obscures code!).

const float PX_SIZE = 3.0; // Crisp pixel-art block size

float hash12(vec2 p) {
    vec3 p3 = fract(vec3(p.xyx) * 0.1031);
    p3 += dot(p3, p3.yzx + 33.33);
    return fract((p3.x + p3.y) * p3.z);
}

void mainImage(out vec4 fragColor, in vec2 fragCoord) {
    vec2 uv = fragCoord / iResolution.xy;
    vec4 term = texture(iChannel0, uv);

    // EARLY EXIT for text/UI foreground pixels: keep code 100% razor-sharp!
    float bgDist = length(term.rgb - iBackgroundColor);
    if (bgDist > 0.08) {
        fragColor = term;
        return;
    }
    float bgMask = 1.0 - smoothstep(0.02, 0.08, bgDist);

    vec2 cell = floor(fragCoord / PX_SIZE);
    vec3 rainAdd = vec3(0.0);

    // 3 crisp parallax pixel-rain layers falling diagonally DOWNWARD (Metal Y-down)
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer);
        float speed = mix(22.0, 48.0, fl * 0.5);
        float density = mix(0.018, 0.010, fl * 0.5);
        float streakLen = mix(3.0, 7.0, fl * 0.5);
        float slant = 0.22;

        // Subtracting iTime*speed moves fixed drops toward LARGER cell.y (DOWN on screen)
        float sx = floor(cell.x - cell.y * slant + fl * 37.0);
        float sy = cell.y - floor(iTime * speed);

        float slotH = 38.0 + fl * 14.0;
        float slotId = floor(sy / slotH);
        float inSlot = mod(sy, slotH);

        float rnd = hash12(vec2(sx, slotId + fl * 113.0));
        if (rnd < density) {
            float dropStart = floor(hash12(vec2(slotId, sx + fl * 59.0)) * (slotH - streakLen));
            if (inSlot >= dropStart && inSlot < dropStart + streakLen) {
                // Brightest at the bottom leading tip (largest inSlot)
                float head = (inSlot - dropStart + 1.0) / streakLen;
                vec3 col = (layer == 2 && head > 0.72)
                    ? vec3(0.769, 0.925, 1.000)   // #c4ecff near glint
                    : mix(vec3(0.110, 0.314, 0.549), vec3(0.471, 0.800, 0.957), head);
                float strength = mix(0.18, 0.42, fl * 0.5) * (0.4 + 0.6 * head);
                rainAdd = max(rainAdd, col * strength);
            }
        }
    }

    // Subtle pixel puddle splashes along the BOTTOM 12 pixel-art rows
    float maxRow = floor(iResolution.y / PX_SIZE);
    float fromBottom = maxRow - cell.y;
    if (fromBottom >= 0.0 && fromBottom < 12.0) {
        float bucket = floor(cell.x / 18.0);
        float cycle = floor(iTime * 1.6 + hash12(vec2(bucket, 7.0)) * 5.0);
        float t = fract(iTime * 1.6 + hash12(vec2(bucket, 7.0)) * 5.0);
        float cx = bucket * 18.0 + 4.0 + floor(hash12(vec2(bucket, cycle)) * 10.0);
        float cy = 2.0 + floor(hash12(vec2(cycle, bucket + 3.0)) * 6.0);

        vec2 dp = vec2((cell.x - cx) * 0.55, (fromBottom - cy) * 1.6);
        float r = length(dp);
        float ringR = t * 4.5;
        if (abs(r - ringR) < 0.65 && t < 0.75) {
            float fade = (1.0 - t / 0.75) * 0.48;
            rainAdd = max(rainAdd, vec3(0.471, 0.800, 0.957) * fade);
        }
    }

    vec3 outRgb = min(vec3(1.0), term.rgb + rainAdd * bgMask);
    fragColor = vec4(outRgb, term.a);
}
