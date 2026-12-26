import SolidKit

private let frameSource = #"""
constant float nearPlane = 1.0, farPlane = 400.0;
struct Light { float4 place, color; };
struct Frame {
    float4x4 viewProj, sunProj;
    float4 eye;         // w: idő
    float4 bounds;      // a kép bal alsó sarka és mérete a z = 0 síkban
    float4 size;        // képpontok; w: 1, ha a mozgás csökkentett
    float4 sunDir;      // a nap felé; w: erősség
    float4 sunColor;    // w: a napkorong sugara (radián), 0: nem látszik
    float4 zenith;      // w: felhőzet 0…1
    float4 horizon;     // w: csillagok 0…1
    float4 cloud;       // w: a felhők sebessége
    float4 fog;         // w: sűrűség 1/m
    float4 extra;       // x: távoli életlenség, y: szél, z: a víz szintje, w: aurora 0…1
    Light lights[4];
};
"""#

/// Menetek: napárnyék, táj, zugok sötétedése, végső kép.
let landShaderSource = solidShaderSource + frameSource + solidPassSource + #"""
// MARK: Égbolt

static float3 skyAt(constant Frame &f, float3 d, bool sharp) {
    float up = max(d.y, 0.0), t = f.eye.w * (f.size.w > 0.5 ? 0.25 : 1.0);
    float3 c = mix(f.horizon.rgb, f.zenith.rgb, 1 - exp(-up * 3.6));
    float toSun = dot(d, f.sunDir.xyz);
    c += f.sunColor.rgb * f.sunDir.w * (0.22 * pow(saturate(toSun), 6.0) + 0.45 * pow(saturate(toSun), 60.0)) * (0.35 + 0.65 * (1 - f.horizon.w));
    if (f.horizon.w > 0 && sharp && d.y > 0) {
        // Álló csillagok, pislogás nélkül.
        float3 g = d * 130, i = floor(g);
        float h = hash3(i), l = length(fract(g) - 0.5 - (float3(hash3(i + 3), hash3(i + 5), hash3(i + 7)) - 0.5) * 0.5);
        c += smoothstep(0.985, 1.0, h) * smoothstep(0.20, 0.02, l) * mix(float3(0.75, 0.85, 1.0), float3(1.0, 0.85, 0.65), hash3(i + 11)) * 3.5 * f.horizon.w * (h - 0.98) * 50;
        float milky = exp(-pow(dot(d, normalize(float3(0.5, 0.62, 0.45))) * 5.0, 2.0)) * cloud(d * 7);
        c += float3(0.22, 0.20, 0.34) * milky * f.horizon.w;
    }
    if (f.extra.w > 0 && d.y > 0.02) {
        // Sarki fény: lassan hullámzó függöny.
        float x = d.x / max(0.25, -d.z), wave = sin(x * 3.1 + t * 0.07) * 0.09 + sin(x * 7.3 - t * 0.05) * 0.035;
        float y = d.y - 0.24 - wave, rays = 0.55 + 0.45 * noise(float3(x * 24 + t * 0.10, 1, t * 0.05));
        float veil = smoothstep(0.0, 0.03, y) * exp(-max(y, 0.0) * 8) * rays * (0.6 + 0.4 * noise(float3(x * 2 - t * 0.04, 3, 1)));
        c += mix(float3(0.10, 0.95, 0.50), float3(0.55, 0.25, 0.95), smoothstep(0.0, 0.28, y)) * veil * f.extra.w * 0.85;
    }
    if (f.sunColor.w > 0) {
        float a = acos(clamp(toSun, -1.0, 1.0));
        c += f.sunColor.rgb * f.sunDir.w * smoothstep(f.sunColor.w * 1.06, f.sunColor.w * 0.94, a) * 7;
    }
    if (f.zenith.w > 0 && d.y > 0.012) {
        float2 q = d.xz / (d.y + 0.12) * 1.15 + float2(t * f.cloud.w, 0);
        float thick = 0, amount = 0;
        amount = cloud(float3(q, t * 0.012)) + 0.22 * (cloud(float3(q * 3.7, t * 0.02)) - 0.5);
        float low = 0.70 - 0.42 * f.zenith.w;
        thick = smoothstep(low, low + 0.20, amount);
        // A nap felé eső szélük világosabb.
        float lit = saturate((amount - cloud(float3(q + f.sunDir.xz / (f.sunDir.y + 0.3) * 0.14, t * 0.012))) * 3.2 + 0.52);
        float3 body = f.cloud.rgb * (0.42 + 0.35 * lit) + f.sunColor.rgb * f.sunDir.w * lit * lit * (0.42 + 0.9 * pow(saturate(toSun), 5.0));
        c = mix(c, body, thick * smoothstep(0.012, 0.10, d.y) * 0.95);
    }
    return c;
}

vertex Full skyVertex(uint id [[vertex_id]]) {
    float2 p = float2(id == 1 ? 3 : -1, id == 2 ? 3 : -1);
    return { float4(p, 1, 1), float2(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5) };
}
fragment float4 skyFragment(Full in [[stage_in]], constant Frame &f [[buffer(0)]]) {
    float2 q = f.bounds.xy + float2(in.uv.x, 1 - in.uv.y) * f.bounds.zw;
    return float4(skyAt(f, normalize(float3(q, 0) - f.eye.xyz), true), 1);
}

static float3 skyLightAt(constant Frame &f) { return mix(f.horizon.rgb, f.zenith.rgb, 0.5) * (1 - 0.25 * f.zenith.w) + f.cloud.rgb * 0.22 * f.zenith.w; }

// MARK: Táj

static float3 swayed(float3 p, float3 root, float sway, constant Frame &f) {
    if (sway <= 0) return p;
    float h = max(0.0, p.y - root.y), t = f.eye.w;
    float push = sin(t * 1.3 + root.x * 1.7 + root.z) * 0.6 + sin(t * 2.7 + p.x * 2.3 + p.z * 1.9) * 0.4;
    return p + float3(push, 0, push * 0.35) * sway * f.extra.y * h * min(h, 1.5);
}
static Varying body(Vertex v, Instance i, constant Frame &f, float shell) {
    float3 p = v.position.xyz + v.normal.xyz * i.fur.x * shell;
    float4 world = i.model * float4(p, 1);
    world.xyz = swayed(world.xyz, i.model[3].xyz, i.fur.y, f);
    world.y -= i.fur.x * shell * shell * 0.45;
    if (v.material.z > 14.5 && v.material.z < 15.5) {
        // A nyílt víz hullámzása; a partnál elsimul.
        float far = saturate(1 - v.color.w), t = f.eye.w;
        world.y += (sin(world.x * 0.9 + t * 0.9 + world.z * 0.5) + 0.6 * sin(world.x * 0.35 - t * 0.6 + world.z * 1.3)) * v.material.w * far;
    }
    Varying o;
    o.position = f.viewProj * world;
    o.world = world.xyz;
    o.normal = (i.model * float4(v.normal.xyz, 0)).xyz;
    o.local = v.position.xyz;
    o.flatNormal = v.normal.xyz;
    o.color = float4(v.color.rgb * i.tint.rgb, 1);
    o.material = v.material;
    o.glow = v.color.w + i.tint.w;
    o.shell = shell;
    return o;
}
vertex Varying bodyVertex(uint id [[vertex_id]], uint which [[instance_id]], const device Vertex *vertices [[buffer(0)]],
                          const device Instance *instances [[buffer(1)]], constant Frame &f [[buffer(2)]]) {
    return body(vertices[id], instances[which], f, 0);
}
constant int shells = 14;
vertex Varying furVertex(uint id [[vertex_id]], uint which [[instance_id]], const device Vertex *vertices [[buffer(0)]],
                         const device Instance *instances [[buffer(1)]], constant Frame &f [[buffer(2)]]) {
    return body(vertices[id], instances[which / shells], f, float(which % shells + 1) / float(shells));
}
vertex float4 shadowVertex(uint id [[vertex_id]], uint which [[instance_id]], const device Vertex *vertices [[buffer(0)]],
                           const device Instance *instances [[buffer(1)]], constant Frame &f [[buffer(2)]]) {
    float4 world = instances[which].model * vertices[id].position;
    world.xyz = swayed(world.xyz, instances[which].model[3].xyz, instances[which].fur.y, f);
    // A víz nem vet árnyékot.
    if (vertices[id].material.z > 14.5 && vertices[id].material.z < 16.5) world.y -= 100;
    return f.sunProj * world;
}

static float3 hazy(constant Frame &f, float3 c, float3 p) {
    if (f.fog.w <= 0) return c;
    float3 way = p - f.eye.xyz;
    float far = max(0.0, length(way) - 6), toSun = pow(saturate(dot(normalize(way), f.sunDir.xyz)), 8.0);
    float3 air = f.fog.rgb + f.sunColor.rgb * f.sunDir.w * toSun * 0.30;
    return mix(air, c, exp(-far * f.fog.w * exp(-max(0.0, p.y - 2) * 0.03)));
}

static float3 waves(float3 p, float t, float size) {
    float2 q = p.xz * float2(1.0, 1.7) * size;
    float2 a = float2(noise(float3(q * 1.6 + float2(t * 0.35, t * 0.5), 1)), noise(float3(q * 1.6 + float2(t * 0.3, t * 0.45), 8))) - 0.5;
    float2 b = float2(noise(float3(q * 5.1 - float2(t * 0.6, -t * 0.8), 3)), noise(float3(q * 5.1 - float2(t * 0.5, -t * 0.9), 6))) - 0.5;
    return float3(a + b * 0.55, 0);
}

fragment float4 landFragment(Varying in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(0)]], depth2d<float> sunMap [[texture(0)]]) {
    if (in.shell > 0) {
        float3 g = in.local * 520;
        float strand = hash3(floor(g)), thin = length(fract(g) - 0.5);
        if (strand < in.shell * 0.92 || thin > 0.78 - 0.42 * in.shell) discard_fragment();
    }
    float3 p = in.world, v = normalize(f.eye.xyz - p);
    float t = f.eye.w * (f.size.w > 0.5 ? 0.35 : 1.0);
    int kind = int(in.material.z + 0.5);
    float shade = f.sunDir.w > 0 ? lit(sunMap, f.sunProj, p + normalize(in.normal) * 0.02, 0.0009, 0.0011) : 0;
    float3 sun = f.sunColor.rgb * f.sunDir.w;

    if (kind == 15) {
        // Víz: fodrok, az ég tükörképe, naphíd, a part felé átlátszóbb és habos.
        float far = length(p - f.eye.xyz), calm = 1 / (1 + far * 0.035), shallow = in.glow;
        float3 w = waves(p, t, 0.9);
        float3 n = normalize(float3(w.x * 0.55 * calm, 1, w.y * 0.75 * calm));
        float3 r = reflect(-v, n);
        r.y = abs(r.y);
        float fresnel = 0.03 + 0.97 * pow(1 - saturate(dot(n, v)), 5.0);
        float3 deep = in.color.rgb * (0.30 + 0.55 * shade * saturate(f.sunDir.y + 0.35) * f.sunDir.w) * (f.sunColor.rgb * 0.5 + skyAt(f, float3(0, 1, 0), false) * 0.9 + 0.12);
        float net = pow(saturate(1 - abs(noise(p * float3(3.2, 1, 4.4) + float3(t * 0.2, 0, t * 0.3)) - 0.5) * 5), 3.0);
        deep = mix(deep, deep * 1.9 + float3(0.03, 0.10, 0.09) * sun, shallow * (0.5 + 0.5 * net));
        float3 c = mix(deep, skyAt(f, r, false), fresnel * (1 - 0.6 * shallow));
        c += sun * pow(saturate(dot(r, f.sunDir.xyz)), 220.0) * 5 * shade + sun * pow(saturate(dot(r, f.sunDir.xyz)), 24.0) * 0.18;
        // Partot érő habcsíkok, amelyek lassan kifutnak.
        float run = shallow * 5.5 - t * 0.22 + cloud(float3(p.x * 0.9, p.z * 0.4, 2)) * 1.3;
        float line = smoothstep(0.72, 0.98, fract(run)) * smoothstep(0.35, 0.95, shallow);
        float lace = smoothstep(0.40, 0.62, noise(p * float3(9, 1, 13) + float3(0, 0, t * 0.15)) * 0.7 + noise(p * 31) * 0.3);
        c = mix(c, (sun * 0.75 * (0.4 + 0.6 * shade) + skyAt(f, float3(0, 1, 0), false) * 0.8) * 0.95, saturate(line * (0.35 + 0.65 * lace) + smoothstep(0.93, 1.0, shallow) * lace));
        return float4(hazy(f, c, p), 1);
    }
    if (kind == 16) {
        // Vízesés: lefelé futó, széthúzott fátylak.
        float2 q = float2(in.local.x, in.local.y);
        float fall = noise(float3(q.x * 7, q.y * 0.9 + t * 2.6, 1)) * 0.5 + noise(float3(q.x * 23, q.y * 1.9 + t * 3.9, 4)) * 0.32 + noise(float3(q.x * 60, q.y * 3 + t * 5.2, 9)) * 0.18;
        float3 c = mix(in.color.rgb * 0.55, float3(1), smoothstep(0.32, 0.72, fall)) * (sun * (0.25 + 0.5 * shade) + skyLightAt(f) * 0.9);
        return float4(hazy(f, c, p), 1);
    }

    Skin s = skin(in);
    // Vékony levélnek mindkét oldala látszik.
    if (kind == 22 && dot(s.normal, v) < 0) s.normal = -s.normal;
    if (in.shell > 0) s.albedo *= 0.42 + 0.72 * in.shell;
    float3 c = brdf(s, v, f.sunDir.xyz, sun * 3.3) * shade;
    // A levélen átsüt a nap.
    if (kind == 22) c += s.albedo * float3(1.1, 1.25, 0.45) * sun * 0.55 * saturate(dot(-s.normal, f.sunDir.xyz)) * shade + s.albedo * sun * 0.10;
    for (int i = 0; i < 4; i++) {
        float3 d = f.lights[i].place.xyz - p;
        float l = length(d), reach = f.lights[i].place.w;
        if (reach <= 0 || l > reach) continue;
        float fade = 1 - (l / reach) * (l / reach);
        c += brdf(s, v, d / l, f.lights[i].color.rgb * fade * fade * 3 / (0.15 + l * l));
    }
    float3 above = skyLightAt(f), below = f.fog.rgb * 0.30 + sun * 0.10;
    c += s.albedo * (1 - s.metal) * mix(below, above, s.normal.y * 0.5 + 0.5) * 0.95;
    // Lágy derítés a néző felől, hogy ellenfényben se legyen fekete az állatok arca.
    c += s.albedo * saturate(s.normal.z * 0.7 + 0.3) * (f.horizon.rgb * 0.22 + sun * 0.13);
    float3 r = reflect(-v, s.normal), f0 = mix(float3(0.04), s.albedo, s.metal);
    float3 F = f0 + (max(float3(1 - s.rough), f0) - f0) * pow(1 - saturate(dot(s.normal, v)), 5.0);
    if (in.shell == 0 && (s.rough < 0.55 || s.metal > 0.1)) c += (r.y > 0 ? skyAt(f, r, false) : below) * F * (1 - 0.6 * s.rough);
    c += in.color.rgb * s.glow;
    return float4(hazy(f, max(c, 0), p), 1);
}

// MARK: Végső kép

fragment float4 finalFragment(Full in [[stage_in]], constant Frame &f [[buffer(0)]], texture2d<float> image [[texture(0)]], texture2d<float> soft [[texture(1)]],
                              depth2d<float> depth [[texture(2)]]) {
    constexpr sampler exact(address::clamp_to_edge, filter::nearest);
    // A távol lágyabb, így a repülő gyümölcs jól elválik tőle.
    float far = placeOf(f, in.uv, min(depth.sample(exact, in.uv), 0.99999)).z;
    float lod = f.extra.x * smoothstep(-3.0, -26.0, far);
    float3 c = 0;
    float2 e = exp2(lod) * 0.55 / f.size.xy;
    for (int i = 0; i < 4; i++) c += image.sample(smooth, in.uv + e * float2(i & 1 ? 1 : -1, i & 2 ? 1 : -1) * step(0.05, lod), level(max(0.0, lod - 0.4))).rgb / 4;
    c = c * 0.95 + max(soft.sample(smooth, in.uv).rgb - 0.65, 0.0) * 0.20;
    c = pow(film(c * 0.80), 1 / 2.2);
    float2 v = in.uv - 0.5;
    c *= 1 - 0.25 * dot(v, v);
    c += (hash2(floor(in.position.xy)) - 0.5) / 160;
    return float4(c, 1);
}
"""#
