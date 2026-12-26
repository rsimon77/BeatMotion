import SolidKit

/// Az árnyalók közös adatai.
private let frameSource = #"""
constant float nearPlane = 1.0, farPlane = 16.0;
struct Light { float4 place, color; };
struct Frame {
    float4x4 viewProj, sunProj, lampProj;
    float4 eye;         // w: idő
    float4 bounds;      // a kép bal alsó sarka és mérete a z = 0 síkban
    float4 size;        // képpontok; z: ablakok száma, w: 1, ha a mozgás csökkentett
    float4 sunDir;      // a nap felé; w: erősség
    float4 sunColor;
    float4 sky;         // w: napszak 0…3
    float4 horizon;
    float4 lampPlace;   // w: erősség
    float4 lampColor;
    float4 wall, ground;
    float4 fog;         // w: sűrűség
    float4 extra;       // x: hullámzó fényháló, y: habfüggöny 0…1, z: ünneplés, w: lehúzó 0…1
    float4 panes[2];    // bal alsó sarok és méret
    float4 dirty;       // x, y: van-e rács az ablakhoz
    Light lights[4];
};
"""#

/// Futás közben fordul, mint a tenger árnyalói. Menetek: napárnyék, lámpaárnyék, szoba, zugok sötétedése, üveg és homlokzat, végső kép.
let glassShaderSource = solidShaderSource + frameSource + solidPassSource + #"""
// MARK: Hálók

static Varying body(Vertex v, Instance i, constant Frame &f, float shell) {
    float3 p = v.position.xyz + v.normal.xyz * i.fur.x * shell;
    // A szőr kicsit lefelé hajlik.
    float4 world = i.model * float4(p, 1);
    world.y -= i.fur.x * shell * shell * 0.45;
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
                           const device Instance *instances [[buffer(1)]], constant float4x4 &proj [[buffer(2)]]) {
    return proj * (instances[which].model * vertices[id].position);
}

// MARK: Fény

// Két ablaknál a szobában a falköz kimarad (`GlassScene.inward`): ennyivel arrébb látszik a szoba az `i`. ablakban.
static float inward(constant Frame &f, int i) {
    return f.size.z < 1.5 ? 0 : (f.panes[1].x - f.panes[0].x - f.panes[0].z) * (i == 0 ? 0.5 : -0.5);
}

// Mekkora részt lát a pont az ablakból a `d` irányban: így esik be a nap, és így csillan az ablak a fényes tárgyakon.
static float window(constant Frame &f, float3 p, float3 d, float soft) {
    if (d.z <= 0.02) return 0;
    float t = -p.z / d.z;
    if (t < 0) return 0;
    float2 q = p.xy + d.xy * t;
    float s = soft * (0.3 + t), sum = 0;
    for (int i = 0; i < int(f.size.z); i++) {
        float4 r = f.panes[i];
        r.x += inward(f, i);
        float2 a = smoothstep(r.xy - s, r.xy + s, q) * (1 - smoothstep(r.xy + r.zw - s, r.xy + r.zw + s, q));
        sum += a.x * a.y;
    }
    return sum;
}

static float3 skyLight(constant Frame &f) { return mix(f.horizon.rgb, f.sky.rgb, 0.45); }

// Amit egy fényes tárgy maga körül lát: falak, padló, ablak és lámpa.
static float3 around(constant Frame &f, float3 p, float3 r, float rough) {
    float3 low = float3(-4.3, 0, -4.9), high = float3(4.3, 3.2, 0), t3 = max((low - p) / r, (high - p) / r);
    float t = min(t3.x, min(t3.y, t3.z));
    float3 q = p + r * t;
    float bright = 0.20 * f.lampPlace.w + 0.16 * f.sunDir.w + 0.05;
    float3 c = mix(f.wall.rgb, f.ground.rgb, smoothstep(0.10, 0.0, q.y));
    c = mix(c, float3(0.85), smoothstep(3.1, 3.2, q.y));
    // Szekrények, polcok sejtelmes foltjai.
    c *= bright * (0.65 + 0.6 * noise(q * float3(1.7, 2.3, 1.7)));
    c += skyLight(f) * window(f, p, r, 0.03 + rough * 0.5) * 1.5;
    float3 lamp = normalize(f.lampPlace.xyz - p);
    c += f.lampColor.rgb * f.lampPlace.w * pow(saturate(dot(lamp, r)), mix(900.0, 5.0, sqrt(rough))) * mix(7.0, 0.5, sqrt(rough));
    return c;
}

static float netOfLight(float2 p, float t) {
    float2 q = p * 2.6;
    float a = 0;
    for (int i = 0; i < 3; i++) {
        q += float2(sin(q.y * 1.7 + t * 0.6 + i), cos(q.x * 1.6 - t * 0.5 + i * 2)) * 0.5;
        a += abs(sin(q.x + i) + cos(q.y - i));
    }
    return pow(saturate(1.15 - a / 3.4), 3.0) * 3;
}

fragment float4 roomFragment(Varying in [[stage_in]], bool front [[front_facing]], constant Frame &f [[buffer(0)]],
                             depth2d<float> sunMap [[texture(0)]], depth2d<float> lampMap [[texture(1)]]) {
    if (in.shell > 0) {
        // Szálak: a rács minden cellájából egy, a hegye felé vékonyodik.
        float3 g = in.local * 520;
        float strand = hash3(floor(g)), thin = length(fract(g) - 0.5);
        if (strand < in.shell * 0.92 || thin > 0.78 - 0.42 * in.shell) discard_fragment();
    }
    Skin s = skin(in);
    float3 p = in.world, v = normalize(f.eye.xyz - p);
    if (in.shell > 0) s.albedo *= 0.42 + 0.72 * in.shell;
    float open = window(f, p, f.sunDir.xyz, 0.012);
    float3 c = 0;
    if (open > 0 && f.sunDir.w > 0) {
        float shade = lit(sunMap, f.sunProj, p + s.normal * 0.012, 0.0012, 0.0022);
        c += brdf(s, v, f.sunDir.xyz, f.sunColor.rgb * f.sunDir.w * 5.5) * open * shade;
    }
    float3 toLamp = f.lampPlace.xyz - p;
    float away = length(toLamp);
    float shade = lit(lampMap, f.lampProj, p + s.normal * 0.02, 0.0016, 0.006);
    c += brdf(s, v, toLamp / away, f.lampColor.rgb * f.lampPlace.w * 15 / (1 + away * away)) * shade;
    for (int i = 0; i < 4; i++) {
        float3 d = f.lights[i].place.xyz - p;
        float l = length(d), reach = f.lights[i].place.w;
        if (reach <= 0 || l > reach) continue;
        float fade = 1 - (l / reach) * (l / reach);
        c += brdf(s, v, d / l, f.lights[i].color.rgb * fade * fade * 3 / (0.15 + l * l));
    }
    // Szórt fény: az ablakból, a mennyezetről és a padlóról visszaverve.
    float3 toWindow = normalize(float3(clamp(p.x, f.panes[0].x, f.panes[0].x + f.panes[0].z), 1.3, 0.3) - p);
    float near = 1 / (1 + 0.35 * p.z * p.z);
    float3 soft = skyLight(f) * (0.25 + 0.75 * saturate(dot(s.normal, toWindow) * 0.6 + 0.4)) * near * 1.5;
    soft += f.wall.rgb * (0.16 * f.lampPlace.w * f.lampColor.rgb + 0.42 * f.sunDir.w * f.sunColor.rgb) + 0.14 * f.sunDir.w * f.sunColor.rgb;
    // A lámpa fényének a nézőtől visszavert része: este se legyen fekete a tárgyak eleje.
    soft += 0.13 * f.lampColor.rgb * f.lampPlace.w * saturate(s.normal.z * 0.6 + 0.5);
    soft += f.ground.rgb * f.sunColor.rgb * f.sunDir.w * 0.30 * saturate(-s.normal.y * 0.6 + 0.4);
    soft += (0.5 + 0.5 * s.normal.y) * 0.07 * f.lampColor.rgb * f.lampPlace.w;
    c += soft * s.albedo * (1 - s.metal);
    float3 r = reflect(-v, s.normal), f0 = mix(float3(0.04), s.albedo, s.metal);
    float3 F = f0 + (max(float3(1 - s.rough), f0) - f0) * pow(1 - saturate(dot(s.normal, v)), 5.0);
    if (in.shell == 0) c += around(f, p + s.normal * 0.01, r, s.rough) * F * (1 - 0.55 * s.rough);
    if (f.extra.x > 0) c += s.albedo * netOfLight(p.xz + p.y * float2(0.35, 0.2), f.eye.w) * saturate(s.normal.y * 0.7 + 0.4) * f.extra.x * (0.3 + 0.7 * max(f.sunDir.w, 0.4)) * float3(0.6, 0.95, 1.0);
    c += in.color.rgb * s.glow;
    if (f.fog.w > 0) {
        float through = exp(-max(0.0, -p.z) * f.fog.w);
        float beam = 0.75 + 0.5 * smoothstep(0.35, 0.8, noise(float3((p.x + p.y * 0.35) * 1.4, f.eye.w * 0.12, 3)));
        c = mix(f.fog.rgb * (0.55 + 0.2 * p.y) * beam, c, through);
    }
    return float4(max(c, 0), 1);
}

// MARK: Homlokzat

// A ház emeletenként ismétlődik (`Facade.floor`): emelkedéskor a tégla és a fények nem ugranak.
constant float storey = 6.8, courses = 90;

static float3 wrapped(float x, float y, float scale) {
    float a = y / storey * 6.28318, r = storey / 6.28318;
    return float3(x, r * cos(a), r * sin(a)) * scale;
}

static void brickwork(thread Skin &s, Varying in) {
    float3 p = in.local, m = abs(in.flatNormal);
    float2 u = m.y > 0.7 ? p.xz : (m.x > m.z ? p.zy : p.xy);
    float tall = storey / courses, row = floor(u.y / tall), course = fmod(row + courses * 10, courses);
    float2 c = float2(u.x / 0.24 + 0.5 * fmod(course, 2.0), u.y / tall), e = float2(fract(c.x) * 0.24, fract(c.y) * tall);
    float edge = min(min(e.x, 0.24 - e.x), min(e.y, tall - e.y)) + (cloud(wrapped(u.x, u.y, 60)) - 0.5) * 0.004;
    float joint = 1 - smoothstep(0.004, 0.0065, edge);
    float id = hash2(float2(floor(c.x), course));
    float3 albedo = in.color.rgb * (0.62 + 0.62 * id) * (0.72 + 0.5 * cloud(wrapped(u.x, u.y, 28) + id * 9));
    albedo = mix(albedo, float3(0.27, 0.235, 0.20) * (0.7 + 0.5 * noise(wrapped(u.x, u.y, 130))), joint);
    // Kormos, esőverte foltok.
    albedo *= 0.62 + 0.55 * cloud(wrapped(u.x * 1.5, u.y, 0.8) + 3) - 0.12 * smoothstep(0.55, 0.8, noise(wrapped(u.x * 10, u.y, 0.7) + 5));
    s.albedo = albedo;
    s.rough = 0.92;
    float top = smoothstep(0.010, 0.004, tall - e.y), low = smoothstep(0.010, 0.004, e.y);
    float3 bump = float3((smoothstep(0.010, 0.004, 0.24 - e.x) - smoothstep(0.010, 0.004, e.x)) * 0.5, (top - low) * 0.6, 0) * (1 - joint);
    bump += (float3(noise(wrapped(u.x, u.y, 90) + 4), noise(wrapped(u.x, u.y, 90) + 8), 0.5) - 0.5) * 0.35;
    s.normal = normalize(normalize(in.normal) + bump);
}

fragment float4 facadeFragment(Varying in [[stage_in]], constant Frame &f [[buffer(0)]], depth2d<float> sunMap [[texture(0)]]) {
    // A téglát itt rajzoljuk meg, a közös anyagminta helyett.
    bool brick = int(in.material.z + 0.5) == 9;
    Varying plain = in;
    if (brick) plain.material.z = 0;
    Skin s = skin(plain);
    if (brick) brickwork(s, in);
    float3 p = in.world, v = normalize(f.eye.xyz - p);
    // Az emeleten belüli magasság.
    float level = p.y - storey * floor((p.y - 1.25 + storey / 2) / storey);
    // Kint a nap szemből, oldalról jön; a keret és a párkány árnyékot vet a falra.
    float3 l = normalize(float3(f.sunDir.x, f.sunDir.y, max(0.35, f.sunDir.z)));
    float shade = 1;
    for (int i = 0; i < int(f.size.z); i++) {
        float4 r = f.panes[i];
        float2 q = float2(p.x, level) + l.xy / l.z * max(0.0, 0.10 - p.z);
        float2 lowSill = float2(r.x - 0.14, r.y - 0.17), highSill = float2(r.x + r.z + 0.14, r.y - 0.08);
        float2 a = smoothstep(lowSill - 0.02, lowSill + 0.02, q) * (1 - smoothstep(highSill - 0.02, highSill + 0.02, q));
        if (p.z < 0.09 && in.normal.z > 0.5) shade = min(shade, 1 - 0.75 * a.x * a.y);
    }
    float3 c = brdf(s, v, l, f.sunColor.rgb * f.sunDir.w * 3.6) * shade;
    float3 sky = mix(f.horizon.rgb, f.sky.rgb, saturate(s.normal.y * 0.5 + 0.5));
    c += s.albedo * sky * 0.62 * (1 - s.metal);
    // Este az ablakból kiszűrődő fény a kereten és a párkányon.
    for (int i = 0; i < int(f.size.z); i++) {
        float4 r = f.panes[i];
        float2 at = float2(p.x, level), d = max(max(r.xy - at, at - r.xy - r.zw), 0.0);
        c += s.albedo * f.lampColor.rgb * f.lampPlace.w * 0.26 * exp(-length(d) * 3.6) * smoothstep(1.0, 3.0, f.sky.w);
    }
    // A két fali lámpa fénye.
    float2 lamps = float2(f.panes[0].x - 0.92, f.panes[int(f.size.z) - 1].x + f.panes[int(f.size.z) - 1].z + 0.92);
    for (int i = 0; i < 2; i++) c += s.albedo * f.lampColor.rgb * smoothstep(1.6, 3.0, f.sky.w) * 0.9 * exp(-length(float2(p.x, level) - float2(lamps[i], 1.62)) * 2.6);
    float3 r = reflect(-v, s.normal), f0 = mix(float3(0.04), s.albedo, s.metal);
    c += mix(f.horizon.rgb, f.sky.rgb, saturate(r.y)) * (f0 + (1 - f0) * pow(1 - saturate(dot(s.normal, v)), 5.0) * (1 - s.rough)) * (1 - 0.6 * s.rough);
    return float4(c + in.color.rgb * s.glow, 1);
}

// MARK: Teljes képes menetek

vertex Full glassVertex(uint id [[vertex_id]], uint which [[instance_id]], constant Frame &f [[buffer(2)]]) {
    float4 r = f.panes[which];
    float4 c = f.viewProj * float4(r.xy + r.zw * float2(id & 1, id >> 1), 0, 1);
    float2 n = c.xy / c.w;
    return { c, float2(n.x * 0.5 + 0.5, 0.5 - n.y * 0.5) };
}

// MARK: Üveg

// Köbös simítás, hogy a rács pontjai ne látsszanak.
static float4 gridAt(texture2d<float> grid, float2 uv) {
    float2 size = float2(grid.get_width(), grid.get_height()), p = uv * size - 0.5, i = floor(p), t = p - i;
    float2 w0 = (1 - t) * (1 - t) * (1 - t) / 6, w1 = (4 - 6 * t * t + 3 * t * t * t) / 6, w3 = t * t * t / 6, w2 = 1 - w0 - w1 - w3;
    float2 a = w0 + w1, b = w2 + w3, pa = (i - 0.5 + w1 / a) / size, pb = (i + 1.5 + w3 / b) / size;
    return grid.sample(smooth, pa) * a.x * a.y + grid.sample(smooth, float2(pb.x, pa.y)) * b.x * a.y
         + grid.sample(smooth, float2(pa.x, pb.y)) * a.x * b.y + grid.sample(smooth, pb) * b.x * b.y;
}

// Buborékok egy méretben: x, y lejtés, z perem, w fényfolt.
static float4 bubbles(float2 p, float size, float t) {
    float2 q = p / size, i = floor(q), g = q - i;
    float best = 9, second = 9;
    float2 way = 0, id = 0;
    for (int y = -1; y <= 1; y++) for (int x = -1; x <= 1; x++) {
        float2 c = float2(x, y), h = pair(i + c), d = c + 0.5 + (h - 0.5) * 0.78 - g;
        // Lassan megnő, aztán újra kicsiben kezdi.
        float life = 0.82 + 0.18 * sin(t * (0.25 + 0.3 * h.x) + h.y * 6.28);
        float l = length(d) / life;
        if (l < best) { second = best; best = l; way = d; id = h; } else second = min(second, l);
    }
    float edge = second - best;
    float rim = 1 - smoothstep(0.02, 0.24, edge);
    float spot = smoothstep(0.20, 0.05, length(way + float2(-0.17, 0.19))) * (0.5 + 0.5 * id.x);
    return float4(-way * smoothstep(0.02, 0.4, edge), rim, spot);
}

// Az utca az üvegen: ég felhőkkel, napkorong, szemközti háztetők, este kivilágított ablakokkal. És néha átúszik egy léghajó.
static float3 street(constant Frame &f, float3 p, float2 bend) {
    float3 d = normalize(float3(p.xy - f.eye.xy + bend * 3, -f.eye.z));
    d.z = -d.z;
    float2 q = p.xy + d.xy / d.z * 16;
    q.y -= 1.0;
    float t = f.size.w > 0.5 ? f.eye.w * 0.3 : f.eye.w, evening = smoothstep(1.8, 3.0, f.sky.w);
    float3 c = mix(f.horizon.rgb * 1.15, f.sky.rgb, saturate(q.y / 9));
    float puff = cloud(float3(q * float2(0.30, 0.62) + float2(t * 0.035, 0), t * 0.012));
    c = mix(c, mix(f.horizon.rgb, float3(1), 0.55) * (1.25 - evening), smoothstep(0.50, 0.72, puff) * smoothstep(0.4, 2.5, q.y) * 0.85);
    float2 sun = q - float2(-4.6, 5.4);
    c += f.sunColor.rgb * f.sunDir.w * (3.2 * smoothstep(0.55, 0.42, length(sun)) + 0.55 * exp(-dot(sun, sun) * 0.18));
    // Léghajó: percenként egyszer halad át, propellerrel és szalaggal.
    float trip = fmod(t + 12, 46.0) / 26.0;
    float2 ship = q - float2(mix(-10.0, 10.0, trip), 4.5 + 0.25 * sin(t * 0.7));
    float hull = length(ship / float2(1.55, 0.62));
    float3 paintwork = mix(float3(0.95, 0.24, 0.20), float3(0.98, 0.93, 0.82), step(0.0, sin(ship.x * 5.2)));
    c = mix(c, paintwork * (0.5 + 0.6 * saturate(ship.y + 0.6)) * (1.1 - 0.7 * evening), smoothstep(1.03, 0.97, hull));
    c = mix(c, float3(0.30, 0.20, 0.14), smoothstep(0.03, 0.0, max(abs(ship.x) - 0.42, abs(ship.y + 0.78) - 0.15)));
    // Háztetők.
    for (int layer = 0; layer < 2; layer++) {
        float wide = layer == 0 ? 2.1 : 2.9, x = q.x + layer * 1.3, id = floor(x / wide), h = hash2(float2(id, 5 + layer));
        float2 l = float2(fract(x / wide) * wide - wide / 2, q.y);
        float top = (layer == 0 ? 2.1 : 0.9) + h * 1.3;
        top += h > 0.45 ? max(0.0, 0.75 - abs(l.x) * 0.9) : 0.0;
        top = max(top, abs(l.x - 0.55) < 0.13 ? top + 0.42 : 0.0);
        float in = smoothstep(0.16, -0.16, l.y - top);
        float3 wall = mix(float3(0.42, 0.24, 0.20), float3(0.50, 0.45, 0.38), hash2(float2(id, 9 + layer))) * (layer == 0 ? 0.75 : 0.5);
        wall *= mix(f.horizon.rgb * 0.9 + f.sunColor.rgb * f.sunDir.w * 0.5, float3(0.05, 0.06, 0.12), evening);
        float2 w = float2(l.x / 0.52, (l.y - 0.1) / 0.68), g = abs(fract(w) - 0.5);
        float pane = layer == 1 ? 0 : smoothstep(0.38, 0.16, g.x) * smoothstep(0.42, 0.18, g.y) * smoothstep(-0.4, -0.8, l.y - top) * smoothstep(0.6, 1.4, l.y);
        float lamp = step(0.62, hash3(float3(floor(w), id + layer * 40)));
        wall = mix(wall, mix(wall * 1.25 + f.sky.rgb * 0.08, float3(1.5, 0.95, 0.4) * lamp, evening), pane * 0.8);
        c = mix(c, wall, in);
    }
    return c;
}

static float3 through(texture2d<float> room, float2 uv, float2 bend, float haze) {
    float lod = haze * 5.2;
    if (lod < 0.05) return room.sample(smooth, uv + bend).rgb;
    float3 c = 0;
    float r = exp2(lod) / float(room.get_height()) * 0.8, aspect = float(room.get_height()) / float(room.get_width());
    for (int i = 0; i < 8; i++) {
        float a = i * 2.39996 + 0.4, s = sqrt((i + 0.5) / 8.0) * r;
        c += room.sample(smooth, uv + bend + float2(cos(a) * aspect, sin(a)) * s, level(max(0.0, lod - 1.0))).rgb;
    }
    return c / 8;
}

fragment float4 glassFragment(Full in [[stage_in]], constant Frame &f [[buffer(0)]],
                              texture2d<float> room [[texture(0)]], texture2d<float> one [[texture(1)]], texture2d<float> two [[texture(2)]]) {
    float2 q = f.bounds.xy + float2(in.uv.x, 1 - in.uv.y) * f.bounds.zw;
    int pane = f.size.z > 1.5 && q.x > (f.panes[0].x + f.panes[0].z + f.panes[1].x) / 2 ? 1 : 0;
    float4 r = f.panes[pane];
    float2 g = (q - r.xy) / r.zw, e = 0.012 / r.zw;
    float t = f.eye.w * (f.size.w > 0.5 ? 0.35 : 1.0);
    float4 cell = 0;
    float2 slope = 0;
    if (f.dirty[pane] > 0.5) {
        // Finoman egyenetlen szél, hogy a folt határa ne legyen kiszámítható.
        float2 rough = (float2(noise(float3(q * 34, 1)), noise(float3(q * 34, 5))) - 0.5) * 0.013 / r.zw;
        texture2d<float> grid = pane == 0 ? one : two;
        cell = gridAt(grid, g + rough);
        float2 right = gridAt(grid, g + rough + float2(e.x, 0)).zw, up = gridAt(grid, g + rough + float2(0, e.y)).zw;
        slope = float2(dot(right - cell.zw, float2(1, 0.6)), dot(up - cell.zw, float2(1, 0.6)));
    }
    // Habfüggöny a szobaváltáshoz: felülről lefut, aztán a lehúzó balról jobbra elviszi.
    float drop = f.extra.y * 1.25 - 0.10 + 0.05 * sin(g.x * 17 + t) + 0.03 * sin(g.x * 41);
    float cover = f.extra.y <= 0 ? 0 : smoothstep(0.0, 0.05, drop - (1 - g.y));
    float blade = f.extra.w * 1.2 - 0.1 + 0.03 * (g.y - 0.5);
    float wiped = f.extra.w <= 0 ? 0 : smoothstep(0.0, 0.006, blade - g.x);
    cover *= 1 - wiped;
    cell.z = max(cell.z, cover);

    float dirt = cell.x * (1 - cell.y), foam = saturate(cell.z), water = saturate(cell.w);
    // A por szemcséi, leszáradt esőcsíkok, a sarkokban vastagabb kosz.
    float grit = noise(float3(q * 210, 3)) * 0.6 + noise(float3(q * 95, 8)) * 0.4;
    float streak = smoothstep(0.45, 0.8, noise(float3(q.x * 34, q.y * 1.6, 2)));
    float2 side = min(g, 1 - g) * r.zw;
    float corner = exp(-min(side.x, side.y) * 9);
    float dust = saturate(dirt * (0.60 + 0.30 * grit + 0.22 * streak + 0.35 * corner));

    float wet = smoothstep(0.03, 0.3, water);
    float2 ripple = (float2(noise(float3(q * 46 + float2(0, t * 0.5), 1)), noise(float3(q * 46 + float2(0, t * 0.5), 6))) - 0.5) * wet;
    float2 bend = -slope * 0.010 + ripple * 0.012;
    float haze = saturate(dust * 0.95 + foam * 0.75);
    float3 c = through(room, in.uv + float2(inward(f, pane) / f.bounds.z, 0), float2(bend.x, -bend.y), haze);

    // Napfény az ablak síkjában: ettől látszik a por és a hab.
    float3 day = skyLight(f) * 0.62 + f.sunColor.rgb * f.sunDir.w * 0.55 + f.lampColor.rgb * f.lampPlace.w * 0.10;
    float grey = dot(c, float3(0.3, 0.59, 0.11));
    c = mix(c, float3(grey), dust * 0.5);
    float3 dirtColor = mix(float3(0.42, 0.36, 0.27), float3(0.30, 0.27, 0.22), grit) * day;
    c = mix(c, dirtColor, dust * 0.66);

    // Tükröződés: a koszos és habos üveg nem tükröz, a tiszta igen.
    float3 look = normalize(float3(q, 0) - f.eye.xyz);
    float grazing = pow(1 - abs(look.z), 2.0);
    float clear = (1 - saturate(dust * 1.6)) * (1 - foam);
    // Fent az ég tükröződik erősebben, lent a szoba látszik.
    float mirror = (0.045 + 0.085 * smoothstep(0.35, 1.0, g.y) + 0.75 * grazing) * clear;
    float2 wobble = float2(sin(q.y * 2.1 + 1) * 0.004, sin(q.x * 1.7) * 0.004) + ripple * 0.05 - slope * 0.05;
    float3 outside = street(f, float3(q, 0), wobble);
    // A sötét szoba előtt erősebben látszik, mint a világos előtt.
    c = c * (1 - mirror) + outside * mirror * (1.35 - 0.55 * saturate(grey * 1.6));
    // Ferde fénypászma, mint a frissen mosott üvegen.
    float band = fract((q.x * 0.8 + q.y * 0.55 - r.x) * 0.36 + 0.12);
    c += day * clear * 0.030 * (smoothstep(0.10, 0.13, band) * smoothstep(0.30, 0.27, band) + 0.6 * smoothstep(0.34, 0.35, band) * smoothstep(0.40, 0.39, band));

    // Víz csillanása.
    float3 n = normalize(float3(-slope * 0.8 + ripple * 1.6, 1));
    float3 h = normalize(float3(-0.45, 0.62, 0.65));
    c += day * wet * pow(saturate(dot(n, h)), 28.0) * 1.6;

    if (foam > 0.01) {
        float2 slide = q + float2(0, t * 0.010);
        float4 big = bubbles(slide, 0.030, t), mid = bubbles(slide + 3.1, 0.0125, t * 1.3), fine = bubbles(slide + 8.7, 0.0058, t);
        float patchy = cloud(float3(slide * 9, 1));
        float bigShare = smoothstep(0.48, 0.62, patchy);
        float2 tilt = mix(mid.xy, big.xy, bigShare) + fine.xy * 0.35 - slope * 1.6;
        float rim = mix(mid.z, big.z, bigShare) * 0.75 + fine.z * 0.35, spot = max(mid.w, big.w * bigShare);
        float3 fn = normalize(float3(tilt * 1.7, 1));
        float light = 0.62 + 0.5 * saturate(dot(fn, normalize(float3(-0.4, 0.7, 0.6)))) - 0.18 * rim;
        float3 film = 0.5 + 0.5 * cos(6.283 * (float3(0.0, 0.33, 0.67) + tilt.x * 0.9 + tilt.y * 0.7 + patchy * 2));
        float3 suds = float3(0.93, 0.97, 1.0) * light * day * 1.25 + film * day * 0.10 * bigShare + day * spot * 0.9;
        // Vékony habnál külön buborékok látszanak, vastagnál összefüggő hab.
        float thick = smoothstep(0.10, 0.85, foam + (rim - 0.45) * 0.35 + (patchy - 0.5) * 0.4);
        c = mix(c, suds, thick * (0.70 + 0.22 * rim));
    }
    // A függönyt elvivő lehúzó.
    if (f.extra.w > 0 && f.extra.w < 1) {
        float x = (g.x - blade) * r.z;
        float rubber = smoothstep(0.014, 0.010, abs(x)), metal = smoothstep(0.040, 0.036, abs(x - 0.045));
        c = mix(c, float3(0.62, 0.66, 0.72) * day * (0.8 + 1.2 * smoothstep(0.02, 0.0, abs(x - 0.035))), metal);
        c = mix(c, float3(0.02), rubber);
    }
    // A keret árnyéka az üveg szélén.
    c *= 0.55 + 0.45 * smoothstep(0.0, 0.07, min(min(side.x, r.w - q.y + r.y), side.y + 0.03));
    return float4(c, 1);
}

// MARK: Cseppek

struct Drop { float4 position [[position]]; float2 local; float2 uv [[flat]]; float2 world [[flat]]; int pane [[flat]]; };
vertex Drop dropVertex(uint id [[vertex_id]], uint which [[instance_id]], const device float4 *drops [[buffer(0)]], constant Frame &f [[buffer(2)]]) {
    // A csepp fölött rövid vizes nyom húzódik.
    float2 l = float2(float(id & 1) * 3.6 - 1.8, float(id >> 1) * 10.6 - 1.8);
    // Tévén is látszódjon: a legkisebb csepp is néhány képpont.
    float2 p = drops[which].xy + l * (0.0065 + drops[which].z * 1.15);
    float4 c = f.viewProj * float4(p, 0.001, 1), m = f.viewProj * float4(drops[which].xy, 0, 1);
    int pane = f.size.z > 1.5 && drops[which].x > (f.panes[0].x + f.panes[0].z + f.panes[1].x) / 2 ? 1 : 0;
    return { c, l, float2(m.x / m.w * 0.5 + 0.5 + inward(f, pane) / f.bounds.z, 0.5 - m.y / m.w * 0.5), drops[which].xy, pane };
}
fragment float4 dropFragment(Drop in [[stage_in]], constant Frame &f [[buffer(0)]], texture2d<float> room [[texture(0)]],
                             texture2d<float> one [[texture(1)]], texture2d<float> two [[texture(2)]]) {
    float2 l = in.local;
    // Könnycsepp: fölfelé kissé megnyúlik.
    float2 head = float2(l.x, l.y / (1 + 0.55 * saturate(l.y)));
    float d = length(head);
    float up = saturate((l.y - 1.0) / 7.6);
    float wiggle = 0.22 * sin(l.y * 1.3 + in.world.x * 90);
    float width = 0.50 * (1 - up);
    float tail = l.y > 0.8 ? smoothstep(width, width * 0.4, abs(l.x - wiggle * up * 2)) * (1 - up) : 0;
    float body_ = smoothstep(1.04, 0.90, d);
    if (body_ <= 0 && tail <= 0) discard_fragment();
    // A habon lefutó csepp világos marad.
    float4 r = f.panes[in.pane];
    float2 g = (in.world - r.xy) / r.zw;
    float foam = f.dirty[in.pane] > 0.5 ? saturate((in.pane == 0 ? one : two).sample(smooth, g).z) : 0.0;
    float3 day = skyLight(f) + f.sunColor.rgb * f.sunDir.w * 0.4;
    float3 milk = float3(0.62, 0.74, 0.90) * day;
    float shine = body_ > 0 ? 1.0 : 0.0;
    float3 n = normalize(float3(head, sqrt(max(0.05, 1 - d * d))));
    // Lencse: fejjel lefelé mutatja a szobát, a pereme sötét, az alja világos.
    float3 c = room.sample(smooth, in.uv + float2(-head.x, head.y) * float2(0.05, 0.09), level(2)).rgb;
    c = mix(c, milk, foam * 0.85);
    c = c * (1.30 - 0.90 * pow(saturate(d), 3.0)) + day * 0.55 * saturate(-n.y) * d;
    c += day * (pow(saturate(dot(n, normalize(float3(-0.5, 0.65, 0.6)))), 24.0) * 2.6 + 0.9 * smoothstep(0.24, 0.08, length(head - float2(-0.34, 0.38))));
    float3 wet = mix(room.sample(smooth, in.uv + float2((l.x - wiggle) * 0.012, 0), level(1)).rgb, milk, foam * 0.85) * 1.1
        + day * 0.45 * smoothstep(0.30, 0.0, abs(l.x - wiggle * up * 2 + 0.2));
    float a = body_, b = tail * 0.75 * (1 - a);
    // A csepp alatt halvány árnyék.
    float shade = smoothstep(1.5, 0.9, length(head - float2(0.28, -0.42))) * 0.35 * (1 - a - b);
    return float4(c * a * shine + wet * b, a + b + shade);
}

// MARK: Végső kép

fragment float4 finalFragment(Full in [[stage_in]], constant Frame &f [[buffer(0)]], texture2d<float> image [[texture(0)]], texture2d<float> soft [[texture(1)]]) {
    float3 c = image.sample(smooth, in.uv).rgb;
    c = c * 0.94 + max(soft.sample(smooth, in.uv).rgb - 0.55, 0.0) * 0.16;
    c = film(c * 0.80);
    c = pow(c, 1 / 2.2);
    float2 v = in.uv - 0.5;
    c *= 1 - 0.28 * dot(v, v);
    // Álló szemcse: a lágy átmenetek ne csíkozódjanak.
    c += (hash2(floor(in.position.xy)) - 0.5) / 160;
    return float4(c, 1);
}
"""#
