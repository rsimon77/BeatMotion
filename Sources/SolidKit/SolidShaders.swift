/// A 3D-s hátterek közös árnyalórésze: zaj, anyagminták, fényvisszaverés. A rajzolók a saját forrásuk elé fűzik.
package let solidShaderSource = #"""
#include <metal_stdlib>
using namespace metal;

struct Vertex { float4 position, normal, color, material; };
struct Instance { float4x4 model; float4 tint; float4 fur; };

// MARK: Zaj

static float hash3(float3 p) { p = fract(p * float3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
static float hash2(float2 p) { return hash3(float3(p, 7.1)); }
static float2 pair(float2 p) { return float2(hash3(float3(p, 1.7)), hash3(float3(p, 9.3))); }
static float noise(float3 p) {
    float3 i = floor(p), f = fract(p);
    f = f * f * (3 - 2 * f);
    float4 a = float4(hash3(i), hash3(i + float3(1, 0, 0)), hash3(i + float3(0, 1, 0)), hash3(i + float3(1, 1, 0)));
    float4 b = float4(hash3(i + float3(0, 0, 1)), hash3(i + float3(1, 0, 1)), hash3(i + float3(0, 1, 1)), hash3(i + float3(1, 1, 1)));
    float4 c = mix(a, b, f.z);
    float2 d = mix(c.xz, c.yw, f.x);
    return mix(d.x, d.y, f.y);
}
static float cloud(float3 p) { return noise(p) * 0.55 + noise(p * 2.1 + 5) * 0.29 + noise(p * 4.3 + 11) * 0.16; }

struct Varying {
    float4 position [[position]];
    float3 world, normal, local, flatNormal;
    float4 color;
    float4 material;
    float glow, shell [[flat]];
};

// MARK: Anyagok

struct Skin { float3 albedo; float rough, metal, sheen; float3 normal; float glow; };

static Skin skin(Varying in) {
    int kind = int(in.material.z + 0.5);
    float size = max(0.001, in.material.w);
    float3 p = in.local, m = abs(in.flatNormal);
    // A felület síkja: a lapra merőleges tengely kimarad.
    float2 u = m.y > 0.7 ? p.xz : (m.x > m.z ? p.zy : p.xy);
    Skin s = { in.color.rgb, in.material.x, in.material.y, 0, normalize(in.normal), in.glow };
    float3 bump = 0;
    if (kind == 1 || kind == 2) {
        // Fa: hosszanti erezet; padlónál deszkák, eltolt végekkel.
        float2 q = kind == 2 ? u : (m.y > 0.7 ? p.xz : p.yx);
        float tone = 1, gap = 0;
        if (kind == 2) {
            float row = floor(q.y / size), shift = hash2(float2(row, 3)) * 1.7;
            float board = floor((q.x + shift) / 1.5);
            tone = 0.78 + 0.42 * hash2(float2(row, board));
            float2 e = float2(fract((q.x + shift) / 1.5) * 1.5, fract(q.y / size) * size);
            gap = max(1 - smoothstep(0.0, 0.004, min(e.x, 1.5 - e.x)), 1 - smoothstep(0.0, 0.003, min(e.y, size - e.y)));
            q.x += row * 3.7;
        }
        float grain = cloud(float3(q.x * 2.2, q.y * 46, p.z * 3)), rings = 0.5 + 0.5 * sin((q.y * 34 + cloud(float3(q.x * 1.3, q.y * 7, 2)) * 9));
        s.albedo *= tone * (0.72 + 0.36 * grain + 0.14 * rings) * (1 - 0.75 * gap);
        s.rough = saturate(s.rough + 0.22 * (grain - 0.5) + gap * 0.4);
    } else if (kind == 3) {
        float2 c = u / size, e = abs(fract(c) - 0.5);
        float gap = smoothstep(0.482, 0.492, max(e.x, e.y)), check = fmod(abs(floor(c.x) + floor(c.y)), 2.0);
        s.albedo *= (check > 0.5 ? 1.0 : 0.42) * (0.92 + 0.14 * cloud(p * 9));
        s.albedo = mix(s.albedo, float3(0.35), gap);
        s.rough = mix(s.rough + 0.1 * noise(p * 14), 0.9, gap);
    } else if (kind == 4) {
        float2 c = u / 0.0045;
        float a = sin(c.x * 3.14159), b = sin(c.y * 3.14159), strand = fmod(floor(c.x) + floor(c.y), 2.0) == 0 ? abs(a) : abs(b);
        float far = saturate(fwidth(c.x) + fwidth(c.y));
        s.albedo *= mix(0.72 + 0.36 * strand, 0.9, far) * (0.88 + 0.22 * cloud(p * 16));
        s.sheen = 0.35;
        s.rough = max(s.rough, 0.85);
    } else if (kind == 5) {
        // Cirmok és foltok a szőrben.
        float stripe = smoothstep(0.42, 0.62, 0.5 + 0.5 * sin(p.y * 38 + p.z * 30 + cloud(p * 9) * 7));
        s.albedo *= 1 - size * 0.62 * stripe;
        s.albedo *= 0.8 + 0.4 * noise(p * 55);
        s.sheen = 0.5;
        s.rough = 0.95;
    } else if (kind == 6) {
        // Csíkos tapéta apró mintával.
        float c = fract(u.x / size), band = smoothstep(0.46, 0.48, c) * smoothstep(0.98, 0.96, c);
        float2 g = fract(float2(u.x / size * 2 + 0.52, u.y / size)) - 0.5;
        float bud = 1 - smoothstep(0.08, 0.1, length(g * float2(1, 1.4)) + 0.02 * sin(atan2(g.y, g.x) * 5));
        s.albedo *= (1 - 0.13 * band) * (0.96 + 0.08 * cloud(p * 12));
        s.albedo = mix(s.albedo, s.albedo * 1.35 + 0.03, bud * 0.7);
    } else if (kind == 7) {
        float vein = abs(cloud(p * 2.3 + cloud(p * 5) * 1.4) - 0.5);
        s.albedo *= 0.72 + 0.32 * smoothstep(0.0, 0.05, vein) + 0.08 * noise(p * 20);
    } else if (kind == 8) {
        float dirt = cloud(p * 11);
        s.albedo *= 0.62 + 0.55 * dirt;
        s.albedo = mix(s.albedo, s.albedo * float3(0.72, 0.55, 0.36), smoothstep(0.55, 0.3, dirt));
        bump = (float3(noise(p * 60), noise(p * 60 + 9), noise(p * 60 + 21)) - 0.5) * 0.28;
    } else if (kind == 9) {
        float row = floor(u.y / 0.075);
        float2 c = float2(u.x / 0.24 + 0.5 * fmod(abs(row), 2.0), u.y / 0.075), e = float2(fract(c.x) * 0.24, fract(c.y) * 0.075);
        float edge = min(min(e.x, 0.24 - e.x), min(e.y, 0.075 - e.y)) + (cloud(float3(u * 60, 1)) - 0.5) * 0.004;
        float joint = 1 - smoothstep(0.004, 0.0065, edge);
        float id = hash2(float2(floor(c.x), row));
        s.albedo *= (0.62 + 0.62 * id) * (0.72 + 0.5 * cloud(float3(u * 28, id * 9)));
        s.albedo = mix(s.albedo, float3(0.27, 0.235, 0.20) * (0.7 + 0.5 * noise(float3(u * 130, 2))), joint);
        // Kormos, esőverte foltok.
        s.albedo *= 0.62 + 0.55 * cloud(float3(u * float2(1.5, 0.8), 3)) - 0.12 * smoothstep(0.55, 0.8, noise(float3(u.x * 7, u.y * 0.7, 5)));
        s.rough = 0.92;
        // A fuga mélyebben van: felül sötét, alul világos él.
        float top = smoothstep(0.010, 0.004, 0.075 - e.y), low = smoothstep(0.010, 0.004, e.y);
        bump = float3((smoothstep(0.010, 0.004, 0.24 - e.x) - smoothstep(0.010, 0.004, e.x)) * 0.5, (top - low) * 0.6, 0) * (1 - joint);
        bump += (float3(noise(float3(u * 90, 4)), noise(float3(u * 90, 8)), 0.5) - 0.5) * 0.35;
    } else if (kind == 10) {
        float2 g = (fract(u / size) - 0.5);
        s.albedo = mix(s.albedo, float3(0.92, 0.90, 0.86), 1 - smoothstep(0.24, 0.27, length(g)));
    } else if (kind == 11) {
        float2 q = float2(u.x / size, u.y / size * 1.4);
        q.x += 0.5 * fmod(abs(floor(q.y)), 2.0);
        float2 g = fract(q) - float2(0.5, 1.0);
        float r = length(g * float2(1, 0.85));
        s.albedo *= 0.62 + 0.55 * smoothstep(0.85, 0.35, r) + 0.12 * noise(p * 30);
        bump = float3(g.x, 0.4 - r, 0) * 0.5;
    } else if (kind == 12) {
        float line = noise(float3(u.x * 4, u.y * 420, 1));
        s.albedo *= 0.82 + 0.28 * line;
        s.rough = saturate(s.rough + 0.16 * (line - 0.5));
    } else if (kind == 13) {
        s.albedo *= 0.72 + 0.42 * cloud(p * 5) + 0.1 * (noise(p * 120) - 0.5);
        bump = (float3(noise(p * 90), noise(p * 90 + 5), noise(p * 90 + 8)) - 0.5) * 0.2;
    } else if (kind == 14) {
        // Könyvgerinc: díszcsíkok.
        float y = fract(p.y / size), line = smoothstep(0.02, 0.0, abs(y - 0.16)) + smoothstep(0.02, 0.0, abs(y - 0.84)) + smoothstep(0.06, 0.05, abs(y - 0.6));
        s.albedo = mix(s.albedo * (0.85 + 0.2 * noise(p * 80)), float3(0.72, 0.54, 0.22), saturate(line) * 0.7);
    } else if (kind == 17) {
        // Homok: szél fodrozta hullámok és szemcsék.
        float ripple = sin(p.z * 26 + cloud(p * 1.7) * 9 + p.x * 3);
        s.albedo *= 0.86 + 0.07 * ripple + 0.22 * (cloud(p * 3) - 0.5) + 0.22 * (noise(p * 260) - 0.5);
        bump = float3(0, 0, ripple * 0.10) + (float3(noise(p * 150), 0.5, noise(p * 150 + 7)) - 0.5) * 0.25;
    } else if (kind == 18) {
        float tuft = cloud(p * float3(9, 3, 9)), blade = noise(p * float3(120, 14, 60));
        s.albedo *= 0.55 + 0.5 * tuft + 0.35 * blade;
        s.albedo = mix(s.albedo, s.albedo * float3(1.45, 1.2, 0.6), smoothstep(0.5, 0.75, cloud(p * 1.1)));
        bump = (float3(noise(p * 70), 0.5, noise(p * 70 + 9)) - 0.5) * 0.7;
        s.sheen = 0.4;
    } else if (kind == 19) {
        s.albedo *= 0.94 + 0.08 * cloud(p * 5);
        bump = (float3(cloud(p * 4), 0.5, cloud(p * 4 + 5)) - 0.5) * 0.35;
        s.rough = 0.85 - 0.45 * step(0.985, hash3(floor(p * 160)));
        s.sheen = 0.25;
    } else if (kind == 20) {
        float strata = noise(float3(p.x * 1.3, p.y * 9 + cloud(p * 1.5) * 5, p.z * 1.3)), lump = cloud(p * 3.3);
        s.albedo *= 0.45 + 0.5 * strata + 0.45 * lump;
        s.albedo = mix(s.albedo, s.albedo * float3(0.75, 0.95, 0.6), smoothstep(0.55, 0.8, cloud(p * 1.4 + 3)) * saturate(in.flatNormal.y));
        bump = (float3(cloud(p * 8), cloud(p * 8 + 4), cloud(p * 8 + 9)) - 0.5) * 1.3;
    } else if (kind == 21) {
        float crack = noise(float3(p.x * 38, p.y * 5, p.z * 38));
        s.albedo *= 0.5 + 0.75 * crack;
        bump = (float3(noise(float3(p.x * 50, p.y * 6, p.z * 50)), 0.5, noise(float3(p.x * 50 + 7, p.y * 6, p.z * 50))) - 0.5) * 0.9;
    } else if (kind == 22) {
        s.albedo *= 0.78 + 0.4 * noise(p * 14);
        s.sheen = 0.3;
    }
    s.normal = normalize(s.normal + bump);
    s.rough = clamp(s.rough, 0.06, 1.0);
    return s;
}

// MARK: Fény

static float3 brdf(Skin s, float3 v, float3 l, float3 light) {
    float nl = dot(s.normal, l);
    float wrap = s.sheen > 0 ? saturate((nl + 0.35) / 1.35) : saturate(nl);
    if (wrap <= 0) return 0;
    float3 h = normalize(v + l);
    float nv = saturate(dot(s.normal, v)) + 1e-3, nh = saturate(dot(s.normal, h)), vh = saturate(dot(v, h));
    float a = s.rough * s.rough, a2 = a * a, d = nh * nh * (a2 - 1) + 1;
    float D = a2 / (M_PI_F * d * d), k = (s.rough + 1) * (s.rough + 1) / 8;
    float G = 1 / ((nv * (1 - k) + k) * (saturate(nl) * (1 - k) + k) * 4);
    float3 f0 = mix(float3(0.04), s.albedo, s.metal), F = f0 + (1 - f0) * pow(1 - vh, 5.0);
    float3 spec = min(D * G, 24.0) * F * saturate(nl);
    float3 fuzz = s.sheen * s.albedo * pow(1 - nv, 3.0) * wrap;
    return ((1 - s.metal) * s.albedo * wrap / M_PI_F * (1 - F) + spec + fuzz) * light;
}
"""#

/// A saját `Frame` után fűzendő közös rész: árnyéktérkép, teljes képes menet, a zugok sötétedése, filmszerű tónusok.
/// A `Frame`-nek `eye`, `bounds` és `size` mezője, a forrásnak előtte `nearPlane` és `farPlane` állandója kell.
package let solidPassSource = #"""
constexpr sampler smooth(address::clamp_to_edge, filter::linear, mip_filter::linear);
constexpr sampler shadowed(address::clamp_to_edge, filter::linear, compare_func::less_equal);

static float lit(depth2d<float> map, float4x4 proj, float3 p, float bias, float spread) {
    float4 c = proj * float4(p, 1);
    c.xyz /= c.w;
    float2 uv = float2(c.x * 0.5 + 0.5, 0.5 - c.y * 0.5);
    if (any(uv < 0) || any(uv > 1) || c.z > 1) return 1;
    float sum = 0, turn = hash2(floor(p.xy * 900) + p.z * 77) * 6.283;
    for (int i = 0; i < 8; i++) {
        float r = sqrt((i + 0.5) / 8.0) * spread, a = i * 2.39996 + turn;
        sum += map.sample_compare(shadowed, uv + r * float2(cos(a), sin(a)), c.z - bias);
    }
    return sum / 8;
}

struct Full { float4 position [[position]]; float2 uv; };
vertex Full fullVertex(uint id [[vertex_id]]) {
    float2 p = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
    return { float4(p, 1, 1), float2(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5) };
}
static float3 placeOf(constant Frame &f, float2 uv, float z) {
    float w = farPlane * nearPlane / (farPlane - z * (farPlane - nearPlane)), D = f.eye.z;
    float2 q = f.bounds.xy + float2(uv.x, 1 - uv.y) * f.bounds.zw;
    return float3(f.eye.xy + (q - f.eye.xy) * w / D, D - w);
}

// A zugok sötétedése: a környező pontok közül mennyi takarja az eget.
fragment float4 cornerFragment(Full in [[stage_in]], constant Frame &f [[buffer(0)]], depth2d<float> depth [[texture(0)]]) {
    constexpr sampler exact(address::clamp_to_edge, filter::nearest);
    float z = depth.sample(exact, in.uv);
    if (z >= 1) return 1;
    float3 p = placeOf(f, in.uv, z);
    float2 e = 1.5 / f.size.xy;
    float3 r = placeOf(f, in.uv + float2(e.x, 0), depth.sample(exact, in.uv + float2(e.x, 0))) - p, l = p - placeOf(f, in.uv - float2(e.x, 0), depth.sample(exact, in.uv - float2(e.x, 0)));
    float3 u = placeOf(f, in.uv - float2(0, e.y), depth.sample(exact, in.uv - float2(0, e.y))) - p, d = p - placeOf(f, in.uv + float2(0, e.y), depth.sample(exact, in.uv + float2(0, e.y)));
    float3 n = normalize(cross(abs(r.z) < abs(l.z) ? r : l, abs(u.z) < abs(d.z) ? u : d));
    float turn = hash2(floor(in.position.xy)) * 6.283, sum = 0;
    float reach = 0.30 * f.eye.z / (f.eye.z - p.z);
    for (int i = 0; i < 16; i++) {
        float a = i * 2.39996 + turn, s = sqrt((i + 0.5) / 16.0) * reach;
        float2 q = in.uv + float2(cos(a) / f.bounds.z, sin(a) / f.bounds.w) * s;
        float3 w = placeOf(f, q, depth.sample(exact, q)) - p;
        float far = length(w);
        sum += saturate(dot(w / max(far, 1e-4), n) - 0.08) * smoothstep(0.45, 0.10, far);
    }
    return float4(saturate(1 - sum / 16 * 2.3));
}
fragment float4 mergeFragment(Full in [[stage_in]], constant Frame &f [[buffer(0)]], texture2d<float> image [[texture(0)]], texture2d<float> corner [[texture(1)]]) {
    float a = 0;
    float2 e = 2.0 / f.size.xy;
    for (int y = -1; y <= 2; y++) for (int x = -1; x <= 2; x++) a += corner.sample(smooth, in.uv + (float2(x, y) - 0.5) * e).r;
    a /= 16;
    float3 c = image.sample(smooth, in.uv).rgb;
    // A világító felületek nem sötétednek.
    return float4(c * mix(a, 1.0, smoothstep(1.0, 3.0, max(c.r, max(c.g, c.b)))), 1);
}

static float3 film(float3 x) { return saturate((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)); }
"""#
