/// Futás közben fordul, ahogy a táncpálya árnyalói is.
let oceanShaderSource = #"""
#include <metal_stdlib>
using namespace metal;

struct Vertex { float4 position, normal, aux; };
struct Instance {
    float4x4 model;
    float4 color, color2;
    // fázis, kilengés, mozgásfajta, anyag
    float4 anim;
    float4 extra; // egyedi szám 0…1, a vízbe veszés mértéke, többi tartalék
};
struct Frame {
    float4x4 viewProj;
    float4 eye;     // w: idő
    float4 right;   // w: vízszintes látószög tangense
    float4 up;      // w: függőleges
    float4 forward; // w: tompítás
    float4 size;
};
struct Varying {
    float4 position [[position]];
    float3 world, normal, local;
    float4 aux;
    float4 color [[flat]];
    float4 color2 [[flat]];
    float3 kind [[flat]];   // anyag, egyedi szám, vízbe veszés
};

constant float surfaceY = 15.0;
constant float3 sunDir = float3(0.22, 0.94, -0.26);
constexpr sampler tiled(address::repeat, filter::linear, mip_filter::linear, max_anisotropy(4));
constexpr sampler clamped(address::clamp_to_edge, filter::linear);

static float hash1(float n) { return fract(sin(n) * 43758.5453); }
static float2 hash2(float2 p) { return fract(sin(float2(dot(p, float2(127.1, 311.7)), dot(p, float2(269.5, 183.3)))) * 43758.5453); }

// MARK: Előre elkészített textúrák

struct Full { float4 position [[position]]; float2 uv; };
vertex Full fullVertex(uint id [[vertex_id]]) {
    float2 p = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
    return { float4(p, 1, 1), float2(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5) };
}

static float wrappedNoise(float2 p, float period) {
    float2 i = floor(p), f = fract(p);
    f = f * f * f * (f * (f * 6 - 15) + 10);
    float2 a = fmod(i, period), b = fmod(i + 1, period);
    return mix(mix(hash2(a).x, hash2(float2(b.x, a.y)).x, f.x), mix(hash2(float2(a.x, b.y)).x, hash2(b).x, f.x), f.y);
}
static float2 cells(float2 p, float period, float t) {
    float2 i = floor(p), f = fract(p);
    float first = 8, second = 8;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        float2 g = float2(x, y), h = hash2(fmod(i + g + period, period));
        float2 d = g + 0.5 + 0.42 * sin(t + 6.2831 * h) - f;
        float l = dot(d, d);
        if (l < first) { second = first; first = l; } else second = min(second, l);
    }
    return sqrt(float2(first, second));
}
// r: lágy, több rétegű zaj; g: másik; b: finom szemcse; a: sejtek
fragment float4 noiseFragment(Full in [[stage_in]]) {
    float2 u = in.uv;
    float a = 0, b = 0, w = 0.5;
    for (int i = 0; i < 6; i++) {
        float p = 6 * exp2(float(i));
        a += w * wrappedNoise(u * p, p);
        b += w * wrappedNoise(u * p + 0.37 * p, p);
        w *= 0.5;
    }
    float2 c = cells(u * 24, 24, 1.7);
    return float4(a, b, wrappedNoise(u * 256, 256), saturate(c.y - c.x));
}
// A felszín hullámai által összegyűjtött fény hálója; csempézhető.
fragment float4 causticFragment(Full in [[stage_in]], constant float &t [[buffer(0)]]) {
    float2 u = in.uv;
    float2 bend = 0.018 * float2(sin(6.2831 * (u.y * 2 + u.x) + t * 0.7), cos(6.2831 * (u.x * 2 - u.y) + t * 0.6));
    float2 one = cells((u + bend) * 7, 7, t * 0.9), two = cells((u - bend) * 11 , 11, t * 1.1 + 3);
    float a = 1 - smoothstep(0.0, 0.34, one.y - one.x), b = 1 - smoothstep(0.0, 0.4, two.y - two.x);
    float net = a * a * a + 0.55 * b * b * b + 0.9 * a * b;
    return float4(net * 0.8, 0, 0, 1);
}

// MARK: Víz

static float3 waterColor(float3 d) {
    float3 c = mix(float3(0.001, 0.016, 0.050), float3(0.003, 0.072, 0.175), smoothstep(-0.45, 0.03, d.y));
    c = mix(c, float3(0.016, 0.245, 0.430), smoothstep(-0.02, 0.50, d.y));
    float sun = saturate(dot(d, normalize(sunDir + float3(0, -0.45, -0.75))));
    return c + float3(0.08, 0.34, 0.36) * pow(sun, 9);
}
// A víz a vöröset nyeli el leghamarabb, a távolság a víz színébe olvad.
static float3 throughWater(float3 color, float3 world, float3 eye) {
    float3 v = world - eye;
    float d = length(v);
    return color * exp(-d * float3(0.074, 0.031, 0.026)) + waterColor(v / d) * (1 - exp(-d * 0.040));
}

fragment float4 waterFragment(Full in [[stage_in]], constant Frame &f [[buffer(0)]], texture2d<float> noise [[texture(0)]]) {
    float2 p = float2(in.uv.x * 2 - 1, 1 - in.uv.y * 2);
    float3 d = normalize(f.forward.xyz + f.right.xyz * p.x * f.right.w + f.up.xyz * p.y * f.up.w);
    float3 c = waterColor(d);
    if (d.y > 0.02) {
        // A felszín alulról: hullámzó, ezüstös tükör.
        float dist = (surfaceY - f.eye.y) / d.y, t = f.eye.w;
        float2 q = f.eye.xz + d.xz * dist;
        float2 bend = (float2(noise.sample(tiled, q * 0.012 + t * 0.003).r, noise.sample(tiled, q * 0.012 - t * 0.003).g) - 0.5) * 3.2;
        float one = noise.sample(tiled, (q + bend) * float2(0.030, 0.052) + float2(t * 0.007, t * 0.010)).r;
        float two = noise.sample(tiled, (q - bend) * float2(0.047, 0.080) - float2(t * 0.009, -t * 0.007)).g;
        float swell = smoothstep(0.40, 0.68, one * 0.55 + two * 0.45);
        float glint = smoothstep(0.045, 0.0, abs(one - two)) * smoothstep(0.42, 0.62, one);
        // A nap foltja alatt a legfényesebb, a távolban a víz elnyeli.
        float under = exp(-pow((d.x + 0.05) / 0.42, 2.0));
        c += (float3(0.05, 0.26, 0.33) * swell + float3(0.42, 0.92, 0.95) * glint * (0.35 + 0.9 * under)) * exp(-dist * 0.036) * smoothstep(0.03, 0.34, d.y);
    }
    return float4(c, 1);
}

// MARK: Élőlények és tengerfenék

static float2 rotate(float2 v, float a) { float s = sin(a), c = cos(a); return float2(v.x * c - v.y * s, v.x * s + v.y * c); }

vertex Varying bodyVertex(uint id [[vertex_id]], uint which [[instance_id]], const device Vertex *vertices [[buffer(0)]],
                          const device Instance *instances [[buffer(1)]], constant Frame &f [[buffer(2)]]) {
    Vertex v = vertices[id];
    Instance i = instances[which];
    float3 p = v.position.xyz, n = v.normal.xyz, local = p;
    float phase = i.anim.x, amount = i.anim.y;
    int kind = int(i.anim.z + 0.5);
    float3 sway = 0;
    float u = 0.5 - p.x;
    if (kind == 0) {
        float t = f.eye.w, h = max(0.0, p.y);
        float3 base = i.model[3].xyz;
        float wave = sin(t * 0.55 + base.x * 0.5 + base.z * 0.3 + h * 2.2) + 0.45 * sin(t * 1.15 + base.x + h * 5 + v.aux.x * 2);
        sway = float3(wave, 0, 0.6 * cos(t * 0.48 + base.z * 0.6 + h * 2)) * amount * h * h;
    } else if (kind == 1) {
        // Hal: a hullám a farok felé erősödik.
        float a = amount * (0.12 + 1.1 * u * u), k = 5.2;
        float slope = -a * k * cos(phase - u * k);
        p.z += a * sin(phase - u * k);
        n = normalize(float3(n.x + slope * n.z, n.y, n.z - slope * n.x));
        if (v.aux.w != 0) p.z += v.aux.w * 0.05 * sin(phase * 0.6 + 1);
    } else if (kind == 2) {
        // Delfin és bálna: függőleges hullám, a farokúszó utánacsap.
        float a = amount * (0.10 + 1.5 * u * u * u - 0.12 * u), k = 3.6;
        float slope = -a * k * cos(phase - u * k);
        p.y += a * sin(phase - u * k);
        n = normalize(float3(n.x + slope * n.y, n.y - slope * n.x, n.z));
        if (v.aux.w != 0) p.y += abs(v.aux.w) * 0.02 * sin(phase * 0.5);
    } else if (kind == 4) {
        float s = v.aux.w, flap = sin(phase - abs(s) * 0.7);
        p.y += abs(s) * amount * flap;
        p.x += abs(s) * amount * 0.35 * cos(phase);
    } else if (kind == 5) {
        float s = p.z / 0.78, a = abs(s), lift = pow(a, 1.55) * amount;
        p.y += lift * sin(phase - a * 1.25);
        p.z *= 1 - 0.10 * a * abs(sin(phase - a));
        n = normalize(float3(n.x, n.y, n.z - sign(s) * 1.9 * amount * sqrt(a) * sin(phase - a * 1.25) * n.y));
    } else if (kind == 6) {
        // Medúza: a harang összehúzódik, a karok késve követik.
        float rim = v.aux.w, beat = sin(phase - min(rim, 1.0) * 0.9);
        float squeeze = 1 - 0.17 * min(rim, 1.0) * (0.5 + 0.5 * beat);
        p.xz *= squeeze;
        p.y += 0.05 * beat * (1 - min(rim, 1.0));
        float hang = max(0.0, rim - 1);
        p.xz += hang * 0.16 * float2(sin(phase * 0.5 - hang * 4 + v.aux.y), cos(phase * 0.43 - hang * 3.4 + v.aux.y * 2));
    }
    float4 world = i.model * float4(p, 1);
    world.xyz += sway;
    Varying o;
    o.position = f.viewProj * world;
    o.world = world.xyz;
    o.normal = (i.model * float4(n, 0)).xyz;
    o.local = local;
    o.aux = v.aux;
    o.color = i.color;
    o.color2 = i.color2;
    o.kind = float3(i.anim.w, i.extra.x, i.extra.y);
    return o;
}

struct Skin { float3 albedo; float gloss, shine, glow; };

static float band(float x, float center, float half_, float soft) { return 1 - smoothstep(half_, half_ + soft, abs(x - center)); }

static Skin fishSkin(Varying in, int m, texture2d<float> noise) {
    float3 p = in.local;
    float u = 0.5 - p.x, y = p.y, up = in.aux.y;
    int part = int(in.aux.z + 0.5);
    float3 a = in.color.rgb, b = in.color2.rgb;
    Skin s = { a, 40, 0.5, 0 };
    float n = noise.sample(tiled, p.xy * 1.7 + in.kind.y * 7).r;
    // Pikkelyek: eltolt sorok finom, íves mintája.
    float2 q = float2(u * 46, y * 58 + 0.5 * fmod(floor(u * 46), 2.0));
    float scale = smoothstep(0.62, 0.2, length(fract(q) - float2(0.35, 0.5)));
    if (m == 1) {          // szardínia
        float back = smoothstep(-0.1, 0.55, up);
        s.albedo = mix(float3(0.80, 0.87, 0.90), a, back);
        s.albedo = mix(s.albedo, b, band(up, 0.18, 0.05, 0.12) * 0.7);
        s.albedo *= 1 - 0.55 * band(up, 0.38, 0.05, 0.08) * step(0.8, sin(u * 58)) * step(0.2, u);
        s.gloss = 26; s.shine = 1.7;
    } else if (m == 2) {   // kék doktorhal
        float curl = length((float2(u, y) - float2(0.47, 0.03)) * float2(0.9, 1.7));
        float black = band(curl, 0.24, 0.035, 0.02) * smoothstep(0.24, 0.34, u + y * 0.3) + band(y, 0.16 - (u - 0.4) * 0.12, 0.03, 0.03) * step(0.2, u);
        black += smoothstep(0.80, 0.86, u) * smoothstep(0.02, 0.05, abs(y)) * step(u, 1.0) * 0.6;
        s.albedo = mix(a, float3(0.004, 0.006, 0.02), saturate(black));
        s.albedo = mix(s.albedo, b, smoothstep(0.89, 0.93, u + abs(y) * 0.25));
    } else if (m == 3) {   // sárga doktorhal
        s.albedo = mix(a, b, 0.35 * smoothstep(0.2, -0.9, up) + 0.25 * n);
        s.albedo = mix(s.albedo, float3(0.95), band(u, 0.87, 0.025, 0.01) * band(y, 0, 0.006, 0.006));
    } else if (m == 4) {   // bohóchal
        float edge = y * y * 1.5;
        float white = max(band(u, 0.235 + edge, 0.036, 0.008), max(band(u, 0.53 - edge + 0.10 * band(y, 0, 0.02, 0.07), 0.042, 0.008), band(u, 0.86, 0.022, 0.008)));
        float ring = max(band(u, 0.235 + edge, 0.053, 0.008), max(band(u, 0.53 - edge + 0.10 * band(y, 0, 0.02, 0.07), 0.06, 0.008), band(u, 0.86, 0.036, 0.008)));
        s.albedo = mix(a, b, 0.3 * n);
        s.albedo = mix(s.albedo, float3(0.015), ring);
        s.albedo = mix(s.albedo, float3(0.92, 0.93, 0.95), white);
        if (part == 1) s.albedo = mix(s.albedo, float3(0.02), smoothstep(0.72, 0.95, in.aux.x));
    } else if (m == 5) {   // pillangóhal
        float stripe = smoothstep(0.45, 0.8, sin((u * 0.9 + abs(y) * 0.55) * 72)) * smoothstep(0.24, 0.3, u) * smoothstep(0.72, 0.6, u);
        s.albedo = mix(float3(0.94, 0.94, 0.88), a, smoothstep(0.52, 0.74, u + y * 0.5));
        s.albedo = mix(s.albedo, b, stripe * 0.55);
        s.albedo = mix(s.albedo, float3(0.01), band(u, 0.165 + y * 0.12, 0.022, 0.012));
        s.albedo = mix(s.albedo, float3(0.01), band(u, 0.80 - y * 0.1, 0.028, 0.012) * 0.9);
    } else if (m == 6) {   // zászlóshal
        s.albedo = mix(b, a, smoothstep(-0.5, 0.7, up + n * 0.6 - 0.3));
        s.albedo = mix(s.albedo, float3(0.75, 0.25, 0.85), band(y, 0.02 - u * 0.06, 0.006, 0.01) * step(u, 0.35));
    } else {               // papagájhal
        s.albedo = mix(a, b, smoothstep(0.25, 0.9, n + 0.35 * sin(u * 9 + y * 6)) * 0.8);
        s.albedo = mix(s.albedo, float3(0.95, 0.35, 0.5), (1 - scale) * 0.35 * step(0.18, u));
        s.albedo = mix(s.albedo, float3(0.98, 0.65, 0.3), band(u, 0.03, 0.03, 0.03));
    }
    if (part == 0) {
        s.albedo *= 0.82 + 0.28 * scale * smoothstep(0.17, 0.24, u);
        s.albedo *= 1 - 0.35 * band(u, 0.235 - 1.4 * y * y, 0.004, 0.008) * step(abs(y), 0.1); // kopoltyúfedő
        s.albedo = mix(s.albedo, s.albedo * 1.18 + 0.04, smoothstep(0.0, -0.9, up));
    } else if (part == 1) {
        float ray = 0.5 + 0.5 * sin(in.aux.y * 9.0);
        s.albedo *= 0.62 + 0.45 * ray;
        s.shine = 0.25; s.glow = 0.35;
    }
    return s;
}

static float3 eyeColor(Varying in, float3 iris) {
    // A szem közepe a pupilla: a felület kifelé néző részén.
    float side = in.aux.y;
    float facing = abs(normalize(in.normal).z);
    (void)side;
    return facing > 0.62 ? float3(0.004) : iris;
}

static float4 around(texture2d<float> noise, float3 p, float3 n) {
    float3 w = pow(abs(n), 4.0);
    w /= w.x + w.y + w.z;
    return noise.sample(tiled, p.zy) * w.x + noise.sample(tiled, p.xz) * w.y + noise.sample(tiled, p.xy) * w.z;
}

// A zaj lejtése a három vetítési síkban, világkoordinátában.
static float3 slopeOf(texture2d<float> noise, float3 p, float3 n) {
    float3 w = pow(abs(n), 4.0);
    w /= w.x + w.y + w.z;
    float e = 0.003;
    float x = noise.sample(tiled, p.zy).r, y = noise.sample(tiled, p.xz).r, z = noise.sample(tiled, p.xy).r;
    float2 dx = float2(noise.sample(tiled, p.zy + float2(e, 0)).r, noise.sample(tiled, p.zy + float2(0, e)).r) - x;
    float2 dy = float2(noise.sample(tiled, p.xz + float2(e, 0)).r, noise.sample(tiled, p.xz + float2(0, e)).r) - y;
    float2 dz = float2(noise.sample(tiled, p.xy + float2(e, 0)).r, noise.sample(tiled, p.xy + float2(0, e)).r) - z;
    return clamp((float3(0, dx.y, dx.x) * w.x + float3(dy.x, 0, dy.y) * w.y + float3(dz.x, dz.y, 0) * w.z) / e, -9.0, 9.0);
}

static Skin skinOf(Varying in, float3 n, texture2d<float> noise) {
    int m = int(in.kind.x + 0.5), part = int(in.aux.z + 0.5);
    float3 p = in.local, w = in.world;
    Skin s = { in.color.rgb, 20, 0.15, 0 };
    if (part == 2) {
        s.albedo = m >= 8 && m <= 12 ? float3(0.008) : float3(0.75, 0.62, 0.25);
        s.gloss = 90; s.shine = 2.2;
        return s;
    }
    if (m >= 1 && m <= 7) return fishSkin(in, m, noise);
    float n1 = noise.sample(tiled, p.xz * 0.9 + p.y * 0.7 + in.kind.y).r;
    float n2 = noise.sample(tiled, p.xy * 2.3 + in.kind.y * 3).g;
    if (m == 8) {          // palackorrú delfin: sötét hát, világosabb oldal, fehér has
        float u = 0.5 - p.x, line = p.y + 0.02 * sin(u * 9) + (n1 - 0.5) * 0.012;
        s.albedo = mix(float3(0.62, 0.68, 0.70), float3(0.25, 0.32, 0.37), smoothstep(-0.040, -0.012, line));
        s.albedo = mix(s.albedo, float3(0.075, 0.105, 0.135), smoothstep(0.012, 0.055, line + 0.10 * saturate(u - 0.55)));
        s.albedo = mix(s.albedo, float3(0.10, 0.13, 0.16), smoothstep(0.80, 0.9, u));
        if (part == 3) s.albedo = float3(0.095, 0.125, 0.155);
        s.albedo *= 1 - 0.75 * band(p.y, -0.0045 - max(0.0, u - 0.07) * 0.10, 0.0010, 0.0012) * smoothstep(0.012, 0.03, u) * step(u, 0.135); // száj
        s.albedo *= 1 - 0.4 * exp(-pow(length((float2(u, p.y) - float2(0.173, 0.003)) * float2(1, 1.3)) / 0.013, 2.0));
        s.albedo *= 0.93 + 0.14 * n2;
        s.gloss = 46; s.shine = 0.75;
    } else if (m == 9) {   // bálna
        float groove = 0.5 + 0.5 * sin(in.aux.y * 60);
        s.albedo = mix(float3(0.42, 0.47, 0.50), float3(0.045, 0.065, 0.085), smoothstep(-0.55, -0.1, in.aux.y));
        if (in.aux.y < -0.2 && p.x > 0.05 && part == 0) s.albedo *= 0.65 + 0.35 * groove;
        s.albedo *= 0.8 + 0.4 * n1;
    } else if (m == 10) {  // teknős
        if (part == 0) {
            // Páncéllapok: középen egy sor, kétoldalt nagyobbak.
            float2 q = float2(p.x * 7.6 + 0.5, p.z * 5.4);
            q.x += 0.5 * fmod(abs(floor(q.y + 0.5)), 2.0);
            float2 g = fract(float2(q.x, q.y + 0.5)) - 0.5;
            float edge = max(abs(g.x) + abs(g.y) * 0.28, abs(g.y) * 1.02);
            float streak = 0.5 + 0.5 * sin(atan2(g.y, g.x) * 9 + n2 * 7);
            s.albedo = mix(float3(0.16, 0.085, 0.03), float3(0.46, 0.27, 0.09), streak * smoothstep(0.5, 0.05, length(g)));
            s.albedo = mix(s.albedo, float3(0.62, 0.52, 0.27), smoothstep(0.445, 0.49, edge));
            s.gloss = 30; s.shine = 0.5;
        } else if (part == 4) s.albedo = float3(0.72, 0.62, 0.36);
        else {
            float cell = noise.sample(tiled, p.xz * 0.55 + 0.2).a;
            s.albedo = mix(float3(0.74, 0.68, 0.42), float3(0.13, 0.12, 0.07), smoothstep(0.06, 0.2, cell));
        }
        s.albedo *= 0.75 + 0.5 * n1;
    } else if (m == 12) {  // ördögrája
        float shoulder = band(p.x, 0.13 - abs(p.z) * 0.35, 0.035, 0.05) * smoothstep(0.04, 0.12, abs(p.z)) * smoothstep(0.42, 0.25, abs(p.z));
        s.albedo = mix(float3(0.022, 0.032, 0.045), float3(0.55, 0.6, 0.62), shoulder * 0.7);
        if (part == 4) s.albedo = mix(float3(0.78, 0.82, 0.83), float3(0.08), smoothstep(0.52, 0.75, abs(p.z) + n1 * 0.2));
        s.shine = 0.4;
        // Az üveghez érő rája hasa dereng, hogy árnyékban se vesszen el; közelről szája és kopoltyúi is látszanak.
        if (part == 4 && in.color.r < 1) {
            float slits = smoothstep(0.55, 0.9, sin((p.x - 0.07) * 190)) * band(p.x, 0.13, 0.065, 0.01) * band(abs(p.z), 0.085, 0.04, 0.015);
            float mouth = 1 - smoothstep(0.8, 1.0, length(float2((p.x - 0.262 + 1.2 * p.z * p.z) / 0.018, p.z / 0.085)));
            s.albedo *= 1 - 0.85 * max(slits, mouth);
            s.glow = 2.2 * (1 - in.color.r);
        }
    } else if (m == 20 || m == 30) {   // kő és tengerfenék
        float big = noise.sample(tiled, w.xz * 0.045).r;
        float4 wide = around(noise, w * 0.075 + 0.3, n), middle = around(noise, w * 0.27, n), close = around(noise, w * 0.95, n);
        float mid = middle.g, fine = close.r;
        float3 sand = mix(float3(0.42, 0.34, 0.22), float3(0.66, 0.57, 0.40), fine) * (0.7 + 0.5 * mid);
        float3 stone = mix(float3(0.07, 0.06, 0.055), float3(0.30, 0.25, 0.20), smoothstep(0.3, 0.7, fine));
        // Rákérgesedett élővilág: bíbor, okker és zöld foltok.
        stone = mix(stone, float3(0.42, 0.10, 0.24) * (0.6 + 0.8 * fine), smoothstep(0.50, 0.58, mid));
        stone = mix(stone, float3(0.52, 0.27, 0.05) * (0.5 + fine), smoothstep(0.53, 0.61, wide.r) * smoothstep(0.35, 0.5, fine));
        stone = mix(stone, float3(0.09, 0.22, 0.06) * (0.5 + fine), smoothstep(0.50, 0.60, wide.g) * smoothstep(0.6, 0.45, mid));
        stone *= 0.55 + 0.6 * smoothstep(0.02, 0.25, middle.a);
        float cover = m == 20 ? 0.9 - 0.7 * smoothstep(0.55, 0.95, n.y) * smoothstep(0.45, 0.6, big)
                              : saturate(smoothstep(0.55, 1.3, w.y + (big - 0.5) * 2.4) + smoothstep(0.86, 0.72, n.y));
        s.albedo = mix(sand, stone, cover);
        s.albedo *= 0.6 + 0.65 * smoothstep(0.3, 0.7, middle.r);
        s.shine = 0.03;
    } else if (m == 21) {  // agancskorall
        s.albedo = mix(in.color.rgb, in.color2.rgb, smoothstep(0.35, 1.0, in.aux.x)) * (0.65 + 0.6 * n2);
        s.glow = 0.25 * in.aux.x;
    } else if (m == 22) {  // agykorall
        float a = noise.sample(tiled, p.xz * 0.52 + p.y * 0.33).r, b = noise.sample(tiled, p.zx * 0.5 - p.y * 0.3 + 0.5).g;
        float groove = abs(sin(a * 62 + b * 34));
        s.albedo = mix(in.color2.rgb * 0.45, in.color.rgb, smoothstep(0.15, 0.7, groove));
    } else if (m == 23) {  // asztalkorall
        s.albedo = mix(in.color.rgb, in.color2.rgb, smoothstep(0.80, 1.0, in.aux.x)) * (0.5 + 0.8 * noise.sample(tiled, p.xz * 2.2).b) * (in.aux.y > 0.5 ? 1.0 : 0.5);
    } else if (m == 24) {  // csőszivacs
        s.albedo = mix(in.color.rgb, in.color2.rgb, in.aux.x) * (0.55 + 0.7 * n2);
        if (part == 1) s.albedo *= 0.12;
        s.glow = 0.2;
    } else if (m == 26 || m == 27) {   // moszat, tengerifű
        s.albedo = mix(in.color.rgb, in.color2.rgb, saturate(p.y)) * (0.7 + 0.5 * n2);
        if (m == 26 && part == 1) s.albedo *= 0.75 + 0.35 * abs(in.aux.y);
        s.glow = 0.9; s.shine = 0.25;
    } else if (m == 28) {  // tengeri rózsa
        s.albedo = mix(in.color.rgb * 0.45, in.color2.rgb, smoothstep(0.1, 1.0, in.aux.x));
        s.glow = 0.7;
    } else if (m == 29) {
        s.albedo = in.color.rgb * (0.6 + 0.6 * noise.sample(tiled, p.xz * 1.4).b) * (0.8 + 0.4 * step(0.55, noise.sample(tiled, p.xz * 0.7).a));
    }
    return s;
}

static float3 lit(Skin s, float3 n, float3 v, float3 world, float3 eye, float t, texture2d<float> caustics) {
    float depth = max(0.0, surfaceY - world.y);
    float2 q = (world.xz + sunDir.xz / sunDir.y * depth) * 0.16;
    // Mélyebben lágyabb a háló.
    float net = caustics.sample(tiled, q, level(0.6 + depth * 0.07)).r;
    float shade = exp(-depth * 0.028);
    float day = saturate(dot(n, sunDir) * 0.82 + 0.18);
    float through = saturate(-dot(n, sunDir)) * s.glow + s.glow * 0.25;
    float3 sun = float3(1.55, 1.62, 1.42) * shade * (0.50 + 1.55 * net);
    float3 ambient = mix(float3(0.085, 0.13, 0.13), float3(0.16, 0.34, 0.42), n.y * 0.5 + 0.5);
    float3 c = s.albedo * (sun * (day + through) + ambient);
    float3 h = normalize(sunDir + v);
    c += sun * pow(saturate(dot(n, h)), s.gloss) * s.shine * 0.5;
    // Peremfény: a környező víz fénye csillan a nedves bőrön.
    c += float3(0.10, 0.30, 0.34) * pow(1 - saturate(dot(n, v)), 3) * (0.25 + s.shine) * (0.5 + 0.5 * n.y);
    return c;
}

fragment float4 bodyFragment(Varying in [[stage_in]], constant Frame &f [[buffer(0)]], texture2d<float> noise [[texture(0)]],
                             texture2d<float> caustics [[texture(1)]]) {
    float3 v = normalize(f.eye.xyz - in.world), n = normalize(in.normal);
    if (dot(n, v) < 0) n = -n;
    int m = int(in.kind.x + 0.5);
    if (m == 30 || m == 20) {
        float ripple = cos((in.world.z + in.world.x * 0.35) * 8.5 + noise.sample(tiled, in.world.xz * 0.1).r * 22);
        n = normalize(n + float3(0, 0, ripple * 0.13 * smoothstep(1.0, 0.3, in.world.y) * exp(-length(in.world - f.eye.xyz) * 0.05)));
    }
    if (m >= 20 && m <= 25 || m == 30) {
        // Érdes felszín: a minta magasságkülönbsége dönti meg a normálist.
        float3 q = m >= 21 && m <= 25 ? in.local * 1.1 : in.world * 0.5;
        float rough = m == 30 ? 0.35 + 0.65 * smoothstep(0.6, 1.4, in.world.y) : m == 20 ? 1.0 : 0.35;
        n = normalize(n - rough * (0.075 * slopeOf(noise, q, n) + 0.05 * slopeOf(noise, q * 3.1, n)));
    }
    Skin s = skinOf(in, n, noise);
    float3 c = lit(s, n, v, in.world, f.eye.xyz, f.eye.w, caustics);
    c = throughWater(c, in.world, f.eye.xyz);
    return float4(mix(c, waterColor(-v), in.kind.z), 1);
}

fragment float4 jellyFragment(Varying in [[stage_in]], constant Frame &f [[buffer(0)]]) {
    float3 v = normalize(f.eye.xyz - in.world), n = normalize(in.normal);
    float edge = pow(1 - abs(dot(n, v)), 2.2), d = length(f.eye.xyz - in.world);
    int part = int(in.aux.z + 0.5);
    float alpha = 0.10 + 0.55 * edge;
    float3 c = mix(in.color.rgb, in.color2.rgb, edge);
    if (part == 0) {
        float spokes = pow(0.5 + 0.5 * cos(in.aux.y * 16), 6) * smoothstep(0.15, 0.6, in.aux.x) * 0.25;
        // A harangon átlátszó négykaréjos rajzolat.
        float2 q = in.local.xz * 4.6;
        float clover = 0;
        for (int i = 0; i < 4; i++) {
            float a = i * 1.5708 + 0.785;
            clover += band(length(q - 0.72 * float2(cos(a), sin(a))), 0.42, 0.05, 0.12);
        }
        alpha += spokes + clover * 0.35 * step(in.aux.x, 0.72);
        c += clover * in.color2.rgb * 0.4;
    } else if (part == 1) alpha = 0.32 * (1 - in.aux.x * 0.8);
    else alpha = 0.30 * (1 - in.aux.x * 0.7);
    alpha *= exp(-d * 0.035);
    c = c * (0.5 + 0.5 * saturate(n.y + 0.5)) * exp(-d * float3(0.06, 0.03, 0.026));
    return float4(c * alpha, alpha * 0.75);
}

// MARK: Fénynyalábok, lebegő szemcsék, buborékok

struct Sprite { float4 position [[position]]; float2 uv; float4 color; float kind [[flat]]; };

vertex Sprite shaftVertex(uint id [[vertex_id]], uint i [[instance_id]], constant Frame &f [[buffer(0)]]) {
    float k = float(i), t = f.eye.w, z = -5.5 - 1.9 * k;
    float half_ = (4.0 - z) * f.right.w * 1.05;
    float x = (hash1(k * 3.1) * 2 - 1) * half_ + sin(t * 0.045 + k * 2.1) * 1.4;
    float width = 0.5 + 1.5 * hash1(k * 7.7);
    float2 c = float2(id & 1, id >> 1);
    float3 p = float3(x, 0, z);
    p.y = mix(-0.5, surfaceY, c.y);
    // Lefelé szélesedik és a nap felől dől.
    p.x += (c.x - 0.5) * width * mix(2.6, 0.9, c.y) + (surfaceY - p.y) * (-0.26 + 0.05 * sin(k));
    Sprite o;
    o.position = f.viewProj * float4(p, 1);
    o.uv = c;
    float breathe = 0.55 + 0.45 * sin(t * (0.16 + 0.09 * hash1(k)) + k * 1.9);
    o.color = float4(float3(0.30, 0.78, 0.80) * 0.115 * breathe * exp(z * 0.03), 0);
    o.kind = k;
    return o;
}
fragment float4 shaftFragment(Sprite in [[stage_in]], constant Frame &f [[buffer(0)]], texture2d<float> noise [[texture(0)]]) {
    float x = in.uv.x * 2 - 1, edge = 1 - x * x;
    float streak = noise.sample(tiled, float2(in.uv.x * 0.16 + in.kind * 0.13 + f.eye.w * 0.0025, 0.5)).r;
    return float4(in.color.rgb * edge * edge * smoothstep(0.0, 0.6, in.uv.y) * smoothstep(0.30, 0.72, streak) * 1.6, 0);
}

vertex Sprite speckVertex(uint id [[vertex_id]], uint i [[instance_id]], constant Frame &f [[buffer(0)]]) {
    float k = float(i), t = f.eye.w;
    float2 c = float2(id & 1, id >> 1) * 2 - 1;
    float3 p;
    float size, alpha, kind;
    if (i < 420) {
        // Lebegő plankton; a doboz szélén körbefordul, ott már láthatatlan.
        float3 h = float3(hash1(k * 1.3), hash1(k * 2.7 + 4), hash1(k * 5.1 + 9));
        float3 q = fract(h + float3(0.0045 * t * (h.y - 0.3), -0.0035 * t * (0.4 + h.x), 0.002 * t));
        p = float3((q.x - 0.5) * 15 + 0.12 * sin(t * 0.4 + k), q.y * 8, 1.5 - q.z * 14);
        size = 0.006 + 0.013 * h.x * h.x;
        float3 border = smoothstep(0.0, 0.08, q) * smoothstep(1.0, 0.92, q);
        alpha = 0.35 * border.x * border.y * border.z;
        kind = 0;
    } else {
        // Buborékfüzérek a zátony réseiből: gyorsulnak, nőnek, imbolyognak.
        float j = k - 420, vent = floor(fmod(j, 6.0));
        float cycle = 9 + 2 * hash1(vent), life = fract(t / cycle + hash1(j * 1.7)), burst = 0.5 + 0.5 * sin(floor(t / cycle + hash1(j * 1.7)) * 2.3 + vent * 1.7);
        float x = (vent - 2.5) * 2.7 + 1.1 * sin(vent * 4), z = -5 - 2.1 * vent * 0.8 - 3 * hash1(vent * 3);
        float y = 0.4 + 14 * pow(life, 1.12);
        size = (0.018 + 0.055 * pow(hash1(j * 9.1), 3)) * (0.8 + 0.7 * life);
        p = float3(x + (hash1(j) - 0.5) * 0.35 * (1 + 3 * life) + 0.07 * sin(t * 3.1 + j * 2 + y * 1.3), y, z + 0.06 * cos(t * 2.7 + j));
        alpha = smoothstep(0.0, 0.03, life) * smoothstep(1.0, 0.85, life) * step(0.35, burst);
        kind = 1;
    }
    float d = length(p - f.eye.xyz);
    // A közeli szemcse elmosódott és halvány.
    if (kind == 0) { float blur = saturate((2.2 - d) / 2.2); size *= 1 + 2.5 * blur; alpha *= 1 - 0.85 * blur; }
    float3 world = p + (f.right.xyz * c.x + f.up.xyz * c.y) * size;
    Sprite o;
    o.position = f.viewProj * float4(world, 1);
    o.uv = c;
    o.color = float4(float3(0.45, 0.85, 0.9) * exp(-d * 0.05), alpha * exp(-d * 0.05));
    o.kind = kind;
    return o;
}
fragment float4 speckFragment(Sprite in [[stage_in]]) {
    float r = length(in.uv);
    if (r > 1) discard_fragment();
    if (in.kind < 0.5) { float a = in.color.a * (1 - r) * (1 - r); return float4(in.color.rgb * a, a * 0.5); }
    float ring = smoothstep(0.62, 0.92, r) * smoothstep(1.0, 0.94, r);
    float spot = smoothstep(0.30, 0.0, length(in.uv - float2(-0.35, 0.42))), low = smoothstep(0.5, 0.0, length(in.uv - float2(0.3, -0.45)));
    float a = in.color.a * (0.07 + 0.75 * ring + spot + 0.28 * low);
    return float4(in.color.rgb * a * 1.25, a * 0.45);
}

// MARK: Végső kép

fragment float4 finalFragment(Full in [[stage_in]], constant Frame &f [[buffer(0)]], texture2d<float> image [[texture(0)]],
                              texture2d<float> soft [[texture(1)]]) {
    float3 c = image.sample(clamped, in.uv).rgb, b = soft.sample(clamped, in.uv).rgb;
    c = mix(c, b, 0.10) + max(b - 0.55, 0.0) * 0.35;
    float2 q = in.uv - 0.5;
    c *= (1 - 0.42 * dot(q, q)) * f.forward.w * 1.12;
    c = (c * (2.51 * c + 0.03)) / (c * (2.43 * c + 0.59) + 0.14);
    c = saturate(mix(float3(dot(c, float3(0.25, 0.6, 0.15))), c, 1.16));
    c = pow(c, 1 / 2.2);
    // Finom szemcse a kék átmenetek sávosodása ellen.
    float grain = fract(52.9829189 * fract(dot(in.position.xy, float2(0.06711056, 0.00583715)))) - 0.5;
    return float4(c + grain / 255, 1);
}
"""#
