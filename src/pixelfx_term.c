// pixelfx-term — Ultra-light native C11 CLI switcher & TrueColor/Kitty pixel-art player
// Works with Ghostty GPU custom shaders (.glsl) and plays .pfx pixel animations natively
// on both Ghostty and Kitty (zero JS/Python runtime, <2ms startup, <1MB RAM).

#define _DARWIN_C_SOURCE
#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <limits.h>
#ifdef __APPLE__
#include <mach-o/dyld.h>
#endif
#include <signal.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

static char g_project_root[PATH_MAX] = ".";
#define PROJECT_ROOT g_project_root

static void init_project_root(const char *argv0) {
    const char *env_root = getenv("PIXELFX_ROOT");
    if (env_root && env_root[0]) {
        snprintf(g_project_root, sizeof(g_project_root), "%s", env_root);
        return;
    }
    char exe[PATH_MAX] = {0};
    char resolved[PATH_MAX] = {0};
#ifdef __APPLE__
    uint32_t sz = (uint32_t)sizeof(exe);
    if (_NSGetExecutablePath(exe, &sz) == 0 && realpath(exe, resolved)) {
        // Strip /bin/pixelfx-term -> project root
        char *slash = strrchr(resolved, '/');
        if (slash) {
            *slash = '\0';
            char *parent = strrchr(resolved, '/');
            if (parent && strcmp(parent, "/bin") == 0) *parent = '\0';
            snprintf(g_project_root, sizeof(g_project_root), "%s", resolved);
            return;
        }
    }
#elif defined(__linux__)
    ssize_t n = readlink("/proc/self/exe", exe, sizeof(exe) - 1);
    if (n > 0) {
        exe[n] = '\0';
        if (realpath(exe, resolved)) {
            char *slash = strrchr(resolved, '/');
            if (slash) {
                *slash = '\0';
                char *parent = strrchr(resolved, '/');
                if (parent && strcmp(parent, "/bin") == 0) *parent = '\0';
                snprintf(g_project_root, sizeof(g_project_root), "%s", resolved);
                return;
            }
        }
    }
#endif
    if (argv0 && realpath(argv0, resolved)) {
        char *slash = strrchr(resolved, '/');
        if (slash) {
            *slash = '\0';
            char *parent = strrchr(resolved, '/');
            if (parent && strcmp(parent, "/bin") == 0) *parent = '\0';
            snprintf(g_project_root, sizeof(g_project_root), "%s", resolved);
            return;
        }
    }
    if (!getcwd(g_project_root, sizeof(g_project_root))) {
        snprintf(g_project_root, sizeof(g_project_root), ".");
    }
}

#define MARKER_START "# >>> pixelfx-ghostty >>>"
#define MARKER_END   "# <<< pixelfx-ghostty <<<"
#define MAX_SHADERS  16

static volatile sig_atomic_t g_stop = 0;

static void on_signal(int sig) {
    (void)sig;
    g_stop = 1;
}

typedef struct {
    const char *name;
    const char *desc;
    const char *shaders[4];
    int count;
} ComboPreset;

static const ComboPreset COMBOS[] = {
    {"zenitsu", "Storm + Anime Breeze + Zenitsu (Long Katana & 1st Form) + Golden Bolt", {"ambient-storm", "zenitsu", "cursor-zenitsu"}, 3},
    {"zenitsu-calm", "Zenitsu (Long Katana & 1st Form) + Golden Bolt (no rain)",             {"zenitsu", "cursor-zenitsu"}, 2},
    {"cozy",    "Campfire (corner) + Fire Ember Cursor",              {"campfire", "cursor-fire"}, 2},
    {"arcane",  "Arcane Portal (corner) + Arcane Starburst Cursor",   {"portal", "cursor-arcane"}, 2},
    {"cyber",   "Energy Core (corner) + Cyber Neon Glitch Cursor",    {"energy-core", "cursor-cyber"}, 2},
    {"storm",   "Storm Clouds + Forked Lightning + Rain + Plasma Ball + Electric Cursor", {"ambient-storm", "plasma-ball", "cursor-lightning"}, 3},
    {"tesla",   "Storm Clouds + Forked Lightning + Rain + Tesla Coil + Electric Cursor",  {"ambient-storm", "tesla-coil", "cursor-lightning"}, 3},
    {"ghost",   "Pixel Ghost + Fireflies + Arcane Cursor",            {"ghost", "ambient-fireflies", "cursor-arcane"}, 3},
    {"frost",   "Ice Crystal (corner) + Electric Lightning Cursor",   {"ice-crystal", "cursor-lightning"}, 2},
    {"void",    "Black Hole (corner) + Arcane Starburst Cursor",      {"black-hole", "cursor-arcane"}, 2},
    {"candle",  "Warm Candle + Fireflies + Fire Ember Cursor",        {"candle", "ambient-fireflies", "cursor-fire"}, 3},
    {"slime",   "Bouncing Slime Buddy + Cyber Cursor",                {"slime", "cursor-cyber"}, 2},
    {"minimal", "Ultra-minimal Fire Ember Cursor only (~0 ambient)",  {"cursor-fire"}, 1},
    {"rain",    "Subtle Pixel Night Rain + Electric Cursor",          {"ambient-rain", "cursor-lightning"}, 2},
};
static const int NUM_COMBOS = (int)(sizeof(COMBOS) / sizeof(COMBOS[0]));

static bool file_exists(const char *path) {
    struct stat st;
    return stat(path, &st) == 0 && S_ISREG(st.st_mode);
}

static void mkdir_p_parent(const char *filepath) {
    char tmp[1024];
    snprintf(tmp, sizeof(tmp), "%s", filepath);
    char *slash = strrchr(tmp, '/');
    if (!slash) return;
    *slash = '\0';
    for (char *p = tmp + 1; *p; p++) {
        if (*p == '/') {
            *p = '\0';
            mkdir(tmp, 0755);
            *p = '/';
        }
    }
    mkdir(tmp, 0755);
}

static void resolve_ghostty_config(char *out, size_t out_sz, const char *override_path) {
    if (override_path && override_path[0]) {
        snprintf(out, out_sz, "%s", override_path);
        return;
    }
    const char *env_cfg = getenv("GHOSTTY_CONFIG");
    if (env_cfg && env_cfg[0]) {
        snprintf(out, out_sz, "%s", env_cfg);
        return;
    }
    const char *home = getenv("HOME");
    if (!home) home = ".";

    // Check macOS Ghostty 1.3+/1.4+ config paths first (highest precedence on macOS),
    // then XDG paths, defaulting to ~/.config/ghostty/config.
    char candidates[4][1024];
    const char *xdg_home = getenv("XDG_CONFIG_HOME");
    snprintf(candidates[0], sizeof(candidates[0]), "%s/Library/Application Support/com.mitchellh.ghostty/config.ghostty", home);
    snprintf(candidates[1], sizeof(candidates[1]), "%s/Library/Application Support/com.mitchellh.ghostty/config", home);
    if (xdg_home && xdg_home[0]) {
        snprintf(candidates[2], sizeof(candidates[2]), "%s/ghostty/config.ghostty", xdg_home);
        snprintf(candidates[3], sizeof(candidates[3]), "%s/ghostty/config", xdg_home);
    } else {
        snprintf(candidates[2], sizeof(candidates[2]), "%s/.config/ghostty/config.ghostty", home);
        snprintf(candidates[3], sizeof(candidates[3]), "%s/.config/ghostty/config", home);
    }
    for (int i = 0; i < 4; i++) {
        if (file_exists(candidates[i])) {
            snprintf(out, out_sz, "%s", candidates[i]);
            return;
        }
    }
    snprintf(out, out_sz, "%s", candidates[3]);
}

static bool resolve_shader_path(const char *arg, char *out, size_t out_sz) {
    // Allow direct path, basename with .glsl, or preset slug without .glsl
    if (strchr(arg, '/')) {
        snprintf(out, out_sz, "%s", arg);
        return file_exists(out);
    }
    size_t len = strlen(arg);
    if (len > 5 && strcmp(arg + len - 5, ".glsl") == 0) {
        snprintf(out, out_sz, "%s/shaders/%s", PROJECT_ROOT, arg);
    } else {
        snprintf(out, out_sz, "%s/shaders/%s.glsl", PROJECT_ROOT, arg);
    }
    return file_exists(out);
}

static int update_ghostty_config(const char *cfg_path, char shader_paths[MAX_SHADERS][1024], int num_shaders, const char *anim_mode) {
    mkdir_p_parent(cfg_path);

    char *old_buf = NULL;
    size_t old_len = 0;
    FILE *fp = fopen(cfg_path, "rb");
    if (fp) {
        fseek(fp, 0, SEEK_END);
        long sz = ftell(fp);
        if (sz > 0) {
            old_len = (size_t)sz;
            old_buf = (char *)malloc(old_len + 1);
            fseek(fp, 0, SEEK_SET);
            if (old_buf) {
                size_t rd = fread(old_buf, 1, old_len, fp);
                old_buf[rd] = '\0';
                old_len = rd;
            }
        }
        fclose(fp);
    }

    // Build cleaned content without any previous pixelfx-ghostty managed block
    size_t cap = old_len + 4096;
    char *new_buf = (char *)malloc(cap);
    if (!new_buf) { free(old_buf); return 1; }
    size_t pos = 0;

    if (old_buf && old_len > 0) {
        bool skipping = false;
        char *line = old_buf;
        while (*line) {
            char *nl = strchr(line, '\n');
            size_t llen = nl ? (size_t)(nl - line + 1) : strlen(line);
            if (strncmp(line, MARKER_START, strlen(MARKER_START)) == 0) {
                skipping = true;
            } else if (skipping) {
                if (strncmp(line, MARKER_END, strlen(MARKER_END)) == 0) {
                    skipping = false;
                }
            } else {
                memcpy(new_buf + pos, line, llen);
                pos += llen;
            }
            if (!nl) break;
            line = nl + 1;
        }
        // Trim trailing blank lines cleanly
        while (pos > 1 && new_buf[pos - 1] == '\n' && new_buf[pos - 2] == '\n') {
            pos--;
        }
    }

    if (num_shaders > 0) {
        if (pos > 0 && new_buf[pos - 1] != '\n') new_buf[pos++] = '\n';
        if (pos > 0) new_buf[pos++] = '\n';
        pos += (size_t)snprintf(new_buf + pos, cap - pos, "%s\n", MARKER_START);
        for (int i = 0; i < num_shaders; i++) {
            pos += (size_t)snprintf(new_buf + pos, cap - pos, "custom-shader = %s\n", shader_paths[i]);
        }
        pos += (size_t)snprintf(new_buf + pos, cap - pos, "custom-shader-animation = %s\n", anim_mode);
        pos += (size_t)snprintf(new_buf + pos, cap - pos, "%s\n", MARKER_END);
    }

    FILE *out = fopen(cfg_path, "wb");
    if (!out) {
        fprintf(stderr, "Error: cannot write Ghostty config '%s': %s\n", cfg_path, strerror(errno));
        free(old_buf);
        free(new_buf);
        return 1;
    }
    fwrite(new_buf, 1, pos, out);
    fclose(out);
    free(old_buf);
    free(new_buf);
    return 0;
}

static int cmp_str(const void *a, const void *b) {
    return strcmp(*(const char *const *)a, *(const char *const *)b);
}

static void list_dir_ext(const char *dir_path, const char *ext) {
    DIR *d = opendir(dir_path);
    if (!d) return;
    char *names[512];
    int n = 0;
    size_t ext_len = strlen(ext);
    struct dirent *ent;
    while ((ent = readdir(d)) != NULL && n < 512) {
        size_t len = strlen(ent->d_name);
        if (len > ext_len && strcmp(ent->d_name + len - ext_len, ext) == 0) {
            char *s = (char *)malloc(len - ext_len + 1);
            memcpy(s, ent->d_name, len - ext_len);
            s[len - ext_len] = '\0';
            names[n++] = s;
        }
    }
    closedir(d);
    qsort(names, (size_t)n, sizeof(char *), cmp_str);
    for (int i = 0; i < n; i++) {
        printf("  %-22s", names[i]);
        if ((i + 1) % 3 == 0 || i + 1 == n) printf("\n");
        free(names[i]);
    }
}

static int cmd_list(void) {
    printf("\x1b[1;36m=== Curated Ghostty Combo Presets ===\x1b[0m\n");
    for (int i = 0; i < NUM_COMBOS; i++) {
        printf("  \x1b[1;33m%-10s\x1b[0m %s\n", COMBOS[i].name, COMBOS[i].desc);
    }
    char dir[1024];
    snprintf(dir, sizeof(dir), "%s/shaders", PROJECT_ROOT);
    printf("\n\x1b[1;36m=== Individual GPU Shaders (stackable) ===\x1b[0m\n");
    list_dir_ext(dir, ".glsl");

    snprintf(dir, sizeof(dir), "%s/assets", PROJECT_ROOT);
    printf("\n\x1b[1;36m=== Native Playable .pfx Animations (Ghostty & Kitty) ===\x1b[0m\n");
    list_dir_ext(dir, ".pfx");

    printf("\nTip: Bake any of 244 patch-gg/pixelfx effects with:\n");
    printf("  pixelfx-term bake <effect-id> [--palette fire|ice|arcane|cyber|neon] [--scale 3]\n");
    return 0;
}

static int cmd_status(const char *cfg_path) {
    printf("Ghostty config: %s\n", cfg_path);
    FILE *fp = fopen(cfg_path, "rb");
    if (!fp) {
        printf("Status: config file does not exist yet.\n");
        return 0;
    }
    char line[1024];
    bool in_block = false;
    bool found = false;
    while (fgets(line, sizeof(line), fp)) {
        if (strncmp(line, MARKER_START, strlen(MARKER_START)) == 0) {
            in_block = true;
            found = true;
            printf("\x1b[1;32mActive pixelfx-ghostty shaders:\x1b[0m\n");
            continue;
        }
        if (in_block) {
            if (strncmp(line, MARKER_END, strlen(MARKER_END)) == 0) {
                in_block = false;
                continue;
            }
            printf("  %s", line);
        }
    }
    fclose(fp);
    if (!found) {
        printf("Status: no pixelfx-ghostty shaders currently enabled.\n");
    }
    return 0;
}

static int cmd_use(int argc, char **argv, const char *cfg_path) {
    if (argc < 1) {
        fprintf(stderr, "Usage: pixelfx-term use <preset|shader> [shader2 ...] [--anim true|always|false]\n");
        return 1;
    }
    const char *anim_mode = "true";
    char paths[MAX_SHADERS][1024];
    int count = 0;

    for (int i = 0; i < argc; i++) {
        if (strcmp(argv[i], "--anim") == 0 && i + 1 < argc) {
            anim_mode = argv[++i];
            continue;
        }
        // Check if it matches a named combo preset
        bool matched_combo = false;
        for (int c = 0; c < NUM_COMBOS; c++) {
            if (strcmp(argv[i], COMBOS[c].name) == 0) {
                matched_combo = true;
                for (int k = 0; k < COMBOS[c].count && count < MAX_SHADERS; k++) {
                    if (!resolve_shader_path(COMBOS[c].shaders[k], paths[count], sizeof(paths[count]))) {
                        fprintf(stderr, "Error: missing shader '%s'\n", COMBOS[c].shaders[k]);
                        return 1;
                    }
                    count++;
                }
                break;
            }
        }
        if (!matched_combo) {
            if (count >= MAX_SHADERS) break;
            if (!resolve_shader_path(argv[i], paths[count], sizeof(paths[count]))) {
                fprintf(stderr, "Error: unknown preset or shader '%s'. Run 'pixelfx-term list'.\n", argv[i]);
                return 1;
            }
            count++;
        }
    }

    if (count == 0) {
        fprintf(stderr, "Error: no shaders specified.\n");
        return 1;
    }

    if (update_ghostty_config(cfg_path, paths, count, anim_mode) != 0) {
        return 1;
    }

    printf("\x1b[1;32mUpdated Ghostty config:\x1b[0m %s\n", cfg_path);
    for (int i = 0; i < count; i++) {
        printf("  + %s\n", paths[i]);
    }
    printf("  custom-shader-animation = %s\n", anim_mode);
    printf("\nPress \x1b[1mCmd + Shift + ,\x1b[0m in Ghostty to hot-reload instantly!\n");
    return 0;
}

static int cmd_off(const char *cfg_path) {
    char empty[MAX_SHADERS][1024];
    if (update_ghostty_config(cfg_path, empty, 0, "true") != 0) return 1;
    printf("\x1b[1;33mDisabled pixelfx shaders in:\x1b[0m %s\n", cfg_path);
    printf("Press \x1b[1mCmd + Shift + ,\x1b[0m in Ghostty to reload.\n");
    return 0;
}

// ---- Base64 encoder for Kitty Graphics Protocol ----
static const char B64[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

static size_t base64_encode(const uint8_t *in, size_t len, char *out) {
    size_t i = 0, o = 0;
    while (i + 2 < len) {
        uint32_t v = ((uint32_t)in[i] << 16) | ((uint32_t)in[i + 1] << 8) | in[i + 2];
        out[o++] = B64[(v >> 18) & 63];
        out[o++] = B64[(v >> 12) & 63];
        out[o++] = B64[(v >> 6) & 63];
        out[o++] = B64[v & 63];
        i += 3;
    }
    if (i < len) {
        uint32_t v = (uint32_t)in[i] << 16;
        if (i + 1 < len) v |= (uint32_t)in[i + 1] << 8;
        out[o++] = B64[(v >> 18) & 63];
        out[o++] = B64[(v >> 12) & 63];
        out[o++] = (i + 1 < len) ? B64[(v >> 6) & 63] : '=';
        out[o++] = '=';
    }
    out[o] = '\0';
    return o;
}

// ---- Native .pfx Binary Player (Unicode TrueColor Half-Blocks + Kitty Graphics Protocol) ----
typedef struct {
    uint16_t w, h, frames, fps_x10;
    uint8_t num_colors, loop;
    uint8_t pal[16][3];
    uint8_t *packed;
    size_t packed_len;
} PfxAsset;

static bool load_pfx(const char *arg, PfxAsset *a) {
    char path[1024];
    if (strchr(arg, '/')) {
        snprintf(path, sizeof(path), "%s", arg);
    } else {
        size_t len = strlen(arg);
        if (len > 4 && strcmp(arg + len - 4, ".pfx") == 0) {
            snprintf(path, sizeof(path), "%s/assets/%s", PROJECT_ROOT, arg);
        } else {
            snprintf(path, sizeof(path), "%s/assets/%s.pfx", PROJECT_ROOT, arg);
        }
    }
    FILE *fp = fopen(path, "rb");
    if (!fp) {
        fprintf(stderr, "Error: cannot open asset '%s'\n", path);
        return false;
    }
    uint8_t hdr[64];
    if (fread(hdr, 1, 64, fp) != 64 || memcmp(hdr, "PFX1", 4) != 0) {
        fprintf(stderr, "Error: invalid .pfx file '%s'\n", path);
        fclose(fp);
        return false;
    }
    a->w          = (uint16_t)(hdr[4] | (hdr[5] << 8));
    a->h          = (uint16_t)(hdr[6] | (hdr[7] << 8));
    a->frames     = (uint16_t)(hdr[8] | (hdr[9] << 8));
    a->fps_x10    = (uint16_t)(hdr[10] | (hdr[11] << 8));
    a->num_colors = hdr[12];
    a->loop       = hdr[13];
    memcpy(a->pal, hdr + 16, 48);

    size_t total_px = (size_t)a->w * a->h * a->frames;
    a->packed_len = (total_px + 1) / 2;
    a->packed = (uint8_t *)malloc(a->packed_len);
    if (!a->packed || fread(a->packed, 1, a->packed_len, fp) != a->packed_len) {
        fprintf(stderr, "Error: truncated .pfx data in '%s'\n", path);
        free(a->packed);
        fclose(fp);
        return false;
    }
    fclose(fp);
    return true;
}

static inline uint8_t pfx_pixel(const PfxAsset *a, uint32_t f, uint32_t x, uint32_t y) {
    if (y >= a->h || x >= a->w) return 0;
    size_t idx = ((size_t)f * a->h + y) * a->w + x;
    uint8_t byte = a->packed[idx >> 1];
    return (idx & 1) ? (byte >> 4) : (byte & 0x0f);
}

static void sleep_ms(int ms) {
    if (ms <= 0) return;
    struct timespec ts;
    ts.tv_sec = ms / 1000;
    ts.tv_nsec = (long)(ms % 1000) * 1000000L;
    nanosleep(&ts, NULL);
}

static int cmd_play(int argc, char **argv) {
    if (argc < 1) {
        fprintf(stderr, "Usage: pixelfx-term play <asset> [--kitty] [--scale N] [--loops N] [--fps N]\n");
        return 1;
    }
    const char *name = argv[0];
    bool kitty_mode = false;
    int kitty_scale = 4;
    int loops = 0; // 0 = infinite
    double fps_override = 0.0;

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--kitty") == 0) kitty_mode = true;
        else if (strcmp(argv[i], "--scale") == 0 && i + 1 < argc) kitty_scale = atoi(argv[++i]);
        else if (strcmp(argv[i], "--loops") == 0 && i + 1 < argc) loops = atoi(argv[++i]);
        else if (strcmp(argv[i], "--fps") == 0 && i + 1 < argc) fps_override = atof(argv[++i]);
    }
    if (kitty_scale < 1) kitty_scale = 1;
    if (kitty_scale > 12) kitty_scale = 12;

    PfxAsset a;
    if (!load_pfx(name, &a)) return 1;

    double fps = fps_override > 0.1 ? fps_override : (a.fps_x10 / 10.0);
    if (fps < 1.0) fps = 8.0;
    int frame_ms = (int)(1000.0 / fps);

    signal(SIGINT, on_signal);
    signal(SIGTERM, on_signal);

    // Hide cursor and reserve clean screen space
    if (kitty_mode) {
        // Nearest-neighbor upscaled RGBA buffer for crisp pixel art via Kitty Graphics Protocol
        uint32_t uw = (uint32_t)a.w * (uint32_t)kitty_scale;
        uint32_t uh = (uint32_t)a.h * (uint32_t)kitty_scale;
        size_t rgba_len = (size_t)uw * uh * 4;
        uint8_t *rgba = (uint8_t *)malloc(rgba_len);
        char *b64 = (char *)malloc(((rgba_len + 2) / 3) * 4 + 16);
        if (!rgba || !b64) {
            free(rgba); free(b64); free(a.packed);
            return 1;
        }
        // Reserve rows & hide cursor
        fputs("\x1b[?25l", stdout);
        fflush(stdout);

        int played_loops = 0;
        while (!g_stop && (loops == 0 || played_loops < loops)) {
            for (uint32_t f = 0; f < a.frames && !g_stop; f++) {
                memset(rgba, 0, rgba_len);
                for (uint32_t y = 0; y < a.h; y++) {
                    for (uint32_t x = 0; x < a.w; x++) {
                        uint8_t c = pfx_pixel(&a, f, x, y);
                        if (!c) continue;
                        uint8_t r = a.pal[c][0], g = a.pal[c][1], b = a.pal[c][2];
                        for (uint32_t sy = 0; sy < (uint32_t)kitty_scale; sy++) {
                            uint32_t dy = y * (uint32_t)kitty_scale + sy;
                            for (uint32_t sx = 0; sx < (uint32_t)kitty_scale; sx++) {
                                size_t o = ((size_t)dy * uw + (x * (uint32_t)kitty_scale + sx)) * 4;
                                rgba[o] = r; rgba[o + 1] = g; rgba[o + 2] = b; rgba[o + 3] = 255;
                            }
                        }
                    }
                }
                size_t b64_len = base64_encode(rgba, rgba_len, b64);
                // Transmit in 4096-byte chunks using Kitty Graphics Protocol (works in Ghostty & Kitty!)
                // i=77 reuses the same image ID so frames replace smoothly without flicker
                fputs("\x1b[s", stdout);
                const size_t CHUNK = 4096;
                for (size_t off = 0; off < b64_len; off += CHUNK) {
                    size_t n = (b64_len - off > CHUNK) ? CHUNK : (b64_len - off);
                    int more = (off + n < b64_len) ? 1 : 0;
                    if (off == 0) {
                        fprintf(stdout, "\x1b_Ga=T,f=32,s=%u,v=%u,i=77,p=1,q=2,m=%d;", uw, uh, more);
                    } else {
                        fprintf(stdout, "\x1b_Gm=%d;", more);
                    }
                    fwrite(b64 + off, 1, n, stdout);
                    fputs("\x1b\\", stdout);
                }
                fputs("\x1b[u", stdout);
                fflush(stdout);
                sleep_ms(frame_ms);
            }
            played_loops++;
        }
        // Clean up Kitty image ID 77 & restore cursor
        fputs("\x1b_Ga=d,d=i,i=77,q=2;\x1b\\\x1b[?25h\n", stdout);
        fflush(stdout);
        free(rgba);
        free(b64);
    } else {
        // Ultra-fast single-buffer Unicode Half-Block TrueColor renderer (works everywhere!)
        uint32_t rows = (a.h + 1) / 2;
        size_t buf_cap = (size_t)rows * ((size_t)a.w * 48 + 32) + 256;
        char *buf = (char *)malloc(buf_cap);
        if (!buf) { free(a.packed); return 1; }

        fputs("\x1b[?25l", stdout);
        bool first = true;
        int played_loops = 0;
        while (!g_stop && (loops == 0 || played_loops < loops)) {
            for (uint32_t f = 0; f < a.frames && !g_stop; f++) {
                size_t p = 0;
                if (!first) {
                    p += (size_t)snprintf(buf + p, buf_cap - p, "\x1b[%uA\r", rows);
                }
                first = false;
                for (uint32_t y = 0; y < a.h; y += 2) {
                    for (uint32_t x = 0; x < a.w; x++) {
                        uint8_t top = pfx_pixel(&a, f, x, y);
                        uint8_t bot = pfx_pixel(&a, f, x, y + 1);
                        if (top == 0 && bot == 0) {
                            p += (size_t)snprintf(buf + p, buf_cap - p, "\x1b[0m ");
                        } else if (top > 0 && bot == 0) {
                            p += (size_t)snprintf(buf + p, buf_cap - p, "\x1b[0;38;2;%u;%u;%um\xe2\x96\x80",
                                                  a.pal[top][0], a.pal[top][1], a.pal[top][2]);
                        } else if (top == 0 && bot > 0) {
                            p += (size_t)snprintf(buf + p, buf_cap - p, "\x1b[0;38;2;%u;%u;%um\xe2\x96\x84",
                                                  a.pal[bot][0], a.pal[bot][1], a.pal[bot][2]);
                        } else {
                            p += (size_t)snprintf(buf + p, buf_cap - p, "\x1b[38;2;%u;%u;%u;48;2;%u;%u;%um\xe2\x96\x80",
                                                  a.pal[top][0], a.pal[top][1], a.pal[top][2],
                                                  a.pal[bot][0], a.pal[bot][1], a.pal[bot][2]);
                        }
                    }
                    p += (size_t)snprintf(buf + p, buf_cap - p, "\x1b[0m\n");
                }
                fwrite(buf, 1, p, stdout);
                fflush(stdout);
                sleep_ms(frame_ms);
            }
            played_loops++;
        }
        fputs("\x1b[0m\x1b[?25h", stdout);
        fflush(stdout);
        free(buf);
    }

    free(a.packed);
    return 0;
}

static int cmd_bake(int argc, char **argv) {
    char baker[1024];
    snprintf(baker, sizeof(baker), "%s/tools/bake-shader.mjs", PROJECT_ROOT);
    char **exec_argv = (char **)malloc((size_t)(argc + 3) * sizeof(char *));
    if (!exec_argv) return 1;
    exec_argv[0] = "node";
    exec_argv[1] = baker;
    for (int i = 0; i < argc; i++) exec_argv[i + 2] = argv[i];
    exec_argv[argc + 2] = NULL;
    execvp("node", exec_argv);
    fprintf(stderr, "Error: failed to invoke node (%s)\n", strerror(errno));
    free(exec_argv);
    return 1;
}

static void print_usage(void) {
    printf("pixelfx-term — Ultra-light GPU pixel-art manager for Ghostty + native player (Ghostty & Kitty)\n\n"
           "Usage:\n"
           "  pixelfx-term list                          List combo presets, GPU shaders & playable assets\n"
           "  pixelfx-term use <preset|shader...>        Activate Ghostty GPU shader(s) (e.g. cozy, arcane, storm)\n"
           "  pixelfx-term off                           Disable pixelfx shaders in Ghostty config\n"
           "  pixelfx-term status                        Show active Ghostty shaders\n"
           "  pixelfx-term play <asset> [--kitty]        Play .pfx pixel animation natively (Ghostty & Kitty)\n"
           "  pixelfx-term bake <effect-id> [opts...]    Bake any of 244 patch-gg/pixelfx effects to GPU shader\n\n"
           "Options:\n"
           "  --config <path>   Override Ghostty config path\n");
}

int main(int argc, char **argv) {
    init_project_root(argc > 0 ? argv[0] : NULL);
    const char *cfg_override = NULL;
    char *filtered[64];
    int narg = 0;

    for (int i = 1; i < argc && narg < 64; i++) {
        if (strcmp(argv[i], "--config") == 0 && i + 1 < argc) {
            cfg_override = argv[++i];
        } else {
            filtered[narg++] = argv[i];
        }
    }

    if (narg < 1 || strcmp(filtered[0], "-h") == 0 || strcmp(filtered[0], "--help") == 0) {
        print_usage();
        return 0;
    }

    char cfg_path[1024];
    resolve_ghostty_config(cfg_path, sizeof(cfg_path), cfg_override);

    if (strcmp(filtered[0], "list") == 0)   return cmd_list();
    if (strcmp(filtered[0], "status") == 0) return cmd_status(cfg_path);
    if (strcmp(filtered[0], "use") == 0)    return cmd_use(narg - 1, filtered + 1, cfg_path);
    if (strcmp(filtered[0], "off") == 0)    return cmd_off(cfg_path);
    if (strcmp(filtered[0], "play") == 0)   return cmd_play(narg - 1, filtered + 1);
    if (strcmp(filtered[0], "bake") == 0)   return cmd_bake(narg - 1, filtered + 1);

    fprintf(stderr, "Unknown command '%s'. Run 'pixelfx-term --help'.\n", filtered[0]);
    return 1;
}
