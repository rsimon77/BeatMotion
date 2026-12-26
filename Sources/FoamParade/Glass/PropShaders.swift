/// Az üvegre simuló rajzok (foltok, vetett árnyékok) és az előtte mozgó tárgyak árnyalói; a `glassShaderSource` után fűzve.
let propShaderSource = #"""
// MARK: Az ablak előtti tárgyak

static float3 frontLight(constant Frame &f) {
    float3 day = skyLight(f) * 0.62 + f.sunColor.rgb * f.sunDir.w * 0.55 + f.lampColor.rgb * f.lampPlace.w * 0.22;
    // Este is jól látsszon, amit a kezében tart.
    return max(day, float3(0.50, 0.48, 0.52));
}

vertex Varying propVertex(uint id [[vertex_id]], uint which [[instance_id]], const device Vertex *vertices [[buffer(0)]],
                          const device Instance *instances [[buffer(1)]], constant Frame &f [[buffer(2)]]) {
    Vertex v = vertices[id];
    Instance i = instances[which];
    float3 p = v.position.xyz;
    p.y += i.fur.x * sqrt(saturate((p.z - 0.004) / 0.050));
    p.x += i.fur.y * saturate((-0.030 - p.y) / 0.050);
    v.position = float4(p, 1);
    Instance plain = i;
    plain.fur = 0;
    Varying o = body(v, plain, f, 0);
    // Mindig a homlokzat előtt, egymáshoz képest a sorrend megmarad.
    o.position.z *= 0.1;
    return o;
}

fragment float4 propFragment(Varying in [[stage_in]], constant Frame &f [[buffer(0)]]) {
    Skin s = skin(in);
    float3 v = normalize(f.eye.xyz - in.world), day = frontLight(f);
    float3 key = normalize(float3(-0.48, 0.62, 0.62));
    float3 c = brdf(s, v, key, day * 2.7);
    c += s.albedo * day * (0.46 + 0.20 * s.normal.y) * (1 - 0.7 * s.metal);
    // Peremfény a jobb alsó oldalról, mint az animációs filmekben.
    float rim = pow(1 - saturate(dot(s.normal, v)), 3.0);
    c += skyLight(f) * rim * (0.35 + 0.35 * saturate(dot(s.normal, float3(0.8, -0.3, 0.3))));
    c += around(f, in.world, reflect(-v, s.normal), s.rough) * mix(float3(0.04), s.albedo, s.metal) * (1 - s.rough) * 1.4;
    return float4(c + in.color.rgb * s.glow, 1);
}

// MARK: Rajzok az üvegen

struct Decal { float4 quad, a, b; };
struct Spot { float4 position [[position]]; float2 world; uint which [[flat]]; };

vertex Spot decalVertex(uint id [[vertex_id]], uint which [[instance_id]], const device Decal *decals [[buffer(0)]], constant Frame &f [[buffer(2)]]) {
    float4 r = decals[which].quad;
    float2 p = mix(r.xy, r.zw, float2(id & 1, id >> 1));
    return { f.viewProj * float4(p, 0, 1), p, which };
}

static float segment(float2 p, float2 a, float2 b) {
    float2 d = b - a;
    return length(p - a - d * saturate(dot(p - a, d) / max(1e-6, dot(d, d))));
}
static float roundBox(float2 p, float2 extent, float r) {
    float2 d = abs(p) - extent + r;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - r;
}
static float fill(float d) { return saturate(0.5 - d / max(fwidth(d), 1e-5)); }
static float smin(float a, float b, float k) {
    float h = saturate(0.5 + 0.5 * (b - a) / k);
    return mix(b, a, h) - k * h * (1 - h);
}
/// Rétegezés előre szorzott színnel.
static float4 over(float4 top, float4 bottom) { return top + bottom * (1 - top.a); }
static float4 paint(float3 color, float a) { return float4(color * a, a); }

// Sár és madárpötty: a körvonal negatív belül. `R` a folt sugara.
static float splat(float2 q, float R, float seed, bool mud) {
    float a = atan2(q.y, q.x);
    float2 ring = float2(cos(a), sin(a));
    float rad = R * (mud ? 0.66 + 0.46 * noise(float3(ring * 2.6, seed)) + 0.07 * sin(a * 9 + seed)
                         : 0.50 + 0.46 * pow(noise(float3(ring * 4.2, seed)), 2.0) + 0.20 * pow(saturate(sin(a * 8 + seed * 3)), 3.0));
    float d = length(q * float2(1, mud ? 1.12 : 1.05)) - rad;
    for (int i = 0; i < 7; i++) {
        float2 h = pair(float2(i, seed));
        float w = i * 0.898 + h.x;
        float2 c = float2(cos(w), sin(w)) * R * (1.02 + 0.36 * h.y);
        d = min(d, length(q - c) - R * (0.05 + 0.13 * h.x));
    }
    // Lefolyt csurgás, a végén kövérebb cseppel.
    for (int i = 0; i < (mud ? 3 : 1); i++) {
        float x = R * (mud ? -0.42 + 0.42 * i : 0.14), low = -R * (mud ? 1.02 + 0.3 * hash2(float2(i, seed)) : 1.50);
        float drip = min(segment(q, float2(x, -R * 0.3), float2(x, low)) - R * (mud ? 0.075 : 0.10), length(q - float2(x, low)) - R * (mud ? 0.12 : 0.17));
        d = smin(d, drip, R * 0.16);
    }
    return d;
}

static float mudHeight(float2 q, float R, float seed) {
    float d = splat(q, R, seed, true);
    return sqrt(saturate(-d / (R * 0.34))) * (0.75 + 0.55 * cloud(float3(q * 34, seed)));
}

/// Ami a kopásból megmarad: foltokban fogy, a közepe a legtovább tart.
static float kept(float2 q, float R, float progress, float seed) {
    float w = noise(float3(q * 34, seed + 3)) * 0.62 + noise(float3(q * 90, seed)) * 0.38;
    float thick = saturate(1 - length(q) / R);
    return smoothstep(-0.05, 0.05, w + 0.35 * thick - (progress * 1.60 - 0.18));
}

static float4 mudStain(float2 q, float progress, float seed, float3 day) {
    float R = 0.12, d = splat(q, R, seed, true), keep = kept(q, R, progress, seed);
    float a = fill(d) * keep;
    float shadow = smoothstep(0.012, -0.006, splat(q + float2(-0.011, 0.017), R, seed, true)) * keep * 0.45;
    float h = mudHeight(q, R, seed), e = 0.004;
    float3 n = normalize(float3(h - mudHeight(q + float2(e, 0), R, seed), h - mudHeight(q + float2(0, e), R, seed), 0.34));
    float3 key = normalize(float3(-0.48, 0.62, 0.62));
    float3 mud = mix(float3(0.085, 0.040, 0.014), float3(0.26, 0.135, 0.046), cloud(float3(q * 24, seed + 9)));
    mud = mix(mud, float3(0.40, 0.25, 0.11), smoothstep(0.72, 0.85, noise(float3(q * 120, seed))) * 0.7);
    float3 c = mud * day * (0.55 + 1.25 * saturate(dot(n, key)));
    c += day * pow(saturate(dot(n, normalize(key + float3(0, 0, 1)))), 34.0) * 0.85;
    // Nedves, sötét perem.
    c *= 0.6 + 0.4 * smoothstep(0.0, -0.018, d);
    float4 out = over(paint(c, a), paint(float3(0), shadow));
    // Félig ledörzsölve barna maszat marad körülötte.
    float smear = sin(3.14159 * progress) * smoothstep(R * 1.35, R * 0.2, length(q * float2(0.8, 1.25))) * smoothstep(0.30, 0.75, noise(float3(q.x * 18, q.y * 95, seed))) * 0.55;
    return over(out, paint(float3(0.20, 0.11, 0.045) * day, smear)) * (1 - smoothstep(0.9, 1.0, progress));
}

static float4 droppingStain(float2 q, float progress, float seed, float3 day) {
    float R = 0.12, d = splat(q, R, seed, false), keep = kept(q, R, progress, seed);
    float a = fill(d) * keep;
    float shadow = smoothstep(0.010, -0.005, splat(q + float2(-0.008, 0.012), R, seed, false)) * keep * 0.42;
    float3 c = mix(float3(0.88, 0.86, 0.74), float3(0.62, 0.63, 0.45), smoothstep(0.45, 0.75, cloud(float3(q * 38, seed))));
    // Sötét, zöldes mag és egy barnás folt: a fehér habon is feltűnő.
    float core = length((q - float2(-0.012, 0.012)) * float2(1, 1.2)) - R * 0.34 - 0.014 * (noise(float3(q * 70, seed)) - 0.5) * 2;
    c = mix(c, mix(float3(0.05, 0.08, 0.015), float3(0.22, 0.28, 0.07), smoothstep(-0.03, 0.035, q.y - q.x * 0.6) * noise(float3(q * 90, seed + 4)) * 1.6), fill(core));
    c = mix(c, float3(0.16, 0.09, 0.03), fill(length(q - float2(0.020, -0.012)) - R * 0.15));
    // Határozott, sötét körvonal.
    c = mix(c, float3(0.13, 0.13, 0.085), smoothstep(-0.010, -0.004, d));
    float3 lit = c * day * 1.25 + day * fill(length(q - float2(-0.032, 0.034)) - 0.009) * 0.9;
    return over(paint(lit, a), paint(float3(0), shadow)) * (1 - smoothstep(0.9, 1.0, progress));
}

/// `corner`: a sarok a folt közepéhez képest.
static float4 webStain(float2 q, float2 corner, float progress, float seed, float3 day) {
    float2 s = float2(corner.x < 0 ? 1.0 : -1.0, corner.y < 0 ? 1.0 : -1.0), p = (q - corner) * s;
    float r = length(p), th = atan2(max(p.y, 0.0), max(p.x, 0.0));
    const float first = 0.03, step_ = (1.5708 - 0.06) / 5;
    float at = clamp((th - first) / step_, 0.0, 4.999), k = floor(at), in_ = at - k;
    // Küllők, mindegyik más hosszú.
    float spoke = 1;
    for (int i = 0; i < 6; i++) {
        float a = first + step_ * i, long_ = 0.40 + 0.09 * hash2(float2(i, seed));
        spoke = min(spoke, segment(p, float2(0), float2(cos(a), sin(a)) * long_));
    }
    // Körszálak, a küllők között a sarok felé belógva.
    float sag = 1 - 0.14 * sin(3.14159 * in_), ring = 1;
    for (int i = 0; i < 6; i++) {
        float radius = 0.055 + 0.062 * i + 0.010 * (hash2(float2(k + i * 7, seed)) - 0.5);
        ring = min(ring, abs(r - radius * sag));
    }
    float line = min(spoke, ring * 1.1);
    float torn = smoothstep(progress * 1.35 - 0.20, progress * 1.35 - 0.05, noise(float3(p * 24, seed)));
    float silk = fill(line - 0.0030) * torn, halo = smoothstep(0.015, 0.002, line) * 0.80 * torn;
    float4 out = over(paint(float3(0.94, 0.96, 1.0) * max(day, float3(0.75)), silk), paint(float3(0.04, 0.06, 0.11), halo));
    // Harmatcseppek.
    for (int i = 0; i < 7; i++) {
        float2 h = pair(float2(i, seed + 2));
        float ki = floor(h.x * 5), a = first + step_ * ki, radius = 0.055 + 0.062 * floor(h.y * 5);
        float2 c = float2(cos(a), sin(a)) * radius;
        float dew = length(p - c) - 0.0075;
        out = over(paint(float3(0.75, 0.90, 1.0) * day * 1.4 + fill(length(p - c - float2(-0.002, 0.002) * s) - 0.0028), fill(dew) * torn), out);
    }
    // A pók: fonalon lóg a folt közepén; suhintásra leesik.
    float2 m = (q - float2(0, -0.14 * progress * progress)) / 1.2;
    float there = 1 - smoothstep(0.55, 0.95, progress);
    float strand = fill(segment(q, corner, m * 1.2 + float2(0, 0.012)) - 0.0022);
    out = over(paint(float3(0.9, 0.93, 1.0) * day, strand * there), out);
    float legs = 1;
    for (int side = -1; side <= 1; side += 2) {
        for (int i = 0; i < 4; i++) {
            float y = 0.014 - 0.013 * i;
            float2 root = float2(side * 0.018, y - 0.006), knee = float2(side * (0.052 + 0.006 * (i % 2)), y + 0.030 - 0.012 * i), foot = float2(side * (0.074 - 0.003 * i), y - 0.004 - 0.012 * i);
            legs = min(legs, min(segment(m, root, knee), segment(m, knee, foot)));
        }
    }
    float belly = length((m - float2(0, 0.008)) * float2(1, 0.95)) - 0.037, head = length(m - float2(0, -0.030)) - 0.027;
    float body_ = min(min(belly, head), legs - 0.0050);
    float3 dark = float3(0.035, 0.018, 0.055) * (1 + day);
    out = over(paint(float3(0.92, 0.94, 1.0) * day, fill(body_ - 0.006) * there * 0.85), out);
    float3 skin = dark + day * 0.30 * pow(saturate(1 - length(m - float2(-0.014, 0.024)) / 0.030), 2.0) + float3(0.20, 0.02, 0.02) * day * fill(length((m - float2(0, 0.012)) * float2(1.4, 1)) - 0.012);
    out = over(paint(skin, fill(body_) * there), out);
    for (int side = -1; side <= 1; side += 2) {
        float2 eye = m - float2(side * 0.0115, -0.028);
        out = over(paint(float3(1) * max(day, float3(0.8)), fill(length(eye) - 0.0112) * there), out);
        out = over(paint(float3(0.01), fill(length(eye - float2(0, -0.002)) - 0.0058) * there), out);
        out = over(paint(float3(1), fill(length(eye - float2(-0.0025, 0.0015)) - 0.0022) * there), out);
    }
    out = over(paint(float3(0.9, 0.35, 0.40) * day, fill(abs(length(m - float2(0, -0.036)) - 0.009) - 0.0018) * step(m.y, -0.041) * there), out);
    return out * (1 - smoothstep(0.9, 1.0, progress));
}

static float star(float2 p, float r, float inner) {
    float a = atan2(p.x, p.y), k = 6.28318 / 5;
    a = abs(fmod(a + k / 2 + 6.28318, k) - k / 2);
    float2 q = length(p) * float2(cos(a), sin(a)), A = float2(r, 0), B = float2(cos(k / 2), sin(k / 2)) * r * inner;
    float2 e = B - A;
    float d = length(q - A - e * saturate(dot(q - A, e) / dot(e, e)));
    return (e.x * (q.y - A.y) - e.y * (q.x - A.x)) > 0 ? -d : d;
}

/// A matrica rajza: mosolygó csillag napsugaras, türkiz körben, fehér szegéllyel.
static float3 art(float2 q, float R) {
    float r = length(q), a = atan2(q.y, q.x);
    float3 c = mix(float3(0.02, 0.55, 0.75), float3(0.04, 0.22, 0.70), smoothstep(0.02, R, r));
    c = mix(c, float3(0.10, 0.70, 0.85), smoothstep(-0.15, 0.15, sin(a * 12)) * 0.6);
    for (int i = 0; i < 5; i++) {
        float w = 1.5708 + 0.628 + i * 1.2566;
        c = mix(c, float3(0.95, 0.12, 0.45), fill(length(q - float2(cos(w), sin(w)) * R * 0.66) - R * 0.085));
    }
    float2 m = q - float2(0, -0.004);
    float s = star(m, R * 0.80, 0.52) - 0.008;
    c = mix(c, float3(0.75, 0.22, 0.01), fill(s - 0.008));
    c = mix(c, mix(float3(1.0, 0.55, 0.01), float3(1.0, 0.86, 0.06), smoothstep(-0.07, 0.07, m.y - m.x)), fill(s));
    for (int side = -1; side <= 1; side += 2) {
        float2 eye = m - float2(side * 0.022, 0.012);
        c = mix(c, float3(0.04, 0.015, 0.01), fill(length(eye * float2(1.25, 1)) - 0.0145));
        c = mix(c, float3(1.2), fill(length(eye - float2(-0.003, 0.006)) - 0.0048));
        c = mix(c, float3(1.0, 0.18, 0.15), fill(length((m - float2(side * 0.038, -0.012)) * float2(1, 1.5)) - 0.012) * 0.8);
    }
    float mouth = max(length(m - float2(0, -0.012)) - 0.026, m.y + 0.014);
    c = mix(c, float3(0.20, 0.01, 0.01), fill(mouth));
    c = mix(c, float3(0.95, 0.20, 0.22), fill(max(mouth + 0.003, length(m - float2(0, -0.040)) - 0.016)));
    return mix(c, float3(0.92, 0.93, 0.95), fill(R - 0.016 - r));
}

static float4 stickerStain(float2 q, float2 peel, float progress, float time, float3 day) {
    float R = 0.14;
    float2 u = length(peel) > 0.1 ? normalize(peel) : float2(1, 0), corner = -u * R;
    float t = dot(q - corner, u), fold = 0.054 + progress * (2 * R - 0.054), length_ = min(fold, 0.065);
    float3 light = day * 1.12;
    // Ami még rajta van az üvegen.
    float stuck = max(length(q) - R, fold - t);
    float4 out = paint(art(q, R) * light, fill(stuck));
    out = over(out, paint(float3(0), smoothstep(0.014, -0.004, max(length(q - float2(0.008, -0.012)) - R, fold - t)) * 0.30));
    // Halvány ragasztónyom a leválasztott helyen.
    out = over(out, paint(float3(0.75, 0.78, 0.85) * light, fill(max(length(q) - R, t - fold)) * 0.10 * step(0.07, progress)));
    // A visszahajtott fül: a leválasztott rész tükörképe, a fehér hátoldalával.
    float2 mirrored = q + u * 2 * (fold - t);
    float back = max(max(length(mirrored) - R, fold - t), t - fold - length_);
    float flapShadow = smoothstep(0.022, -0.006, max(max(length(q + u * 2 * (fold - t) - float2(0.0, 0.016)) - R, fold - 0.012 - t), t - fold - length_ - 0.016));
    out = over(paint(float3(0), flapShadow * 0.38), out);
    float k = saturate((t - fold) / max(length_, 0.001));
    float3 paper = mix(float3(0.93, 0.90, 0.80), art(mirrored, R), 0.08) * light * (0.62 + 0.55 * sin(k * 2.4 + 0.25));
    paper = mix(paper, float3(0.20, 0.17, 0.14) * light, smoothstep(-0.006, -0.001, back));
    out = over(paint(paper, fill(back)), out);
    out *= 1 - smoothstep(0.88, 1.0, progress);
    // Nagy nyíl a saroknál, a húzás irányába; finoman előre-hátra mozog.
    float2 v = float2(-u.y, u.x), a = float2(dot(q - corner, u), dot(q - corner, v));
    float x = a.x - (fold - 0.066) - 0.010 * sin(time * 3.2);
    float shaft = roundBox(float2(x + 0.125, a.y), float2(0.055, 0.021), 0.012);
    float tip = max(max(-(x + 0.078), (x * 0.66 + abs(a.y) * 0.75) - 0.0), abs(a.y) - 0.062);
    float arrow = min(shaft, tip);
    float fade = 1 - smoothstep(0.20, 0.75, progress);
    float4 sign_ = paint(float3(0), smoothstep(0.016, -0.004, arrow + 0.004) * 0.35);
    sign_ = over(paint(float3(0.015, 0.03, 0.13), fill(arrow - 0.012)), sign_);
    sign_ = over(paint(float3(1.0, 0.98, 0.9) * max(day, float3(0.8)), fill(arrow - 0.004)), sign_);
    sign_ = over(paint(mix(float3(1.0, 0.16, 0.02), float3(1.0, 0.62, 0.02), saturate(a.y * 14 + 0.5)) * max(day, float3(0.8)), fill(arrow + 0.004)), sign_);
    return over(sign_ * fade, out);
}

/// A szerszám lágy árnyéka az üvegen; elemelve messzebb és halványabb.
static float toolShadow(float2 q, int kind, float2 way, float width, float raised) {
    float2 off = mix(float2(0.024, -0.036), float2(0.085, -0.115), raised);
    float2 p = q - off;
    float d;
    if (kind == 4) {
        d = roundBox(p, float2(width * 0.50, width * 0.32), width * 0.14);
    } else if (kind == 6) {
        d = roundBox(p, float2(width * 0.52, width * 0.26), width * 0.24);
    } else {
        float2 l = float2(p.x * way.y - p.y * way.x, dot(p, way));
        d = roundBox(l - float2(0, 0.012), float2(width / 2 + 0.01, 0.022), 0.012);
        if (kind == 5) {
            d = min(d, segment(l, float2(0), float2(0, 0.24)) - 0.024);
        } else {
            float at = min(0.32, width * 0.28);
            d = min(d, segment(l, float2(-at - 0.09, 0.165), float2(at + 0.09, 0.165)) - 0.028);
            d = min(d, segment(float2(abs(l.x), l.y), float2(at, 0), float2(at, 0.165)) - 0.012);
        }
    }
    float soft = mix(0.022, 0.065, raised);
    return smoothstep(soft, -soft, d) * mix(0.46, 0.26, raised);
}

fragment float4 decalFragment(Spot in [[stage_in]], constant Frame &f [[buffer(0)]], const device Decal *decals [[buffer(1)]]) {
    Decal d = decals[in.which];
    int kind = int(d.a.z + 0.5);
    float2 q = in.world - d.a.xy;
    // A foltok a házzal süllyednek; az állvány deszkája eltakarja őket (`f.dirty.z` az emelkedés).
    if (kind < 4 && in.world.y - f.dirty.z < -0.10) discard_fragment();
    float3 day = frontLight(f);
    float progress = d.a.w, time = f.size.w > 0.5 ? 0.0 : f.eye.w;
    switch (kind) {
    case 0: return mudStain(q, progress, d.b.x, day);
    case 1: return webStain(q, d.b.xy, progress, d.b.z, day);
    case 2: return droppingStain(q, progress, d.b.x, day);
    case 3: return stickerStain(q, d.b.xy, progress, time, day);
    case 8: {
        // Pedál alatti árnyék, kiemelve lágy arany udvarral.
        float2 e = q * float2(1, 2.3);
        float glow = d.b.x * smoothstep(0.45, 0.20, length(e)) * 0.85;
        float shade = smoothstep(0.32, 0.12, length((q - float2(0, -0.05)) * float2(0.85, 3.2))) * 0.5;
        return over(float4(float3(1.0, 0.55, 0.04) * glow * 1.5, glow * 0.55), paint(float3(0), shade));
    }
    case 9: return paint(float3(0), smoothstep(0.24, 0.05, length((q - float2(0.05, -0.05)) * float2(1, 0.85))) * 0.35);
    default: return paint(float3(0), toolShadow(q, kind, d.b.xy, d.b.z, progress));
    }
}
"""#
