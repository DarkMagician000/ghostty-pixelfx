// Ghostty Interactive Anime Character GPU Shader — Zenitsu Agatsuma — First Form: Thunderclap & Flash + Long Nichirin Katana
// Source sprite: legeling/awesome-codex-pet (wangfan002) (personal non-commercial use)
// Calibrated for Ghostty macOS Metal (Y-down, 1709 non-empty uvec4 chunks, zero arrays).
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

const int   CH_W          = 48;
const int   CH_H          = 63;
const int   CH_CHUNKS_X   = 2;
const float CH_SCALE      = 3.0000;
const float CH_MARGIN_X   = 28.0000;
const float CH_MARGIN_Y   = 20.0000;

const int   IDLE_START    = 0;
const int   IDLE_COUNT    = 4;
const float IDLE_FPS      = 3.2000;

const int   CHARGE_START  = 4;
const int   CHARGE_COUNT  = 6;
const float CHARGE_FPS    = 9.0000;

const int   BURST_START   = 10;
const int   BURST_COUNT   = 8;
const float BURST_FPS     = 9.5000;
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

uvec4 chF0(int c) {
    switch (c) {
        case 0: return uvec4(0x00000000u, 0x00000000u, 0x10000000u, 0x00000002u);
        case 2: return uvec4(0x00000000u, 0x21000000u, 0x44443111u, 0x00001113u);
        case 4: return uvec4(0x00000000u, 0x11120000u, 0xccccccc1u, 0x0022ccccu);
        case 6: return uvec4(0x00000000u, 0xcc812000u, 0x79ccccccu, 0x01ccccccu);
        case 8: return uvec4(0x00000000u, 0xbccc1110u, 0xccccb99bu, 0x2ccccc97u);
        case 10: return uvec4(0x00000000u, 0x99ccc431u, 0xccccc77cu, 0xcccccbccu);
        case 11: return uvec4(0x00000011u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 12: return uvec4(0x00000000u, 0xcc9cccc1u, 0xccccccccu, 0xcccc7cccu);
        case 13: return uvec4(0x000001ecu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 14: return uvec4(0x11000000u, 0xccc9cccbu, 0xcccbccccu, 0xccc7ccccu);
        case 15: return uvec4(0x00002eccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 16: return uvec4(0xc1000000u, 0xcccbccccu, 0xcc7cccccu, 0xccccccccu);
        case 17: return uvec4(0x00023cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 18: return uvec4(0xc4000000u, 0xcccbccccu, 0xcbbcccccu, 0xccccccccu);
        case 19: return uvec4(0x00026cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 20: return uvec4(0xc8100000u, 0xccc9ccceu, 0xc9ccccccu, 0xbcccccccu);
        case 21: return uvec4(0x0011ccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0xfc100000u, 0xcccc7cedu, 0x9cccccccu, 0xcccbccccu);
        case 23: return uvec4(0x0021ccc7u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0xddc10000u, 0xceedcbddu, 0x9cccbcccu, 0xccc9ccc9u);
        case 25: return uvec4(0x001ccc7cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0xffc10000u, 0xceefebfdu, 0xcccc9cccu, 0xccc9ccc9u);
        case 27: return uvec4(0x01ecccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0xecc41000u, 0xceefe9ceu, 0xcc7ccbccu, 0xcc9ccc99u);
        case 29: return uvec4(0x397cc7ccu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0xc7cc1000u, 0xccccc9ccu, 0xc99cccccu, 0xcc7ccc9cu);
        case 31: return uvec4(0x977c9cccu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0xc7ccc100u, 0xcccccc7cu, 0xc9cccbccu, 0xcc7cc7ccu);
        case 33: return uvec4(0x3996ccccu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0xccbcc100u, 0xcc9ccc6cu, 0xc7cc1ccbu, 0xbc9cc3ccu);
        case 35: return uvec4(0x29779bc7u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0xccbcc100u, 0xcc9cc17cu, 0x9cc39cc9u, 0xbc9cc1ccu);
        case 37: return uvec4(0x11699997u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0xccbc9100u, 0xcc9cb17cu, 0x6b948cbcu, 0x9969c399u);
        case 39: return uvec4(0x14997997u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x6cb99310u, 0xcc6e1b3cu, 0x792d8cbcu, 0x99699361u);
        case 41: return uvec4(0x19979999u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x7c996620u, 0xb3791b1bu, 0x138d8979u, 0x99799116u);
        case 43: return uvec4(0x21679939u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x7c996910u, 0x17799719u, 0xbc676979u, 0x99799637u);
        case 45: return uvec4(0x02379739u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x99691100u, 0x177b9116u, 0xb66bd599u, 0x69611bddu);
        case 47: return uvec4(0x00239749u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x99371000u, 0x8d334d16u, 0xdddd8777u, 0x39939dddu);
        case 49: return uvec4(0x00116463u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x97171000u, 0xddddd417u, 0xddddddddu, 0x7594ddddu);
        case 51: return uvec4(0x001374d9u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x94971000u, 0xddddd319u, 0xddddddddu, 0xb788d6ddu);
        case 53: return uvec4(0x000176ddu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x73220000u, 0xddddd419u, 0xdd1dddddu, 0xddddd41du);
        case 55: return uvec4(0x0000171du, 0x00000000u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x12000000u, 0x3fd4d199u, 0x44fdddddu, 0x418ddd86u);
        case 57: return uvec4(0x00000136u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x00000000u, 0xd44d4471u, 0xddddddddu, 0x663dddddu);
        case 59: return uvec4(0x00000015u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x00000000u, 0xdddd4211u, 0xddddddddu, 0x1993fdddu);
        case 61: return uvec4(0x00000001u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0xf0000000u, 0xdddd2fffu, 0xddddddddu, 0xcccb43ddu);
        case 63: return uvec4(0x00000046u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0xf0000000u, 0xddf2ffffu, 0xdddd57ddu, 0xc9ccc11du);
        case 65: return uvec4(0x000001ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0xf0000000u, 0x4410ffffu, 0x18dffdddu, 0xffbcc616u);
        case 67: return uvec4(0x00001cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0xf0000000u, 0x6100ffffu, 0xd8411134u, 0xffd9cc13u);
        case 69: return uvec4(0x00001ccfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0xf0000000u, 0xc3000fffu, 0x33d111bcu, 0xcccc7cc3u);
        case 71: return uvec4(0x0001ccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00000000u, 0xcc200000u, 0x311331ccu, 0xcccc7cc3u);
        case 73: return uvec4(0x0001cfccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00000000u, 0xef110000u, 0x4df141fbu, 0xcccfe9c3u);
        case 75: return uvec4(0x0013cffcu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x00000100u, 0xcce20000u, 0x4dd141fbu, 0xccceb7c4u);
        case 77: return uvec4(0x0023cfccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x00111c10u, 0xcee32000u, 0x144341c6u, 0xcfcb97b1u);
        case 79: return uvec4(0x00247cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x018d3910u, 0xbcec2000u, 0x133311c4u, 0xffccccc3u);
        case 81: return uvec4(0x00297ccfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x18f9f320u, 0x9cccb202u, 0x41611194u, 0xffcccb99u);
        case 83: return uvec4(0x014b7cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xfeff1200u, 0x9c411111u, 0x7911617cu, 0xcccc999fu);
        case 85: return uvec4(0x01cc6cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xff410000u, 0x997d666bu, 0xb9961169u, 0xc99d999fu);
        case 87: return uvec4(0x4bcc66ccu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0xd1100000u, 0x419bdf9fu, 0x99711179u, 0xc9ff999bu);
        case 89: return uvec4(0x9cc976ccu, 0x0000002bu, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x10000000u, 0x8d1988f4u, 0x4443fd13u, 0x999ff999u);
        case 91: return uvec4(0xcc9c71cbu, 0x0000127fu, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x10000000u, 0x49d4bf13u, 0x343f43ddu, 0x99999994u);
        case 93: return uvec4(0xdccc9399u, 0x000119dfu, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x60000000u, 0xbf7d1986u, 0x34f1ddddu, 0xf9999991u);
        case 95: return uvec4(0x97cc93bfu, 0x00179999u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x20000000u, 0xb6bd18b3u, 0x31f6ddddu, 0xd99bf933u);
        case 97: return uvec4(0x999c63bfu, 0x00599b99u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0x00000000u, 0xb6d11111u, 0x11f6ddddu, 0x999bf194u);
        case 99: return uvec4(0xff9113b9u, 0x0249bf99u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x10000000u, 0x81134317u, 0x3184bddbu, 0x99664693u);
        case 101: return uvec4(0xfd413399u, 0x019bff9fu, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0xb2000000u, 0x34444446u, 0x1d9c1661u, 0xb1799713u);
        case 103: return uvec4(0x99333399u, 0x01999b99u, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0x92000000u, 0x44443441u, 0x1bf63344u, 0x33111333u);
        case 105: return uvec4(0xb9133311u, 0x01611399u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x12000000u, 0x44444441u, 0x1b613444u, 0x44444443u);
        case 107: return uvec4(0xd3113334u, 0x011019dfu, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0x10000000u, 0x44444441u, 0x14333334u, 0x44434443u);
        case 109: return uvec4(0x31233344u, 0x000019bfu, 0x00000000u, 0x00000000u);
        case 110: return uvec4(0x20000000u, 0x44444331u, 0x11333333u, 0x44344443u);
        case 111: return uvec4(0x20023334u, 0x00029994u, 0x00000000u, 0x00000000u);
        case 112: return uvec4(0x00000000u, 0x33333131u, 0x22211133u, 0x43344433u);
        case 113: return uvec4(0x00011333u, 0x00013322u, 0x00000000u, 0x00000000u);
        case 114: return uvec4(0x00000000u, 0x33339d75u, 0x00001213u, 0x81133331u);
        case 115: return uvec4(0x00002119u, 0x00001200u, 0x00000000u, 0x00000000u);
        case 116: return uvec4(0x10000000u, 0x199fc913u, 0x00000002u, 0xbf941323u);
        case 117: return uvec4(0x0000017fu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 118: return uvec4(0x81000000u, 0x01bde918u, 0x00000000u, 0x763bb200u);
        case 119: return uvec4(0x0000016bu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 120: return uvec4(0x41000000u, 0x02763343u, 0x00000000u, 0x48831000u);
        case 121: return uvec4(0x00000136u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 122: return uvec4(0xf1000000u, 0x0018ffffu, 0x00000000u, 0xf4ff1000u);
        case 123: return uvec4(0x00000063u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 124: return uvec4(0x10000000u, 0x00011111u, 0x00000000u, 0x11111000u);
        case 125: return uvec4(0x00000011u, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF1(int c) {
    switch (c) {
        case 0: return uvec4(0x00000000u, 0x00000000u, 0x22222200u, 0x00000112u);
        case 2: return uvec4(0x00000000u, 0x10000000u, 0x88866411u, 0x00222188u);
        case 4: return uvec4(0x00000000u, 0x62100000u, 0xccccccbbu, 0x113eccccu);
        case 6: return uvec4(0x00000000u, 0xcc121000u, 0xbcccc9ccu, 0x1cccccc7u);
        case 8: return uvec4(0x00000000u, 0xccc61200u, 0xccc99999u, 0xccccb99cu);
        case 9: return uvec4(0x00000004u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 10: return uvec4(0x00000000u, 0x9ccc8110u, 0xcccc99c9u, 0xcccbccccu);
        case 11: return uvec4(0x0000011cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 12: return uvec4(0x00000000u, 0xc9cccc12u, 0xcc9bccccu, 0xccc9ccccu);
        case 13: return uvec4(0x00021cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 14: return uvec4(0x00000000u, 0xc9bccce2u, 0xc9ecccccu, 0xcc9cccccu);
        case 15: return uvec4(0x0001ccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 16: return uvec4(0x20000000u, 0xc9ccccc8u, 0x9cccccccu, 0xccccccccu);
        case 17: return uvec4(0x001bccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 18: return uvec4(0x10000000u, 0xcc9cccccu, 0x9cccccccu, 0xccccccccu);
        case 19: return uvec4(0x002cccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 20: return uvec4(0xc2000000u, 0xccccccdcu, 0xccccccccu, 0xcccccccbu);
        case 21: return uvec4(0x024cccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0xe3000000u, 0xcee9cedeu, 0xccccccccu, 0xcc7ccccbu);
        case 23: return uvec4(0x014ccb9cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0xe8100000u, 0xcfdcefddu, 0xccc7ccccu, 0xcc7ccc9bu);
        case 25: return uvec4(0x11ccc7ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0xcb200000u, 0xcfee9edeu, 0xcccbccccu, 0xcccccc9cu);
        case 27: return uvec4(0x7ccc7cccu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0xcc110000u, 0xceee9cccu, 0xc7cbccccu, 0xc9ccc99cu);
        case 29: return uvec4(0x75c9ccccu, 0x00000013u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x9cc20000u, 0xccccc9ccu, 0x7ccbccccu, 0xc7cc79ccu);
        case 31: return uvec4(0x67bcccccu, 0x00000019u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x9cc82000u, 0xccccc9ccu, 0x7cc3ccccu, 0xc7cc7cccu);
        case 33: return uvec4(0x996ccc9cu, 0x00000023u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x9cc82000u, 0xcbccc9ccu, 0x9cb3cc7cu, 0xc7cc1cc9u);
        case 35: return uvec4(0x95799e7bu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x9cc82000u, 0xc9cc19ccu, 0xcc19ec9cu, 0xc7cc1996u);
        case 37: return uvec4(0x17999969u, 0x00000001u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x9cc61000u, 0xcbcb19ccu, 0x94b6cbccu, 0x969c1997u);
        case 39: return uvec4(0x19959979u, 0x00000002u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x7c771000u, 0xc4b487c7u, 0x91d6cbccu, 0x96991437u);
        case 41: return uvec4(0x99799979u, 0x00000002u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x79793100u, 0x149166c7u, 0x1fd6979bu, 0x97991671u);
        case 43: return uvec4(0x17799969u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x96679100u, 0x947b7696u, 0xcb7b5791u, 0x97693b47u);
        case 45: return uvec4(0x01795166u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x96611000u, 0x6cc91669u, 0x77dd5991u, 0x9916bdd7u);
        case 47: return uvec4(0x02394b66u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x91620000u, 0xdddbd369u, 0xddd8343du, 0x991dddddu);
        case 49: return uvec4(0x00111d86u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x71620000u, 0xdddd3199u, 0xddddddddu, 0x461dddddu);
        case 51: return uvec4(0x01171dbbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x37610000u, 0xdddd3199u, 0xddddddddu, 0xaddd1dddu);
        case 53: return uvec4(0x001773dbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x11000000u, 0xdddd1436u, 0x31ddddddu, 0x4dddd133u);
        case 55: return uvec4(0x00014644u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x10000000u, 0x441f1761u, 0xddddddd1u, 0x68ddddddu);
        case 57: return uvec4(0x00001477u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x00000000u, 0xddd81110u, 0xddddddddu, 0x633dddddu);
        case 59: return uvec4(0x00000133u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x00000000u, 0xddd80000u, 0xddddddddu, 0x3938ddddu);
        case 61: return uvec4(0x00000023u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x00000000u, 0xddffff00u, 0xddd57dddu, 0xccc618ddu);
        case 63: return uvec4(0x000001ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x00000000u, 0xd8dffff0u, 0xdddabdddu, 0xcccb314du);
        case 65: return uvec4(0x00002cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x00000000u, 0x11fffff0u, 0x18888884u, 0xfbcc9141u);
        case 67: return uvec4(0x0001ccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x00000000u, 0x10ffff00u, 0x6d83167cu, 0xfeccc134u);
        case 69: return uvec4(0x0002cccfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x00000000u, 0xc2000000u, 0x4f6117ccu, 0xffc9cc14u);
        case 71: return uvec4(0x0014ccffu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00000000u, 0xe6000000u, 0x331338ccu, 0xccc79c14u);
        case 73: return uvec4(0x0013fcccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00000000u, 0xf8200000u, 0x4d3348c9u, 0xccec6c14u);
        case 75: return uvec4(0x001cffccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x00000120u, 0xcc100000u, 0x4d3348c7u, 0xcffe6c14u);
        case 77: return uvec4(0x021ffcccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x00222c62u, 0xcfc30000u, 0x443348bcu, 0xfccb7913u);
        case 79: return uvec4(0x0247ccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x011ffb62u, 0xbce40000u, 0x3313367cu, 0xfccc9611u);
        case 81: return uvec4(0x0277cccfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x1f89f120u, 0xddec1002u, 0x1d131649u, 0xfcccc991u);
        case 83: return uvec4(0x0196bccfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xdbbd1200u, 0x9d131111u, 0x93131759u, 0xcccc99b7u);
        case 85: return uvec4(0x5bb6bcccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xdf320000u, 0x93cfd1d9u, 0x999119b9u, 0xcbf99bfbu);
        case 87: return uvec4(0xccc77cccu, 0x00000002u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x81200000u, 0x33b88fbdu, 0x99131677u, 0x9ff99bd9u);
        case 89: return uvec4(0x9c974ccbu, 0x00000049u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x20000000u, 0xdd1bf881u, 0x343f8113u, 0x99ff9999u);
        case 91: return uvec4(0x9bb76c99u, 0x000021bfu, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x10000000u, 0x8966bd64u, 0x48f86dddu, 0x99999993u);
        case 93: return uvec4(0xbbc91b99u, 0x000279ffu, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x10000000u, 0x3dddb8f7u, 0x3f4dddddu, 0x99999914u);
        case 95: return uvec4(0x5cc91bfdu, 0x002b9999u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x30000000u, 0x94dd16c1u, 0x1d6dddddu, 0x99bd9413u);
        case 97: return uvec4(0xb9931bf9u, 0x02699999u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0x00000000u, 0x74f11111u, 0x1d6dddddu, 0x9dfd6761u);
        case 99: return uvec4(0xf9711999u, 0x0199f999u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x10000000u, 0x41144169u, 0x111ddd96u, 0x97767934u);
        case 101: return uvec4(0xff631999u, 0x199ff99fu, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x20000000u, 0x44434419u, 0x4bd3b8d3u, 0x46777131u);
        case 103: return uvec4(0xbb131999u, 0x1999d99bu, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0x62000000u, 0x44444431u, 0xffd13344u, 0x31111431u);
        case 105: return uvec4(0xb7331133u, 0x19311999u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x62000000u, 0x44443441u, 0xd7434444u, 0x44444441u);
        case 107: return uvec4(0xb1233344u, 0x011139dfu, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0x20000000u, 0x44443441u, 0x13333444u, 0x44444441u);
        case 109: return uvec4(0x11133344u, 0x000139fdu, 0x00000000u, 0x00000000u);
        case 110: return uvec4(0x00000000u, 0x44443431u, 0x43333333u, 0x44344441u);
        case 111: return uvec4(0x20013334u, 0x000179d7u, 0x00000000u, 0x00000000u);
        case 112: return uvec4(0x00000000u, 0x33443132u, 0x11213333u, 0x34344431u);
        case 113: return uvec4(0x00013333u, 0x00019911u, 0x00000000u, 0x00000000u);
        case 114: return uvec4(0x00000000u, 0x3434bf71u, 0x00012134u, 0x11133331u);
        case 115: return uvec4(0x00001119u, 0x00022220u, 0x00000000u, 0x00000000u);
        case 116: return uvec4(0x00000000u, 0x168db761u, 0x00000021u, 0xbb643112u);
        case 117: return uvec4(0x0000119du, 0x00000000u, 0x00000000u, 0x00000000u);
        case 118: return uvec4(0x11000000u, 0x13cdf91fu, 0x00000000u, 0x61e97100u);
        case 119: return uvec4(0x0000017bu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 120: return uvec4(0x42000000u, 0x01763386u, 0x00000000u, 0x88842000u);
        case 121: return uvec4(0x00000144u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 122: return uvec4(0xf2000000u, 0x016fffffu, 0x00000000u, 0xf8ff2000u);
        case 123: return uvec4(0x000001fdu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 124: return uvec4(0x10000000u, 0x00111111u, 0x00000000u, 0x11111000u);
        case 125: return uvec4(0x00000011u, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF2(int c) {
    switch (c) {
        case 0: return uvec4(0x00000000u, 0x00000000u, 0x22222200u, 0x00000022u);
        case 2: return uvec4(0x00000000u, 0x00000000u, 0x88666432u, 0x00022366u);
        case 4: return uvec4(0x00000000u, 0x11000000u, 0xcccccb88u, 0x021eccccu);
        case 6: return uvec4(0x00000000u, 0xcc110000u, 0x7cccc9ccu, 0x2bccccc7u);
        case 8: return uvec4(0x00000000u, 0xcce11000u, 0xcccc9999u, 0x6ccccb9cu);
        case 9: return uvec4(0x00000001u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 10: return uvec4(0x00000000u, 0x9ccc3300u, 0xcccc77c9u, 0xcccc7cccu);
        case 11: return uvec4(0x0000021cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 12: return uvec4(0x00000000u, 0xb9cccb20u, 0xcc99ccccu, 0xccc9ccccu);
        case 13: return uvec4(0x000016ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 14: return uvec4(0x00000000u, 0xc9cccc81u, 0xccbcccccu, 0xccccccccu);
        case 15: return uvec4(0x00013cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 16: return uvec4(0x00000000u, 0xc9ccccc1u, 0xcbccccccu, 0xccccccccu);
        case 17: return uvec4(0x00028cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 18: return uvec4(0x10000000u, 0xccbcccceu, 0xbcccccccu, 0xccccccccu);
        case 19: return uvec4(0x0003ccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 20: return uvec4(0x82000000u, 0xcccccedcu, 0xccccccccu, 0xcccccccbu);
        case 21: return uvec4(0x001cccc9u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0x81000000u, 0xccbccffcu, 0xccccccccu, 0xccc9ccc9u);
        case 23: return uvec4(0x003ccc9cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0xc1000000u, 0xcfd7fffdu, 0xccccccccu, 0xcc9bcc99u);
        case 25: return uvec4(0x01bccbccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0xcb200000u, 0xcddcbffeu, 0xcbccccccu, 0xcc9ccc9cu);
        case 27: return uvec4(0x16ccc7ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0xcc100000u, 0xceec9cccu, 0xb9ccccccu, 0xc9ccc79cu);
        case 29: return uvec4(0x97cc9bccu, 0x00000002u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0xcc810000u, 0xcccc9ccbu, 0xbcccccccu, 0xc9ccb9ccu);
        case 31: return uvec4(0x9697ccccu, 0x00000027u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x7cc10000u, 0xcbcc9cccu, 0xbcc1ccccu, 0xc7cc9cccu);
        case 33: return uvec4(0x7995ccbcu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x7cc10000u, 0xc7cc9cccu, 0x9c63cc7cu, 0xc9cc3cccu);
        case 35: return uvec4(0x17699c99u, 0x00000001u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x7cc10000u, 0xc7cc4cccu, 0x9c1bcc9cu, 0xb7cc1999u);
        case 37: return uvec4(0x13999969u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x7c910000u, 0xc7c94cccu, 0x96bbcbccu, 0x96993971u);
        case 39: return uvec4(0x27997969u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x79631000u, 0x69916cbcu, 0x73dbcbccu, 0x96991736u);
        case 41: return uvec4(0x39969969u, 0x00000001u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x79192000u, 0x1991699cu, 0x6ddd9799u, 0x96991774u);
        case 43: return uvec4(0x16599919u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x99191000u, 0x6969497bu, 0xcb975991u, 0x97664b59u);
        case 45: return uvec4(0x01397137u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x99112000u, 0x3cc11979u, 0x64dd5991u, 0x9937adddu);
        case 47: return uvec4(0x00197b37u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x79100000u, 0xdbb86179u, 0xddd8346du, 0x594dddddu);
        case 49: return uvec4(0x01111db3u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x69100000u, 0xdddd3797u, 0xddddddddu, 0x463dddddu);
        case 51: return uvec4(0x01171db9u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x35100000u, 0xdddd1797u, 0xddddddddu, 0x9ddd16ddu);
        case 53: return uvec4(0x003771ddu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x21000000u, 0xdddd1119u, 0x11ddddddu, 0x8dddf111u);
        case 55: return uvec4(0x00024668u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x00000000u, 0x13114921u, 0xddddddd1u, 0x61ddddddu);
        case 57: return uvec4(0x00001176u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0xff000000u, 0xddd1112fu, 0xddddddddu, 0x464dddddu);
        case 59: return uvec4(0x00000134u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0xfff00000u, 0xddd100ffu, 0xddddddddu, 0xccc1fdddu);
        case 61: return uvec4(0x00000013u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0xfff00000u, 0xdd3000ffu, 0xddd5adddu, 0xccc718ddu);
        case 63: return uvec4(0x0000018cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0xfff00000u, 0x811000ffu, 0xdddaddddu, 0xbccb413du);
        case 65: return uvec4(0x00002cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0xfff00000u, 0x100000ffu, 0x38888881u, 0xfcccc331u);
        case 67: return uvec4(0x00006ccfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x00000000u, 0x30000000u, 0xdd8317bcu, 0xfdbbc338u);
        case 69: return uvec4(0x00026ccfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x00000000u, 0x31000000u, 0x3d111cceu, 0xcccbcc13u);
        case 71: return uvec4(0x0001ccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00000000u, 0xc1000000u, 0x33133cc9u, 0xcccb7c13u);
        case 73: return uvec4(0x0001dcccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00000000u, 0xfe100000u, 0x4f433eccu, 0xccfc6c14u);
        case 75: return uvec4(0x002cffccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x00000310u, 0xce300000u, 0x48434dccu, 0xccccbb14u);
        case 77: return uvec4(0x001cfcccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x00211e30u, 0xcf810000u, 0x443448bcu, 0xfcc77911u);
        case 79: return uvec4(0x0017ccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x018b8630u, 0x9cc10000u, 0x3313369cu, 0xfccccc61u);
        case 81: return uvec4(0x0047ccffu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x34dbf150u, 0xbccb2001u, 0x38111667u, 0xfccccb96u);
        case 83: return uvec4(0x02b69cefu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xf9f31100u, 0x9c117111u, 0x99141799u, 0xccc999ffu);
        case 85: return uvec4(0x16c97cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xfd410000u, 0x71bd8388u, 0xb9941699u, 0xcbbd99fdu);
        case 87: return uvec4(0x6cc96cccu, 0x00000002u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x81000000u, 0x113bff9fu, 0x99111479u, 0x9dfd99f9u);
        case 89: return uvec4(0x9c997cccu, 0x00000029u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x10000000u, 0xd78cd6d4u, 0x3448d113u, 0x99ff9996u);
        case 91: return uvec4(0xcb993cb9u, 0x0000119fu, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x20000000u, 0x66b1bf16u, 0x44ff1dddu, 0x99999793u);
        case 93: return uvec4(0x9bcc1b99u, 0x000149dfu, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x40000000u, 0xdd9d69d3u, 0x4f64dddbu, 0xd9999933u);
        case 95: return uvec4(0x79cc19ffu, 0x00279999u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x20000000u, 0x63dd1bb1u, 0x3d1dddddu, 0x999f9413u);
        case 97: return uvec4(0xb99b19ffu, 0x00499999u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0x00000000u, 0xf4b11171u, 0x181ddddbu, 0x99ff6673u);
        case 99: return uvec4(0xfdb119f9u, 0x0169df99u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x50000000u, 0x63133349u, 0x3364dddbu, 0x97664963u);
        case 101: return uvec4(0xfd631999u, 0x0199ff9du, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x20000000u, 0x44434419u, 0x1d9d77d1u, 0x6399b133u);
        case 103: return uvec4(0x99131999u, 0x01999f9bu, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0x62000000u, 0x44444446u, 0xfcd43344u, 0x31111343u);
        case 105: return uvec4(0x97133133u, 0x01641199u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x61000000u, 0x44444441u, 0xdd133444u, 0x44444443u);
        case 107: return uvec4(0xf4213334u, 0x0111199fu, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0x20000000u, 0x44444441u, 0x33333344u, 0x44444443u);
        case 109: return uvec4(0x42014344u, 0x0000299fu, 0x00000000u, 0x00000000u);
        case 110: return uvec4(0x00000000u, 0x44444441u, 0x33333334u, 0x44444443u);
        case 111: return uvec4(0x30013334u, 0x00023999u, 0x00000000u, 0x00000000u);
        case 112: return uvec4(0x00000000u, 0x34433312u, 0x22211333u, 0x43344433u);
        case 113: return uvec4(0x00011334u, 0x00029991u, 0x00000000u, 0x00000000u);
        case 114: return uvec4(0x00000000u, 0x3338bd92u, 0x20001133u, 0x63133333u);
        case 115: return uvec4(0x00002118u, 0x00002220u, 0x00000000u, 0x00000000u);
        case 116: return uvec4(0x10000000u, 0x179fb7e1u, 0x00000011u, 0xcd931110u);
        case 117: return uvec4(0x0000016fu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 118: return uvec4(0x11000000u, 0x23bdd738u, 0x00000000u, 0x96d97200u);
        case 119: return uvec4(0x0000013du, 0x00000000u, 0x00000000u, 0x00000000u);
        case 120: return uvec4(0x42000000u, 0x02483446u, 0x00000000u, 0x48f31000u);
        case 121: return uvec4(0x00000211u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 122: return uvec4(0xf2000000u, 0x0318ffffu, 0x00000000u, 0xfdff1000u);
        case 123: return uvec4(0x00000038u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 124: return uvec4(0x10000000u, 0x00011111u, 0x00000000u, 0x11111000u);
        case 125: return uvec4(0x00000011u, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF3(int c) {
    switch (c) {
        case 0: return uvec4(0x00000000u, 0x00000000u, 0x11111100u, 0x00000021u);
        case 2: return uvec4(0x00000000u, 0x20000000u, 0x66666622u, 0x00011116u);
        case 4: return uvec4(0x00000000u, 0x82200000u, 0xcccccc88u, 0x0126bcccu);
        case 6: return uvec4(0x00000000u, 0xcc120000u, 0x7cccc9bcu, 0x03ccccc7u);
        case 8: return uvec4(0x00000000u, 0xccc61200u, 0xcccc9999u, 0x1ccccc7cu);
        case 10: return uvec4(0x00000000u, 0x9ccc8410u, 0xccccb7cbu, 0xcccccbccu);
        case 11: return uvec4(0x00000024u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 12: return uvec4(0x00000000u, 0xcbcccc42u, 0xccc9ccccu, 0xcccbccccu);
        case 13: return uvec4(0x000001ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 14: return uvec4(0x00000000u, 0xccccccc1u, 0xcc9cccccu, 0xcccbccccu);
        case 15: return uvec4(0x00001eccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 16: return uvec4(0x20000000u, 0xccccccc8u, 0xc9ccccccu, 0xccccccccu);
        case 17: return uvec4(0x00024cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 18: return uvec4(0x40000000u, 0xcc9cccccu, 0xccccccccu, 0xccccccccu);
        case 19: return uvec4(0x0001ecccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 20: return uvec4(0xc2000000u, 0xcccbccfcu, 0xbcccccccu, 0xccccccc9u);
        case 21: return uvec4(0x0026cccbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0xe4000000u, 0xcee9cdddu, 0xccccccccu, 0xccc9ccc9u);
        case 23: return uvec4(0x0026cccbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0xeb100000u, 0xfdfecfffu, 0xcccc9cccu, 0xcc99ccb9u);
        case 25: return uvec4(0x001ccc9cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0xcc100000u, 0xddde7cdcu, 0xcbcc9cccu, 0xcc9cccbcu);
        case 27: return uvec4(0x03ccc7ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0xccc10000u, 0xeeee9cccu, 0xc9cc9cccu, 0xcbccc97cu);
        case 29: return uvec4(0x49ccb6ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x9cc30000u, 0xccccb7ccu, 0xcbcc9cccu, 0xcbccc9bcu);
        case 31: return uvec4(0x9777bcccu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0xbcc82000u, 0xccccc7ccu, 0xccc19cccu, 0xcbcccbccu);
        case 33: return uvec4(0x7995cccbu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0xbcc82000u, 0xcbccc7ccu, 0x7cb17cbcu, 0xcbccbbccu);
        case 35: return uvec4(0x19699bc9u, 0x00000001u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0xbcc82000u, 0xcbcc17ccu, 0x6c8b4cbcu, 0xc9ccb797u);
        case 37: return uvec4(0x14799967u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0xbcc61000u, 0xc9cc19ccu, 0x993b4cbcu, 0x9799b791u);
        case 39: return uvec4(0x11995969u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x9c791000u, 0xb194e3c7u, 0x768d6bbcu, 0x97996731u);
        case 41: return uvec4(0x19969969u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x99674100u, 0x139473b6u, 0x1ddd4597u, 0x97996941u);
        case 43: return uvec4(0x11799919u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x96679200u, 0x93467377u, 0xbbbb8797u, 0x97796b86u);
        case 45: return uvec4(0x01199619u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x96611100u, 0xbbc84369u, 0x668d7996u, 0x79733ddfu);
        case 47: return uvec4(0x00279419u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x91620000u, 0xddddd149u, 0xdddd111du, 0x6998ddddu);
        case 49: return uvec4(0x001136b4u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x64620000u, 0xdddd6399u, 0xddddddddu, 0x7468ddddu);
        case 51: return uvec4(0x002466dbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x43100000u, 0xdddd7199u, 0xddddddddu, 0x99ddd1ddu);
        case 53: return uvec4(0x000174fdu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x31000000u, 0xdddd3643u, 0x114dddddu, 0x88ddd311u);
        case 55: return uvec4(0x00001548u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x10000000u, 0x113d1962u, 0xddddddd3u, 0x64ddddddu);
        case 57: return uvec4(0x00000117u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x00000000u, 0xdddd1110u, 0xddddddddu, 0x143bddddu);
        case 59: return uvec4(0x00000021u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x00000000u, 0xddd81000u, 0xddddddddu, 0xccc48dddu);
        case 61: return uvec4(0x00000001u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x00000000u, 0xddd2fff0u, 0xdddd8dddu, 0xcccb41ddu);
        case 63: return uvec4(0x0000001cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x00000000u, 0xd45fffffu, 0xdddbbdddu, 0xcccc9318u);
        case 65: return uvec4(0x000002ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x00000000u, 0x120fffffu, 0x38666666u, 0xffbcc63du);
        case 67: return uvec4(0x00002cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x00000000u, 0xb200fff0u, 0x46d3317bu, 0xfffbcc13u);
        case 69: return uvec4(0x00002cceu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x00000000u, 0xc2000000u, 0x31d411beu, 0xcccc7c83u);
        case 71: return uvec4(0x00013cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00000000u, 0xce100000u, 0x443141ccu, 0xccccbcb4u);
        case 73: return uvec4(0x00011fccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00000200u, 0xfd100000u, 0x4fd141fbu, 0xccedc7b8u);
        case 75: return uvec4(0x0001cffcu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x00001410u, 0xcce20000u, 0x444141e6u, 0xcffcc6b3u);
        case 77: return uvec4(0x0001cfccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x00221b10u, 0xccf62000u, 0x444341c4u, 0xdfdb9961u);
        case 79: return uvec4(0x00237cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x21fd1c10u, 0x79c72000u, 0x133131b3u, 0xfdccccb3u);
        case 81: return uvec4(0x00297ccfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x6fe8f120u, 0x9ff91101u, 0x91d131b7u, 0xffcccb99u);
        case 83: return uvec4(0x001b7bccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xbdd82000u, 0x97349341u, 0x9941417fu, 0xcccc99bfu);
        case 85: return uvec4(0x038c6bccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xff110000u, 0x94bd63dbu, 0x999b1169u, 0xc99f99bfu);
        case 87: return uvec4(0x1bcc74ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x61000000u, 0x461bfdbfu, 0x96433147u, 0x99ffb9b9u);
        case 89: return uvec4(0xb9c976ccu, 0x00000016u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x10000000u, 0xddd378d1u, 0x144df111u, 0x999dd999u);
        case 91: return uvec4(0xfc9c44c9u, 0x00002179u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x10000000u, 0x46d8b887u, 0x44d88dddu, 0x99999791u);
        case 93: return uvec4(0xfbbc44b9u, 0x0001679fu, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x62000000u, 0xfb6d1b81u, 0x41d1ddddu, 0xf9999991u);
        case 95: return uvec4(0x97bc44dfu, 0x00039999u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x10000000u, 0x93dd1161u, 0x318dddddu, 0x999dd661u);
        case 97: return uvec4(0x9d9b14dfu, 0x00299b99u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0x00000000u, 0xf1b11361u, 0x1188ddddu, 0x999b9671u);
        case 99: return uvec4(0xbf9414d9u, 0x00199d99u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x50000000u, 0x33334419u, 0x31d37d7du, 0x99116993u);
        case 101: return uvec4(0xffb13499u, 0x0299ff9bu, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x50000000u, 0x44444437u, 0x1bbd1334u, 0x31999613u);
        case 103: return uvec4(0x99733399u, 0x02999b99u, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0x71000000u, 0x44443441u, 0x39f33344u, 0x34331443u);
        case 105: return uvec4(0x9b733111u, 0x02b11199u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x60000000u, 0x44444441u, 0x18433344u, 0x44444443u);
        case 107: return uvec4(0xfb123334u, 0x0222019fu, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0x20000000u, 0x44444441u, 0x13333344u, 0x44434443u);
        case 109: return uvec4(0xb1023334u, 0x0000219fu, 0x00000000u, 0x00000000u);
        case 110: return uvec4(0x00000000u, 0x44444431u, 0x11113333u, 0x44444443u);
        case 111: return uvec4(0x11001333u, 0x0000199bu, 0x00000000u, 0x00000000u);
        case 112: return uvec4(0x00000000u, 0x33311162u, 0x11121333u, 0x33344444u);
        case 113: return uvec4(0x10001333u, 0x00001791u, 0x00000000u, 0x00000000u);
        case 114: return uvec4(0x00000000u, 0x1114bf71u, 0x10001113u, 0xb1133331u);
        case 115: return uvec4(0x00000119u, 0x00001110u, 0x00000000u, 0x00000000u);
        case 116: return uvec4(0x20000000u, 0x149dc961u, 0x00000002u, 0xdbd76111u);
        case 117: return uvec4(0x00000239u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 118: return uvec4(0x12000000u, 0x01cbe93fu, 0x00000000u, 0x971f9200u);
        case 119: return uvec4(0x00000019u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 120: return uvec4(0x31000000u, 0x01633333u, 0x00000000u, 0x34d13200u);
        case 121: return uvec4(0x00000014u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 122: return uvec4(0xf2000000u, 0x0018ffffu, 0x00000000u, 0xd84d8200u);
        case 123: return uvec4(0x00000013u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 124: return uvec4(0x10000000u, 0x00011111u, 0x00000000u, 0x11111000u);
        case 125: return uvec4(0x00000001u, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF4(int c) {
    switch (c) {
        case 30: return uvec4(0x00000000u, 0x10000000u, 0x02444411u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0xc3200000u, 0x3cccccccu, 0x00000002u);
        case 34: return uvec4(0x00000000u, 0xccc20000u, 0xcccc99ccu, 0x0000002cu);
        case 36: return uvec4(0x00000000u, 0x9ccc2000u, 0xccb9ccc7u, 0x000002ccu);
        case 38: return uvec4(0x00000000u, 0x7c9cc100u, 0xccccccccu, 0x00002cccu);
        case 39: return uvec4(0xa0000000u, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x00000000u, 0xccc9cc10u, 0xcccccc9cu, 0x0002bccbu);
        case 41: return uvec4(0xea000000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x00000000u, 0xcc9ccc10u, 0xcccccbccu, 0x002bccccu);
        case 43: return uvec4(0x0bc00000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x00000000u, 0xcccccfe1u, 0xc9ccbcccu, 0x0177c7ccu);
        case 45: return uvec4(0x0bec0000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x00000000u, 0xccc7cff6u, 0x9cccbcccu, 0x01777cccu);
        case 47: return uvec4(0x0abfb000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x00000000u, 0xceffedc6u, 0xbcc9cccbu, 0x0137797cu);
        case 49: return uvec4(0x0aba0000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x10000000u, 0xcffe7c9cu, 0xccbccbc9u, 0x02777797u);
        case 51: return uvec4(0xbda00000u, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x20000000u, 0xcccc7cbcu, 0xbc6cccbbu, 0x02467697u);
        case 53: return uvec4(0xafca0000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x20000000u, 0xbc7c9c9cu, 0x9699be3cu, 0x00193b99u);
        case 55: return uvec4(0x09fbb0a0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x72000000u, 0xcc6cb776u, 0x9131986cu, 0x00271719u);
        case 57: return uvec4(0x09bddb00u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x61000000u, 0x96979974u, 0x4b977735u, 0x00026d76u);
        case 59: return uvec4(0x000aafc0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x00000000u, 0x691b9772u, 0x68ed7d79u, 0x000661dbu);
        case 61: return uvec4(0x0000ada0u, 0x000000d0u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x00000000u, 0x9dd47694u, 0xdd464d46u, 0x006ccc66u);
        case 63: return uvec4(0x00000ba0u, 0x000000efu, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x00000000u, 0x14616220u, 0xbdddddddu, 0x05ccfcc6u);
        case 65: return uvec4(0x000000deu, 0x000000beu, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x00000000u, 0xddd22000u, 0x1dddddddu, 0x5bdbcc6bu);
        case 67: return uvec4(0xa0005527u, 0x0000000cu, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x00000000u, 0xd810000au, 0x164dab6du, 0x17bcccccu);
        case 69: return uvec4(0x00259999u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x00000000u, 0x6bb20000u, 0x14368881u, 0xbcbecce7u);
        case 71: return uvec4(0x0599fd93u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00000000u, 0x6ee200a0u, 0xd33d117cu, 0x9bcfcc77u);
        case 73: return uvec4(0x599997bbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00000000u, 0xcbe60000u, 0x348341e9u, 0x17ccb999u);
        case 75: return uvec4(0x7fd997bbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x00000bb0u, 0xbbe80000u, 0x63313349u, 0x9b99db99u);
        case 77: return uvec4(0xb999fd6bu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x0000da00u, 0x99992000u, 0x9111139bu, 0x9f99dbbfu);
        case 79: return uvec4(0x97d99996u, 0x0a000006u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x00aed000u, 0x9f966000u, 0x66443659u, 0x99999999u);
        case 81: return uvec4(0x97fd9763u, 0x0dd00006u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x09fa0000u, 0xb9959200u, 0x44131111u, 0x999fb993u);
        case 83: return uvec4(0xb9771136u, 0x009b0024u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xbfa00000u, 0x37f7b20au, 0xf1d16486u, 0x99673113u);
        case 85: return uvec4(0x22133441u, 0x00afa007u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xfba00a00u, 0x16699aaeu, 0x8dddf133u, 0x33133341u);
        case 87: return uvec4(0x02c33344u, 0x000bda00u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0xfa9aba00u, 0x47791aefu, 0x8ddd3841u, 0x443316cdu);
        case 89: return uvec4(0x23ec1334u, 0x0a0afcc0u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0xef9dc000u, 0x88811334u, 0x4678bf9bu, 0x33112114u);
        case 91: return uvec4(0x16b1d333u, 0x0ceccf91u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0xbbfcdb00u, 0xffeeccceu, 0x23146388u, 0x11000084u);
        case 93: return uvec4(0xf8833111u, 0x00abfb41u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0xdffeba00u, 0x33888ddbu, 0x55551644u, 0x00000284u);
        case 95: return uvec4(0x33110000u, 0x00bbbf14u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0xecac0000u, 0xbabbcceeu, 0xaa9bccbbu, 0x22aaaa47u);
        case 97: return uvec4(0x11100000u, 0x00000a22u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF5(int c) {
    switch (c) {
        case 21: return uvec4(0x00000000u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 23: return uvec4(0xa0000000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 25: return uvec4(0xca000000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 27: return uvec4(0xfd000000u, 0x0ba00000u, 0x00000000u, 0x00000000u);
        case 29: return uvec4(0xbfa00000u, 0x00cdca00u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xb00000aau);
        case 31: return uvec4(0xff900000u, 0x00afffecu, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xe90000afu);
        case 33: return uvec4(0x0ab00000u, 0x000bffb0u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x00000000u, 0x00000000u, 0xa0000000u, 0xbfb0009fu);
        case 35: return uvec4(0x00000000u, 0x0000cfcau, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x00000000u, 0x62100000u, 0x00021466u, 0xafadabddu);
        case 37: return uvec4(0x00000000u, 0x0000acfcu, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x00000000u, 0xccc72000u, 0x0056ccccu, 0xad0000e0u);
        case 39: return uvec4(0xb0000000u, 0x00000bffu, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x00000000u, 0x9cccc300u, 0x18ccccc9u, 0x0b0000b0u);
        case 41: return uvec4(0xfb000000u, 0x000000bfu, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x00000000u, 0xcc99cc20u, 0x6cccc9ccu, 0x0aa00a02u);
        case 43: return uvec4(0xffca0000u, 0x000000abu, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x00000000u, 0xccc7bcc2u, 0xccbcccccu, 0x00a00027u);
        case 45: return uvec4(0xcffc0000u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x20000000u, 0xbccccccbu, 0xccccccccu, 0x00002797u);
        case 47: return uvec4(0xaeffb000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x10000000u, 0xcccccbccu, 0xbcccbcc9u, 0xa0000697u);
        case 49: return uvec4(0x0cfdea00u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x80000000u, 0xcccccbccu, 0xcbc9cc9cu, 0xb0000169u);
        case 51: return uvec4(0xccfaca00u, 0x0ba0000au, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0xe1000000u, 0xcccccccfu, 0x997ccbccu, 0xce002999u);
        case 53: return uvec4(0xcffa0000u, 0x00eaa000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0xe1000000u, 0xc7ccfdcfu, 0x99bccccbu, 0xdd001657u);
        case 55: return uvec4(0xacfb000bu, 0x00af9a00u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x94000000u, 0xc8cccb9cu, 0x179949ccu, 0xa0a00273u);
        case 57: return uvec4(0x0bfda00au, 0x000afdb0u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x74000000u, 0x8c9cbc9cu, 0x399777b9u, 0xe000029du);
        case 59: return uvec4(0xb0cfc000u, 0x0000bffcu, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0xc4000000u, 0x4cbc9cbcu, 0x9998b76du, 0x2523227du);
        case 61: return uvec4(0xcbbffb00u, 0x0000aebfu, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x99200000u, 0x39b19bb9u, 0xb6166667u, 0xb92ccc64u);
        case 63: return uvec4(0xefccfb55u, 0x00000bcau, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x69100b00u, 0x99686399u, 0x48df31dcu, 0xb7ceecd6u);
        case 65: return uvec4(0xacfff7bcu, 0x0b00cee0u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x6200de00u, 0x68381675u, 0xb3df966bu, 0x5fc9fe7cu);
        case 67: return uvec4(0x55bfffb9u, 0x0acabb00u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x2000ce00u, 0xd843d676u, 0xcb4d86ddu, 0x99b9bcccu);
        case 69: return uvec4(0xbe5aef97u, 0x00aedeb2u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x0000bf00u, 0xdd1d4612u, 0xc41bddddu, 0x99f994cbu);
        case 71: return uvec4(0x57d85bf9u, 0x000acfc0u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00009fc0u, 0xddd82200u, 0xc33d87fdu, 0x99ff967eu);
        case 73: return uvec4(0x006f79ceu, 0x0000acfau, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x0aaafd00u, 0x88310000u, 0x6434f1ddu, 0x999994cbu);
        case 75: return uvec4(0xc0026797u, 0x00000acfu, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0xcdeabb00u, 0x6bc400b0u, 0x4844111cu, 0x133413fcu);
        case 77: return uvec4(0xfa009344u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0xbfa00000u, 0xbcf30000u, 0x33444199u, 0x84f18c93u);
        case 79: return uvec4(0xafd5f73du, 0x00000000u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0xbd000000u, 0xcec320b0u, 0x331317bcu, 0x41bdd613u);
        case 81: return uvec4(0x9bc77997u, 0x0aa000c0u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0xafd00000u, 0xcce79700u, 0x111899b9u, 0x76ddd816u);
        case 83: return uvec4(0x005b9fd7u, 0x00bb00ddu, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xeda000a0u, 0x9bb7f90bu, 0x11434bfdu, 0x117d1d6bu);
        case 85: return uvec4(0xe02d7991u, 0x000be00cu, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xd0000e00u, 0x9779995cu, 0xddd41499u, 0x4316184du);
        case 87: return uvec4(0xa0794533u, 0x0000cea0u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x000af000u, 0xd949bd96u, 0x8ddbd399u, 0x44411d16u);
        case 89: return uvec4(0xaa252334u, 0x0000ecfeu, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0xaaaee000u, 0xf7319d70u, 0x8d111637u, 0x44344138u);
        case 91: return uvec4(0x0a200134u, 0x00000bfbu, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0xabfaa000u, 0x93431970u, 0x368f4166u, 0x43444331u);
        case 93: return uvec4(0xa0a01633u, 0x00a00acdu, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0xbfb00000u, 0x34332270u, 0x2116b643u, 0x13343122u);
        case 95: return uvec4(0xfb002e11u, 0x00ca000eu, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0xea000000u, 0x1163006eu, 0x00011e41u, 0x33331000u);
        case 97: return uvec4(0xfe05dcd4u, 0x000cce0au, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0xdaaac000u, 0xb1c10eafu, 0x0000014bu, 0x61210000u);
        case 99: return uvec4(0xbfd83757u, 0x00000adcu, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0xabb00000u, 0x87350cfcu, 0x00000024u, 0x00000000u);
        case 101: return uvec4(0xd7184811u, 0x000bb0bfu, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0xfaa00000u, 0x38841dffu, 0x00000014u, 0x00000000u);
        case 103: return uvec4(0xedd43310u, 0x0000aabbu, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0xa0000000u, 0xdfffdcccu, 0x00000032u, 0x00a00000u);
        case 105: return uvec4(0x00222110u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x00000000u, 0x03300000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF6(int c) {
    switch (c) {
        case 21: return uvec4(0x0000000au, 0x00000000u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xc0000000u);
        case 23: return uvec4(0x000000bfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xdd000000u);
        case 25: return uvec4(0x00000affu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0x0ee00000u);
        case 27: return uvec4(0x00ccaef0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0x00a00000u);
        case 29: return uvec4(0x0cfffeb0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0x00a00000u);
        case 31: return uvec4(0x0efa0000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0x00000000u, 0x00111111u, 0x00000000u);
        case 33: return uvec4(0x0cfc0000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x00000000u, 0xb2100000u, 0x11ecccccu, 0x00000001u);
        case 35: return uvec4(0x00efa000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x00000000u, 0xcc820000u, 0xccccccccu, 0x00000028u);
        case 37: return uvec4(0x00dfd000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x000e0000u, 0xcccc6100u, 0xcbcccccbu, 0x000004ecu);
        case 39: return uvec4(0x000fea00u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x0ebe0000u, 0xbcccc610u, 0xccccccccu, 0x00015cccu);
        case 41: return uvec4(0x00cfc000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0xbc0fa000u, 0xbcccccb1u, 0xccccccccu, 0x023ccebcu);
        case 43: return uvec4(0xcedba000u, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0xa00ad000u, 0xbb9cccc2u, 0xccccccc9u, 0x169bcdecu);
        case 45: return uvec4(0xffd00000u, 0x000000cfu, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x000ae000u, 0xc9ccccc4u, 0xccccccccu, 0x0175edccu);
        case 47: return uvec4(0xda000000u, 0x00000effu, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x200ffe00u, 0x77c9ccceu, 0xcccccccbu, 0x21bcecccu);
        case 49: return uvec4(0xa0000000u, 0x00000affu, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x10dfe000u, 0xcc9cccceu, 0xbfccccbcu, 0x9997ccccu);
        case 51: return uvec4(0xc0000000u, 0x000000cfu, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0xefea0000u, 0xcc9cccccu, 0xeccccbccu, 0x276ccccbu);
        case 53: return uvec4(0xe0000000u, 0x000000afu, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0xe1b00000u, 0xccccccceu, 0xccccbcccu, 0x1699bcc9u);
        case 55: return uvec4(0xfebe0021u, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0xd1c00000u, 0xccc9cccfu, 0xccccccccu, 0x677b9c7cu);
        case 57: return uvec4(0xffdb667bu, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0xf1000000u, 0xcccbcfbcu, 0xccebccccu, 0x797797bcu);
        case 59: return uvec4(0xc7ffb9b7u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0xe1000000u, 0xcccbbebcu, 0xcc9cccccu, 0x717696ccu);
        case 61: return uvec4(0x279ceb99u, 0x000a0000u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0xcb100000u, 0xccc7ccbcu, 0xc2cbccc7u, 0x11775999u);
        case 63: return uvec4(0x199cfcb1u, 0x000bd000u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x6b300000u, 0xccc6cc7cu, 0xbc6bcce5u, 0xb75d4799u);
        case 65: return uvec4(0x0299cbccu, 0x000dd000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x59300000u, 0xccc9c7bcu, 0x695b9c6bu, 0xbfcd2779u);
        case 67: return uvec4(0x2576cbeeu, 0x000ea001u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x63300000u, 0x9c69b7bbu, 0x997996ccu, 0xfcc8b772u);
        case 69: return uvec4(0x9bbbccdcu, 0x0000dd59u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x50000000u, 0xb9b79799u, 0xbb294d1bu, 0xffdf6373u);
        case 71: return uvec4(0x991bcccdu, 0x0000fdc9u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x30000000u, 0x93773969u, 0x68b69b49u, 0xecbfcbddu);
        case 73: return uvec4(0xbc1bcc9cu, 0x00005cf9u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00000000u, 0x3d387711u, 0xdd11f899u, 0x193fbf4fu);
        case 75: return uvec4(0xdb999cb4u, 0x00004fffu, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x00000000u, 0x66b13500u, 0xddddddbdu, 0x949bcdc3u);
        case 77: return uvec4(0xbbed1cb9u, 0x00003999u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x00000000u, 0xdf372000u, 0x3dddddddu, 0x91bcee68u);
        case 79: return uvec4(0xb49bf9d9u, 0x00001999u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x00000000u, 0x4cbb7000u, 0x3d13ffd3u, 0x3c3dc633u);
        case 81: return uvec4(0xf199fb11u, 0x0000047du, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x00000000u, 0xcc16b100u, 0x3667779cu, 0xd47b6111u);
        case 83: return uvec4(0xf16778ddu, 0x000eff4bu, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0x00000000u, 0xd9446a00u, 0xdd37dfbbu, 0xdc634867u);
        case 85: return uvec4(0x76721dddu, 0x0eeddf02u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0x00000000u, 0x71444120u, 0xdd887b99u, 0x16cde4d1u);
        case 87: return uvec4(0x8d441dddu, 0x0ee00026u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x00000000u, 0x14444420u, 0xdd8f1cbbu, 0x1931314du);
        case 89: return uvec4(0xf88418bbu, 0xaf000013u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x00000000u, 0x44444441u, 0x5d117693u, 0x186131b8u);
        case 91: return uvec4(0x22214411u, 0x0de00013u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x00000000u, 0x44443331u, 0x34779914u, 0x44143333u);
        case 93: return uvec4(0x00024444u, 0x00cf0000u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x00000000u, 0x44443320u, 0x62131333u, 0x41444431u);
        case 95: return uvec4(0x002b1444u, 0x000ff000u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x00000000u, 0x33334b81u, 0xe0010133u, 0x34444110u);
        case 97: return uvec4(0x027ec334u, 0x0000a000u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0x00000000u, 0x116bf3b2u, 0xee000011u, 0x44442000u);
        case 99: return uvec4(0x13996411u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x2000b000u, 0x0039bb41u, 0x0ecd0c00u, 0x11120000u);
        case 101: return uvec4(0x16886742u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x12dde000u, 0x00211d48u, 0x000ebc00u, 0x0000df00u);
        case 103: return uvec4(0x133f3300u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0xd1eecaa0u, 0xb01d8688u, 0xaacefdcbu, 0x0bbeeed0u);
        case 105: return uvec4(0x18dd8100u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x10000000u, 0x00021111u, 0x00a00000u, 0x00000000u);
        case 107: return uvec4(0x01112000u, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF7(int c) {
    switch (c) {
        case 15: return uvec4(0x0ab00000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 17: return uvec4(0x00d00000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 19: return uvec4(0x00aa0000u, 0x0000a000u, 0x00000000u, 0x00000000u);
        case 21: return uvec4(0x00000000u, 0x00000a00u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0x00000000u, 0x00000000u, 0x000b0000u, 0x00000000u);
        case 23: return uvec4(0x000a0000u, 0x00000cb0u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0x00000000u, 0x00000000u, 0x00ba0000u, 0x00000000u);
        case 25: return uvec4(0x00000000u, 0x00000afau, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0x00000000u, 0x00000000u, 0x00be0000u, 0x00000000u);
        case 27: return uvec4(0xa00000a0u, 0x000000ccu, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0x00000000u, 0x00000000u, 0x00de0000u, 0x00000bfau);
        case 29: return uvec4(0xb00000adu, 0x000000afu, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0x00000000u, 0xadfe0000u, 0x00000bfdu);
        case 31: return uvec4(0xfc0000bfu, 0x000000abu, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0x00000000u, 0x0abc0000u, 0xb0000bfau);
        case 33: return uvec4(0xffb000afu, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xb00009fbu);
        case 35: return uvec4(0xbfee0abcu, 0x00000009u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x00000000u, 0x000000a0u, 0x00000000u, 0xa0000adau);
        case 37: return uvec4(0x9ffeabebu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x00000000u, 0x000a00aau, 0x00000000u, 0x00b0b9fbu);
        case 39: return uvec4(0x9cffcbabu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0xe0000000u, 0x0000a00cu, 0x00000000u, 0x0dd00afcu);
        case 41: return uvec4(0x0bfffa0au, 0x00000a00u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0xaba00000u, 0x00000000u, 0x02111200u, 0x0be00ec0u);
        case 43: return uvec4(0xabcff900u, 0x000000eeu, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0xcfc00000u, 0x45000000u, 0x6bcccc46u, 0x0ad000a4u);
        case 45: return uvec4(0xffffdda0u, 0x0000000cu, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x0bfb0000u, 0xcb100000u, 0xcccccccbu, 0x00b005bcu);
        case 47: return uvec4(0xfbacafb0u, 0x00000a0bu, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x0afd0000u, 0xbcc1000au, 0xcc9bc9c7u, 0x00b02cccu);
        case 49: return uvec4(0xfc0009d0u, 0x00000ebau, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x00bfb000u, 0x9cce100au, 0xccccccc7u, 0x00027cccu);
        case 51: return uvec4(0xafa000aau, 0x00000ceau, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0xa00cca00u, 0xccbcb00au, 0xcccccbccu, 0x026bcbccu);
        case 53: return uvec4(0x9fa0000bu, 0x0a0000bfu, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0xa00cfa00u, 0xc9ccc200u, 0xbcccbcccu, 0x19777cccu);
        case 55: return uvec4(0xff9000a0u, 0x0aa000abu, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x0a0bfaa0u, 0xccccc400u, 0xccccccccu, 0x2395cccbu);
        case 57: return uvec4(0xcffa00b0u, 0x00ea000au, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x00acb0a0u, 0xcc7cfc20u, 0xccbcccccu, 0x02797cbcu);
        case 59: return uvec4(0xcefb00a0u, 0x00eea000u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x00af9000u, 0xefccfc10u, 0xc7ccccbcu, 0x2995999cu);
        case 61: return uvec4(0xacff900au, 0x000afb00u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x00cfa000u, 0xffcbcb10u, 0xbbc7ccccu, 0x1269959cu);
        case 63: return uvec4(0x0acffa00u, 0x000cea00u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x00bd7000u, 0xccc9c910u, 0x3b6bc6ccu, 0x02793997u);
        case 65: return uvec4(0x00beffa0u, 0x0abea000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x000bfa00u, 0xc6bbc9b1u, 0x374994cbu, 0x02617999u);
        case 67: return uvec4(0x000bfffbu, 0x0afda000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x000aebb0u, 0x694cb772u, 0x8466949cu, 0xb0717493u);
        case 69: return uvec4(0xaa00afffu, 0x00bfb000u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x0000bfb0u, 0x766c7491u, 0xd81d8999u, 0xfb46e778u);
        case 71: return uvec4(0x0bc00cefu, 0x000bf9a0u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x000acfa0u, 0x36377420u, 0xdd6d1968u, 0xffcb41ddu);
        case 73: return uvec4(0x00a000bcu, 0x0000caeau, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00bfda00u, 0x86677300u, 0xdc6db8bdu, 0xbffeb7ddu);
        case 75: return uvec4(0xa00a0005u, 0x00000acfu, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0xaffbb000u, 0x83722000u, 0xdddddd3bu, 0xcbdfe93du);
        case 77: return uvec4(0xc0022225u, 0x000000abu, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0xbdaa0000u, 0xd310000au, 0xddbddddbu, 0xdf9cffb3u);
        case 79: return uvec4(0xa529b917u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0xfa000000u, 0x2c30000bu, 0x3d7d1dddu, 0xccc69ffcu);
        case 81: return uvec4(0x5bb9e5b7u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0xfa000000u, 0x6950aa0bu, 0xe7888119u, 0xcce993bfu);
        case 83: return uvec4(0x79f97bbcu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xfaa00000u, 0xbd95000au, 0xff961979u, 0x7b999c74u);
        case 85: return uvec4(0x79977c7cu, 0x00000005u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xfb000000u, 0x39c750abu, 0x69de9183u, 0x7799f938u);
        case 87: return uvec4(0xf799f779u, 0x00000059u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0xb0000000u, 0xb17730bfu, 0xdd7bf63du, 0x9679944fu);
        case 89: return uvec4(0x77d99679u, 0x00000029u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x0000c000u, 0xd64750eeu, 0x8ddd1dddu, 0xda799336u);
        case 91: return uvec4(0x9bd9f974u, 0x00000029u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x0a0afa00u, 0x414559e0u, 0x14416b6du, 0x9994776bu);
        case 93: return uvec4(0x7fb79b34u, 0x0b000029u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0xab0afa00u, 0xedb21700u, 0x1333414du, 0x693118d8u);
        case 95: return uvec4(0xf7313333u, 0x00a00029u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x0aadca00u, 0x18ee8502u, 0x33344413u, 0x44431143u);
        case 97: return uvec4(0x92134444u, 0x00baa006u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0xbacf9000u, 0x33196e1au, 0x33444444u, 0x44444343u);
        case 99: return uvec4(0x60134444u, 0x000fa005u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0xbdfc0000u, 0x44101c5au, 0x11344343u, 0x44433313u);
        case 101: return uvec4(0x00413444u, 0x000aeaa0u, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0xf9e00000u, 0x9400baabu, 0x21663331u, 0x44311aa2u);
        case 103: return uvec4(0x05e13334u, 0x0a00cccau, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0xb0000000u, 0x130acabfu, 0x002196ebu, 0x33100abau);
        case 105: return uvec4(0x2db51333u, 0x00cabfaau, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0xb004b000u, 0x6109fdfcu, 0xeb0027ccu, 0x1200000au);
        case 107: return uvec4(0x1465b711u, 0x000ef9edu, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0xbaa60000u, 0x686cbfeau, 0xbfca2363u, 0x0000220au);
        case 109: return uvec4(0x83635100u, 0x00aaefd3u, 0x00000000u, 0x00000000u);
        case 110: return uvec4(0xea200000u, 0x3341fdffu, 0xaaffbef3u, 0x00aed5bau);
        case 111: return uvec4(0x11130000u, 0x000bcfd1u, 0x00000000u, 0x00000000u);
        case 112: return uvec4(0x00000000u, 0x4448cc9cu, 0xabbbb114u, 0xa00acdacu);
        case 113: return uvec4(0x33310000u, 0x00000b14u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF8(int c) {
    switch (c) {
        case 18: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xa00aa000u);
        case 19: return uvec4(0x000000bbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 20: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xfbcffc00u);
        case 21: return uvec4(0x00000afbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xccb9cfb0u);
        case 23: return uvec4(0x00000ad0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0x00000000u, 0x000a0000u, 0x00000000u, 0x0000afc0u);
        case 25: return uvec4(0xb0000a00u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0x00000000u, 0x00afa000u, 0x00bab000u, 0xebabaedau);
        case 27: return uvec4(0xb900dd00u, 0x0000a00du, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0x00000000u, 0x0aaaa000u, 0xbaa00ba0u, 0xfababcfcu);
        case 29: return uvec4(0xaeaae00bu, 0x0000aafau, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0xeaa00000u, 0xccccaaedu, 0xcccccccfu);
        case 31: return uvec4(0x0dffbbbcu, 0x00000da0u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0xd0e00000u, 0xfbfcccbfu, 0xcfffffffu);
        case 33: return uvec4(0x0aaacffcu, 0x00000fa0u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x00000000u, 0xbadc0000u, 0xffdfffecu, 0xffdfceeeu);
        case 35: return uvec4(0xeaabcbffu, 0x0000bf00u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0xb0000000u, 0xccbda000u, 0xcffdfffdu, 0xfcfcccccu);
        case 37: return uvec4(0xbaccffffu, 0x0000ad0cu, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0xfed00000u, 0xfccbccedu, 0xaaebccffu, 0xfbaa0a00u);
        case 39: return uvec4(0xbcffffccu, 0x0009daacu, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x0dbc0000u, 0xfffcece0u, 0x0acedaccu, 0xda0da0a0u);
        case 41: return uvec4(0xcfffecaau, 0x0aade0bcu, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x000fb000u, 0xffffefbau, 0x000aba09u, 0x0dd00000u);
        case 43: return uvec4(0xfffccaebu, 0xffe0ebfcu, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0xa00ce000u, 0xecceffcbu, 0x00000aedu, 0x00000000u);
        case 45: return uvec4(0xfeca00d0u, 0xec00acefu, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0xa0aeb000u, 0xaa9cefeeu, 0x3200000bu, 0x00001321u);
        case 47: return uvec4(0xec9a0ba0u, 0xba0abcffu, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0xaaffd000u, 0xe0a9cefcu, 0xccc20000u, 0x023cccc7u);
        case 49: return uvec4(0xcbaef000u, 0xda09cffeu, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0xcafe0000u, 0xed0abcffu, 0x9ccc2000u, 0x2bccc77bu);
        case 51: return uvec4(0xa0eba000u, 0xfc9cfffcu, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0xc9fa0000u, 0x0be0acefu, 0xbcbcc500u, 0xcccbccccu);
        case 53: return uvec4(0xa0a00003u, 0xdfccffcau, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0xffe00000u, 0x0aacbbcfu, 0xcbcccb00u, 0xcccccc9cu);
        case 55: return uvec4(0x0dd00005u, 0xbfcffcc0u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0xbfbab000u, 0x00a0bacfu, 0xccbccc10u, 0xcccccbccu);
        case 57: return uvec4(0x0b00005cu, 0x9cfcfca0u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0xfcc0ae00u, 0x00000bbcu, 0xcc9cffc2u, 0xcc7cccccu);
        case 59: return uvec4(0x0000059cu, 0xacdfcc0au, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0xfdca0e00u, 0x000a00bfu, 0xccbfbcc1u, 0xccccbec9u);
        case 61: return uvec4(0x00000476u, 0xacdffba0u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0xcfc90e00u, 0x0000a0bfu, 0xcc9c9cc1u, 0xc6cccbc7u);
        case 63: return uvec4(0x00000159u, 0xccfccfb0u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0xffcc0d00u, 0x2000aefcu, 0xcc9b9cb9u, 0x99b6b98bu);
        case 65: return uvec4(0x00000196u, 0xcdfcbbdau, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0xcfec0fa0u, 0x20000adbu, 0x9b47cb99u, 0x39943987u);
        case 67: return uvec4(0xc0d00059u, 0xcffeb0beu, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0xcfeb9aa0u, 0x0000afeau, 0x91166992u, 0x367b74b7u);
        case 69: return uvec4(0xc0ad0024u, 0xcffca0adu, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0xcfeb0e00u, 0x000afb0au, 0x7b6d9672u, 0xc838f689u);
        case 71: return uvec4(0x00de0034u, 0xcffca0edu, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0xcfebeb00u, 0x000afa0au, 0xd6685600u, 0x74dd61d6u);
        case 73: return uvec4(0x00bb77eeu, 0xcffc9cbbu, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0xefcee000u, 0x0a00bb0au, 0xddd31000u, 0x7b6dddddu);
        case 75: return uvec4(0xa007dbbcu, 0xfffc9e00u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0xeffc0000u, 0xdd000dabu, 0xdd4bb300u, 0xbeb1ddddu);
        case 77: return uvec4(0x2a277f99u, 0xfffcdf00u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0xeefc0000u, 0xfa0000bbu, 0x647bc600u, 0x97e1318du);
        case 79: return uvec4(0x94297bbbu, 0xccffca02u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0xcfcfa000u, 0xed0000a9u, 0x47ecc600u, 0x643d3111u);
        case 81: return uvec4(0x8df5d79bu, 0xccffea02u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0xffcdc000u, 0xd0b0c00cu, 0x669cf795u, 0x41134d33u);
        case 83: return uvec4(0x0449b733u, 0xbcfdda00u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xfcbdc000u, 0x70a0adacu, 0xb9b9c77du, 0x7d331317u);
        case 85: return uvec4(0x0591641du, 0x9cffcbadu, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xfcbf9000u, 0x9500dd9cu, 0x49f996ebu, 0xdd484d13u);
        case 87: return uvec4(0x07d97143u, 0xaccfc9aau, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0xcffc0000u, 0x99009dcdu, 0x3699f699u, 0xbddc1ddfu);
        case 89: return uvec4(0xa999f791u, 0xaacffcaau, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0xfcb00000u, 0xd790bdbfu, 0x41799499u, 0x1d614dd8u);
        case 91: return uvec4(0x5d997144u, 0x0acffca0u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0xb9000a00u, 0xb920cffdu, 0x14969369u, 0x141387d1u);
        case 93: return uvec4(0x99743444u, 0xebbcffeau, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0xaa0ee000u, 0x7959efecu, 0x83311433u, 0x44333618u);
        case 95: return uvec4(0x55024444u, 0x0bfcefecu, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0xaa0de000u, 0x2aacefc9u, 0x4d444444u, 0x44333c31u);
        case 97: return uvec4(0xbdc7e344u, 0x00cffffeu, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0xd0550000u, 0xabbcffbau, 0x13444331u, 0x33323e72u);
        case 99: return uvec4(0xcaa36436u, 0x000bceffu, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x6ab00000u, 0xbceffca0u, 0x1344433cu, 0x61aaaea0u);
        case 101: return uvec4(0xfec6ee34u, 0x0055accfu, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0xbf000000u, 0x3fffc9aau, 0xa0226c4du, 0x10aabf00u);
        case 103: return uvec4(0xffe476c7u, 0x0055a9ccu, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0xe0000000u, 0x44fccdeau, 0xcadb3331u, 0xca0bcfbau);
        case 105: return uvec4(0xef433210u, 0x000a95bfu, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x00000000u, 0x13dffc67u, 0x5beaa831u, 0xaecbffdeu);
        case 107: return uvec4(0xf813134eu, 0x0024bdffu, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0x00000000u, 0x11000000u, 0x0daad011u, 0xa0abdfebu);
        case 109: return uvec4(0x0621116cu, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF9(int c) {
    switch (c) {
        case 14: return uvec4(0x00000000u, 0x00000000u, 0x10000000u, 0x00000111u);
        case 16: return uvec4(0x00000000u, 0x00000000u, 0xc3333100u, 0x000133ccu);
        case 18: return uvec4(0x00000000u, 0x00000000u, 0xcc7ccc11u, 0x012cccccu);
        case 20: return uvec4(0x00000000u, 0x10000000u, 0x9bc9ccc8u, 0x2bcccc99u);
        case 22: return uvec4(0x00000000u, 0x61000000u, 0xc9999bccu, 0xbcccc9ccu);
        case 23: return uvec4(0x00000002u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0x00000000u, 0xc6100000u, 0xcccc9cbcu, 0xcccbccccu);
        case 25: return uvec4(0x0000002bu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0x00000000u, 0xcc200000u, 0xbbcccbccu, 0xccccccccu);
        case 27: return uvec4(0x0000001cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0x00000000u, 0xccc10000u, 0xccccccbcu, 0xcbcccccbu);
        case 29: return uvec4(0x0000049cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0xcfc10000u, 0xcccccc9cu, 0xbccbcccbu);
        case 31: return uvec4(0x00002bccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0xeffe1000u, 0xccccccccu, 0xcccccc9cu);
        case 33: return uvec4(0x000299c9u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x00000000u, 0xefec2000u, 0xcccccceeu, 0xcc7ccbccu);
        case 35: return uvec4(0x0027777cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x00000000u, 0x9ccc1000u, 0xccccffdeu, 0xcbcccbccu);
        case 37: return uvec4(0x0002969cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x00000000u, 0x7ccc1000u, 0xccccccccu, 0x77ccbcc9u);
        case 39: return uvec4(0x00013979u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x00000000u, 0x7cccb100u, 0xc3cccc7cu, 0x97cc1ccbu);
        case 41: return uvec4(0x00029999u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x00000000u, 0xcccb7320u, 0x66cbcbbcu, 0x4999494bu);
        case 43: return uvec4(0x00026599u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x00000000u, 0x5bc96910u, 0xd4c7c1b6u, 0x79994577u);
        case 45: return uvec4(0x00001673u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x00000000u, 0x77bb5100u, 0x74699697u, 0x7996c5c9u);
        case 47: return uvec4(0x0000025du, 0x00000000u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x00000000u, 0x66993000u, 0x78991766u, 0x71b4ddd5u);
        case 49: return uvec4(0x0000029du, 0x00000000u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x00000000u, 0x19491000u, 0xd791bddbu, 0x878d68ddu);
        case 51: return uvec4(0x00000016u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x00000000u, 0x34620000u, 0xddbd1d4du, 0x718dd111u);
        case 53: return uvec4(0x00000002u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x00000000u, 0x91000000u, 0xddddddb1u, 0x251dddddu);
        case 56: return uvec4(0xa0000000u, 0x10000000u, 0xddddddd2u, 0x58b3ddddu);
        case 57: return uvec4(0x00000000u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0xa0000000u, 0x0000000au, 0x6d2ddd11u, 0x7ccb18ddu);
        case 59: return uvec4(0xa0000005u, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0xd0000000u, 0x0000000fu, 0xddd13bc2u, 0xeccc1836u);
        case 61: return uvec4(0xb0000002u, 0x000000abu, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0xa0000000u, 0x6000000fu, 0x116bccccu, 0xc7e13384u);
        case 63: return uvec4(0xde00001bu, 0x0000000cu, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0xeb000000u, 0x3000000du, 0x43c6ccdcu, 0x9cc13341u);
        case 65: return uvec4(0xefee006fu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0xa0000000u, 0xc10000bcu, 0x47bcdcccu, 0xbc683633u);
        case 67: return uvec4(0xda0003ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x00000000u, 0xc1009db0u, 0x1cbbccccu, 0x91634444u);
        case 69: return uvec4(0xe0005bf9u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x00000000u, 0xb100afb0u, 0x47bcccfcu, 0x91433341u);
        case 71: return uvec4(0x00029b99u, 0x0ab00000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00000000u, 0xb1000adau, 0xbb99ccecu, 0x99113419u);
        case 73: return uvec4(0x0ba2999fu, 0x00a00000u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00000000u, 0x22200adau, 0xdf9bbccbu, 0x331d111bu);
        case 75: return uvec4(0x0a079993u, 0x00ae0000u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x00000000u, 0x19650c00u, 0x999dd999u, 0xf1448813u);
        case 77: return uvec4(0xa02b763fu, 0x000ab000u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x0000ec00u, 0x199e5600u, 0x79bb999bu, 0x68ddd4d4u);
        case 79: return uvec4(0x00177318u, 0x000afd0au, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x000bb000u, 0xb79f9600u, 0x39999f99u, 0x4dddd883u);
        case 81: return uvec4(0x0076443fu, 0x0aec00d0u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x00ae0000u, 0xc9999950u, 0x36799b91u, 0x41dddb13u);
        case 83: return uvec4(0x0281183fu, 0x0bfa0000u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0x00ab0000u, 0xb6b99995u, 0x19669999u, 0x114d63ffu);
        case 85: return uvec4(0x2bbe7678u, 0x9eda0012u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0x000a9a00u, 0x799bbf92u, 0x13396969u, 0x44113131u);
        case 87: return uvec4(0xbfd88134u, 0x0afa2588u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x0000ca00u, 0x9d999972u, 0x34431199u, 0x34443331u);
        case 89: return uvec4(0xd4373331u, 0x02afbeddu, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x00009fb0u, 0xbfd99925u, 0x34443339u, 0x44443141u);
        case 91: return uvec4(0x15913444u, 0x049eed11u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0xaa0bbfb0u, 0x7b9995a5u, 0x34444341u, 0x44443313u);
        case 93: return uvec4(0x02523443u, 0x05928da0u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0xbbeef900u, 0x49995250u, 0x13444444u, 0x44443111u);
        case 95: return uvec4(0x05913344u, 0x0000aceau, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0xede0b000u, 0x4772215du, 0x51344434u, 0x3433312au);
        case 97: return uvec4(0xa0001333u, 0x000000aeu, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0xfa000000u, 0x3141050cu, 0x01334433u, 0x33313100u);
        case 99: return uvec4(0xe0002311u, 0x000000acu, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0xea000000u, 0x1bb2000au, 0x00233331u, 0x11113000u);
        case 101: return uvec4(0xcc002cc9u, 0x000000ddu, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0xb0000000u, 0x4992000eu, 0x0001118bu, 0xb9200000u);
        case 103: return uvec4(0xab002e17u, 0x0000000du, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0xadb00000u, 0x388100efu, 0x00000239u, 0x61000000u);
        case 105: return uvec4(0x0a0031b7u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0xcc000000u, 0x111820ceu, 0x00000021u, 0x31000000u);
        case 107: return uvec4(0x0011dff3u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0x00000000u, 0xfff13200u, 0x00000021u, 0xf1000000u);
        case 109: return uvec4(0x00133331u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 110: return uvec4(0x00000000u, 0xdddd8200u, 0x00000014u, 0x20000000u);
        case 111: return uvec4(0x00211111u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 112: return uvec4(0x00000000u, 0x22222000u, 0x00000002u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF10(int c) {
    switch (c) {
        case 22: return uvec4(0x00000000u, 0x44311000u, 0x00001444u, 0xcb0000b0u);
        case 23: return uvec4(0x000000ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0x00000000u, 0xcccee620u, 0x0024ccccu, 0xfea00000u);
        case 25: return uvec4(0x000000efu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0x00000000u, 0xcb99cce5u, 0x03eccc9cu, 0xaaabfa00u);
        case 27: return uvec4(0x00000aefu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0x20000000u, 0xccccc9ceu, 0x2cccccccu, 0x0000b000u);
        case 29: return uvec4(0x00000afbu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0xc4000000u, 0xcbccccccu, 0xccccccccu, 0x00000005u);
        case 31: return uvec4(0x000000ebu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0xcc300000u, 0xbcccccccu, 0xccccccccu, 0xa000001bu);
        case 33: return uvec4(0x0000abfcu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0xfe800000u, 0xccccccbcu, 0xcbcccccbu, 0x0000005bu);
        case 35: return uvec4(0x0000cfaau, 0x00000000u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0xff800000u, 0xccccccfcu, 0xccccbcc9u, 0x000002bcu);
        case 37: return uvec4(0x000bfe00u, 0x000aea00u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0xccc60000u, 0xcc9cccf9u, 0x7cc9ccccu, 0x000029ccu);
        case 39: return uvec4(0x0009cea0u, 0x000affb0u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0xccb800b0u, 0xbc9cccccu, 0xccc7cc9cu, 0x00007775u);
        case 41: return uvec4(0x000009f0u, 0x000accaeu, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0xcc9b2ef0u, 0xbe7cbc9cu, 0xcbc7ccccu, 0xd0002769u);
        case 43: return uvec4(0xb00000cau, 0x0000aa00u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0xcb995ee0u, 0xc41cbc7bu, 0x9797b8b9u, 0xfb000199u);
        case 45: return uvec4(0x0e00000au, 0x0000ea00u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x97599fb0u, 0xbd1cebb9u, 0x77979396u, 0xf9001975u);
        case 47: return uvec4(0x0000000bu, 0x00000ee0u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0xb965aeb0u, 0xb7359919u, 0x73979357u, 0xaeb00267u);
        case 49: return uvec4(0x0ec00ebbu, 0x0d000ce0u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x17720ff0u, 0x59e97e3eu, 0x31691dddu, 0x0aea1029u);
        case 51: return uvec4(0x00edde90u, 0x00b00adcu, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x35520dd0u, 0xd711d4d3u, 0x1b671bbdu, 0x01a9664bu);
        case 53: return uvec4(0x000cec00u, 0x00aaacdau, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x6100ddd0u, 0x4dddd638u, 0x7bdddd44u, 0x599bccc4u);
        case 55: return uvec4(0xa000b000u, 0x0bbccfd9u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x500ec000u, 0xddddd7d1u, 0x7674ddddu, 0x977fecceu);
        case 57: return uvec4(0xb0aaecc2u, 0x0edffecbu, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x00cee000u, 0xddddddb2u, 0xccc63dddu, 0xb7d9bb9cu);
        case 59: return uvec4(0xeccb09b7u, 0x00aeffffu, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x00ada000u, 0xda86d810u, 0xcdcc918du, 0x7979fcb3u);
        case 61: return uvec4(0xfffdca59u, 0x000abeffu, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x0aa00000u, 0x88866b60u, 0xc9cc9184u, 0x47b7766cu);
        case 63: return uvec4(0xefffffe9u, 0x0000bbedu, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x2a000000u, 0x63cccee4u, 0x7bbe1333u, 0xf9771331u);
        case 65: return uvec4(0xcaccffffu, 0x000000afu, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x20000000u, 0x33e4ebfbu, 0x4c7c4838u, 0xfff8468du);
        case 67: return uvec4(0xeca9bdddu, 0x000000aau, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x20000000u, 0x334ce7ccu, 0xd8bc4643u, 0x4fdf8dddu);
        case 69: return uvec4(0xefbaa005u, 0x000000aau, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x80000000u, 0x6cbbecccu, 0x4fc38dd1u, 0xb67338ddu);
        case 71: return uvec4(0x0eca0002u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x92000000u, 0xd7dfbfecu, 0x8eb6fdd6u, 0xb99994cfu);
        case 73: return uvec4(0x00bcd02cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x50000000u, 0xf39f9bb9u, 0x8411bdddu, 0xd9cd9b93u);
        case 75: return uvec4(0x00ebabbfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x20000000u, 0x43999979u, 0xc1817bd3u, 0x99bf9bbbu);
        case 77: return uvec4(0x00000299u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x20000000u, 0xf767db97u, 0x11dd8663u, 0x777999dbu);
        case 79: return uvec4(0xdb000167u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0xc2000000u, 0x17759796u, 0x33113884u, 0xbb7f99b1u);
        case 81: return uvec4(0xa0000067u, 0x000000bfu, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0xbb200000u, 0x13769741u, 0x44431333u, 0xdb777134u);
        case 83: return uvec4(0xa0000029u, 0x0000000cu, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0x48a00000u, 0x33199144u, 0x41441333u, 0x97121344u);
        case 85: return uvec4(0x90000029u, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0x46500000u, 0x44434444u, 0x44444333u, 0x50014444u);
        case 87: return uvec4(0xec000027u, 0x000000aeu, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x44300000u, 0x33344444u, 0x44433313u, 0x00134444u);
        case 89: return uvec4(0xabcdd002u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x43300000u, 0x11333444u, 0x44332221u, 0x00134443u);
        case 91: return uvec4(0x000dc000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x14300000u, 0x00133333u, 0x44330000u, 0x00113334u);
        case 93: return uvec4(0x000ea000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0xdc300000u, 0x00021111u, 0x33200000u, 0x00163333u);
        case 95: return uvec4(0x00cbf000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0xb3200000u, 0x0b00027fu, 0x11000000u, 0x02f9b311u);
        case 97: return uvec4(0x0b0eaed0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0xbb220000u, 0x00000017u, 0x00000000u, 0x012b9520u);
        case 99: return uvec4(0x0e000aefu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x11141000u, 0x00000011u, 0x00000000u, 0x138d1100u);
        case 101: return uvec4(0x000000ebu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x63311000u, 0x0000001du, 0x00000000u, 0x38884000u);
        case 104: return uvec4(0x44443000u, 0x00000001u, 0x00000000u, 0x31111000u);
        default: return uvec4(0u);
    }
}

uvec4 chF11(int c) {
    switch (c) {
        case 20: return uvec4(0x00000000u, 0x00000000u, 0x22222200u, 0x00000000u);
        case 22: return uvec4(0x00000000u, 0x20000000u, 0xccbccc11u, 0x00000118u);
        case 24: return uvec4(0x00000000u, 0x82000000u, 0xccc9ccccu, 0x00021bccu);
        case 25: return uvec4(0x0000b000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0x00000000u, 0xcc200000u, 0xccbb9cccu, 0x003bccbcu);
        case 27: return uvec4(0x0000c000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0x00000000u, 0xccc20000u, 0xccc7979bu, 0x028ccccbu);
        case 29: return uvec4(0x0000f000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0xcccb1000u, 0xccbccbccu, 0x04ecccccu);
        case 31: return uvec4(0x0000cb00u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0xcccc3000u, 0xcbccccccu, 0x2eecccccu);
        case 33: return uvec4(0x0000ee00u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x00000000u, 0xccccd500u, 0xccccccbcu, 0x6cbcceccu);
        case 35: return uvec4(0x00afdda0u, 0x000b0000u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x00000000u, 0xcccce100u, 0x9cccccdcu, 0xccccdcccu);
        case 37: return uvec4(0x00af00d7u, 0x000c000au, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x00000000u, 0xcddfbb00u, 0xcccccce9u, 0xcbc7ccccu);
        case 39: return uvec4(0x000e0069u, 0x000ae000u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x00000000u, 0xcc7c8e10u, 0xccc9ccc9u, 0x6cccccc9u);
        case 41: return uvec4(0xb00ee299u, 0x0000ba00u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x00000000u, 0xcc6ccb61u, 0xccc9ccc5u, 0xb7cecc9bu);
        case 43: return uvec4(0xa00aa057u, 0x0000cfc0u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x00000000u, 0xcc6cc795u, 0xcce6ccc4u, 0x796bcc54u);
        case 45: return uvec4(0xcc00e029u, 0x00000eeeu, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x00000000u, 0xb77cc692u, 0x9b14cbb4u, 0x79299c75u);
        case 47: return uvec4(0xcbd0cb59u, 0x00000bfcu, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x000c0000u, 0x772c7920u, 0x99d4c748u, 0x4997977bu);
        case 49: return uvec4(0xceeeee59u, 0x000d00cfu, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x00ea0000u, 0x77497930u, 0x79b499b9u, 0x929794d6u);
        case 51: return uvec4(0xeeeeeeb6u, 0x000db0cfu, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x00ae0000u, 0x1d474970u, 0x36737281u, 0x93279f14u);
        case 53: return uvec4(0xfcb33443u, 0x0000aaacu, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x00de0000u, 0xd1794210u, 0x4d879d46u, 0x43b678d8u);
        case 55: return uvec4(0xffcbdbbbu, 0x0bb00abcu, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0xaadc0000u, 0x88441000u, 0x13dddf43u, 0xcb88ddf6u);
        case 57: return uvec4(0xeffebd9bu, 0x00ee0bacu, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0xfdd00000u, 0xf8b7000eu, 0xd8ddddb9u, 0xcfc8ddddu);
        case 59: return uvec4(0xcfffeeccu, 0x000dececu, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x00000000u, 0xd120000eu, 0x8dddddb6u, 0xccdc8ddbu);
        case 61: return uvec4(0xcffffec6u, 0x0000efccu, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x00000000u, 0x860000adu, 0xddfdfdddu, 0x86cbd68du);
        case 63: return uvec4(0xccffeffdu, 0x0000aeffu, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x00000000u, 0xbc100ed0u, 0x8ddb8d84u, 0x661bbc16u);
        case 65: return uvec4(0xfdfffffcu, 0x00000cefu, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x00000000u, 0xcf822a00u, 0x1666868cu, 0xed89ef44u);
        case 67: return uvec4(0xefefffccu, 0x000a00beu, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x00000000u, 0xfc699565u, 0x4131bb9cu, 0xe841c883u);
        case 69: return uvec4(0xcffeffffu, 0x0000eabcu, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x70c00ea0u, 0xcc3999f9u, 0x6b999bc4u, 0xfcd36133u);
        case 71: return uvec4(0xcefcfefeu, 0x00000eecu, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0xb2fddb00u, 0xcb44999du, 0xb89bdbecu, 0xeece414bu);
        case 73: return uvec4(0xbefeceffu, 0x00000aabu, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x7ffbe000u, 0xc7cbbb99u, 0xd639dbbcu, 0xfcfcbb3du);
        case 75: return uvec4(0xaefeefcfu, 0x000000abu, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0xeb000000u, 0x67cb9946u, 0xd9449999u, 0xffffc66du);
        case 77: return uvec4(0xbfbbcdfeu, 0x0bbd0000u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x20000000u, 0xd4ccbc9fu, 0x18f6b999u, 0xefffec64u);
        case 79: return uvec4(0xbd79bccfu, 0x00de0000u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x92000000u, 0x7cccbfd9u, 0xf11649d9u, 0x9effcfc3u);
        case 81: return uvec4(0xfcbf9cdeu, 0x00dea00au, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x96ae0000u, 0x6bb99999u, 0x63c74bf9u, 0xc4befffeu);
        case 83: return uvec4(0xa99d99b3u, 0x0000bddfu, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xdf2b0000u, 0x36cfeb9bu, 0xc62775b6u, 0x4b64cfffu);
        case 85: return uvec4(0x24941134u, 0x00000efau, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xd7200000u, 0x443bc99fu, 0xfec39746u, 0x444444cfu);
        case 87: return uvec4(0x02200244u, 0x00000ce0u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x92000000u, 0x4444169du, 0xcffcb443u, 0x43464446u);
        case 89: return uvec4(0x0dee2464u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x20000000u, 0x4444312bu, 0x25cffe64u, 0x44444432u);
        case 91: return uvec4(0xaf002434u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x00000000u, 0xb4443002u, 0x00023beeu, 0x4444420au);
        case 93: return uvec4(0x00d03333u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x00000000u, 0x44719200u, 0xbc001444u, 0x34442000u);
        case 95: return uvec4(0x00eab633u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x00000000u, 0x317fc200u, 0xfdd00244u, 0x33320000u);
        case 97: return uvec4(0x0002cf41u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0x00000000u, 0x29e8c720u, 0x00d00011u, 0x3000000cu);
        case 99: return uvec4(0x0001b3ebu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x00000000u, 0x01486442u, 0x000aa000u, 0x000000c0u);
        case 101: return uvec4(0x003f1661u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x00000000u, 0x00183d41u, 0x00000a00u, 0x00000d00u);
        case 103: return uvec4(0x0143d310u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0x00000000u, 0x001ffff4u, 0x00000000u, 0x00000000u);
        case 105: return uvec4(0x01dfff30u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x00000000u, 0x00022220u, 0x00000000u, 0x00000000u);
        case 107: return uvec4(0x00222200u, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF12(int c) {
    switch (c) {
        case 28: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xa0000000u);
        case 29: return uvec4(0x0000000bu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0xdcd00000u);
        case 32: return uvec4(0x11000000u, 0x00113331u, 0x00000000u, 0x0e000000u);
        case 34: return uvec4(0xce300000u, 0x26ecccccu, 0x00000000u, 0x00ea0000u);
        case 35: return uvec4(0xbca000a0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0xbcc83000u, 0xccccccccu, 0x00000002u, 0x00bcb000u);
        case 37: return uvec4(0xdffa0000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0xcbbcb000u, 0xccccccccu, 0x0000001cu, 0xabffec00u);
        case 39: return uvec4(0xeaaea000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0xcbccc600u, 0xcbccccccu, 0x000002ccu, 0x0fbacc00u);
        case 41: return uvec4(0xa00ded00u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0xcccccc20u, 0x9cccccccu, 0x000299bcu, 0x0e00bcb0u);
        case 43: return uvec4(0xe0000000u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0xcccccb80u, 0xccbc9cccu, 0x220299c7u, 0xaa0000c7u);
        case 45: return uvec4(0xeb000beau, 0x00000000u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0xccccfdf0u, 0xcbccccc9u, 0xcb65197cu, 0xa00259bfu);
        case 47: return uvec4(0xfa000cbeu, 0x000beccbu, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0xc9c7efc0u, 0x7cc9ccccu, 0xefcc2999u, 0x959bbf7cu);
        case 49: return uvec4(0x9b0000cdu, 0x0000eb0au, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0xccc7ccc0u, 0x9b7ccc7cu, 0xebc67775u, 0xfb92c7ceu);
        case 51: return uvec4(0x0bea000cu, 0x000aba00u, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x4c38cbc0u, 0x9979bc7cu, 0xc9cc4759u, 0x29f77d99u);
        case 53: return uvec4(0x0aae9a00u, 0x000a00aau, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x96e9c640u, 0x74969997u, 0x96cec999u, 0x2a76799fu);
        case 55: return uvec4(0xcaaafbaau, 0x0abbbbacu, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x47b99910u, 0x8729918du, 0xb4cfe649u, 0x75b97119u);
        case 57: return uvec4(0xeeeecfccu, 0x00acfeeeu, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x61491510u, 0x87719f33u, 0x73bccc49u, 0xecbb9444u);
        case 59: return uvec4(0xffffffffu, 0x0000abcfu, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0xd6d17220u, 0x9bdddddfu, 0xb699ffb4u, 0xffffeceeu);
        case 61: return uvec4(0xeeffffffu, 0x000000abu, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x1dd55000u, 0x395ddddbu, 0xecbccce7u, 0xffffffffu);
        case 63: return uvec4(0xaaeecceeu, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0xddd10000u, 0x44b4ddddu, 0xfffecbe3u, 0xb9ceefffu);
        case 65: return uvec4(0xaacb9aa5u, 0x0000000cu, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x8f200000u, 0x73f34fd8u, 0xecfffeebu, 0xc99994ccu);
        case 67: return uvec4(0x00bea55cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x62000000u, 0xfe99761fu, 0xc56cedffu, 0xc999b994u);
        case 69: return uvec4(0x000bffebu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x00a00000u, 0xdffecc95u, 0x99b7168du, 0xbbfcccc9u);
        case 71: return uvec4(0x00ebb59bu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0xaaacc000u, 0x46edcffcu, 0xcc834434u, 0x7799b99cu);
        case 73: return uvec4(0x00d0027bu, 0x0000000au, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0xeecbfa00u, 0x3922bcceu, 0x41886141u, 0xf99dd996u);
        case 75: return uvec4(0xb0000299u, 0x000000aeu, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0xbbcffdb0u, 0x17508545u, 0x43334dd8u, 0x96664133u);
        case 77: return uvec4(0xbdd00279u, 0x00000bfcu, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x00abcef0u, 0x44430000u, 0x34331314u, 0x51233444u);
        case 79: return uvec4(0x0ec00063u, 0x000000dau, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x00000bb0u, 0x41442000u, 0x44333333u, 0x03344444u);
        case 81: return uvec4(0x00aa0020u, 0x000000fau, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x00000000u, 0x44334500u, 0x44331344u, 0x23444444u);
        case 83: return uvec4(0xe0cea000u, 0x0000000du, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0x00000000u, 0x44444300u, 0x33111333u, 0x23444444u);
        case 85: return uvec4(0x000dfe00u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0x00000000u, 0x33444100u, 0x12002341u, 0xc1333443u);
        case 87: return uvec4(0x000aadb2u, 0x000000d0u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x00000000u, 0x33333100u, 0x00024771u, 0xf7333332u);
        case 89: return uvec4(0x0000022bu, 0x00000cffu, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x00000000u, 0x13331000u, 0x000184bbu, 0x8f711120u);
        case 91: return uvec4(0xa0000f1bu, 0x000000bfu, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x00000000u, 0x22200000u, 0x00018822u, 0xb5200500u);
        case 93: return uvec4(0xaa001df2u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x00000000u, 0x00000000u, 0x00008150u, 0x20000000u);
        case 95: return uvec4(0x0db013f8u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x00000000u, 0x00000000u, 0x00001100u, 0x00000000u);
        case 97: return uvec4(0xbcbe3331u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 99: return uvec4(0x0000d212u, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF13(int c) {
    switch (c) {
        case 12: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0x0ee00000u);
        case 14: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0x00d00000u);
        case 16: return uvec4(0x0dc00000u, 0x00000000u, 0x00000b00u, 0x00bc0000u);
        case 18: return uvec4(0x0ee00000u, 0x00000000u, 0x0000afb0u, 0x0acfa000u);
        case 19: return uvec4(0x0b000000u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 20: return uvec4(0xeb000000u, 0x00000000u, 0x00000a00u, 0x0cfba000u);
        case 22: return uvec4(0xfa000000u, 0x0000000cu, 0x00000000u, 0x0ad00000u);
        case 23: return uvec4(0x00000000u, 0xda000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0xb0000000u, 0x00000acfu, 0xa0000000u, 0x00ba000au);
        case 25: return uvec4(0x00000000u, 0xffc00000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0x00000000u, 0x0b000bfcu, 0xfbb00000u, 0x000b00cbu);
        case 27: return uvec4(0x000000cbu, 0x0effab00u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0x00000000u, 0x0fb9bffbu, 0xca000000u, 0xaaaa99aau);
        case 29: return uvec4(0x00000cfau, 0x0cebaa00u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0xbffcffe0u, 0xcfba0000u, 0xeeeeeeccu);
        case 31: return uvec4(0x000a9eccu, 0x0cd00000u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0xeecfffa0u, 0xffecaa0au, 0xebcccfffu);
        case 33: return uvec4(0x000bcffeu, 0x0ef00000u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x00000000u, 0xfb0cfea0u, 0xffffc9a9u, 0xa009aaccu);
        case 35: return uvec4(0x09cfebaau, 0x00ea0000u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x00000000u, 0xb000ea00u, 0xbcffffcfu, 0x000000aau);
        case 37: return uvec4(0xaceca000u, 0x000ea000u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x0abe0000u, 0x9000a000u, 0x09cefffeu, 0x00000000u);
        case 39: return uvec4(0xce9a0000u, 0x0000caaau, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0xbfb00000u, 0xc9000000u, 0x00acefffu, 0x00000000u);
        case 41: return uvec4(0xfba0ca00u, 0x0009fb9cu, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x0be00000u, 0xfca00000u, 0xb0009effu, 0x0000000bu);
        case 43: return uvec4(0xc9aa0000u, 0x000cffcfu, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x0aa00000u, 0xffca0000u, 0xab00acffu, 0x00000000u);
        case 45: return uvec4(0xffa00000u, 0x000cffffu, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0xcb000000u, 0xffc90000u, 0x00bbaacfu, 0x00000000u);
        case 47: return uvec4(0xe9000000u, 0x00bcffffu, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0xb0000000u, 0xfffca00au, 0x2000a0acu, 0x00023333u);
        case 49: return uvec4(0x90000000u, 0x0caffffdu, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x00000000u, 0xfffe90b9u, 0xc7500ba9u, 0x038cccccu);
        case 51: return uvec4(0x90000000u, 0x0aeffffbu, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x00000000u, 0xcfffeae9u, 0xccc600aau, 0x2ccc9ccbu);
        case 53: return uvec4(0x00000000u, 0xa9fffbfcu, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x90000000u, 0xaffffffeu, 0xccbc600au, 0xccccccccu);
        case 55: return uvec4(0x000c0002u, 0xacffcad9u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0xc0000000u, 0xacfffebfu, 0xccccc50au, 0xc9ccccccu);
        case 57: return uvec4(0xcbe0002cu, 0xbcfe90aeu, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0xc0000000u, 0xacffcb0cu, 0xcccccb3au, 0x7cc9ccbcu);
        case 59: return uvec4(0xaea0067cu, 0xccfca0b0u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x000000c0u, 0xabefca0eu, 0xccc9ef50u, 0xccbccbccu);
        case 61: return uvec4(0x0cb00696u, 0xcefba000u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x0000ae00u, 0xaacfcabau, 0x9cdfce40u, 0xcc9cccccu);
        case 63: return uvec4(0xcafe0569u, 0xceeaa000u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x00cce000u, 0xcabfcaa0u, 0xccccbcc2u, 0x9cccbcbcu);
        case 65: return uvec4(0xc0ab0997u, 0xcfcaab0eu, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0xacffb000u, 0xaabec9aau, 0xcccb9cc2u, 0x269cb9c4u);
        case 67: return uvec4(0x000bd579u, 0xcfbaaaaau, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0xffea0000u, 0xa9bcf9acu, 0xcc9ccc72u, 0x6796273du);
        case 69: return uvec4(0x259bb473u, 0xcfbaafa0u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0xffa00000u, 0x9acfcefeu, 0x7b677955u, 0x957dd4b8u);
        case 71: return uvec4(0x999cec41u, 0xffbaaf57u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0xfc000000u, 0xabdfffbeu, 0x784d973au, 0x8b8863d7u);
        case 73: return uvec4(0x99cccce7u, 0xbefcbecbu, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0xc9000000u, 0xcffccccfu, 0xd1d462abu, 0x16dfb8ddu);
        case 75: return uvec4(0x9dbc9cfeu, 0xbccfffe9u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0xeba00000u, 0xffcccbffu, 0xd6d7aacfu, 0x94dd8dddu);
        case 77: return uvec4(0x9f7b7cecu, 0xbcefefe9u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0xeecaaa00u, 0xfeceeeefu, 0xdb8bceffu, 0xc18db87du);
        case 79: return uvec4(0xf9b9bcbbu, 0xfffcabfbu, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0xfeca0000u, 0xffffffffu, 0xbcefffffu, 0xe43d4dfcu);
        case 81: return uvec4(0xc63379e7u, 0xccfa009eu, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0xb9000000u, 0xffffffccu, 0xffffffffu, 0x6f489bbcu);
        case 83: return uvec4(0xd93d1b9eu, 0xecc9abbbu, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xa0000000u, 0xffeecbbau, 0xffffffffu, 0x66bcefffu);
        case 85: return uvec4(0xedddd879u, 0xefb2bdbcu, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xaa000000u, 0xcbbbbeaau, 0xffffffccu, 0xceffffffu);
        case 87: return uvec4(0xc6ed4cfcu, 0xffc499bbu, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x00000000u, 0xaacc9ce0u, 0xffcccaa9u, 0xffffffffu);
        case 89: return uvec4(0xbe79bcefu, 0xffccb9b9u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x00000000u, 0x0becaeefu, 0xcbaababau, 0xffffffecu);
        case 91: return uvec4(0xcfceffffu, 0xcffc69b9u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x00000000u, 0x0bfec0dcu, 0x49500eaau, 0xffeecc61u);
        case 93: return uvec4(0xffffffffu, 0xecfcccccu, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0xa0000000u, 0xbeeba09fu, 0xebcaab0au, 0xcc7659feu);
        case 95: return uvec4(0xccccffccu, 0xffffffeeu, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0xfe000000u, 0xcfcb00acu, 0x4415cb0bu, 0x4be33383u);
        case 97: return uvec4(0xb7bfb7c3u, 0xfccfccabu, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0x9a000000u, 0xffbaaaefu, 0x3430aabbu, 0x11331444u);
        case 99: return uvec4(0x54976643u, 0xfbbefeaau, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x00000000u, 0xfca0bdfcu, 0x3320aacfu, 0x05693344u);
        case 101: return uvec4(0x564b8432u, 0xe0acffcau, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x00000000u, 0xfa000ceeu, 0x183aebffu, 0x02315333u);
        case 103: return uvec4(0x9f71631au, 0x0009effcu, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0x00000000u, 0xb90000bcu, 0x99aaceffu, 0xa348207cu);
        case 105: return uvec4(0xcbc63eaau, 0x000a9cffu, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0xa0000000u, 0xeba00cefu, 0xcb4cffcbu, 0xbaa6aa3bu);
        case 107: return uvec4(0xfecaa9fau, 0x00caeecfu, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0xfe000000u, 0x0ad0000au, 0xdceffcb0u, 0xfcaddbc4u);
        case 109: return uvec4(0xfffecbcfu, 0x00dfaaacu, 0x00000000u, 0x00000000u);
        case 110: return uvec4(0x0b000000u, 0x09de0000u, 0xffffb000u, 0xbcceccefu);
        case 111: return uvec4(0xbefeffecu, 0x0a9ba00au, 0x00000000u, 0x00000000u);
        case 112: return uvec4(0x00000000u, 0x00000000u, 0xbbbbb000u, 0xeb00bcbbu);
        case 113: return uvec4(0x0ce9aaccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 114: return uvec4(0x00000000u, 0x00000000u, 0x0aeb0000u, 0x00000000u);
        case 115: return uvec4(0x0bdb0000u, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF14(int c) {
    switch (c) {
        case 18: return uvec4(0xcb000000u, 0x000000fcu, 0x00000000u, 0x00000000u);
        case 20: return uvec4(0x0ebc0000u, 0x00000dd0u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0x00ede000u, 0x0000df00u, 0x00000000u, 0x10000000u);
        case 23: return uvec4(0x00001111u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0xe00ee000u, 0x000ffd00u, 0xab000000u, 0x82200000u);
        case 25: return uvec4(0x00328888u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0xdaeb0000u, 0x00bd0000u, 0xa0000000u, 0xcce6100du);
        case 27: return uvec4(0x16cccc9cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0xcbd00000u, 0x00000000u, 0x0000000cu, 0xccccc400u);
        case 29: return uvec4(0xecccb9ccu, 0x00000001u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x0ed00000u, 0x00000000u, 0x0000bffeu, 0xcccccc60u);
        case 31: return uvec4(0xcbc979cbu, 0x0000002cu, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0xecbc0000u, 0x00000000u, 0x000eddf0u, 0xcbccccd6u);
        case 33: return uvec4(0xcccbccccu, 0x000002ecu, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0xabac00e0u, 0x00000000u, 0x20de0000u, 0xcccccdebu);
        case 35: return uvec4(0xccbcccbcu, 0x00003dccu, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x0bbc0e00u, 0x00000000u, 0x32a00000u, 0xccccccccu);
        case 37: return uvec4(0xcbccccccu, 0x00003eccu, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x0cacee00u, 0x00000000u, 0xc6500000u, 0xccccccc7u);
        case 39: return uvec4(0xcecccccbu, 0x0001ccecu, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0xbcabea00u, 0x0000de00u, 0x99910000u, 0xbece7cccu);
        case 41: return uvec4(0xcecccccbu, 0x0002cc7cu, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0xacdbf000u, 0x0000e000u, 0xb7600000u, 0xbeccbcccu);
        case 43: return uvec4(0x7cccccccu, 0x00269cbcu, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0xccfff000u, 0x000ee000u, 0xb6300000u, 0xcccccccbu);
        case 45: return uvec4(0x4ccccec9u, 0x0039beceu, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0xcceb0000u, 0x00dd000bu, 0x99200000u, 0xb2cccb99u);
        case 47: return uvec4(0x1ccb6cc6u, 0x0036bc9cu, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0xece00000u, 0xdefa00ccu, 0x99720000u, 0x97ecb796u);
        case 49: return uvec4(0xdbcbcb97u, 0x00047b4bu, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0xfea00000u, 0xa00900eeu, 0x3750000bu, 0x59b97699u);
        case 51: return uvec4(0x8797d395u, 0x00296949u, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0xfe000000u, 0x00ca0ccfu, 0x720000eeu, 0x96997979u);
        case 53: return uvec4(0xb3775d77u, 0x00024968u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0xfc000000u, 0x00e0beefu, 0x91000a00u, 0x1d377949u);
        case 55: return uvec4(0x1679b811u, 0x00001613u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0xb0000000u, 0x6babeeffu, 0x50001221u, 0x84193867u);
        case 57: return uvec4(0x74fdd686u, 0x0000049fu, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x00000000u, 0xb9aceffcu, 0x675699ccu, 0x88d8d873u);
        case 59: return uvec4(0x59fdd866u, 0x00000001u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x00000000u, 0xebcfffe0u, 0xe96999fcu, 0xdff11969u);
        case 61: return uvec4(0xddbddd44u, 0x00000003u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x00000000u, 0xcefffec0u, 0xbb9f9bccu, 0xbccccb49u);
        case 63: return uvec4(0xdddffdb6u, 0x00000002u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x00000000u, 0xcfffea00u, 0x999bbbccu, 0xcfccecc6u);
        case 65: return uvec4(0x2dd8b1eeu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x00000000u, 0xfffc0000u, 0xc7cb9ccfu, 0xcfccdccbu);
        case 67: return uvec4(0x011d19ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x00000000u, 0xffb00000u, 0x9cccccffu, 0xefcccccbu);
        case 69: return uvec4(0x013cbcccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x00000000u, 0xee0a0000u, 0xcfccffffu, 0xccccccccu);
        case 71: return uvec4(0x2c99bbccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00000000u, 0xa0aa0000u, 0xeefffffbu, 0xcccbcccfu);
        case 73: return uvec4(0x149f9bfcu, 0x00000002u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00000000u, 0x00000000u, 0xfffffeb6u, 0xb9bceeccu);
        case 75: return uvec4(0x18499b9bu, 0x00000321u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x00000000u, 0xc2000000u, 0xfffec9bfu, 0xeeffefffu);
        case 77: return uvec4(0xdd4ccc9bu, 0x00001e1du, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x00000000u, 0x9c000000u, 0xfeccd9b9u, 0xfcefffffu);
        case 79: return uvec4(0xdce3ccefu, 0x0002e1b3u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0x00000000u, 0x9c0000b0u, 0xccbbb9cfu, 0xfffffffcu);
        case 81: return uvec4(0xccffcfcfu, 0x0023474bu, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0x00000000u, 0x93212a00u, 0xccbfb99du, 0xfffffcccu);
        case 83: return uvec4(0xffeeffffu, 0x0466edefu, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0x00000000u, 0x3dffdf80u, 0x9b9bb999u, 0xffccccecu);
        case 85: return uvec4(0xffffffffu, 0x48edeffeu, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0x00000000u, 0x2ddeefd0u, 0x99612222u, 0x7eecb149u);
        case 87: return uvec4(0xfffffffbu, 0xfd6fffffu, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x00000000u, 0x0edf8dd0u, 0x44431000u, 0x96813144u);
        case 89: return uvec4(0xffcbb334u, 0xffffffffu, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x00000000u, 0xde000000u, 0x44443300u, 0x33344444u);
        case 91: return uvec4(0x33444663u, 0xfcccccb7u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x00000000u, 0xb0000000u, 0x44444100u, 0x12134444u);
        case 93: return uvec4(0x46644433u, 0x00000026u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x00000000u, 0x00000000u, 0x444679deu, 0x00014444u);
        case 95: return uvec4(0x14444331u, 0x00000014u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x00a00000u, 0x00000000u, 0x44443c20u, 0x00002666u);
        case 97: return uvec4(0x34444330u, 0x00000001u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0xe0b00000u, 0x0000000eu, 0x4331bd91u, 0x00000244u);
        case 99: return uvec4(0x23114410u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x00000000u, 0x0000db00u, 0x116d4993u, 0x00000012u);
        case 101: return uvec4(0x063eb720u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x00000000u, 0x1000ef00u, 0x2026eb14u, 0x00000000u);
        case 103: return uvec4(0x02487120u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0x00000000u, 0x31db0000u, 0x00011d84u, 0x00000000u);
        case 105: return uvec4(0x23813320u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x00000000u, 0x80000000u, 0x00004666u, 0x00000000u);
        case 107: return uvec4(0x2ffd1120u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0x00000000u, 0x10000000u, 0x00002222u, 0x00000000u);
        case 109: return uvec4(0x03110000u, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF15(int c) {
    switch (c) {
        case 20: return uvec4(0x00000000u, 0x00000000u, 0x00000000u, 0x0000b000u);
        case 23: return uvec4(0x00000aadu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0x00000000u, 0x33000000u, 0x00000333u, 0xdd000000u);
        case 25: return uvec4(0x000000afu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0x00000000u, 0xcc210000u, 0x00033bccu, 0xfec00000u);
        case 27: return uvec4(0x000000bfu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0x00000000u, 0xcccc8400u, 0x002cccccu, 0xa0aa0000u);
        case 29: return uvec4(0x000000afu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0xcccccc42u, 0x32ccccccu, 0xa0000000u);
        case 31: return uvec4(0x000000beu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x20000000u, 0xccb9cbccu, 0xccccc9ccu, 0x00000041u);
        case 33: return uvec4(0x00000cfdu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0xc3000000u, 0xccccccbcu, 0xcccbccccu, 0x00000579u);
        case 35: return uvec4(0x00000cd0u, 0xfda00000u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0xc6000000u, 0xcccccccbu, 0xcc9cccccu, 0x00000377u);
        case 37: return uvec4(0x00000afau, 0xcefcba00u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0xcc200000u, 0xcccbccccu, 0x5bcccc9eu, 0xa0000199u);
        case 39: return uvec4(0x000000bbu, 0x00cfffc0u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0xbc100000u, 0xceccccccu, 0x99ccc7ceu, 0xca000159u);
        case 41: return uvec4(0x00000000u, 0x000cfffcu, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0xcce20000u, 0xc9ccccccu, 0x996cbcccu, 0xac001999u);
        case 43: return uvec4(0x00000222u, 0x000aefbau, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0xcbf10000u, 0xbcccccccu, 0x999bbcccu, 0x9e200176u);
        case 45: return uvec4(0x00057b99u, 0x000aefb0u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0xd9e10000u, 0xcccbc7ccu, 0x9996b9ceu, 0x9cc20429u);
        case 47: return uvec4(0xa259db99u, 0x000cfffbu, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0xe9c10000u, 0xcc6cbbccu, 0x91297994u, 0xdcec6369u);
        case 49: return uvec4(0xe699979eu, 0x0000aabfu, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0xccb40000u, 0x92c7ecccu, 0x1976999bu, 0xccfccc27u);
        case 51: return uvec4(0x5fc99bceu, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x6cb40000u, 0x677becccu, 0x1974994bu, 0xc7ccee49u);
        case 53: return uvec4(0x1cff9cceu, 0xca000000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0xbcb40000u, 0xd7be3cbcu, 0x7e7694ffu, 0xc9edffc6u);
        case 55: return uvec4(0x57bc9999u, 0x0cba0000u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0xb9200000u, 0x3d6c9996u, 0x344dddd6u, 0x9cccccccu);
        case 57: return uvec4(0x4997bd9bu, 0x0aca0000u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x72000000u, 0xf1d16919u, 0xc9eddddfu, 0x977cccceu);
        case 59: return uvec4(0xa297999bu, 0x0aaeba00u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x42000000u, 0x66ddd473u, 0xc963ddddu, 0x9d6bb9ecu);
        case 61: return uvec4(0x0a794433u, 0xfecefcb0u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x00000000u, 0xdddd4550u, 0xe11d8dddu, 0x36699cceu);
        case 63: return uvec4(0x5aa55144u, 0xfffffecbu, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x00000000u, 0x4dddd100u, 0x8434d4ddu, 0xd1cbcc7eu);
        case 65: return uvec4(0xffc92216u, 0xecffffffu, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x00000000u, 0xf6d82000u, 0xd636136du, 0xdd69c7ccu);
        case 67: return uvec4(0xffffed8du, 0x0aecccffu, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x00000000u, 0x31200000u, 0x33831bb3u, 0xddb4bbc3u);
        case 69: return uvec4(0xeeeffffdu, 0x00afaaa9u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x00000000u, 0xb7200000u, 0x3433699bu, 0xddfdf633u);
        case 71: return uvec4(0xcbb6bbfdu, 0x0ceca024u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00000000u, 0xdc200000u, 0x64f38819u, 0xbddffbdcu);
        case 73: return uvec4(0x77c99c6cu, 0x00000029u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00000000u, 0x9c200000u, 0xf868ddf4u, 0x3d17ddffu);
        case 75: return uvec4(0x9999bb93u, 0x000eeef9u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x00000000u, 0x92000000u, 0xdf9dddd1u, 0xccc1816cu);
        case 77: return uvec4(0xf99dd9dbu, 0x000ed279u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x00000000u, 0xc6950000u, 0x6e9ddd8cu, 0x41138dd4u);
        case 79: return uvec4(0x77799994u, 0x00000299u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0xa0000000u, 0xfefca00au, 0x136764ccu, 0x43313111u);
        case 81: return uvec4(0x21311114u, 0x00000293u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0xbb000000u, 0x7ccffaaau, 0x443113d1u, 0x34133333u);
        case 83: return uvec4(0x01334444u, 0x00000020u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xfca00000u, 0x00ab9befu, 0x44443433u, 0x44434334u);
        case 85: return uvec4(0x33444443u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xbefe0000u, 0x000000aau, 0x34444343u, 0x44331133u);
        case 87: return uvec4(0x34444434u, 0x00000001u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x0aeb0000u, 0x10000000u, 0x33344344u, 0x43112211u);
        case 89: return uvec4(0x13444444u, 0x00000002u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x00bec000u, 0x200a0000u, 0x13344343u, 0x32000157u);
        case 91: return uvec4(0x63334443u, 0x00000026u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x0000ca00u, 0x00da0000u, 0x43331342u, 0x10ae284bu);
        case 93: return uvec4(0xf7334333u, 0x0000023cu, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x0000afd0u, 0x00ef0000u, 0x7b134312u, 0xfea02886u);
        case 95: return uvec4(0x6f931153u, 0x00001d6bu, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x000aca00u, 0xc0000000u, 0x22accadcu, 0xed002816u);
        case 97: return uvec4(0x593200efu, 0x00004888u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0xeeac0000u, 0x0000000bu, 0x09cfffc0u, 0x0cc02632u);
        case 99: return uvec4(0x12000eccu, 0x00036d34u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0xced00000u, 0x00000000u, 0xaeebcfb0u, 0x0ebbb2b9u);
        case 101: return uvec4(0x1000bf00u, 0x000283f1u, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x00c00000u, 0x00000000u, 0xfc00abfdu, 0x000aedffu);
        case 103: return uvec4(0x000bed00u, 0x00026dd2u, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0x00000000u, 0xee000000u, 0xb0000dbfu, 0x00beefbbu);
        case 105: return uvec4(0x00000000u, 0x00000110u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x00000000u, 0xab000000u, 0x00000009u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF16(int c) {
    switch (c) {
        case 16: return uvec4(0x00000000u, 0xbc000000u, 0x0000000au, 0x00000000u);
        case 18: return uvec4(0x00000000u, 0xdba00000u, 0x000000beu, 0x00000000u);
        case 19: return uvec4(0x00000ed0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 20: return uvec4(0x00000000u, 0xc0bb0000u, 0x0000000cu, 0x00000000u);
        case 21: return uvec4(0x000000d0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0x00000000u, 0xb00ba000u, 0x000aaeccu, 0x00000000u);
        case 23: return uvec4(0x00000dd0u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0x00000000u, 0xfa000000u, 0xdd00c9ffu, 0x0000000cu);
        case 25: return uvec4(0xbaa9fe00u, 0x0000000au, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0xe0000000u, 0xdfa000ecu, 0xdfd0009au, 0x00000000u);
        case 27: return uvec4(0xccfed000u, 0x0000000eu, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0xdd000000u, 0xbecaa000u, 0x00000000u, 0xb0000000u);
        case 29: return uvec4(0xffeb000bu, 0x000000bfu, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x0d000000u, 0x0acffa00u, 0x000000a0u, 0x00000000u);
        case 31: return uvec4(0xca0000ccu, 0x00000affu, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0x00aaffe0u, 0x00000000u, 0x00000000u);
        case 33: return uvec4(0xb0000a00u, 0x00000ffcu, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x00000000u, 0x00a0adfbu, 0x44312000u, 0x00001333u);
        case 35: return uvec4(0x0000a000u, 0x0000adfbu, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0xa0000000u, 0x00000bedu, 0xccccc110u, 0x0013ecccu);
        case 37: return uvec4(0xb00b0000u, 0x0000affbu, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0xb0000000u, 0x000000afu, 0xccb9ccc1u, 0x028cccc9u);
        case 39: return uvec4(0xc0000000u, 0x000bffceu, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0xb0000000u, 0x2000000cu, 0xcccccbccu, 0x2cccccccu);
        case 41: return uvec4(0x00000000u, 0x00bfeaa0u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0xca00bd00u, 0xc500000au, 0xc9ccccbcu, 0xbcccccccu);
        case 43: return uvec4(0x00000002u, 0x0aefa000u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0xbea00ac0u, 0xcc100000u, 0xccccccccu, 0xcc9cccccu);
        case 45: return uvec4(0x00000008u, 0xeefc0000u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0xafcd0fc0u, 0xed6000a0u, 0x9cccccccu, 0xc7ccccccu);
        case 47: return uvec4(0x0000002cu, 0xfff90000u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0xacfeebd0u, 0xffe200aau, 0xccccccf9u, 0xcccc9cccu);
        case 49: return uvec4(0x000004ccu, 0xefea0000u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x0bffca00u, 0xcdc20000u, 0xccccccf9u, 0x9cccbccbu);
        case 51: return uvec4(0x0000299cu, 0xbfea0000u, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x0cfe0000u, 0x9ccb0000u, 0xccccccccu, 0xbcc9ccbcu);
        case 53: return uvec4(0x00000277u, 0x0ec00000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x0acc0000u, 0x9c7b200bu, 0xbc1cccccu, 0x7bc7ccbcu);
        case 55: return uvec4(0x00000157u, 0x09c00000u, 0x00000000u, 0x00000000u);
        case 56: return uvec4(0x00cc0000u, 0x9c7b200bu, 0xcb8ccc6cu, 0x9796be9bu);
        case 57: return uvec4(0x00000497u, 0x0efb0000u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x00cc0000u, 0xb7991000u, 0x988ccc76u, 0x91979795u);
        case 59: return uvec4(0x00000379u, 0x00fd0000u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x0bfb0000u, 0x9b730000u, 0xc7679736u, 0x5b9791b4u);
        case 61: return uvec4(0x00000027u, 0x00fd0000u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x0bfa0000u, 0x39240000u, 0x8bd97d8du, 0x19696b14u);
        case 63: return uvec4(0x0ca00022u, 0x0cf90000u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x0cb0ab00u, 0x77710000u, 0x1343b1d1u, 0x7d9644f3u);
        case 65: return uvec4(0x0fd00005u, 0x0afc0000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0xee000e00u, 0x66100000u, 0xbfddd883u, 0x838bddf8u);
        case 67: return uvec4(0x0bfa0003u, 0xecfca000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0xed00dd00u, 0x20000a00u, 0x7dddd4d5u, 0xcc96ddd4u);
        case 69: return uvec4(0x0a0ce02cu, 0xffffba00u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0xe000ab00u, 0x2000a00au, 0xdbddddd1u, 0xfccc18ddu);
        case 71: return uvec4(0x0000019cu, 0xfccee900u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0xb00e0000u, 0x0000000bu, 0xbd7bd822u, 0xffcbb38du);
        case 73: return uvec4(0x000004ccu, 0xea0acfcbu, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0xbaee0000u, 0x00000abfu, 0x88866b50u, 0xccc9c384u);
        case 75: return uvec4(0x00001becu, 0x0c00accbu, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0xecfa0000u, 0x0000aeffu, 0x319cb940u, 0xccccc338u);
        case 77: return uvec4(0xa1112bfdu, 0x0c000aaeu, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0xffc00000u, 0x000ae9bcu, 0x1673d1b2u, 0xcfecbf1fu);
        case 79: return uvec4(0xe99997bcu, 0x00000002u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0xcfb00000u, 0x20bef00au, 0x411df487u, 0xccc99bb3u);
        case 81: return uvec4(0xfbc7c77cu, 0x00000279u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0xec000000u, 0x7bae0000u, 0x8dd6f8dcu, 0xcc9dfb34u);
        case 83: return uvec4(0xfb7ccc9cu, 0x00000799u, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0xfa000000u, 0x2e00000cu, 0x8ddfbb99u, 0xb9799946u);
        case 85: return uvec4(0x999bc927u, 0x00001999u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0xd0000000u, 0x000000aeu, 0x4ddd1991u, 0xb9999136u);
        case 87: return uvec4(0x9fbbdcc9u, 0x00027bf9u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x00000000u, 0x00000eebu, 0x38815c92u, 0x99f93963u);
        case 89: return uvec4(0x999bbcc2u, 0x00029d99u, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x00000000u, 0x0000abc0u, 0x33443475u, 0x67967811u);
        case 91: return uvec4(0xf9999bccu, 0x00004999u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x00000000u, 0x00abfe00u, 0x44444441u, 0xb1961334u);
        case 93: return uvec4(0xf99df9bcu, 0x00001979u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x00000000u, 0xebffd000u, 0x44444443u, 0x13333333u);
        case 95: return uvec4(0x79999991u, 0x00003922u, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x00000000u, 0xa00cd000u, 0x34444432u, 0x44331333u);
        case 97: return uvec4(0x11111134u, 0x00000200u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0x00000000u, 0x000aeb00u, 0x33333332u, 0x43322221u);
        case 99: return uvec4(0x11334434u, 0xefd00000u, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0x00000000u, 0x0000dc00u, 0x21113810u, 0x33200000u);
        case 101: return uvec4(0x45334344u, 0x0feaad00u, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0x00000000u, 0x0a0eee00u, 0x17ec4100u, 0x33000000u);
        case 103: return uvec4(0xfc333333u, 0x00da0001u, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0x00000000u, 0xafdee000u, 0x04d99100u, 0x00000000u);
        case 105: return uvec4(0x26b61111u, 0x00cd0038u, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x00000000u, 0xea000000u, 0x0118842du, 0x00000000u);
        case 107: return uvec4(0x68110000u, 0x000fdc16u, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0x00000000u, 0xd0000000u, 0x0684446du, 0x00000000u);
        case 109: return uvec4(0x44100000u, 0x0000bd86u, 0x00000000u, 0x00000000u);
        case 110: return uvec4(0x00000000u, 0x00000000u, 0x00112220u, 0x00000000u);
        case 111: return uvec4(0x22100000u, 0x00000012u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chF17(int c) {
    switch (c) {
        case 10: return uvec4(0x00000000u, 0x00000000u, 0x22100000u, 0x00000222u);
        case 12: return uvec4(0x00000000u, 0x00000000u, 0x88852200u, 0x00022888u);
        case 14: return uvec4(0x00000000u, 0x00000000u, 0xccccee32u, 0x023eecccu);
        case 16: return uvec4(0x00000000u, 0x10000000u, 0xcb99bcceu, 0x1eccc9ccu);
        case 18: return uvec4(0x00000000u, 0xe2000000u, 0xccccccccu, 0xccccbcccu);
        case 19: return uvec4(0x00000002u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 20: return uvec4(0x00000000u, 0xcc200000u, 0xc9ccccbcu, 0xcccbccccu);
        case 21: return uvec4(0x0000002eu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 22: return uvec4(0x00000000u, 0xccb10000u, 0xcccccc9cu, 0xccccccccu);
        case 23: return uvec4(0x0000018cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 24: return uvec4(0x00000000u, 0xcedb1000u, 0xccccccccu, 0xcccccccbu);
        case 25: return uvec4(0x000006ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 26: return uvec4(0x00000000u, 0xcffd2000u, 0xccccccceu, 0xbccbccccu);
        case 27: return uvec4(0x00001bccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 28: return uvec4(0x00000000u, 0xbdfcb100u, 0xcc9ccfefu, 0xccc9cc9cu);
        case 29: return uvec4(0x00001cc9u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 30: return uvec4(0x00000000u, 0xbcccc200u, 0xcccbcfcdu, 0xccc9cc9cu);
        case 31: return uvec4(0x0005ccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 32: return uvec4(0x00000000u, 0xc7ccc810u, 0xbccbccccu, 0xccbcccccu);
        case 33: return uvec4(0x00197c9cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 34: return uvec4(0x00000000u, 0xc9ccbc10u, 0x9c3bccc6u, 0xbc7cccccu);
        case 35: return uvec4(0x05a995ecu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 36: return uvec4(0x00000000u, 0xc7cc9b20u, 0xccc7ccc6u, 0x7c7cc3bbu);
        case 37: return uvec4(0x0029799eu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 38: return uvec4(0x00000000u, 0xc7cc7740u, 0xb2f77c69u, 0x595bb372u);
        case 39: return uvec4(0x00047999u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 40: return uvec4(0x00000000u, 0x439c7550u, 0x3ef7996bu, 0x79599476u);
        case 41: return uvec4(0x00299599u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 42: return uvec4(0x00000000u, 0x637b6100u, 0x9b659971u, 0x195977d3u);
        case 43: return uvec4(0x00067699u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 44: return uvec4(0x00000000u, 0x86596100u, 0x1dd991d1u, 0x49977d11u);
        case 45: return uvec4(0x00002794u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 46: return uvec4(0x00000000u, 0x6e717200u, 0x86d44f46u, 0x6399d3f8u);
        case 47: return uvec4(0x0000117fu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 48: return uvec4(0x00000000u, 0xf1761000u, 0x38bdd841u, 0xbb43d863u);
        case 49: return uvec4(0x0000237du, 0x00000000u, 0x00000000u, 0x00000000u);
        case 50: return uvec4(0x00000000u, 0xd6620000u, 0x78ddd617u, 0xbbbddf46u);
        case 51: return uvec4(0x00000275u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 52: return uvec4(0x00000000u, 0x81500000u, 0x7ddddd3fu, 0x511dddd6u);
        case 53: return uvec4(0x00000023u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 54: return uvec4(0x00000000u, 0x81000000u, 0xdfffddddu, 0x1363ddddu);
        case 56: return uvec4(0x00000000u, 0x20000000u, 0xddfd8dddu, 0xcccc4bddu);
        case 57: return uvec4(0x00000023u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 58: return uvec4(0x00000000u, 0x00000a00u, 0xdaa4de12u, 0xcdccc318u);
        case 59: return uvec4(0x0b00026cu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 60: return uvec4(0x00000000u, 0x0000ab00u, 0xd1114b20u, 0xfffbcc1fu);
        case 61: return uvec4(0x000006ccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 62: return uvec4(0x00000000u, 0x0000e000u, 0x3f33be32u, 0xccccce13u);
        case 63: return uvec4(0x00008cccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 64: return uvec4(0x00000000u, 0x00009000u, 0x3133cee2u, 0xcccfce34u);
        case 65: return uvec4(0x0002eedcu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 66: return uvec4(0x00000000u, 0x20000000u, 0x4f48d3c8u, 0xecbbff88u);
        case 67: return uvec4(0x0029fcccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 68: return uvec4(0x00000000u, 0x50000000u, 0x4446e3bbu, 0xfc96cc88u);
        case 69: return uvec4(0x059ccbccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 70: return uvec4(0x00000000u, 0x40000000u, 0x4643e6bcu, 0xcc7bcc44u);
        case 71: return uvec4(0x2f9cccccu, 0x00000000u, 0x00000000u, 0x00000000u);
        case 72: return uvec4(0x00000300u, 0xe2000000u, 0x1143eb79u, 0xcc9bc131u);
        case 73: return uvec4(0xbb99cefcu, 0x00000222u, 0x00000000u, 0x00000000u);
        case 74: return uvec4(0x00024e10u, 0x9c500000u, 0x8131e96du, 0xb39fb133u);
        case 75: return uvec4(0x997d999bu, 0x000016b6u, 0x00000000u, 0x00000000u);
        case 76: return uvec4(0x015bcf10u, 0xb9600000u, 0x33331c69u, 0x99dd4333u);
        case 77: return uvec4(0x699a99fdu, 0x000599b6u, 0x00000000u, 0x00000000u);
        case 78: return uvec4(0x26ced200u, 0xd9920002u, 0xff8f3c69u, 0xbb9c6f6fu);
        case 79: return uvec4(0x69f99dd9u, 0x00279bd9u, 0x00000000u, 0x00000000u);
        case 80: return uvec4(0xccf31000u, 0xb1320226u, 0xdf441b69u, 0x97b48f8du);
        case 81: return uvec4(0x75799111u, 0x005b9999u, 0x00000000u, 0x00000000u);
        case 82: return uvec4(0xe8100000u, 0x334d24ccu, 0x11133933u, 0x1ce13131u);
        case 83: return uvec4(0xb7771343u, 0x02bdf99fu, 0x00000000u, 0x00000000u);
        case 84: return uvec4(0x21000000u, 0x6fd3bce8u, 0x414131b3u, 0x4e131343u);
        case 85: return uvec4(0xb9691ddfu, 0x08cfd999u, 0x00000000u, 0x00000000u);
        case 86: return uvec4(0x00000000u, 0x6d67fd22u, 0x41443313u, 0xe1333441u);
        case 87: return uvec4(0x99b1ddddu, 0x18e77779u, 0x00000000u, 0x00000000u);
        case 88: return uvec4(0x00000000u, 0x3d881100u, 0x4344344bu, 0xd3434443u);
        case 89: return uvec4(0x9555ddd4u, 0x02b277dfu, 0x00000000u, 0x00000000u);
        case 90: return uvec4(0x00000000u, 0xe4dd4000u, 0x13444ff3u, 0x64444434u);
        case 91: return uvec4(0x55053c9cu, 0x0027bcb9u, 0x00000000u, 0x00000000u);
        case 92: return uvec4(0x00000000u, 0x37120000u, 0x34444133u, 0x34344433u);
        case 93: return uvec4(0x1216f368u, 0x0005bc75u, 0x00000000u, 0x00000000u);
        case 94: return uvec4(0x00000000u, 0x37100000u, 0x34444444u, 0x44444313u);
        case 95: return uvec4(0x28ff3344u, 0x00017c2fu, 0x00000000u, 0x00000000u);
        case 96: return uvec4(0x00000000u, 0x32000dc0u, 0x33444434u, 0x44444313u);
        case 97: return uvec4(0xff813344u, 0x00002d25u, 0x00000000u, 0x00000000u);
        case 98: return uvec4(0x00000000u, 0x32000dbdu, 0x33334433u, 0x33444221u);
        case 99: return uvec4(0xf1221334u, 0x000002ddu, 0x00000000u, 0x00000000u);
        case 100: return uvec4(0xb0000000u, 0x200000edu, 0x13333311u, 0x33333200u);
        case 101: return uvec4(0x10024133u, 0x00000024u, 0x00000000u, 0x00000000u);
        case 102: return uvec4(0xe0000000u, 0x0000000au, 0x01444661u, 0x11111000u);
        case 103: return uvec4(0x00023b64u, 0x00000ba2u, 0x00000000u, 0x00000000u);
        case 104: return uvec4(0xe0000000u, 0x000000ceu, 0x0149fc62u, 0xb6100000u);
        case 105: return uvec4(0x00026ebfu, 0x00000cffu, 0x00000000u, 0x00000000u);
        case 106: return uvec4(0x00000000u, 0x0000daecu, 0x00299b76u, 0x75000ad0u);
        case 107: return uvec4(0x0001eb1eu, 0x00000acdu, 0x00000000u, 0x00000000u);
        case 108: return uvec4(0x00000000u, 0x200efee0u, 0x00138841u, 0x10000fd0u);
        case 109: return uvec4(0xb00321f6u, 0x0000000bu, 0x00000000u, 0x00000000u);
        case 110: return uvec4(0x00000000u, 0xd51ee000u, 0x001134ddu, 0x100dd00eu);
        case 111: return uvec4(0xba2dd1f1u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 112: return uvec4(0x00000000u, 0x33100000u, 0xb014d433u, 0x000a000cu);
        case 113: return uvec4(0x01343d31u, 0x00000000u, 0x00000000u, 0x00000000u);
        case 114: return uvec4(0x00000000u, 0x34000000u, 0x00012113u, 0x00000000u);
        case 115: return uvec4(0x0043333du, 0x00000000u, 0x00000000u, 0x00000000u);
        default: return uvec4(0u);
    }
}

uvec4 chChunk(int f, int c) {
    switch (f) {
        case 0: return chF0(c);
        case 1: return chF1(c);
        case 2: return chF2(c);
        case 3: return chF3(c);
        case 4: return chF4(c);
        case 5: return chF5(c);
        case 6: return chF6(c);
        case 7: return chF7(c);
        case 8: return chF8(c);
        case 9: return chF9(c);
        case 10: return chF10(c);
        case 11: return chF11(c);
        case 12: return chF12(c);
        case 13: return chF13(c);
        case 14: return chF14(c);
        case 15: return chF15(c);
        case 16: return chF16(c);
        case 17: return chF17(c);
        default: return uvec4(0u);
    }
}

vec3 chPalette(uint idx) {
    if (idx == 1u) return vec3(0.0588, 0.0157, 0.0314);
    if (idx == 2u) return vec3(0.2784, 0.0235, 0.2314);
    if (idx == 3u) return vec3(0.1922, 0.1059, 0.0549);
    if (idx == 4u) return vec3(0.3216, 0.2039, 0.1137);
    if (idx == 5u) return vec3(0.5843, 0.1333, 0.2118);
    if (idx == 6u) return vec3(0.5529, 0.3059, 0.1098);
    if (idx == 7u) return vec3(0.8000, 0.4039, 0.0667);
    if (idx == 8u) return vec3(0.6510, 0.5412, 0.3725);
    if (idx == 9u) return vec3(0.9451, 0.5255, 0.0824);
    if (idx == 10u) return vec3(0.9922, 0.4510, 0.4392);
    if (idx == 11u) return vec3(0.9569, 0.6588, 0.2275);
    if (idx == 12u) return vec3(0.9882, 0.8078, 0.1961);
    if (idx == 13u) return vec3(0.9686, 0.8314, 0.6392);
    if (idx == 14u) return vec3(0.9922, 0.9176, 0.4118);
    if (idx == 15u) return vec3(0.9922, 0.9804, 0.9137);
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
        formId = 0;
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
