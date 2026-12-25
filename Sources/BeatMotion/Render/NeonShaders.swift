/// A Metal árnyalók forrása. A SwiftPM futtatható cél nem fordít .metal fájlt, ezért futáskor fordul.
let neonShaderSource = """
#include <metal_stdlib>
using namespace metal;

struct Uniforms {
    float4 res;     // szélesség, magasság (px), fx, fy
    float4 cam;     // horizont (NDC), kameramagasság, célvonal z, padló görgetése
    float4 misc;    // idő, ütempulzus 0…1, játékosok száma, lassú (4 ütemes) hullám 0…1
    float4 lane;    // 1. sáv közepe, 2. sáv közepe, fél szélesség, útkanyar
    float4 color0;
    float4 color1;
    float4 skyTop, skyLow, glow, sunTop, sunBottom, grid, silhouette;
    float4 style;   // égitest, horizont, útminta, égi extra
    float4 sound;   // energia, mély, csillogás, ütősség
    float4 extra;   // világ saját száma 0…1, nap eltolása, átvezető fényalagút 0…1, a zene ereje 0…1
    float4 season;  // tél 0/1, helyszín sorszáma (0: véletlen retro világ), zenerész: -1 nyugodt, 0 ritmus, 1 csúcspont
};

// MARK: - háttér

struct BackOut { float4 position [[position]]; };

vertex BackOut backVertex(uint vid [[vertex_id]]) {
    float2 p = float2((vid << 1) & 2, vid & 2);
    BackOut o;
    o.position = float4(p * 2 - 1, 0, 1);
    return o;
}

static float hash1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }
static float hash2(float2 p) { return fract(sin(dot(p, float2(127.1, 311.7))) * 43758.5453); }

/// Vékony vonal és halvány udvara; `d` és `aa` azonos egységben.
static float neonLine(float d, float width, float aa) {
    float core = 1 - smoothstep(width - aa, width + aa, abs(d));
    float halo = exp(-abs(d) / (width * 3.5)) * 0.35;
    return core + halo;
}

static float segment(float2 p, float2 a, float2 b) {
    float2 pa = p - a, ba = b - a;
    return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

// MARK: égi extrák

static float3 skyExtras(float3 col, float2 q, constant Uniforms& u) {
    int kind = int(u.style.w);
    float t = u.misc.x, seed = u.extra.x;
    float aa = 2.0 / u.res.y;
    if (kind == 0) {
        // hullócsillagok
        for (int i = 0; i < 4; i++) {
            float fi = float(i);
            float period = 5.0 + 3.0 * hash1(fi + seed * 9);
            float life = fract(t / period + hash1(fi * 3.1));
            float cycle = floor(t / period + hash1(fi * 3.1));
            float2 start = float2((hash1(cycle + fi * 17 + seed) - 0.5) * 3.0, 0.45 + 0.25 * hash1(cycle * 2 + fi));
            float2 dir = normalize(float2(fi < 2 ? 1.0 : -1.0, -0.35));
            float2 head = start + dir * life * 1.2;
            float d = segment(q, head - dir * 0.18, head);
            float along = clamp(dot(q - (head - dir * 0.18), dir) / 0.18, 0.0, 1.0);
            col += u.sunTop.rgb * neonLine(d, 0.0022, aa) * along * sin(min(life * 2.2, 1.0) * 3.14159) * 0.8;
        }
    } else if (kind == 1) {
        // sarki fény
        for (int i = 0; i < 3; i++) {
            float fi = float(i);
            float y = 0.30 + 0.10 * fi + 0.07 * sin(q.x * (2.0 + fi) + t * 0.25 + fi * 2 + seed * 6)
                    + 0.03 * sin(q.x * 6.0 - t * 0.4 + fi);
            float d = q.y - y;
            float curtain = exp(-max(d, 0.0) * 11.0) * exp(-max(-d, 0.0) * 55.0);
            float rays = 0.6 + 0.4 * sin(q.x * 38.0 + sin(q.x * 7.0 + t * 0.5) * 3.0 + fi);
            float3 tint = i == 1 ? u.sunBottom.rgb : u.glow.rgb;
            col += tint * curtain * rays * (0.30 + 0.22 * u.season.x);
        }
    } else if (kind == 2) {
        // lassan lengő lézernyalábok
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float side = i < 3 ? -1.0 : 1.0;
            float2 origin = float2(side * (0.75 + 0.12 * fmod(fi, 3.0)), 0.0);
            float angle = 1.5708 + side * (0.15 + 0.28 * fmod(fi, 3.0)) + 0.22 * sin(t * 0.35 + fi * 1.7 + seed * 6);
            float2 dir = float2(cos(angle), sin(angle));
            float2 rel = q - origin;
            float along = dot(rel, dir);
            float d = abs(rel.x * dir.y - rel.y * dir.x);
            float3 tint = fmod(fi, 2.0) < 0.5 ? u.glow.rgb : u.sunTop.rgb;
            col += tint * (exp(-d * 260.0) + 0.25 * exp(-d * 40.0)) * step(0.0, along) * exp(-along * 1.1) * 0.55;
        }
    } else {
        // rácsos mennyezet
        float h = 0.78 - q.y;
        if (h > 0.02 && q.y > 0.27) {
            float z = 1.0 / h;
            float x = q.x * z;
            float gx = abs(fract(x * 1.6) - 0.5) / 1.6;
            float gz = abs(fract(z * 2.5 + t * 0.35) - 0.5) / 2.5;
            float fade = smoothstep(0.27, 0.58, q.y);
            col += u.grid.rgb * (neonLine(gx, 0.006, aa * z) + neonLine(gz, 0.008, aa * z * z)) * fade * 0.33;
        }
    }
    return col;
}

// MARK: égitest

static float3 celestial(float3 col, float2 q, constant Uniforms& u) {
    int kind = int(u.style.x);
    float t = u.misc.x, pulse = u.misc.y, swell = u.misc.w;
    float aa = 2.0 / u.res.y;
    float bass = u.sound.y;
    float radius = 0.34 + 0.13 * bass + 0.012 * bass * swell + 0.030 * pulse;
    float2 c = float2(u.extra.y * 0.18, 0.13);
    float2 p = q - c;
    float d = length(p);
    float3 top = u.sunTop.rgb, bottom = u.sunBottom.rgb, glow = u.glow.rgb;
    col += glow * (0.20 + 0.20 * pulse + 0.10 * u.extra.w + 0.10 * bass * swell) * exp(-max(d - radius, 0.0) * 8.0);

    if (kind == 0) {
        if (d < radius + aa) {
            float k = clamp((p.y + radius * 0.3) / (radius * 1.3), 0.0, 1.0);
            float inside = 1 - smoothstep(radius - aa, radius + aa, d);
            if (p.y < 0.14) {
                float band = fract(p.y * 17.0);
                float gap = clamp((0.14 - p.y) * 1.7, 0.0, 0.62);
                float w = aa * 17.0;
                inside *= smoothstep(gap - w, gap + w, band);
            }
            col = mix(col, mix(bottom, top, k) * 0.9, inside);
        }
    } else if (kind == 1) {
        float r = radius * 0.78;
        float2 pl = p - float2(0, 0.08);
        float tilt = 0.28 * (u.extra.x > 0.5 ? 1.0 : -1.0);
        float2 rp = float2(pl.x * cos(tilt) + pl.y * sin(tilt), pl.y * cos(tilt) - pl.x * sin(tilt));
        float ring = length(float2(rp.x, rp.y * 3.6));
        float ringMask = smoothstep(r * 1.30, r * 1.36, ring) * (1 - smoothstep(r * 1.92, r * 1.98, ring));
        ringMask *= 0.55 + 0.45 * step(0.35, fract(ring * 22.0));
        float disc = 1 - smoothstep(r - aa, r + aa, length(pl));
        float light = clamp(dot(pl / r, float2(-0.55, 0.65)) * 0.7 + 0.55, 0.0, 1.0);
        float3 body = mix(bottom * 0.35, mix(bottom, top, light), light);
        body *= 0.88 + 0.12 * sin(rp.y * 75.0 + sin(rp.x * 9.0) * 2.0);
        if (rp.y > 0) col = mix(col, glow, ringMask * 0.75);
        col = mix(col, body, disc);
        if (rp.y <= 0) col = mix(col, mix(glow, top, 0.3), ringMask * 0.9);
    } else if (kind == 2) {
        for (int i = 0; i < 2; i++) {
            float r = i == 0 ? radius * 0.66 : radius * 0.34;
            float side = u.extra.x > 0.5 ? 1.0 : -1.0;
            float2 m = i == 0 ? float2(-0.20 * side, 0.04) : float2(0.44 * side, 0.27);
            float2 pm = p - m;
            float len = length(pm);
            col += (i == 0 ? glow : bottom) * 0.25 * exp(-max(len - r, 0.0) * 18.0);
            float disc = 1 - smoothstep(r - aa, r + aa, len);
            float shade = smoothstep(-r, r, dot(pm, float2(-0.7, 0.7)) * side);
            float3 body = mix((i == 0 ? bottom : glow) * 0.45, i == 0 ? top : mix(glow, float3(1), 0.45), shade);
            for (int k = 0; k < 5; k++) {
                float2 crater = (float2(hash1(float(k + i * 7) + u.extra.x), hash1(float(k * 3 + i) + 2.0)) - 0.5) * r * 1.4;
                body *= 1 - 0.18 * (1 - smoothstep(r * 0.11, r * 0.15, length(pm - crater)));
            }
            col = mix(col, body, disc);
        }
    } else if (kind == 3) {
        // forgó drótgömb
        float r = radius * 1.05;
        if (d < r + 0.02) {
            float2 n = p / r;
            float zz = sqrt(max(1.0 - dot(n, n), 0.0));
            float inside = 1 - smoothstep(r - aa, r + aa, d);
            col = mix(col, u.skyTop.rgb * 0.8, inside * 0.7);
            float lat = asin(clamp(n.y, -1.0, 1.0));
            float lon = atan2(n.x, zz) + t * 0.12;
            float dlat = abs(fract(lat * 3.2) - 0.5) / 3.2 * r;
            float dlon = abs(fract(lon * 2.9) - 0.5) / 2.9 * r * max(cos(lat), 0.15);
            float3 tint = mix(bottom, top, n.y * 0.5 + 0.5);
            col += tint * (neonLine(dlat, 0.0022, aa) + neonLine(dlon, 0.0022, aa)) * inside * 0.55;
        }
        col += mix(bottom, top, 0.5) * neonLine(d - r, 0.0035, aa) * 0.65;
    } else if (kind == 5) {
        // lassan forgó hópehely
        float turn = t * 0.05;
        float2 n = float2(p.x * cos(turn) - p.y * sin(turn), p.x * sin(turn) + p.y * cos(turn));
        float sector = 1.0471976;
        float a = atan2(n.y, n.x);
        a = abs(a - sector * round(a / sector));
        float2 s = float2(cos(a), sin(a)) * d;
        float r = radius * 0.95;
        float line = segment(s, float2(0), float2(r, 0));
        line = min(line, segment(s, float2(r * 0.72, 0), float2(r * 0.93, r * 0.17)));
        line = min(line, segment(s, float2(r * 0.45, 0), float2(r * 0.70, r * 0.21)));
        line = min(line, segment(s, float2(r * 0.24, 0), float2(r * 0.36, r * 0.12)));
        col += mix(top, bottom, d / r * 0.7) * neonLine(line, 0.0055, aa) * 0.80;
    } else {
        // egymásba ágyazott kapugyűrűk
        for (int i = 0; i < 5; i++) {
            float fi = float(i);
            float r = radius * (0.25 + 0.25 * fi) + 0.008 * sin(t * 0.8 - fi);
            float3 tint = mix(top, bottom, fi / 4.0);
            float angle = atan2(p.y, p.x);
            float gaps = i % 2 == 1 ? smoothstep(-0.55, -0.4, sin(angle * 3.0 + t * 0.2 * (fi - 2.0) + fi)) : 1.0;
            col += tint * neonLine(d - r, 0.006 - 0.0007 * fi, aa) * gaps * (0.9 - 0.09 * fi);
        }
        col = mix(col, top, 1 - smoothstep(radius * 0.1, radius * 0.14, d));
    }
    return col;
}

// MARK: horizont

/// Hegygerinc magassága; ütős zenénél hegyes, simánál lekerekített.
static float ridge(float x, float width, float seed, float punch) {
    float i = floor(x / width), f = fract(x / width);
    f = mix(f * f * (3 - 2 * f), f, punch);
    return mix(hash1(i + seed), hash1(i + 1 + seed), f);
}

/// Hófödte fenyves színes, lassan pislákoló égőkkel.
static float3 pines(float3 col, float2 q, float seed, float tall, constant Uniforms& u) {
    float aa = 2.0 / u.res.y, t = u.misc.x;
    float3 white = float3(0.62, 0.76, 0.96);
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer);
        float width = 0.13 + 0.05 * fl;
        for (int j = -1; j <= 1; j++) {
            float i = floor(q.x / width) + float(j);
            float n = hash1(i * 1.7 + seed + fl * 31);
            float cx = (i + 0.3 + 0.4 * hash1(i + seed + fl * 7)) * width;
            float s = smoothstep(0.22 + 0.12 * fl, 1.25, abs(cx));
            if (s < 0.02) continue;
            float h = (0.07 + s * (0.17 + 0.09 * fl) + 0.09 * n * s) * tall;
            float2 p = float2(q.x - cx, q.y);
            float f = p.y / h;
            if (f > 1.0) continue;
            // egymás fölötti, lefelé szélesedő ágemeletek
            float tier = floor(f * 5.0), within = fract(f * 5.0);
            float half_ = h * 0.42 * (1.0 - tier / 5.4) * (1.0 - 0.60 * within);
            float edge = half_ - abs(p.x);
            float inside = smoothstep(-aa, aa, edge);
            if (inside <= 0) continue;
            float shade = 0.40 + 0.30 * fl;
            float3 body = float3(0.03, 0.20, 0.17) * shade + u.silhouette.rgb * 0.45;
            // a hó az ágak külső felén ül meg
            float line = half_ * (0.40 + 0.20 * sin(p.x * 260.0 + n * 40.0)) * (0.35 + 0.65 * within) + 0.0025;
            body = mix(body, white * (0.45 + 0.20 * fl), 1 - smoothstep(line - aa, line + aa, edge));
            if (layer > 0) {
                float2 g = float2(p.x, p.y) / 0.021;
                g.y += g.x * 0.35;
                float2 cell = floor(g);
                float r = hash2(cell + float2(i * 3.0, fl));
                if (r > 0.70) {
                    float dotd = length(fract(g) - 0.5) * 0.021;
                    float3 lamp = r > 0.94 ? float3(1.0, 0.25, 0.30) : r > 0.86 ? float3(0.35, 0.85, 1.0) : float3(1.0, 0.80, 0.38);
                    float shine = 0.65 + 0.35 * sin(t * (0.7 + r) + r * 90.0);
                    body += lamp * (exp(-dotd * dotd / 0.0000075) + 0.25 * exp(-dotd / 0.004)) * shine;
                }
            }
            col = mix(col, body, inside);
        }
    }
    // hóbucka a fák tövében
    float bank = 0.012 + 0.030 * smoothstep(0.15, 1.2, abs(q.x)) * (0.6 + 0.4 * sin(q.x * 7.0 + seed));
    col = mix(col, white * 0.55, (1 - smoothstep(bank - aa, bank + aa, q.y)) * smoothstep(0.05, 0.3, abs(q.x)));
    return col;
}

/// Hulló hó három mélységben; a kamera előtt lebeg, ezért az egész háttérre kerül.
static float3 snowfall(float3 col, float2 q, constant Uniforms& u) {
    float t = u.misc.x;
    for (int layer = 0; layer < 3; layer++) {
        float fl = float(layer);
        float cell = 0.075 + 0.045 * fl;
        float2 p = q + float2(0.02 * sin(t * 0.5 + q.y * 5.0 + fl * 2.0) + t * 0.012, t * (0.05 + 0.035 * fl));
        float2 g = floor(p / cell);
        float r = hash2(g + fl * 17.0);
        if (r < 0.45) continue;
        float2 c = (g + 0.2 + 0.6 * float2(hash2(g + 3.7 + fl), hash2(g + 9.1 + fl))) * cell;
        float size = (0.0016 + 0.0013 * fl) * (0.6 + 0.8 * r);
        float d = length(p - c);
        col += float3(0.75, 0.86, 1.0) * (1 - smoothstep(size * 0.4, size * 1.5, d)) * (0.35 + 0.12 * fl);
    }
    return col;
}

static float3 horizon(float3 col, float2 q, constant Uniforms& u) {
    int kind = int(u.style.y);
    float aa = 2.0 / u.res.y;
    float seed = u.extra.x * 40.0, t = u.misc.x;
    float bass = u.sound.y, punch = u.sound.w;
    // a táj ütésre megemelkedik, és a hangosabb résznél magasabb
    float tall = (0.70 + 0.55 * bass) * (0.90 + 0.12 * u.extra.w + 0.13 * u.misc.y);
    float3 dark = u.silhouette.rgb, glow = u.glow.rgb, sunBottom = u.sunBottom.rgb;
    float side = smoothstep(0.35, 1.25, abs(q.x));

    if (kind == 0) {
        for (int layer = 0; layer < 2; layer++) {
            float width = layer == 0 ? 0.085 : 0.12;
            float x = q.x + float(layer) * 0.043 + u.extra.x;
            float i = floor(x / width);
            float s = smoothstep(0.45, 1.35, abs((i + 0.5) * width - float(layer) * 0.043 - u.extra.x));
            float h = s * tall * (layer == 0 ? 0.16 + 0.32 * hash1(i + seed) : 0.05 + 0.25 * hash1(i + seed + 57));
            float fx = fract(x / width);
            if (q.y < h && fx > 0.04 && h > 0.02) {
                float3 body = layer == 0 ? mix(dark, u.skyLow.rgb, 0.45) : dark;
                col = body;
                float2 w = float2(fx * 4.0, q.y * 38.0);
                float2 wi = floor(w), wf = fract(w);
                if (hash2(wi + float2(i * 7.0, float(layer))) > 0.80 && wf.x > 0.3 && wf.x < 0.75
                    && wf.y > 0.3 && wf.y < 0.7 && q.y < h - 0.025) {
                    col = mix(body, hash1(i) > 0.5 ? u.sunTop.rgb : glow, layer == 0 ? 0.3 : 0.6);
                }
                col += mix(sunBottom, u.grid.rgb, hash1(i + 3)) * (1 - smoothstep(0.0, 0.008, h - q.y))
                     * (layer == 0 ? 0.5 : 0.8);
            }
        }
    } else if (kind == 1) {
        for (int layer = 0; layer < 2; layer++) {
            float fl = float(layer);
            float width = layer == 0 ? 0.20 : 0.14;
            float h = (0.02 + side * (layer == 0 ? 0.40 : 0.22)) * tall
                    * (0.35 + 0.65 * ridge(q.x + fl * 0.07, width, seed + fl * 13, punch));
            if (q.y < h) {
                col = layer == 0 ? mix(dark, u.skyLow.rgb, 0.3) : dark;
                float3 tint = layer == 0 ? glow : u.grid.rgb;
                float lines = abs(fract((q.x + q.y * 0.35) / width * 2.0) - 0.5) * width * 0.5;
                float contour = abs(fract((h - q.y) * 16.0) - 0.5) / 16.0;
                col += tint * (neonLine(lines, 0.0018, aa) + neonLine(contour, 0.0018, aa)) * 0.22;
            }
            col += (layer == 0 ? glow : sunBottom) * neonLine(q.y - h, 0.0038, aa * 2) * (0.35 + 0.55 * side);
        }
    } else if (kind == 2) {
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float s = i % 2 == 0 ? -1.0 : 1.0;
            float rank = floor(fi / 2);
            float cx = s * (1.55 - 0.40 * rank + 0.1 * hash1(fi + seed));
            float h = (0.38 - 0.11 * rank + 0.08 * hash1(fi * 5 + seed)) * tall;
            float half_ = h * (1.1 + 0.3 * bass);
            float dx = q.x - cx;
            float edge = h * (1 - abs(dx) / half_) - q.y;
            if (edge > 0) col = dark * (dx < 0 ? 1.0 : 1.7);
            float3 tint = rank == 1 ? u.sunTop.rgb : glow;
            float d = min(segment(q, float2(cx - half_, 0), float2(cx, h)), segment(q, float2(cx + half_, 0), float2(cx, h)));
            d = min(d, segment(q, float2(cx, h), float2(cx + half_ * 0.25, 0)));
            col += tint * neonLine(d, 0.0032, aa) * 0.75;
            if (edge > 0) col += tint * neonLine(abs(fract(q.y * 22.0) - 0.5) / 22.0, 0.0012, aa) * 0.20;
        }
    } else if (kind == 3) {
        // dombok és pálmák
        float h = side * 0.07 * tall * (0.5 + ridge(q.x, 0.3, seed, 0.0));
        if (q.y < h) col = dark;
        col += glow * neonLine(q.y - h, 0.0025, aa) * 0.5 * side;
        for (int i = 0; i < 6; i++) {
            float fi = float(i);
            float s = i % 2 == 0 ? -1.0 : 1.0;
            float rank = floor(fi / 2);
            float x = s * (1.50 - 0.34 * rank + 0.14 * hash1(fi + seed));
            float height = (0.43 - 0.09 * rank + 0.08 * hash1(fi * 7 + seed)) * tall;
            if (abs(q.x - x) > 0.3) continue;
            float lean = -s * (0.03 + 0.05 * hash1(fi * 3 + seed));
            float2 base = float2(x, 0), mid = float2(x + lean * 0.3, height * 0.55), crown = float2(x + lean, height);
            float d = min(segment(q, base, mid) - 0.011, segment(q, mid, crown) - 0.008);
            float sway = 0.01 * sin(t * 0.9 + fi);
            float leaf = 1.0;
            for (int k = 0; k < 7; k++) {
                float a = -0.45 + float(k) * 0.66;
                float len = height * (0.34 + 0.06 * hash1(float(k) + fi));
                float2 m = crown + float2(cos(a), sin(a)) * len * 0.6 + float2(0, len * 0.18);
                float2 e = crown + float2(cos(a) * len + sway, sin(a) * len - len * 0.38);
                leaf = min(leaf, min(segment(q, crown, m) - 0.011, segment(q, m, e) - 0.005));
            }
            d = min(d, leaf);
            col = mix(col, dark, 1 - smoothstep(-aa, aa, d));
            col += sunBottom * neonLine(d, 0.0022, aa) * 0.5;
        }
    } else if (kind == 4) {
        // lebegő hasábok
        float h = side * 0.06 * (0.3 + ridge(q.x, 0.11, seed, 1.0));
        if (q.y < h) col = dark;
        col += u.grid.rgb * neonLine(q.y - h, 0.0022, aa) * 0.6 * side;
        for (int i = 0; i < 8; i++) {
            float fi = float(i);
            float s = i % 2 == 0 ? -1.0 : 1.0;
            float2 c = float2(s * (0.70 + 0.95 * hash1(fi + seed)), 0.10 + 0.40 * hash1(fi * 3 + seed));
            c.y += 0.018 * sin(t * 0.6 + fi * 2);
            float2 r = float2(0.030 + 0.045 * hash1(fi * 5 + seed), 0.075 + 0.075 * hash1(fi * 11 + seed)) * tall;
            float2 p = q - c;
            if (abs(p.x) > r.x * 3 || abs(p.y) > r.y * 2) continue;
            float inside = abs(p.x) / r.x + abs(p.y) / r.y;
            float3 tint = i % 3 == 0 ? u.sunTop.rgb : (i % 3 == 1 ? glow : sunBottom);
            if (inside < 1) col = mix(dark, tint, p.x < 0 ? 0.40 : 0.18);
            float d = min(segment(abs(p), float2(r.x, 0), float2(0, r.y)), segment(p, float2(0, -r.y), float2(0, r.y)));
            d = min(d, segment(abs(p), float2(0, 0), float2(r.x, 0)));
            col += tint * neonLine(d, 0.0025, aa) * 0.7;
        }
    } else if (kind == 6) {
        col = pines(col, q, seed, tall, u);
    } else {
        // kupolaváros
        for (int i = 0; i < 10; i++) {
            float fi = float(i);
            float s = i % 2 == 0 ? -1.0 : 1.0;
            float cx = s * (0.60 + 0.25 * floor(fi / 2) + 0.12 * hash1(fi + seed));
            float r = (0.07 + 0.13 * hash1(fi * 3 + seed)) * tall * (0.6 + 0.5 * smoothstep(0.5, 1.4, abs(cx)));
            float base = 0.02 + 0.07 * hash1(fi * 9 + seed);
            float2 p = q - float2(cx, base);
            float d = p.y > 0 ? length(p) - r : abs(p.x) - r;
            float3 tint = i % 3 == 0 ? glow : (i % 3 == 1 ? u.grid.rgb : sunBottom);
            if (d < 0) {
                col = mix(dark, u.skyLow.rgb, 0.25 * hash1(fi));
                col += tint * neonLine(abs(fract(p.y * 30.0) - 0.5) / 30.0, 0.0014, aa) * 0.22;
            }
            col += tint * neonLine(d, 0.0028, aa) * 0.6;
            float spire = segment(p, float2(0, r), float2(0, r + 0.07));
            col += tint * neonLine(spire, 0.002, aa) * 0.6;
        }
    }
    return col;
}

\(cityPlacesShader)
\(naturePlacesShader)

static float3 sky(float2 q, float2 frag, constant Uniforms& u) {
    int place = int(u.season.y + 0.5);
    if (place >= 6) return natureSky(place, q, frag, u);
    if (place >= 1) return citySky(place, q, frag, u);
    float brightness = u.sound.z;
    float3 col = mix(u.skyLow.rgb * (0.85 + 0.4 * brightness), u.skyTop.rgb, smoothstep(0.0, 0.6, q.y));
    col += u.glow.rgb * 0.24 * exp(-q.y * 9.0);

    // csillagok
    float cell = u.res.y / 38.0;
    float2 g = floor(frag / cell);
    float h = hash2(g + u.extra.x * 31);
    if (h > 0.93 - 0.20 * brightness) {
        float2 c = (g + 0.2 + 0.6 * float2(hash2(g + 3.1), hash2(g + 7.7))) * cell;
        float r = u.res.y * (0.0009 + 0.0018 * hash2(g + 1.3) * (0.5 + brightness));
        float twinkle = 0.78 + 0.22 * sin(u.misc.x * (0.6 + h) + h * 40);
        float2 p = frag - c;
        float star = 1 - smoothstep(r * 0.4, r * 1.6, length(p));
        if (hash2(g + 11.0) > 0.93) {
            // nagyobb, négyágú csillogás
            star += (exp(-abs(p.x) / (r * 0.5)) * exp(-abs(p.y) / (r * 3.0))
                     + exp(-abs(p.y) / (r * 0.5)) * exp(-abs(p.x) / (r * 3.0))) * brightness;
        }
        col += mix(float3(0.9, 0.88, 1.0), u.sunTop.rgb, 0.25) * star * twinkle * smoothstep(0.06, 0.3, q.y);
    }
    col = skyExtras(col, q, u);
    col = celestial(col, q, u);
    return horizon(col, q, u);
}

// MARK: - talaj

static float3 ground(float2 ndc, constant Uniforms& u) {
    float drop = u.cam.x - ndc.y;
    float z = u.cam.y * u.res.w / drop;
    float far = clamp((z - u.cam.z) / 25.0, 0.0, 2.0);
    float x = ndc.x * z / u.res.z - u.lane.w * far * far;
    // egy képpont mérete világegységben, élsimításhoz
    float px = 2.0 * z / (u.res.z * u.res.x);
    float pz = 2.0 * z / (drop * u.res.y);
    float pulse = u.misc.y, punch = u.sound.w;
    float fade = exp(-max(z - 8.0, 0.0) / 42.0);
    float flow = fract((z + u.cam.w) / 3.0);
    float dz = min(flow, 1 - flow) * 3.0;
    float detail = clamp(1.6 - pz * 2.2, 0.0, 1.0);
    float3 base = u.silhouette.rgb * 0.7;
    float3 grid = u.grid.rgb;
    int road = int(u.style.z);

    float3 col = base;
    // oldalsó terep
    if (u.season.x > 0.5) {
        // hómező lágy buckákkal és szikrázó kristályokkal
        float s = z + u.cam.w;
        float drift = 0.5 + 0.5 * sin(x * 0.9 + 1.4 * sin(s * 0.2618));
        drift = mix(0.6, drift, fade * detail);
        col = mix(u.skyLow.rgb, float3(0.50, 0.63, 0.86), 0.62 + 0.18 * drift) * (0.72 + 0.14 * drift);
        float2 g = float2(x, s) * 5.0;
        float glint = hash2(floor(float2(g.x, fmod(floor(g.y), 120.0))));
        float2 gf = fract(g) - 0.5;
        col += (glint > 0.94 ? 1.0 : 0.0) * exp(-dot(gf, gf) * 40.0) * float3(0.8, 0.9, 1.0) * 0.5 * detail;
        grid = mix(grid, u.skyLow.rgb, 0.5);
    }
    int place = int(u.season.y + 0.5);
    float gridStrength = 1.0;
    if (place > 0) {
        // a helyszín saját talaja; a .w a neonrács ereje rajta
        float4 terrain = place >= 6 ? natureGround(place, x, z + u.cam.w, px, pz, detail, u)
                                    : cityGround(place, x, z + u.cam.w, px, pz, detail, u);
        col = mix(base, terrain.rgb, fade);
        gridStrength = terrain.w;
    }
    float gx = abs(fract(x / 2.6 + 0.5) - 0.5) * 2.6;
    float across = dz;
    if (punch < 0.45) {
        // sima zene: hullámzó keresztvonalak
        float wave = fract((z + u.cam.w + 0.45 * sin(x * 0.9)) / 3.0);
        across = min(wave, 1 - wave) * 3.0;
    }
    // minden negyedik ütem vonala végigfut az úton és a terepen
    float barFlow = fract((z + u.cam.w) / 24.0);
    float bar = min(barFlow, 1 - barFlow) * 24.0;
    // az ütések vonala: pontosan ütésre éri el a célvonalat
    float beatFlow = fract((z + u.cam.w) / 6.0);
    float beat = min(beatFlow, 1 - beatFlow) * 6.0;
    col += mix(grid, u.glow.rgb, 0.5) * neonLine(beat, 0.07, pz) * (0.34 + 0.30 * pulse) * detail * fade;
    col += u.glow.rgb * neonLine(bar, 0.12, pz) * (0.45 + 0.35 * pulse) * detail * fade;
    col += gridStrength * grid * (neonLine(gx, 0.018, px) * 0.36 + neonLine(across, 0.022, pz) * (0.28 + 0.12 * pulse) * detail) * fade;

    int count = int(u.misc.z + 0.5);
    float half_ = u.lane.z;
    for (int i = 0; i < count; i++) {
        float centre = i == 0 ? u.lane.x : u.lane.y;
        float3 tint = i == 0 ? u.color0.rgb : u.color1.rgb;
        float lx = x - centre;
        float inside = 1 - smoothstep(half_ - px, half_ + px, abs(lx));
        if (inside > 0) {
            float3 surface = base * 0.9 + tint * (0.085 + 0.02 * pulse);
            float s = z + u.cam.w;
            float mark = 0;
            if (road == 0) {
                mark = neonLine(dz, 0.030, pz) * (0.34 + 0.16 * pulse) + neonLine(lx, 0.012, px) * step(flow, 0.5) * 0.14;
            } else if (road == 1) {
                float cx = floor((lx + half_) / (half_ * 0.5));
                float cz = floor(s / 1.5);
                mark = fmod(cx + cz, 2.0) < 0.5 ? 0.10 + 0.05 * pulse : 0.0;
                mark += neonLine(dz, 0.014, pz) * 0.18;
            } else if (road == 2) {
                float v = fract((s - abs(lx) * 0.85) / 3.0);
                mark = neonLine(min(v, 1 - v) * 3.0, 0.085, pz) * (0.24 + 0.14 * pulse);
            } else if (road == 3) {
                float v = fract((s + 0.35 * sin(lx * 3.2)) / 3.0);
                mark = neonLine(min(v, 1 - v) * 3.0, 0.040, pz) * (0.32 + 0.14 * pulse);
                float v2 = fract((s + 0.35 * sin(lx * 3.2 + 3.14)) / 3.0 + 0.5);
                mark += neonLine(min(v2, 1 - v2) * 3.0, 0.016, pz) * 0.18;
            } else {
                float2 cell = float2(lx / (half_ * 0.5), s / 3.0);
                float2 f = abs(fract(cell) - 0.5);
                float dd = (f.x * half_ * 0.5 + f.y * 3.0) - 0.42;
                mark = neonLine(dd, 0.028, pz) * (0.24 + 0.14 * pulse);
            }
            if (u.season.x > 0.5) {
                // tükörsima jég: az ég és a fenyves halványan visszalátszik benne
                float2 frag = float2((ndc.x * 0.5 + 0.5) * u.res.x, (0.5 - (u.cam.x + drop) * 0.5) * u.res.y);
                surface = surface * 0.7 + sky(float2(ndc.x * u.res.x / u.res.y, drop), frag, u) * 0.30;
            }
            surface += tint * mark * detail;
            surface += tint * neonLine(beat, 0.07, pz) * (0.50 + 0.35 * pulse) * detail;
            surface += mix(tint, float3(1), 0.35) * neonLine(bar, 0.12, pz) * (0.45 + 0.35 * pulse) * detail;
            col = mix(col, mix(u.silhouette.rgb * 0.8, surface, fade), inside);
        }
        float edge = abs(abs(lx) - half_);
        col += tint * neonLine(edge, 0.050, px) * (0.80 + 0.20 * pulse) * fade;

        // célvonal
        if (abs(lx) < half_) {
            float d = z - u.cam.z;
            float band = neonLine(d, 0.075 + 0.012 * pulse, pz);
            col = mix(col, float3(1.0, 0.95, 0.86), clamp(band, 0.0, 1.0) * (0.74 + 0.14 * pulse));
            col += tint * exp(-abs(d) * 2.6) * (0.20 + 0.12 * pulse);
        }
    }
    // horizont fénye
    float3 haze = mix(u.glow.rgb * 0.55, float3(0.36, 0.46, 0.66), u.season.x * 0.85);
    col = mix(col, haze, exp(-drop * 22.0));
    return col;
}

static float tunnelRadius(float2 a, float2 p, float mood) {
    float circle = length(p);
    float octagon = max(max(a.x, a.y), (a.x + a.y) * 0.7071);
    return mood < -0.5 ? circle : mix(octagon, circle, 0.35);
}

/// Átvezető: a távolpontból kinyíló fényalagút. Végig egyenletesen suhan, semmi sem villan benne.
static float3 tunnel(float2 q, constant Uniforms& u) {
    float mood = u.season.z, t = u.misc.x;
    float2 p = q - float2(u.lane.w * 0.05, 0.05);
    // nyugodt résznél kör, egyébként lekerekített nyolcszög
    float2 a = abs(p);
    float r = tunnelRadius(a, p, mood);
    float depth = 1.5 / max(r, 0.03);
    float speed = mood > 0.5 ? 2.2 : mood < -0.5 ? 0.8 : 1.5;
    float s = depth + t * speed;
    // fénykarikák
    float ring = abs(fract(s) - 0.5) * 2.0;
    float width = clamp(fwidth(depth) * 2.0, 0.0, 1.0);
    float glow = (exp(-(1.0 - ring) * 14.0) + 0.45 * exp(-(1.0 - ring) * 3.5)) * (1.0 - width) + 0.16;
    float which = floor(s + 0.5);
    float3 tint = mix(u.glow.rgb, u.sunBottom.rgb, 0.5 + 0.5 * sin(which * 2.1));
    tint = mix(tint, which - 3.0 * floor(which / 3.0) < 0.5 ? u.color0.rgb : u.color1.rgb, 0.45);
    float3 col = tint * glow;
    // hosszanti fénycsíkok, csúcspontnál sűrűbben
    float lanes = mood > 0.5 ? 40.0 : mood < -0.5 ? 14.0 : 26.0;
    float angle = atan2(p.y, p.x) / 6.2831853 + 0.5;
    float cell = floor(angle * lanes);
    float across = abs(fract(angle * lanes) - 0.5);
    float h = hash1(cell + 3.0);
    float along = fract(depth * 0.13 + t * speed * (0.25 + 0.2 * h) + h * 7.0);
    float streak = exp(-across * 11.0) * smoothstep(0.55, 1.0, along) * (1.0 - smoothstep(0.97, 1.0, along));
    col += mix(u.sunTop.rgb, float3(1.0), 0.3) * streak * (mood > 0.5 ? 0.9 : 0.55);
    // a távolpont fénye, onnan jön az új világ
    col = col * smoothstep(0.02, 0.35, r) + mix(u.glow.rgb, float3(1.0), 0.35) * exp(-r * 9.0) * 0.75;
    return col * (mood < -0.5 ? 0.72 : 1.05);
}

fragment float4 backFragment(BackOut in [[stage_in]], constant Uniforms& u [[buffer(0)]]) {
    float2 frag = in.position.xy;
    float2 ndc = float2(frag.x / u.res.x * 2 - 1, 1 - frag.y / u.res.y * 2);
    float2 q = float2(ndc.x * u.res.x / u.res.y, ndc.y - u.cam.x);
    float3 col = q.y > 0 ? sky(q, frag, u) : ground(ndc, u);
    if (u.season.x > 0.5) col = snowfall(col, q, u);
    if (abs(q.y) < 0.004) col += u.glow.rgb * 0.55 * (1 - abs(q.y) / 0.004);
    float veil = smoothstep(0.0, 1.0, u.extra.z);
    if (veil > 0.0) {
        // az út az átvezető alatt is látszik, hogy a mozdulatokat végig követni lehessen
        float keep = q.y > 0 ? 0.0 : 0.30;
        col = mix(col, col * keep + tunnel(q, u) * (q.y > 0 ? 1.0 : 0.55), veil);
    }
    return float4(col, 1);
}

// MARK: - izzó szakaszok

struct Capsule {
    float4 a;       // xyz, sugár
    float4 b;       // xyz, udvar erőssége
    float4 color;   // rgb, átlátszóság
};

struct CapsuleOut {
    float4 position [[position]];
    float2 pa [[flat]];
    float2 pb [[flat]];
    float2 radii [[flat]];
    float glow [[flat]];
    float4 color [[flat]];
};

static float3 project(float3 p, constant Uniforms& u) {
    float z = max(p.z, 0.6);
    float far = clamp((z - u.cam.z) / 25.0, 0.0, 2.0);
    float2 ndc = float2(u.res.z * (p.x + u.lane.w * far * far) / z, u.cam.x + u.res.w * (p.y - u.cam.y) / z);
    return float3((ndc.x * 0.5 + 0.5) * u.res.x, (0.5 - ndc.y * 0.5) * u.res.y, z);
}

vertex CapsuleOut capsuleVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                                constant Uniforms& u [[buffer(0)]],
                                const device Capsule* capsules [[buffer(1)]]) {
    Capsule c = capsules[iid];
    float3 a = project(c.a.xyz, u), b = project(c.b.xyz, u);
    float scale = u.res.w * u.res.y * 0.5;
    float ra = max(c.a.w * scale / a.z, 0.7), rb = max(c.a.w * scale / b.z, 0.7);
    float2 axis = b.xy - a.xy;
    float len = length(axis);
    float2 dir = len > 0.001 ? axis / len : float2(1, 0);
    float2 normal = float2(-dir.y, dir.x);
    float reach = max(ra, rb) * (c.b.w > 0 ? 3.2 : 1.0) + 2.0;
    float2 corner = float2(vid & 1, vid >> 1);
    float2 p = (corner.x < 0.5 ? a.xy - dir * reach : b.xy + dir * reach) + normal * (corner.y * 2 - 1) * reach;
    CapsuleOut o;
    o.position = float4(p.x / u.res.x * 2 - 1, 1 - p.y / u.res.y * 2, 0, 1);
    o.pa = a.xy;
    o.pb = b.xy;
    o.radii = float2(ra, rb);
    o.glow = c.b.w;
    o.color = c.color;
    return o;
}

fragment float4 capsuleFragment(CapsuleOut in [[stage_in]]) {
    float2 p = in.position.xy - in.pa, axis = in.pb - in.pa;
    float h = clamp(dot(p, axis) / max(dot(axis, axis), 0.0001), 0.0, 1.0);
    float r = mix(in.radii.x, in.radii.y, h);
    float d = length(p - axis * h);
    float core = 1 - smoothstep(r - 0.9, r + 0.9, d);
    float outside = max(d - r, 0.0) / r;
    float halo = in.glow * exp(-outside * 1.9) * max(1 - outside / 2.2, 0.0) * (1 - core);
    float bright = in.glow > 0 ? 0.38 * (1 - smoothstep(0.0, 0.85, d / r)) : 0.0;
    float3 rgb = mix(in.color.rgb, float3(1.0), bright);
    float a = in.color.a;
    // előszorzott alfa: a mag takar, az udvar hozzáadódik
    return float4(rgb * core * a + in.color.rgb * halo * a, core * a);
}

// MARK: - csíkos akadályok

struct Wall {
    float4 place;   // x, z, hossz, átlátszóság
    float4 tint;    // szín, erő
    float4 box;     // bal alsó és jobb felső sarok
    float4 state;   // szürkeség, szétesés, felvillanás
    float4 look;    // csíkozás fajtája
};

struct WallOut { float4 position [[position]]; };

vertex WallOut wallVertex(uint vid [[vertex_id]], constant Uniforms& u [[buffer(0)]], constant Wall& w [[buffer(1)]]) {
    float2 low = float2(1e6), high = float2(-1e6);
    for (uint i = 0; i < 8; i++) {
        float3 corner = float3(w.place.x + (i & 1 ? w.box.z : w.box.x), i & 2 ? w.box.w : w.box.y,
                               w.place.y + (i & 4 ? w.place.z : 0.0));
        float2 s = project(corner, u).xy;
        low = min(low, s);
        high = max(high, s);
    }
    float margin = 0.3 * u.res.w * u.res.y * 0.5 / max(w.place.y, 0.6);
    low -= margin; high += margin;
    float2 p = float2(vid & 1 ? high.x : low.x, vid >> 1 ? high.y : low.y);
    WallOut o;
    o.position = float4(p.x / u.res.x * 2 - 1, 1 - p.y / u.res.y * 2, 0, 1);
    return o;
}

/// A képpont helye a z mélységben, az akadály saját koordinátáiban.
static float2 wallPoint(float2 ndc, float z, constant Uniforms& u, constant Wall& w) {
    float far = clamp((z - u.cam.z) / 25.0, 0.0, 2.0);
    return float2(ndc.x * z / u.res.z - u.lane.w * far * far - w.place.x, u.cam.y + (ndc.y - u.cam.x) * z / u.res.w);
}

/// Előjeles távolság a téglától: negatív, ha a pont benne van.
static float wallDistance(float2 p, constant Wall& w) {
    float2 q = abs(p - (w.box.xy + w.box.zw) * 0.5) - (w.box.zw - w.box.xy) * 0.5;
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0);
}

/// 0…1 csíkminta; `w` a képpont mérete méterben.
static float wallStripe(float2 p, int kind, float px) {
    float s;
    if (kind == 1) s = p.y * 1.7 + 0.32 * sin(p.x * 3.4);
    else if (kind == 2) s = p.y * 1.5 - abs(p.x) * 1.3;
    else if (kind == 3) {
        float2 f = p * 1.75;
        float2 c = smoothstep(-px * 1.75, px * 1.75, abs(fract(f) - 0.5) - 0.25);
        return c.x + c.y - 2 * c.x * c.y;
    }
    else if (kind == 4) s = atan2(p.y - 1.3, p.x) * 18.0 / 6.2831853;
    else s = (p.x + p.y) * 1.25;
    float soft = kind == 4 ? px * 2.9 / max(length(p - float2(0, 1.3)), 0.05) : px * 1.8;
    return smoothstep(-soft, soft, abs(fract(s) - 0.5) - 0.25);
}

fragment float4 wallFragment(WallOut in [[stage_in]], constant Uniforms& u [[buffer(0)]], constant Wall& w [[buffer(1)]]) {
    float2 ndc = float2(in.position.x / u.res.x * 2 - 1, 1 - in.position.y / u.res.y * 2);
    float z0 = w.place.y, z = z0, back = z0 + w.place.z;
    float px = 2 * z0 / (u.res.w * u.res.y);
    float2 p = wallPoint(ndc, z, u, w), front = p;
    float d = wallDistance(p, w), edge = d;
    bool face = d < 0, solid = face;
    if (!solid) {
        // az oldallapokat a látósugár mentén keressük
        float slope = max(length(float2(ndc.x / u.res.z, (ndc.y - u.cam.x) / u.res.w)), 0.02);
        for (int i = 0; i < 14; i++) {
            z += max(d, 0.012) / slope;
            if (z > back) break;
            p = wallPoint(ndc, z, u, w);
            d = wallDistance(p, w);
            if (d < 0.006) { solid = true; break; }
        }
    }
    float3 tint = w.tint.rgb;
    float strength = w.tint.w, grey = w.state.x, flash = w.state.z;
    float3 rim = mix(tint, float3(1.0), 0.45);
    float3 flat_ = float3(0.45, 0.43, 0.52);
    tint = mix(tint, flat_, grey);
    rim = mix(rim, flat_ * 1.3, grey);

    float alpha = w.place.w, cover = 0;
    float3 col = float3(0);
    if (solid) {
        float stripe = wallStripe(p, int(w.look.x), px);
        col = mix(tint * 0.20 + float3(0.020, 0.008, 0.05), tint * 0.92, stripe);
        col *= 0.42 + 0.58 * strength;
        if (!face) col *= 0.45 * exp(-(z - z0) * 0.45);
        cover = 1;
    }
    // izzó perem a tömb szélén
    float a = abs(edge);
    float core = 1 - smoothstep(0.028, 0.028 + px * 1.5, a);
    float halo = exp(-a * 11.0) * (0.35 + 0.35 * strength + 0.45 * u.misc.y + 1.1 * flash) * (1 - grey);
    float3 rimColor = rim * (0.45 + 0.55 * strength);
    col = mix(col, rimColor, core);
    cover = max(cover, core);
    float3 light = rimColor * halo * (1 - core) * 0.75;
    col += tint * flash * 0.25 * float(solid);

    if (w.state.y > 0) {
        float n = hash2(floor(front * 8.0) + 3.0);
        float keep = 1 - smoothstep(n * 0.8, n * 0.8 + 0.2, w.state.y);
        alpha *= keep * (1 - 0.6 * w.state.y);
    }
    return float4((col * cover + light) * alpha, cover * alpha);
}

// MARK: - hosszú akadályok

struct HoldQuad {
    float4 corner[4];   // xyz, hely a test hossza mentén
    float4 color;       // rgb, átlátszóság
    float4 info;        // a csíkokra merőleges méret, fényesség, fajta (1: padló, 2: tömör tömb), takarás
};

struct HoldOut {
    float4 position [[position]];
    float2 uv;
    float depth;
    float4 color [[flat]];
    float4 info [[flat]];
};

vertex HoldOut holdVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                          constant Uniforms& u [[buffer(0)]], const device HoldQuad* quads [[buffer(1)]]) {
    HoldQuad q = quads[iid];
    float3 s = project(q.corner[vid].xyz, u);
    float2 ndc = float2(s.x / u.res.x * 2 - 1, 1 - s.y / u.res.y * 2);
    HoldOut o;
    // w = mélység, így a csíkok perspektívában futnak
    o.position = float4(ndc * s.z, 0, s.z);
    o.uv = float2(q.corner[vid].w, vid >> 1 ? q.info.x : 0.0);
    o.depth = s.z;
    o.color = q.color;
    o.info = q.info;
    return o;
}

fragment float4 holdFragment(HoldOut in [[stage_in]]) {
    // hosszirányú csíkok
    float v = in.uv.y / 0.42 + 0.25, soft = max(fwidth(v), 0.001);
    float stripe = smoothstep(-soft, soft, abs(fract(v) - 0.5) - 0.24);
    // a testtel együtt haladó keresztjelek mutatják a mozgást
    float w = in.uv.x / 2.4, blur = max(fwidth(w), 0.001);
    float seam = 1 - smoothstep(0.05, 0.05 + blur, abs(fract(w) - 0.5));
    float3 tint = in.color.rgb;
    bool block = in.info.z > 1.5, flat_ = in.info.z > 0.5 && !block;
    float3 col = mix(tint * (block ? 0.70 : 0.24) + float3(0.02, 0.008, 0.05), tint * 0.92, stripe);
    // közel halványabbak, hogy ne látsszanak vágási élnek
    col = mix(col, float3(1.0), seam * (block ? 0.25 : mix(0.18, 0.55, smoothstep(9.0, 20.0, in.depth)))) * in.info.y;
    // közel a kamerához áttetsző, hogy a mögötte jövő feladat látsszon
    float near = flat_ ? 0.92 : mix(0.76, 0.93, smoothstep(8.0, 18.0, in.depth));
    // a látótávolság végén simán tűnik el, ott sincs vágási él
    float far = 1 - smoothstep(50.0, 59.0, in.depth);
    float a = in.color.a * in.info.w * near * far * (0.9 + 0.1 * max(stripe, seam));
    return float4(col * a, a);
}

// MARK: - szembe jövő alakzatok

struct Sprite {
    float4 place;   // xyz, fél oldal méterben
    float4 color;   // rgb, átlátszóság
    float4 shape;   // cella, mód, forgatás, szélesség
    float4 effect;  // szürkeség, felvillanás, szétesés, fényerő
};

struct SpriteOut {
    float4 position [[position]];
    float2 local;           // -1…1, y felfelé
    float4 color [[flat]];
    float2 cell [[flat]];   // sorszám, mód
    float4 effect [[flat]];
};

vertex SpriteOut spriteVertex(uint vid [[vertex_id]], uint iid [[instance_id]],
                              constant Uniforms& u [[buffer(0)]], constant Sprite* sprites [[buffer(1)]]) {
    Sprite s = sprites[iid];
    float3 centre = project(s.place.xyz, u);
    float half_ = s.place.w * u.res.w * u.res.y * 0.5 / centre.z;
    float2 local = float2(vid & 1, vid >> 1) * 2 - 1;
    float2 offset = float2(local.x * s.shape.w, local.y) * half_;
    float c = cos(s.shape.z), k = sin(s.shape.z);
    offset = float2(c * offset.x - k * offset.y, k * offset.x + c * offset.y);
    float2 p = centre.xy + float2(offset.x, -offset.y);
    SpriteOut o;
    o.position = float4(p.x / u.res.x * 2 - 1, 1 - p.y / u.res.y * 2, 0, 1);
    o.local = local;
    o.color = s.color;
    o.cell = s.shape.xy;
    o.effect = s.effect;
    return o;
}

fragment float4 spriteFragment(SpriteOut in [[stage_in]], constant Uniforms& u [[buffer(0)]],
                               texture2d<float> atlas [[texture(0)]]) {
    constexpr sampler smp(filter::linear, mip_filter::linear, address::clamp_to_edge);
    float alpha = in.color.a, grey = in.effect.x, flash = in.effect.y, gone = in.effect.z, shade = in.effect.w;
    int mode = int(in.cell.y);
    if (mode == 2) {
        // vicces alakzat aranyló, lassan forgó szivárványudvara; csak fényt ad hozzá
        float r = length(in.local), angle = atan2(in.local.y, in.local.x);
        float3 rainbow = 0.55 + 0.45 * cos(angle * 2.0 + u.misc.x * 0.9 + float3(0.0, 2.1, 4.2));
        float3 col = mix(float3(1.0, 0.80, 0.30), rainbow, 0.55);
        float rays = 0.55 + 0.45 * smoothstep(-0.3, 0.9, sin(angle * 12.0 + u.misc.x * 0.8));
        float glow = exp(-pow((r - 0.62) * 9.0, 2.0)) * 0.45 + exp(-pow((r - 0.76) * 7.0, 2.0)) * rays * 0.35;
        glow *= (1 - smoothstep(0.85, 1.0, r)) * (1 - grey) * (1 - gone);
        return float4(col * glow * alpha * shade, 0);
    }
    float cell = in.cell.x;
    float2 grid = float2(\(SpriteAtlas.columns), \(SpriteAtlas.rows));
    float2 origin = float2(fmod(cell, grid.x), floor(cell / grid.x));
    float2 uv = float2(in.local.x * 0.5 + 0.5, 0.5 - in.local.y * 0.5);
    // a felirat több cellán át tart
    if (mode == 3) uv.x *= \(SpriteAtlas.labelSpan);
    float4 t = atlas.sample(smp, (origin + uv) / grid);

    float3 col, light = float3(0);
    float cover = t.a;
    if (mode == 0) {
        float3 tint = mix(in.color.rgb, float3(0.45, 0.43, 0.52), grey);
        float3 rim = mix(tint, float3(1.0), 0.68);
        col = mix(tint * (0.16 + 0.90 * t.r), rim, t.g);
        col = mix(col, float3(1.0), flash * 0.65) * shade;
        light = tint * t.b * (1 - t.g) * (0.55 + 0.35 * u.misc.y + flash) * (1 - grey) * shade;
    } else {
        col = t.a > 0.001 ? t.rgb / t.a : float3(0);
        col = mix(col, float3(dot(col, float3(0.30, 0.55, 0.15))) * 0.75, grey);
        col = mix(col, float3(1.0), flash * 0.45) * shade;
    }
    if (gone > 0) {
        // szemcsékre foszlik
        float n = hash2(floor((in.local + 2.0) * 9.0) + cell);
        float keep = 1 - smoothstep(n * 0.8, n * 0.8 + 0.2, gone);
        alpha *= keep * (1 - 0.6 * gone);
    }
    return float4((col * cover + light * (1 - cover * 0.6)) * alpha, cover * alpha);
}

"""
