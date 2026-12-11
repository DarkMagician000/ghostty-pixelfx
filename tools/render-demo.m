// render-demo.m — Offscreen GPU 60fps HD Demo Recorder for Ghostty PixelFX
// Executes the EXACT unmodified .glsl shaders from shaders/ using Apple's real OpenGL 4.1 Core GPU
// + CoreText (same font engine as Ghostty on macOS) and streams raw RGBA frames to stdout for ffmpeg.

#define GL_SILENCE_DEPRECATION
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <CoreText/CoreText.h>
#import <OpenGL/OpenGL.h>
#import <OpenGL/gl3.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define VID_W 1280
#define VID_H 720
#define FPS   60
#define TITLEBAR_H 40
#define TERM_W VID_W
#define TERM_H (VID_H - TITLEBAR_H)

// TokyoNight-inspired dark background matching Ghostty aesthetics
static const float BG_R = 22.0f / 255.0f;
static const float BG_G = 22.0f / 255.0f;
static const float BG_B = 30.0f / 255.0f;

static const char *VERT_SRC =
"#version 410 core\n"
"const vec2 POS[3] = vec2[3](vec2(-1.0, -1.0), vec2(3.0, -1.0), vec2(-1.0, 3.0));\n"
"void main() { gl_Position = vec4(POS[gl_VertexID], 0.0, 1.0); }\n";

static const char *FRAG_PREFIX =
"#version 410 core\n"
"uniform vec3  iResolution;\n"
"uniform float iTime;\n"
"uniform float iTimeDelta;\n"
"uniform float iFrameRate;\n"
"uniform int   iFrame;\n"
"uniform float iChannelTime[4];\n"
"uniform vec3  iChannelResolution[4];\n"
"uniform vec4  iMouse;\n"
"uniform vec4  iDate;\n"
"uniform float iSampleRate;\n"
"uniform vec4  iCurrentCursor;\n"
"uniform vec4  iPreviousCursor;\n"
"uniform vec4  iCurrentCursorColor;\n"
"uniform vec4  iPreviousCursorColor;\n"
"uniform int   iCurrentCursorStyle;\n"
"uniform int   iPreviousCursorStyle;\n"
"uniform int   iCursorVisible;\n"
"uniform float iTimeCursorChange;\n"
"uniform float iTimeFocus;\n"
"uniform int   iFocus;\n"
"uniform vec3  iPalette[256];\n"
"uniform vec3  iBackgroundColor;\n"
"uniform vec3  iForegroundColor;\n"
"uniform vec3  iCursorColor;\n"
"uniform vec3  iCursorText;\n"
"uniform vec3  iSelectionForegroundColor;\n"
"uniform vec3  iSelectionBackgroundColor;\n"
"#define CURSORSTYLE_BLOCK        0\n"
"#define CURSORSTYLE_BLOCK_HOLLOW 1\n"
"#define CURSORSTYLE_BAR          2\n"
"#define CURSORSTYLE_UNDERLINE    3\n"
"#define CURSORSTYLE_LOCK         4\n"
"uniform sampler2D iChannel0;\n"
"out vec4 _fragColor;\n"
"vec4 _metalTex(sampler2D s, vec2 p) { return texture(s, vec2(p.x, 1.0 - p.y)); }\n"
"#define texture _metalTex\n"
"#define texture2D _metalTex\n"
"void mainImage(out vec4 fragColor, in vec2 fragCoord);\n"
"void main() { mainImage(_fragColor, vec2(gl_FragCoord.x, iResolution.y - gl_FragCoord.y)); }\n"
"#line 1\n";

typedef struct {
    const char *presetName;
    const char *subtitle;
    const char *shaders[3];
    int shaderCount;
    const char *cmdText;
    const char *codeLines[6];
    float accentR, accentG, accentB;
} SceneSpec;

static const SceneSpec SCENES[] = {
    {
        "zenitsu",
        "ambient-storm.glsl + zenitsu.glsl (5 Thunder Breathing Forms + Long Katana) + cursor-zenitsu.glsl",
        {"ambient-storm", "zenitsu", "cursor-zenitsu"},
        3,
        "./bin/pixelfx-term use zenitsu",
        {
            "// Kaminari no Kokyu (5 Thunder Breathing Forms + Long Nichirin Blade)",
            "  Form 1: Thunderclap & Flash  (Dash + Afterimages + Long Slash)",
            "  Form 1: Eightfold            (6-Hit Zigzag Lightning Web)",
            "  Form 2: Rice Spirit          (5 Massive Golden Crescent Arcs)",
            "  Form 6: Rumble & Flash       (8-Way Radial Lightning Storm)",
            "  Form 7: Flaming Thunder God  (Roaring Golden Thunder Dragon!)"
        },
        1.0f, 0.82f, 0.24f
    },
    {
        "cozy",
        "campfire.glsl + cursor-fire.glsl  (patch-gg/pixelfx -> Metal GPU)",
        {"campfire", "cursor-fire", NULL},
        2,
        "./bin/pixelfx-term use cozy",
        {
            "// Real-time GPU pixel art -- 0% background CPU, text-safe blending",
            "fn ignite_cursor(curr: Vec4, prev: Vec4, dt: f32) -> Color {",
            "    let ember_trail = trace_pixel_ribbon(prev, curr, PAL_FIRE);",
            "    let sparks = burst_thermal_embers(curr, dt, 8);",
            "    composite_text_safe(ember_trail + sparks, iBackgroundColor)",
            "}  // Notice: text stays 100% sharp even over glowing pixels"
        },
        1.0f, 0.62f, 0.24f
    },
    {
        "storm",
        "ambient-storm.glsl + plasma-ball.glsl + cursor-lightning.glsl",
        {"ambient-storm", "plasma-ball", "cursor-lightning"},
        3,
        "./bin/pixelfx-term use storm",
        {
            "// Cinematic Pixel Storm: Clouds + Forked Lightning + Rain + Plasma",
            "const layers = [\"ambient-storm\", \"plasma-ball\", \"cursor-lightning\"];",
            "for (const drop of parallax_rain(3)) {",
            "    if (is_background(term, iBackgroundColor)) draw_drop(drop);",
            "}",
            "strike_forked_bolt(clouds, floor, PAL_ELECTRIC);"
        },
        0.48f, 0.80f, 1.0f
    },
    {
        "tesla",
        "ambient-storm.glsl + tesla-coil.glsl + cursor-lightning.glsl",
        {"ambient-storm", "tesla-coil", "cursor-lightning"},
        3,
        "./bin/pixelfx-term use tesla",
        {
            "// Storm + Copper Tesla Coil throwing branching electric arcs",
            "const layers = [\"ambient-storm\", \"tesla-coil\", \"cursor-lightning\"];",
            "charge_tesla_torus(volts = 500_000, arcs = PAL_ELECTRIC);",
            "if (cursor_jump_px > 70.0) emit_forked_branch_and_ring();",
            "// Switch anytime: ./bin/pixelfx-term use storm | tesla | cozy",
            "// Press Cmd + Shift + , in Ghostty to hot-reload instantly!"
        },
        0.55f, 0.85f, 1.0f
    },
    {
        "arcane",
        "portal.glsl + cursor-arcane.glsl  (swirling rift + starburst motes)",
        {"portal", "cursor-arcane", NULL},
        2,
        "./bin/pixelfx-term use arcane",
        {
            "// Baked directly from patch-gg/pixelfx (arcane/portal) -- O(1) lookup",
            "struct ArcaneRift { frames: 20, bits_per_px: 4, early_exit: true }",
            "fn cast_cursor_pulse(dist: f32) -> Starburst {",
            "    emit_diamond_ring(radius = lerp(2.0, 9.0, progress));",
            "    orbit_twinkling_motes(count = 7, palette = PAL_ARCANE)",
            "}"
        },
        0.78f, 0.52f, 1.0f
    },
    {
        "cyber",
        "energy-core.glsl + cursor-cyber.glsl  (neon split + scan sparks)",
        {"energy-core", "cursor-cyber", NULL},
        2,
        "./bin/pixelfx-term use cyber",
        {
            "// Retro CRT scanline split & neon afterimage trail on cursor jumps",
            "let core = bake_pixelfx(\"scifi/energy-core\", scale = 3);",
            "let cyan_ghost = offset_scanline(cursor, -PX_SIZE, PAL_CYBER);",
            "let pink_ghost = offset_scanline(cursor, +PX_SIZE, PAL_NEON);",
            "emit_data_slivers(cursor, speed = 60.0);",
            "// Native CLI binary: bin/pixelfx-term (35 KB arm64, <2ms startup)"
        },
        0.30f, 0.91f, 0.85f
    },
    {
        "ghost",
        "ghost.glsl + ambient-fireflies.glsl + cursor-arcane.glsl",
        {"ghost", "ambient-fireflies", "cursor-arcane"},
        3,
        "./bin/pixelfx-term use ghost",
        {
            "// Cozy pixel ghost buddy + drifting background fireflies",
            "let buddy = bake_pixelfx(\"critters/ghost\", colors = 7);",
            "spawn_tile_fireflies(density = 0.58, text_safe = true);",
            "// Want any of 244 effects from patch-gg/pixelfx?",
            "// Run: ./bin/pixelfx-term bake critters/butterfly --palette cyber",
            "// Works on Ghostty (GPU shaders) + Kitty & Ghostty (native play)"
        },
        0.70f, 0.95f, 0.82f
    }
};
static const int NUM_SCENES = (int)(sizeof(SCENES) / sizeof(SCENES[0]));

static GLuint compile_shader(GLenum type, const char **srcs, int count, const char *label) {
    GLuint sh = glCreateShader(type);
    glShaderSource(sh, count, srcs, NULL);
    glCompileShader(sh);
    GLint ok = 0;
    glGetShaderiv(sh, GL_COMPILE_STATUS, &ok);
    if (!ok) {
        char log[4096];
        glGetShaderInfoLog(sh, sizeof(log), NULL, log);
        fprintf(stderr, "Shader compile error (%s):\n%s\n", label, log);
        exit(1);
    }
    return sh;
}

static GLuint load_ghostty_program(const char *shader_name, GLuint vs) {
    const char *root = getenv("PIXELFX_ROOT");
    if (!root || !root[0]) root = ".";
    char path[1024];
    snprintf(path, sizeof(path), "%s/shaders/%s.glsl", root, shader_name);
    FILE *fp = fopen(path, "rb");
    if (!fp) {
        fprintf(stderr, "Cannot open shader %s\n", path);
        exit(1);
    }
    fseek(fp, 0, SEEK_END);
    long sz = ftell(fp);
    fseek(fp, 0, SEEK_SET);
    char *body = (char *)malloc((size_t)sz + 1);
    fread(body, 1, (size_t)sz, fp);
    body[sz] = '\0';
    fclose(fp);

    const char *srcs[2] = { FRAG_PREFIX, body };
    GLuint fs = compile_shader(GL_FRAGMENT_SHADER, srcs, 2, shader_name);
    free(body);

    GLuint prog = glCreateProgram();
    glAttachShader(prog, vs);
    glAttachShader(prog, fs);
    glLinkProgram(prog);
    GLint ok = 0;
    glGetProgramiv(prog, GL_LINK_STATUS, &ok);
    if (!ok) {
        char log[4096];
        glGetProgramInfoLog(prog, sizeof(log), NULL, log);
        fprintf(stderr, "Program link error (%s):\n%s\n", shader_name, log);
        exit(1);
    }
    glDeleteShader(fs);
    return prog;
}

static void draw_ct_text(CGContextRef ctx, CTFontRef font, const char *str, float x, float y, float r, float g, float b, float a) {
    if (!str || !str[0]) return;
    NSString *ns = [NSString stringWithUTF8String:str];
    if (!ns) return;
    CGColorRef col = CGColorCreateSRGB(r, g, b, a);
    NSDictionary *attrs = @{
        (id)kCTFontAttributeName: (__bridge id)font,
        (id)kCTForegroundColorAttributeName: (__bridge id)col
    };
    NSAttributedString *as = [[NSAttributedString alloc] initWithString:ns attributes:attrs];
    CTLineRef line = CTLineCreateWithAttributedString((__bridge CFAttributedStringRef)as);
    CGContextSetTextPosition(ctx, x, y);
    CTLineDraw(line, ctx);
    CFRelease(line);
    CGColorRelease(col);
}

static void draw_titlebar(uint8_t *dstTopDown, CTFontRef titleFont, const char *title) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(dstTopDown, VID_W, TITLEBAR_H, 8, VID_W * 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);
    CGContextSetRGBFillColor(ctx, 28.0/255.0, 29.0/255.0, 41.0/255.0, 1.0);
    CGContextFillRect(ctx, CGRectMake(0, 0, VID_W, TITLEBAR_H));

    // Subtle bottom divider
    CGContextSetRGBFillColor(ctx, 48.0/255.0, 52.0/255.0, 74.0/255.0, 1.0);
    CGContextFillRect(ctx, CGRectMake(0, 0, VID_W, 1));

    // macOS traffic lights
    float lights[3][3] = {
        {255.0f/255.0f,  95.0f/255.0f,  86.0f/255.0f},
        {255.0f/255.0f, 189.0f/255.0f,  46.0f/255.0f},
        { 39.0f/255.0f, 201.0f/255.0f,  63.0f/255.0f}
    };
    for (int i = 0; i < 3; i++) {
        CGContextSetRGBFillColor(ctx, lights[i][0], lights[i][1], lights[i][2], 1.0);
        CGContextFillEllipseInRect(ctx, CGRectMake(18 + i * 22, 13, 13, 13));
    }

    draw_ct_text(ctx, titleFont, title, VID_W * 0.5f - 190.0f, 14.0f, 0.72f, 0.76f, 0.88f, 1.0f);
    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
}

// Render terminal contents (text + cursor block) into cgBuf (top-down RGBA) and return cursor rect in Y-up coords
static void render_terminal_surface(
    uint8_t *cgBuf,
    CTFontRef font,
    CTFontRef boldFont,
    const SceneSpec *sc,
    float sceneT,
    float *outCurX, float *outCurY, float *outCurW, float *outCurH,
    int *outMoveStep
) {
    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(cgBuf, TERM_W, TERM_H, 8, TERM_W * 4, cs, (CGBitmapInfo)kCGImageAlphaPremultipliedLast);

    // Fill exact iBackgroundColor
    CGContextSetRGBFillColor(ctx, BG_R, BG_G, BG_B, 1.0);
    CGContextFillRect(ctx, CGRectMake(0, 0, TERM_W, TERM_H));

    const float padX = 42.0f;
    const float topY = TERM_H - 58.0f;
    const float lineH = 34.0f;
    const float charW = 12.03f; // Menlo 20pt monospace advance

    // Header banner inside terminal
    char hdr[128];
    snprintf(hdr, sizeof(hdr), "Ghostty 1.4.0 (Metal GPU)  •  Preset: %s", sc->presetName);
    draw_ct_text(ctx, boldFont, hdr, padX, topY, sc->accentR, sc->accentG, sc->accentB, 1.0f);
    draw_ct_text(ctx, font, sc->subtitle, padX, topY - lineH, 0.52f, 0.56f, 0.68f, 1.0f);

    // Prompt + animated typing of command (0.0s .. 1.0s)
    float cmdRowY = topY - lineH * 2.6f;
    draw_ct_text(ctx, boldFont, "dev@ghostty", padX, cmdRowY, 0.48f, 0.88f, 0.56f, 1.0f);
    draw_ct_text(ctx, font, " ~/ghostty-pixelfx ", padX + charW * 11.0f, cmdRowY, 0.48f, 0.68f, 0.98f, 1.0f);
    draw_ct_text(ctx, boldFont, "$ ", padX + charW * 30.0f, cmdRowY, 0.95f, 0.80f, 0.35f, 1.0f);

    int cmdLen = (int)strlen(sc->cmdText);
    int typedCmd = (int)floorf(fminf(sceneT / 0.85f, 1.0f) * (float)cmdLen);
    if (typedCmd > cmdLen) typedCmd = cmdLen;
    char partial[256];
    memcpy(partial, sc->cmdText, (size_t)typedCmd);
    partial[typedCmd] = '\0';
    draw_ct_text(ctx, font, partial, padX + charW * 32.0f, cmdRowY, 0.92f, 0.94f, 0.98f, 1.0f);

    float curX = padX + charW * (32.0f + (float)typedCmd);
    float curBaselineY = cmdRowY;
    int moveStep = typedCmd;

    // After 1.05s: show active confirmation & code editor block + dramatic cursor jumps!
    if (sceneT >= 1.05f) {
        draw_ct_text(ctx, font, "✓ Hot-reloaded Ghostty shaders (0% background CPU, Metal GPU)",
                     padX, topY - lineH * 3.8f, 0.45f, 0.86f, 0.62f, 1.0f);

        // Render code lines with subtle syntax tinting
        float codeBaseY = topY - lineH * 5.4f;
        for (int i = 0; i < 6; i++) {
            float ly = codeBaseY - lineH * (float)i;
            // Line numbers
            char ln[16];
            snprintf(ln, sizeof(ln), "%2d │ ", i + 1);
            draw_ct_text(ctx, font, ln, padX, ly, 0.36f, 0.39f, 0.52f, 1.0f);

            const char *lineStr = sc->codeLines[i];
            int fullLen = (int)strlen(lineStr);
            // Type lines 0..5 smoothly from 1.05s to 2.25s, then do crisp editor cursor jumps!
            float revealStart = 1.05f + (float)i * 0.16f;
            int vis = fullLen;
            if (sceneT < revealStart) vis = 0;
            else if (sceneT < revealStart + 0.20f) {
                vis = (int)floorf(((sceneT - revealStart) / 0.20f) * (float)fullLen);
            }
            if (vis > fullLen) vis = fullLen;
            while (vis > 0 && vis < fullLen && (((unsigned char)lineStr[vis]) & 0xC0) == 0x80) vis--;
            if (vis > 0) {
                memcpy(partial, lineStr, (size_t)vis);
                partial[vis] = '\0';
                float r = 0.84f, g = 0.88f, b = 0.96f;
                if (i == 0 || strncmp(lineStr, "//", 2) == 0) { r = 0.50f; g = 0.55f; b = 0.70f; }
                else if (i == 1) { r = 0.76f; g = 0.64f; b = 0.98f; }
                else if (i == 3) { r = 0.55f; g = 0.85f; b = 0.96f; }
                draw_ct_text(ctx, font, partial, padX + charW * 5.0f, ly, r, g, b, 1.0f);
            }
            if (sceneT >= revealStart && sceneT < revealStart + 0.22f) {
                curX = padX + charW * (5.0f + (float)vis);
                curBaselineY = ly;
                moveStep = 100 + i * 100 + vis;
            }
        }

        // Dramatic cursor jumps so every Thunder Breathing form plays in full glory!
        if (sceneT >= 2.20f) {
            typedef struct { int row; int col; } Jump;
            const Jump jumps[] = {
                {1,  4},
                {1, 58},
                {4,  6},
                {2, 56},
                {5,  8},
                {3, 54},
                {0,  4},
                {4, 58}
            };
            int nj = (int)(sizeof(jumps) / sizeof(jumps[0]));
            float jumpStep = (strcmp(sc->presetName, "zenitsu") == 0) ? 1.12f : 0.28f;
            int ji = (int)floorf((sceneT - 2.20f) / jumpStep);
            if (ji >= nj) ji = nj - 1;
            curX = padX + charW * (5.0f + (float)jumps[ji].col);
            curBaselineY = codeBaseY - lineH * (float)jumps[ji].row;
            moveStep = 1000 + ji;
        }
    }

    // Bottom status hint (left side)
    draw_ct_text(ctx, font, "Cmd+Shift+, reload  •  ./bin/pixelfx-term list  •  244 patch-gg/pixelfx effects",
                 padX, 26.0f, 0.36f, 0.40f, 0.52f, 1.0f);

    // Draw crisp hardware cursor block into iChannel0
    float cw = charW;
    float ch = 26.0f;
    float cBottomY = curBaselineY - 5.0f;
    CGContextSetRGBFillColor(ctx, sc->accentR, sc->accentG, sc->accentB, 0.95);
    CGContextFillRect(ctx, CGRectMake(curX, cBottomY, cw, ch));

    // Ghostty macOS Metal (custom_shader_y_is_down = true):
    // iCurrentCursor.xy = (-X, +Y) = (left, bottom edge from TOP of window), zw = (w, h)
    *outCurX = curX;
    *outCurY = TERM_H - cBottomY;
    *outCurW = cw;
    *outCurH = ch;
    *outMoveStep = moveStep;

    CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
}

int main(int argc, char **argv) {
    int startScene = 0;
    int maxScenes = NUM_SCENES;
    float sceneDur = 4.2f;
    if (argc >= 2 && strcmp(argv[1], "--quick") == 0) {
        maxScenes = 1;
        sceneDur = 1.5f;
    } else if (argc >= 2 && strcmp(argv[1], "--storm") == 0) {
        startScene = 2;
        maxScenes = 4;
        sceneDur = 7.4f;
    } else if (argc >= 2 && strcmp(argv[1], "--zenitsu") == 0) {
        startScene = 0;
        maxScenes = 1;
        sceneDur = 11.2f;
    }
    @autoreleasepool {
        // Create OpenGL 4.1 Core context (hardware GPU first, software GL 4.1 fallback in sandbox)
        CGLPixelFormatAttribute attrs[] = {
            kCGLPFAOpenGLProfile, (CGLPixelFormatAttribute)kCGLOGLPVersion_3_2_Core,
            kCGLPFAAccelerated,
            0
        };
        CGLPixelFormatObj pix = NULL;
        GLint npix = 0;
        if (CGLChoosePixelFormat(attrs, &pix, &npix) != kCGLNoError || !pix) {
            CGLPixelFormatAttribute sw[] = {
                kCGLPFAOpenGLProfile, (CGLPixelFormatAttribute)kCGLOGLPVersion_3_2_Core,
                kCGLPFARendererID, (CGLPixelFormatAttribute)kCGLRendererGenericFloatID,
                0
            };
            if (CGLChoosePixelFormat(sw, &pix, &npix) != kCGLNoError || !pix) {
                fprintf(stderr, "Failed to choose OpenGL pixel format\n");
                return 1;
            }
        }
        CGLContextObj glctx = NULL;
        CGLCreateContext(pix, NULL, &glctx);
        CGLDestroyPixelFormat(pix);
        CGLSetCurrentContext(glctx);
        fprintf(stderr, "OpenGL Renderer: %s\n", (const char *)glGetString(GL_RENDERER));

        GLuint vao = 0;
        glGenVertexArrays(1, &vao);
        glBindVertexArray(vao);

        GLuint vs = compile_shader(GL_VERTEX_SHADER, &VERT_SRC, 1, "fullscreen_vs");

        // Precompile shader programs for active scenes
        GLuint sceneProgs[7][3] = {{0}};
        for (int s = startScene; s < maxScenes; s++) {
            for (int k = 0; k < SCENES[s].shaderCount; k++) {
                sceneProgs[s][k] = load_ghostty_program(SCENES[s].shaders[k], vs);
            }
        }
        glDeleteShader(vs);

        // Create ping-pong textures + FBOs for Ghostty multi-shader stacking
        GLuint tex[3] = {0}, fbo[2] = {0};
        glGenTextures(3, tex);
        glGenFramebuffers(2, fbo);
        for (int i = 0; i < 3; i++) {
            glBindTexture(GL_TEXTURE_2D, tex[i]);
            glTexImage2D(GL_TEXTURE_2D, 0, GL_RGBA8, TERM_W, TERM_H, 0, GL_RGBA, GL_UNSIGNED_BYTE, NULL);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_NEAREST);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_NEAREST);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
            glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
        }
        for (int i = 0; i < 2; i++) {
            glBindFramebuffer(GL_FRAMEBUFFER, fbo[i]);
            glFramebufferTexture2D(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_TEXTURE_2D, tex[i + 1], 0);
        }

        CTFontRef font = CTFontCreateWithName(CFSTR("Menlo"), 20.0, NULL);
        CTFontRef boldFont = CTFontCreateWithName(CFSTR("Menlo-Bold"), 20.0, NULL);
        CTFontRef titleFont = CTFontCreateWithName(CFSTR("HelveticaNeue-Medium"), 14.0, NULL);

        uint8_t *titleBuf  = (uint8_t *)malloc((size_t)VID_W * TITLEBAR_H * 4);
        uint8_t *cgBuf     = (uint8_t *)malloc((size_t)TERM_W * TERM_H * 4);
        uint8_t *texFlip   = (uint8_t *)malloc((size_t)TERM_W * TERM_H * 4);
        uint8_t *glOut     = (uint8_t *)malloc((size_t)TERM_W * TERM_H * 4);
        uint8_t *frameOut  = (uint8_t *)malloc((size_t)VID_W * VID_H * 4);

        const int framesPerScene = (int)(sceneDur * FPS);
        int globalFrame = 0;

        for (int s = startScene; s < maxScenes; s++) {
            const SceneSpec *sc = &SCENES[s];
            char winTitle[128];
            snprintf(winTitle, sizeof(winTitle), "ghostty — pixelfx-term (%s)", sc->presetName);
            draw_titlebar(titleBuf, titleFont, winTitle);

            float prevX = 0, prevY = 0, prevW = 0, prevH = 0;
            float lastX = 0, lastY = 0, lastW = 0, lastH = 0;
            int lastStep = -1;
            float timeCursorChange = -10.0f;

            for (int f = 0; f < framesPerScene; f++) {
                float sceneT = (float)f / (float)FPS;
                float iTime = (float)globalFrame / (float)FPS;

                float cx, cy, cw, ch;
                int step = 0;
                render_terminal_surface(cgBuf, font, boldFont, sc, sceneT, &cx, &cy, &cw, &ch, &step);

                if (lastStep == -1) {
                    lastX = cx; lastY = cy; lastW = cw; lastH = ch;
                    prevX = cx; prevY = cy; prevW = cw; prevH = ch;
                    lastStep = step;
                } else if (step != lastStep) {
                    prevX = lastX; prevY = lastY; prevW = lastW; prevH = lastH;
                    lastX = cx; lastY = cy; lastW = cw; lastH = ch;
                    lastStep = step;
                    timeCursorChange = iTime;
                }

                // Flip CoreGraphics top-down buffer -> OpenGL bottom-up texture
                size_t rowBytes = (size_t)TERM_W * 4;
                for (int y = 0; y < TERM_H; y++) {
                    memcpy(texFlip + (size_t)y * rowBytes, cgBuf + (size_t)(TERM_H - 1 - y) * rowBytes, rowBytes);
                }
                glBindTexture(GL_TEXTURE_2D, tex[0]);
                glTexSubImage2D(GL_TEXTURE_2D, 0, 0, 0, TERM_W, TERM_H, GL_RGBA, GL_UNSIGNED_BYTE, texFlip);

                // Run Ghostty's stacked custom shaders in sequence (ping-pong)
                GLuint inputTex = tex[0];
                int outSlot = 0;
                glViewport(0, 0, TERM_W, TERM_H);
                for (int k = 0; k < sc->shaderCount; k++) {
                    outSlot = k % 2;
                    glBindFramebuffer(GL_FRAMEBUFFER, fbo[outSlot]);
                    GLuint prog = sceneProgs[s][k];
                    glUseProgram(prog);

                    glActiveTexture(GL_TEXTURE0);
                    glBindTexture(GL_TEXTURE_2D, inputTex);
                    glUniform1i(glGetUniformLocation(prog, "iChannel0"), 0);
                    glUniform3f(glGetUniformLocation(prog, "iResolution"), (float)TERM_W, (float)TERM_H, 1.0f);
                    glUniform1f(glGetUniformLocation(prog, "iTime"), iTime);
                    glUniform1f(glGetUniformLocation(prog, "iTimeDelta"), 1.0f / (float)FPS);
                    glUniform1i(glGetUniformLocation(prog, "iFrame"), globalFrame);
                    glUniform4f(glGetUniformLocation(prog, "iCurrentCursor"), cx, cy, cw, ch);
                    glUniform4f(glGetUniformLocation(prog, "iPreviousCursor"), prevX, prevY, prevW, prevH);
                    glUniform4f(glGetUniformLocation(prog, "iCurrentCursorColor"), sc->accentR, sc->accentG, sc->accentB, 1.0f);
                    glUniform1i(glGetUniformLocation(prog, "iCursorVisible"), 1);
                    glUniform1f(glGetUniformLocation(prog, "iTimeCursorChange"), timeCursorChange);
                    glUniform1f(glGetUniformLocation(prog, "iTimeFocus"), 0.0f);
                    glUniform1i(glGetUniformLocation(prog, "iFocus"), 1);
                    glUniform3f(glGetUniformLocation(prog, "iBackgroundColor"), BG_R, BG_G, BG_B);
                    glUniform3f(glGetUniformLocation(prog, "iForegroundColor"), 0.90f, 0.92f, 0.96f);

                    glDrawArrays(GL_TRIANGLES, 0, 3);
                    inputTex = tex[outSlot + 1];
                }

                // Read back final GPU framebuffer (bottom-up) and compose full top-down video frame with titlebar
                glReadPixels(0, 0, TERM_W, TERM_H, GL_RGBA, GL_UNSIGNED_BYTE, glOut);

                memcpy(frameOut, titleBuf, (size_t)VID_W * TITLEBAR_H * 4);
                uint8_t *termDst = frameOut + (size_t)VID_W * TITLEBAR_H * 4;
                for (int y = 0; y < TERM_H; y++) {
                    memcpy(termDst + (size_t)y * rowBytes, glOut + (size_t)(TERM_H - 1 - y) * rowBytes, rowBytes);
                }

                fwrite(frameOut, 1, (size_t)VID_W * VID_H * 4, stdout);
                globalFrame++;
            }
            fprintf(stderr, "Rendered scene %d/%d (%s)\n", s + 1, NUM_SCENES, sc->presetName);
        }

        free(titleBuf); free(cgBuf); free(texFlip); free(glOut); free(frameOut);
        CFRelease(font); CFRelease(boldFont); CFRelease(titleFont);
        CGLDestroyContext(glctx);
    }
    return 0;
}
