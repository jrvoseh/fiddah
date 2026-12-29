import SwiftUI
import WebKit
import AVFoundation
import AVKit
import MetalKit
import CoreImage
import Photos
import ImageIO

@main
struct FiddaApp: App {
    @StateObject private var settings = Settings()
    var body: some Scene {
        WindowGroup {
            CameraScreen()
                .environmentObject(settings)
                .preferredColorScheme(.dark)
        }
    }
}

// MARK: - Language and settings

func isArabic() -> Bool { UserDefaults.standard.object(forKey: "arabic") as? Bool ?? true }
func L(_ ar: String, _ en: String) -> String { isArabic() ? ar : en }

let filmArabic: [String: String] = [
    "Provia": "بروفيا", "Velvia": "فيلفيا", "Astia": "أستيا", "Classic Chrome": "كلاسيك كروم",
    "Classic Neg": "كلاسيك نيج", "Eterna": "إتيرنا", "Acros": "أكروس", "Amman 640T": "عمّان 640T",
    "Petra Blue": "بترا الأزرق", "Wadi Red": "رم الأحمر", "Golden 200": "ذهبي 200",
    "Portrait 400": "بورتريه 400", "Street 400": "شارع 400", "CCD 2003": "ديجيتال 2003",
    "D Classic": "ديجيتال كلاسيك", "Cyber Shot": "سايبر", "Pocket Flash": "فلاش الجيب",
    "Super 8": "سوبر 8", "Ruby 2009": "الحمرا 2009", "8mm Mono": "8 ملم أبيض وأسود", "VHS 90s": "فيديو التسعينات",
    "DV Cam": "كاميرا DV", "Instant": "فوري", "Instant Cool": "فوري بارد", "Toy Cam": "كاميرا لعبة",
    "Teal Orange": "تركواز وبرتقالي", "Noir": "نوار", "Bleach": "باهت سينمائي", "Neon Night": "ليل النيون"
]
let groupEnglish: [String: String] = [
    "فيلم": "Film", "ديجيتال قديم": "Old Digital", "8mm و VHS": "8mm & VHS", "فوري": "Instant", "سينما": "Cinema"
]
func filmTitle(_ name: String) -> String { isArabic() ? (filmArabic[name] ?? name) : name }
func groupTitle(_ name: String) -> String { isArabic() ? name : (groupEnglish[name] ?? name) }

func color(_ hex: String) -> Color {
    let value = UInt64(hex, radix: 16) ?? 0
    return Color(red: Double((value >> 16) & 255) / 255,
                 green: Double((value >> 8) & 255) / 255,
                 blue: Double(value & 255) / 255)
}

func hexString(_ value: Color) -> String {
    var r: CGFloat = 0
    var g: CGFloat = 0
    var b: CGFloat = 0
    var a: CGFloat = 0
    UIColor(value).getRed(&r, green: &g, blue: &b, alpha: &a)
    func byte(_ c: CGFloat) -> Int { Int((min(max(c, 0), 1) * 255).rounded()) }
    return String(format: "%02X%02X%02X", byte(r), byte(g), byte(b))
}

func stored<T>(_ key: String, _ fallback: T) -> T { UserDefaults.standard.object(forKey: key) as? T ?? fallback }
func keep(_ value: Any, _ key: String) { UserDefaults.standard.set(value, forKey: key) }

final class Settings: ObservableObject {
    @Published var arabic: Bool = stored("arabic", true) { didSet { keep(arabic, "arabic") } }
    @Published var accent: String = stored("accent", "E8CF9A") { didSet { keep(accent, "accent") } }
    @Published var background: String = stored("background", "17130F") { didSet { keep(background, "background") } }
    @Published var text: String = stored("text", "FFFFFF") { didSet { keep(text, "text") } }
    @Published var shutterColor: String = stored("shutterColor", "FFFFFF") { didSet { keep(shutterColor, "shutterColor") } }
    @Published var layout: Int = stored("layout", 0) { didSet { keep(layout, "layout") } }
    @Published var corner: Double = stored("corner", 20.0) { didSet { keep(corner, "corner") } }
    @Published var grid: Bool = stored("grid", false) { didSet { keep(grid, "grid") } }
    @Published var mirror: Bool = stored("mirror", true) { didSet { keep(mirror, "mirror") } }
    @Published var volumeShutter: Bool = stored("volumeShutter", true) { didSet { keep(volumeShutter, "volumeShutter") } }
    @Published var haptics: Bool = stored("haptics", true) { didSet { keep(haptics, "haptics") } }
    @Published var timer: Int = stored("timer", 0) { didSet { keep(timer, "timer") } }
    @Published var use4K: Bool = stored("use4K", true) { didSet { keep(use4K, "use4K") } }
    @Published var fps: Int = stored("fps", 30) { didSet { keep(fps, "fps") } }
    @Published var album: String = stored("album", "") { didSet { keep(album, "album") } }
    @Published var favorites: [String] = stored("favorites", [String]()) { didSet { keep(favorites, "favorites") } }

    var tint: Color { color(accent) }
    var back: Color { color(background) }
    var ink: Color { color(text) }

    func toggleFavorite(_ name: String) {
        if let i = favorites.firstIndex(of: name) { favorites.remove(at: i) } else { favorites.append(name) }
    }
}

// MARK: - Film simulations

struct Film {
    let name: String
    var wb: [Float] = [1, 1, 1]
    var sat: Float = 1
    var con: Float = 1
    var tint: [Float] = [0, 0, 0]
    var htint: [Float] = [0, 0, 0]
    var hs: [Float] = [1, 1, 1]
    var mono = false
    var red = false
    var halation: Float = 0.15
    var group = "فيلم"
    var fade: Float = 0
    var vignette: Float = 0
    var leak: Float = 0
    var soft: Float = 0
    var shift: Float = 0
    var lines = false
    var stamp = false
    var border = false
}

let groups = ["فيلم", "ديجيتال قديم", "8mm و VHS", "فوري", "سينما"]

let films: [Film] = [
    Film(name: "Provia", sat: 1.08, con: 1.05),
    Film(name: "Velvia", sat: 1.38, con: 1.22, tint: [0.008, -0.006, 0.012], hs: [1.08, 1.1, 1.12]),
    Film(name: "Astia", sat: 1.1, con: 0.9, htint: [0.012, 0, -0.004], hs: [0.94, 1.04, 1.06]),
    Film(name: "Classic Chrome", sat: 0.74, con: 1.12, tint: [-0.01, 0.008, 0.012], htint: [0.008, 0.003, -0.014], hs: [0.88, 0.9, 0.82]),
    Film(name: "Classic Neg", sat: 0.92, con: 1.2, tint: [-0.018, 0.016, 0.018], htint: [0.026, 0, -0.014], hs: [1.08, 0.78, 0.95]),
    Film(name: "Eterna", sat: 0.72, con: 0.8, tint: [-0.006, 0.006, 0.016]),
    Film(name: "Acros", con: 1.12, mono: true),
    Film(name: "Amman 640T", wb: [1.22, 1, 0.74], sat: 1.05, tint: [0, 0.01, 0.025], halation: 0.55),
    Film(name: "Petra Blue", wb: [0.9, 1, 1.2], sat: 1.15, tint: [-0.015, 0.005, 0.06], halation: 0.9),
    Film(name: "Wadi Red", sat: 1.1, tint: [0.02, 0, -0.01], red: true, halation: 0.45),
    Film(name: "Golden 200", wb: [1.12, 1, 0.86], sat: 1.15, con: 1.05, htint: [0.02, 0.008, -0.02], vignette: 0.5),
    Film(name: "Portrait 400", sat: 0.95, con: 0.88, htint: [0.015, 0.004, -0.008], hs: [0.92, 1, 1], fade: 0.03),
    Film(name: "Street 400", con: 1.3, mono: true, vignette: 0.8),

    Film(name: "Ruby 2009", wb: [1.0, 0.77, 0.54], sat: 1.06, con: 0.8, tint: [0.02, 0.012, 0.004], htint: [0.085, -0.04, -0.11], halation: 0.3, group: "ديجيتال قديم", vignette: 0.9, soft: 0.5),
    Film(name: "CCD 2003", sat: 1.18, con: 1.15, tint: [-0.01, 0, 0.02], halation: 0.6, group: "ديجيتال قديم", soft: 0.6, shift: 0.5, stamp: true),
    Film(name: "D Classic", wb: [1.05, 1, 0.95], sat: 1.05, con: 1.1, group: "ديجيتال قديم", vignette: 0.6, soft: 0.4, stamp: true),
    Film(name: "Cyber Shot", wb: [0.93, 1, 1.1], sat: 1.25, con: 1.12, halation: 0.8, group: "ديجيتال قديم", soft: 0.8),
    Film(name: "Pocket Flash", sat: 1.1, con: 1.3, halation: 0.3, group: "ديجيتال قديم", vignette: 1.4, stamp: true),

    Film(name: "Super 8", wb: [1.15, 1, 0.82], sat: 1.1, con: 1.1, halation: 0.6, group: "8mm و VHS", fade: 0.07, vignette: 1.6, leak: 0.7, soft: 1.2),
    Film(name: "8mm Mono", con: 1.2, mono: true, group: "8mm و VHS", fade: 0.06, vignette: 1.6, soft: 1),
    Film(name: "VHS 90s", sat: 1.3, con: 0.95, group: "8mm و VHS", fade: 0.08, soft: 1.6, shift: 2.2, lines: true, stamp: true),
    Film(name: "DV Cam", wb: [0.95, 1, 1.07], sat: 0.95, group: "8mm و VHS", soft: 0.8, shift: 1, lines: true, stamp: true),

    Film(name: "Instant", wb: [1.06, 1, 0.94], sat: 0.95, con: 0.92, tint: [0, 0.01, 0.03], group: "فوري", fade: 0.08, vignette: 0.5, soft: 0.5, border: true),
    Film(name: "Instant Cool", wb: [0.92, 1, 1.08], sat: 0.85, con: 0.95, group: "فوري", fade: 0.1, border: true),
    Film(name: "Toy Cam", sat: 1.35, con: 1.2, tint: [0.02, 0.01, -0.01], group: "فوري", vignette: 2, leak: 1, soft: 0.6),

    Film(name: "Teal Orange", sat: 1.1, con: 1.12, tint: [-0.03, 0.012, 0.045], htint: [0.04, 0.004, -0.035], halation: 0.4, group: "سينما"),
    Film(name: "Noir", con: 1.45, mono: true, halation: 0.5, group: "سينما", vignette: 1.2),
    Film(name: "Bleach", sat: 0.45, con: 1.4, halation: 0.3, group: "سينما"),
    Film(name: "Neon Night", wb: [1.1, 0.96, 1.08], sat: 1.3, con: 1.1, tint: [0.005, -0.01, 0.05], halation: 1.1, group: "سينما")
]

struct Look {
    var halation: Float = 1
    var grain: Float = 1
    var bloom: Float = 1
    var contrast: Float = 1
    var saturation: Float = 1
    var film: Film = films[0]
}

/// Silver-halide crystals per pixel and layer for each film: fewer crystals means coarser grain
let filmCrystals: [String: Float] = [
    "Provia": 220, "Velvia": 300, "Astia": 220, "Classic Chrome": 220, "Classic Neg": 120, "Eterna": 200,
    "Acros": 240, "Amman 640T": 150, "Petra Blue": 120, "Wadi Red": 100, "Golden 200": 130,
    "Portrait 400": 180, "Street 400": 90, "CCD 2003": 200, "D Classic": 200, "Ruby 2009": 260, "Cyber Shot": 220,
    "Pocket Flash": 150, "Super 8": 60, "8mm Mono": 55, "VHS 90s": 110, "DV Cam": 150, "Instant": 130,
    "Instant Cool": 130, "Toy Cam": 90, "Teal Orange": 200, "Noir": 90, "Bleach": 100, "Neon Night": 120
]

// MARK: - Film engine (Metal)

/// Compiled on the phone when the app starts
let filmKernels = #"""
#include <metal_stdlib>
using namespace metal;

struct Params { float4 wbEv; float4 tintCon; float4 htintSat; float4 hsFade; float4 grain; float4 glow; };

// ---- core (plain math, shared by all kernels) ----
static inline float toLinear(float c) { return c <= 0.04045f ? c / 12.92f : pow((c + 0.055f) / 1.055f, 2.4f); }
static inline float3 toLinear3(float3 c) { return float3(toLinear(c.x), toLinear(c.y), toLinear(c.z)); }

static inline float hashNoise(float2 p, float k) {
    float3 q = fract(float3(p.x, p.y, p.x) * 0.1031f + k * 0.013f);
    q += dot(q, float3(q.y, q.z, q.x) + 33.33f);
    return fract((q.x + q.y) * q.z);
}
static inline float valueNoise(float2 p, float k) {
    float2 i = floor(p);
    float2 f = p - i;
    float a = hashNoise(i, k);
    float b = hashNoise(i + float2(1.0f, 0.0f), k);
    float c = hashNoise(i + float2(0.0f, 1.0f), k);
    float d = hashNoise(i + float2(1.0f, 1.0f), k);
    float2 u = f * f * (3.0f - 2.0f * f);
    float v = mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
    float2 w = (1.0f - u) * (1.0f - u) + u * u;
    return (v - 0.5f) * 3.46f / sqrt(w.x * w.y);
}
// characteristic curve, grain in the negative, then the scan
static inline float developLayer(float H, float layer, float2 pos, float con, float amount, float crystals, float cell, float seed) {
    float x = log2(max(H, 0.00001f) / 0.18f);
    float p = 1.0f / (1.0f + exp(-1.1f * (x - 0.15f)));
    float2 q = pos / cell;
    float n = 0.68f * valueNoise(q, seed + layer)
            + 0.45f * valueNoise(q * 1.9f + 7.0f, seed + layer + 31.0f)
            + 0.30f * valueNoise(q * 0.55f + 13.0f, seed + layer + 57.0f);
    p = clamp(p + amount * sqrt(p * (1.0f - p) / crystals) * n, 0.0015f, 0.999f);
    float s = log(p / (1.0f - p)) / 1.1f + 0.15f;
    float z = 0.15f + (1.0f - con) * 0.16f;
    return 1.0f / (1.0f + exp(-1.1f * con * (s - z)));
}
static inline float3 filmPixel(float3 encoded, float halo, float2 pos, Params u) {
    float3 lin = toLinear3(encoded) * u.wbEv.xyz;
    // halation (red-orange) and a soft neutral bloom, added to the exposure
    lin += halo * u.glow.x * float3(1.0f, 0.24f, 0.06f) + float3(halo * u.glow.y * 0.3f);
    lin *= exp2(u.wbEv.w);
    float r = 0.94f * lin.x + 0.05f * lin.y + 0.01f * lin.z;
    float g = 0.03f * lin.x + 0.94f * lin.y + 0.03f * lin.z;
    float b = 0.01f * lin.x + 0.05f * lin.y + 0.94f * lin.z;
    float con = u.tintCon.w;
    float amount = u.grain.x, crystals = u.grain.y, cell = u.grain.z, seed = u.grain.w;
    float mode = u.glow.z;
    float3 c;
    if (mode > 0.5f && mode < 1.5f) {
        float y = developLayer(0.28f * r + 0.45f * g + 0.27f * b, 1.0f, pos, con, amount, crystals, cell, seed);
        c = float3(y, y, y);
    } else {
        if (mode > 1.5f) {
            float nr = 0.95f * r + 0.35f * g;
            float ng = 0.55f * g + 0.04f * r;
            float nb = 0.14f * b + 0.03f * g;
            r = nr; g = ng; b = nb;
        }
        c = float3(developLayer(r, 1.0f, pos, con, amount, crystals, cell, seed),
                   developLayer(g, 2.0f, pos, con, amount, crystals, cell, seed),
                   developLayer(b, 3.0f, pos, con, amount, crystals, cell, seed));
        float y = dot(c, float3(0.3f, 0.59f, 0.11f));
        float3 d = c - y;
        float3 w = max(d, float3(0.0f, 0.0f, 0.0f));
        w /= max(w.x + w.y + w.z, 0.0001f);
        c = clamp(float3(y, y, y) + d * u.htintSat.w * dot(w, u.hsFade.xyz), float3(0.0f, 0.0f, 0.0f), float3(1.0f, 1.0f, 1.0f));
    }
    c += u.tintCon.xyz * (1.0f - c) * (1.0f - c) + u.htintSat.xyz * c * c * (1.5f - c);
    c = clamp(c, float3(0.0f, 0.0f, 0.0f), float3(1.0f, 1.0f, 1.0f));
    return float3(u.hsFade.w, u.hsFade.w, u.hsFade.w) + (1.0f - u.hsFade.w) * c;
}
static inline float brightness(float3 encoded) {
    float3 l = toLinear3(encoded);
    float t = clamp((max(l.x, max(l.y, l.z)) - 0.5f) / 0.45f, 0.0f, 1.0f);
    return t * t * (3.0f - 2.0f * t);
}
// ---- end core ----

kernel void highlights(texture2d<float, access::sample> input [[texture(0)]],
                       texture2d<float, access::write> output [[texture(1)]],
                       uint2 id [[thread_position_in_grid]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 size = float2(output.get_width(), output.get_height());
    float total = 0.0f;
    for (int y = 0; y < 3; y++) {
        for (int x = 0; x < 3; x++) {
            float2 uv = (float2(id) + (float2(x, y) + 0.5f) / 3.0f) / size;
            total += brightness(input.sample(s, uv).xyz);
        }
    }
    output.write(float4(total / 9.0f, 0.0f, 0.0f, 1.0f), id);
}

kernel void blur(texture2d<float, access::sample> input [[texture(0)]],
                 texture2d<float, access::write> output [[texture(1)]],
                 constant float2 &step [[buffer(0)]],
                 uint2 id [[thread_position_in_grid]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 size = float2(output.get_width(), output.get_height());
    float2 uv = (float2(id) + 0.5f) / size;
    float total = 0.0f, weight = 0.0f;
    for (int i = -8; i <= 8; i++) {
        float g = exp(-float(i * i) / 24.0f);
        total += g * input.sample(s, uv + step * float(i)).x;
        weight += g;
    }
    output.write(float4(total / weight, 0.0f, 0.0f, 1.0f), id);
}

kernel void film(texture2d<float, access::read> input [[texture(0)]],
                 texture2d<float, access::write> output [[texture(1)]],
                 texture2d<float, access::sample> glow [[texture(2)]],
                 constant Params &u [[buffer(0)]],
                 uint2 id [[thread_position_in_grid]]) {
    constexpr sampler s(filter::linear, address::clamp_to_edge);
    float2 uv = (float2(id) + 0.5f) / float2(output.get_width(), output.get_height());
    float3 c = filmPixel(input.read(id).xyz, glow.sample(s, uv).x, float2(id), u);
    output.write(float4(c, 1.0f), id);
}

// ---- PRO: physical grain (inhomogeneous Boolean model, Monte Carlo) ----
struct GrainParams { float4 shape; uint4 job; };   // shape: radius, sigma, strength, mono. job: samples, seed, first row

static inline uint nextRandom(thread uint &state) {
    state = state * 747796405u + 2891336453u;
    uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
    return (word >> 22u) ^ word;
}
static inline float nextFloat(thread uint &state) { return float(nextRandom(state) >> 8) / 16777216.0f; }

kernel void grains(texture2d<float, access::read> input [[texture(0)]],
                   texture2d<float, access::write> output [[texture(1)]],
                   constant GrainParams &u [[buffer(0)]],
                   uint2 gid [[thread_position_in_grid]]) {
    uint2 id = uint2(gid.x, gid.y + u.job.z);
    float radius = u.shape.x, sigma = u.shape.y, strength = u.shape.z;
    bool mono = u.shape.w > 0.5f;
    uint samples = u.job.x;
    float3 tone = input.read(id).xyz;
    float3 covered = float3(0.0f);
    int2 limit = int2(input.get_width() - 1, input.get_height() - 1);
    int layers = mono ? 1 : 3;
    for (int layer = 0; layer < layers; layer++) {
        float hits = 0.0f;
        uint jitter = u.job.y + 977u * uint(layer);
        for (uint k = 0; k < samples; k++) {
            float a = nextFloat(jitter), b = nextFloat(jitter);
            float len = sigma * sqrt(-2.0f * log(max(a, 1e-6f)));
            float2 q = float2(id) + 0.5f + len * float2(cos(6.2831853f * b), sin(6.2831853f * b));
            int2 low = int2(floor((q - radius) / radius));
            int2 high = int2(floor((q + radius) / radius));
            bool hit = false;
            for (int cy = low.y; cy <= high.y && !hit; cy++) {
                for (int cx = low.x; cx <= high.x && !hit; cx++) {
                    int2 at = clamp(int2((float2(cx, cy) + 0.5f) * radius), int2(0), limit);
                    float density = min(input.read(uint2(at))[layer], 0.985f);
                    if (density <= 0.0f) continue;
                    float mean = -log(1.0f - density) * 0.31830989f;
                    uint state = (uint(cx) * 1597334677u) ^ (uint(cy) * 3812015801u) ^ (u.job.y + uint(layer) * 2654435761u);
                    nextRandom(state);
                    float term = exp(-mean), sum = term, pick = nextFloat(state);
                    int count = 0;
                    while (pick > sum && count < 12) { count++; term *= mean / float(count); sum += term; }
                    for (int g = 0; g < count; g++) {
                        float gx = nextFloat(state), gy = nextFloat(state);
                        float2 delta = (float2(cx, cy) + float2(gx, gy)) * radius - q;
                        if (dot(delta, delta) <= radius * radius) { hit = true; break; }
                    }
                }
            }
            if (hit) hits += 1.0f;
        }
        covered[layer] = hits / float(samples);
    }
    if (mono) covered = float3(covered.x);
    // mostly shared between the dye layers, and quieter in deep shadows
    float3 noise = covered - tone;
    noise = mix(noise, float3((noise.x + noise.y + noise.z) / 3.0f), 0.55f);
    float light = smoothstep(0.0f, 0.22f, dot(tone, float3(0.3f, 0.59f, 0.11f)));
    float3 result = tone + noise * strength * (0.35f + 0.65f * light);
    output.write(float4(clamp(result, 0.0f, 1.0f), 1.0f), id);
}
"""#

struct FilmParams {
    var wbEv: SIMD4<Float>
    var tintCon: SIMD4<Float>
    var htintSat: SIMD4<Float>
    var hsFade: SIMD4<Float>
    var grain: SIMD4<Float>
    var glow: SIMD4<Float>
}

struct GrainParams {
    var shape: SIMD4<Float>
    var job: SIMD4<UInt32>
}

private struct FilmPipelines {
    let device: MTLDevice
    let highlights: MTLComputePipelineState
    let blur: MTLComputePipelineState
    let film: MTLComputePipelineState
    let grains: MTLComputePipelineState

    static var failure = ""

    static let shared: FilmPipelines? = {
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        do {
            let library = try device.makeLibrary(source: filmKernels, options: nil)
            func pipeline(_ name: String) throws -> MTLComputePipelineState {
                guard let function = library.makeFunction(name: name) else {
                    throw NSError(domain: "fidda", code: 1, userInfo: [NSLocalizedDescriptionKey: "missing " + name])
                }
                return try device.makeComputePipelineState(function: function)
            }
            return FilmPipelines(device: device, highlights: try pipeline("highlights"),
                                 blur: try pipeline("blur"), film: try pipeline("film"),
                                 grains: try pipeline("grains"))
        } catch {
            failure = String(describing: error)
            return nil
        }
    }()
}

/// Every pixel goes through the film curve, the grain and the halation on the GPU.
/// Each user (preview, video, photo) owns one engine and calls it from one thread at a time.
final class FilmEngine {
    private struct Buffers {
        let input: MTLTexture
        let output: MTLTexture
        let glowA: MTLTexture
        let glowB: MTLTexture
    }

    static var failure: String {
        _ = FilmPipelines.shared
        return FilmPipelines.failure
    }

    private let commands = FilmPipelines.shared?.device.makeCommandQueue()
    private lazy var context: CIContext? = commands.map { CIContext(mtlCommandQueue: $0) }
    private var ring: [Buffers] = []
    private var next = 0
    private var lastOutput: MTLTexture?
    private let capacity: Int

    init(capacity: Int = 3) { self.capacity = capacity }

    private func buffers(width: Int, height: Int, device: MTLDevice) -> Buffers? {
        if let first = ring.first, first.input.width != width || first.input.height != height {
            ring = []
            next = 0
        }
        if ring.count == capacity {
            next = (next + 1) % capacity
            return ring[next]
        }
        func texture(_ w: Int, _ h: Int, _ format: MTLPixelFormat) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: false)
            d.usage = [.shaderRead, .shaderWrite, .renderTarget]
            return device.makeTexture(descriptor: d)
        }
        let gw = max(width / 6, 1)
        let gh = max(height / 6, 1)
        guard let input = texture(width, height, .rgba8Unorm),
              let output = texture(width, height, .rgba8Unorm),
              let glowA = texture(gw, gh, .rgba16Float),
              let glowB = texture(gw, gh, .rgba16Float) else { return nil }
        let made = Buffers(input: input, output: output, glowA: glowA, glowB: glowB)
        ring.append(made)
        next = ring.count - 1
        return made
    }

    func develop(_ image: CIImage, _ look: Look) -> CIImage {
        lastOutput = nil
        let extent = image.extent
        let width = Int(extent.width)
        let height = Int(extent.height)
        guard width > 8, height > 8,
              let pipes = FilmPipelines.shared,
              let context = context,
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let set = buffers(width: width, height: height, device: pipes.device),
              let command = commands?.makeCommandBuffer() else { return image }

        let moved = image.transformed(by: CGAffineTransform(translationX: -extent.minX, y: -extent.minY))
        context.render(moved, to: set.input, commandBuffer: command,
                       bounds: CGRect(x: 0, y: 0, width: width, height: height), colorSpace: space)

        guard let encoder = command.makeComputeCommandEncoder() else { return image }
        func run(_ pipeline: MTLComputePipelineState, _ target: MTLTexture) {
            let w = pipeline.threadExecutionWidth
            let h = max(pipeline.maxTotalThreadsPerThreadgroup / w, 1)
            encoder.dispatchThreads(MTLSize(width: target.width, height: target.height, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: w, height: h, depth: 1))
        }

        encoder.setComputePipelineState(pipes.highlights)
        encoder.setTexture(set.input, index: 0)
        encoder.setTexture(set.glowA, index: 1)
        run(pipes.highlights, set.glowA)

        let longSide = Float(max(width, height))
        let reach = max(longSide * 0.00046, 0.5)
        encoder.setComputePipelineState(pipes.blur)
        for pass in 0..<4 {
            let across = pass % 2 == 0
            let from = across ? set.glowA : set.glowB
            let to = across ? set.glowB : set.glowA
            var step = across ? SIMD2<Float>(reach / Float(from.width), 0) : SIMD2<Float>(0, reach / Float(from.height))
            encoder.setTexture(from, index: 0)
            encoder.setTexture(to, index: 1)
            encoder.setBytes(&step, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)
            run(pipes.blur, to)
        }

        let film = look.film
        let mode: Float = film.mono ? 1 : (film.red ? 2 : 0)
        let halation = min(film.halation * look.halation * 1.15, 3)
        var params = FilmParams(
            wbEv: SIMD4<Float>(film.wb[0], film.wb[1], film.wb[2], 0),
            tintCon: SIMD4<Float>(film.tint[0], film.tint[1], film.tint[2], film.con * look.contrast),
            htintSat: SIMD4<Float>(film.htint[0], film.htint[1], film.htint[2], film.sat * look.saturation),
            hsFade: SIMD4<Float>(film.hs[0], film.hs[1], film.hs[2], film.fade),
            grain: SIMD4<Float>(look.grain, filmCrystals[film.name] ?? 150, max(longSide / 1800, 1), Float.random(in: 0...100)),
            glow: SIMD4<Float>(halation, 0.1 * look.bloom, mode, 0))

        encoder.setComputePipelineState(pipes.film)
        encoder.setTexture(set.input, index: 0)
        encoder.setTexture(set.output, index: 1)
        encoder.setTexture(set.glowA, index: 2)
        encoder.setBytes(&params, length: MemoryLayout<FilmParams>.stride, index: 0)
        run(pipes.film, set.output)
        encoder.endEncoding()
        command.commit()
        command.waitUntilCompleted()

        guard command.status == .completed,
              let result = CIImage(mtlTexture: set.output, options: [.colorSpace: space]) else { return image }
        lastOutput = set.output
        return result.transformed(by: CGAffineTransform(translationX: extent.minX, y: extent.minY))
    }

    /// PRO: throws silver grains of real size onto every pixel of every colour layer
    /// and measures how much of it they cover. Slow on purpose.
    func developPro(_ image: CIImage, _ look: Look, progress: (Int) -> Void) -> CIImage? {
        var clean = look
        clean.grain = 0
        let toned = develop(image, clean)
        guard let source = lastOutput, let pipes = FilmPipelines.shared,
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        if look.grain <= 0.01 { return toned }

        let width = source.width
        let height = source.height
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm, width: width, height: height, mipmapped: false)
        d.usage = [.shaderRead, .shaderWrite]
        guard let target = pipes.device.makeTexture(descriptor: d) else { return nil }

        let crystals = filmCrystals[look.film.name] ?? 150
        let radius = max(1.15 * (150 / crystals).squareRoot() * Float(max(width, height)) / 4032, 0.7)
        let seed = UInt32.random(in: 1...UInt32.max)
        let strip = 64
        var row = 0
        while row < height {
            let count = min(strip, height - row)
            guard let command = commands?.makeCommandBuffer(),
                  let encoder = command.makeComputeCommandEncoder() else { return nil }
            var params = GrainParams(
                shape: SIMD4<Float>(radius, 0.8, min(0.16 * look.grain, 0.4), look.film.mono ? 1 : 0),
                job: SIMD4<UInt32>(192, seed, UInt32(row), 0))
            encoder.setComputePipelineState(pipes.grains)
            encoder.setTexture(source, index: 0)
            encoder.setTexture(target, index: 1)
            encoder.setBytes(&params, length: MemoryLayout<GrainParams>.stride, index: 0)
            let w = pipes.grains.threadExecutionWidth
            let h = max(pipes.grains.maxTotalThreadsPerThreadgroup / w, 1)
            encoder.dispatchThreads(MTLSize(width: width, height: count, depth: 1),
                                    threadsPerThreadgroup: MTLSize(width: w, height: h, depth: 1))
            encoder.endEncoding()
            command.commit()
            command.waitUntilCompleted()
            guard command.status == .completed else { return nil }
            row += count
            progress(row * 100 / height)
        }
        guard let result = CIImage(mtlTexture: target, options: [.colorSpace: space]) else { return nil }
        return result.transformed(by: CGAffineTransform(translationX: image.extent.minX, y: image.extent.minY))
    }
}

func finish(_ input: CIImage, _ film: Film) -> CIImage {
    let extent = input.extent
    let unit: CGFloat = extent.width / 1000
    var image = input

    if film.soft > 0 {
        image = image.clampedToExtent()
            .applyingGaussianBlur(sigma: Double(unit * CGFloat(film.soft)))
            .cropped(to: extent)
    }
    if film.shift > 0 {
        let zero = CIVector(x: 0, y: 0, z: 0, w: 0)
        let red = image.applyingFilter("CIColorMatrix", parameters: ["inputGVector": zero, "inputBVector": zero])
            .clampedToExtent()
            .transformed(by: CGAffineTransform(translationX: unit * CGFloat(film.shift) * 3, y: 0))
            .cropped(to: extent)
        let rest = image.applyingFilter("CIColorMatrix", parameters: ["inputRVector": zero])
        image = red.applyingFilter("CILinearDodgeBlendMode", parameters: ["inputBackgroundImage": rest]).cropped(to: extent)
    }
    if film.leak > 0, let gradient = CIFilter(name: "CIRadialGradient", parameters: [
        "inputCenter": CIVector(x: extent.minX, y: extent.minY + extent.height * 0.7),
        "inputRadius0": 0,
        "inputRadius1": extent.width * 0.75,
        "inputColor0": CIColor(red: CGFloat(film.leak) * 0.6, green: CGFloat(film.leak) * 0.18, blue: 0),
        "inputColor1": CIColor(red: 0, green: 0, blue: 0)
    ])?.outputImage {
        image = gradient.cropped(to: extent)
            .applyingFilter("CIScreenBlendMode", parameters: ["inputBackgroundImage": image])
    }
    if film.lines, let stripes = CIFilter(name: "CIStripesGenerator", parameters: [
        "inputColor0": CIColor(red: 1, green: 1, blue: 1),
        "inputColor1": CIColor(red: 0.7, green: 0.7, blue: 0.7),
        "inputWidth": max(unit * 3, 1),
        "inputSharpness": 0.6
    ])?.outputImage {
        image = stripes.transformed(by: CGAffineTransform(rotationAngle: CGFloat.pi / 2))
            .cropped(to: extent)
            .applyingFilter("CIMultiplyBlendMode", parameters: ["inputBackgroundImage": image])
    }
    if film.vignette > 0 {
        image = image.applyingFilter("CIVignette", parameters: ["inputIntensity": film.vignette, "inputRadius": 2])
    }
    if film.stamp {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "''yy MM dd"
        let text = NSAttributedString(string: formatter.string(from: Date()), attributes: [
            .font: UIFont.monospacedSystemFont(ofSize: max(unit * 36, 8), weight: .bold),
            .foregroundColor: UIColor(red: 1, green: 0.55, blue: 0.1, alpha: 1)
        ])
        if let label = CIFilter(name: "CIAttributedTextImageGenerator", parameters: ["inputText": text, "inputScaleFactor": 1])?.outputImage {
            let dx = extent.maxX - label.extent.width - unit * 50
            let dy = extent.minY + unit * 50
            image = label.transformed(by: CGAffineTransform(translationX: dx, y: dy)).composited(over: image)
        }
    }
    if film.border {
        let paper = CIImage(color: CIColor(red: 0.95, green: 0.93, blue: 0.89)).cropped(to: extent)
        let move = CGAffineTransform(translationX: extent.width * 0.06, y: extent.height * 0.14)
        image = image.transformed(by: move.scaledBy(x: 0.88, y: 0.8)).composited(over: paper)
    }
    return image.cropped(to: extent)
}

// MARK: - Saving

enum Library {
    /// Albums need full photo access, which needs its own line in Info.plist
    static var albumsSupported: Bool {
        Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryUsageDescription") != nil
    }

    static func albums() -> [String] {
        var names: [String] = []
        PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: nil)
            .enumerateObjects { item, _, _ in
                if let title = item.localizedTitle, !names.contains(title) { names.append(title) }
            }
        return names
    }

    private static func find(_ name: String) -> PHAssetCollection? {
        let options = PHFetchOptions()
        options.predicate = NSPredicate(format: "title = %@", name)
        return PHAssetCollection.fetchAssetCollections(with: .album, subtype: .albumRegular, options: options).firstObject
    }

    /// Saves to Photos and, when an album is chosen, adds it there too
    static func save(_ type: PHAssetResourceType, data: Data? = nil, file: URL? = nil,
                     completion: @escaping (String) -> Void) {
        let name: String = stored("album", "")
        func write(_ useAlbum: Bool) {
            PHPhotoLibrary.shared().performChanges({
                let request = PHAssetCreationRequest.forAsset()
                if let data = data { request.addResource(with: type, data: data, options: nil) }
                if let file = file { request.addResource(with: type, fileURL: file, options: nil) }
                if useAlbum, let asset = request.placeholderForCreatedAsset {
                    let album = find(name).flatMap { PHAssetCollectionChangeRequest(for: $0) }
                        ?? PHAssetCollectionChangeRequest.creationRequestForAssetCollection(withTitle: name)
                    album.addAssets([asset] as NSArray)
                }
            }, completionHandler: { saved, _ in
                if !saved {
                    completion(L("ما انحفظ", "Not saved"))
                } else if useAlbum {
                    completion(L("انحفظ في ", "Saved to ") + name + " ✓")
                } else if !name.isEmpty {
                    completion(L("انحفظ بالصور بس، الألبوم بده وصول كامل", "Saved to Photos only, album needs full access"))
                } else {
                    completion(L("انحفظ بالصور ✓", "Saved ✓"))
                }
            })
        }
        func addOnly() {
            PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
                if status == .authorized || status == .limited {
                    write(false)
                } else {
                    completion(L("فعّل صلاحية الصور من الإعدادات", "Allow Photos access"))
                }
            }
        }
        if name.isEmpty || !albumsSupported {
            addOnly()
        } else {
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
                if status == .authorized { write(true) } else { addOnly() }
            }
        }
    }
}

/// The app keeps its own copy of the last shots, so showing them needs no extra permission
enum Recent {
    static let limit = 30

    static var folder: URL {
        let url = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("recent", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func list() -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        return all.sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    private static func newFile(_ ext: String) -> URL {
        folder.appendingPathComponent("\(Int(Date().timeIntervalSince1970 * 1000)).\(ext)")
    }

    static func add(photo: Data) {
        try? photo.write(to: newFile("jpg"))
        trim()
    }

    static func add(video: URL) {
        try? FileManager.default.moveItem(at: video, to: newFile("mov"))
        trim()
    }

    static func remove(_ url: URL) {
        try? FileManager.default.removeItem(at: url)
    }

    private static func trim() {
        for url in list().dropFirst(limit) { remove(url) }
    }

    static func thumbnail(_ url: URL, size: CGFloat = 300) -> UIImage? {
        if url.pathExtension == "mov" {
            let generator = AVAssetImageGenerator(asset: AVURLAsset(url: url))
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: size, height: size)
            return (try? generator.copyCGImage(at: .zero, actualTime: nil)).map { UIImage(cgImage: $0) }
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: size
        ]
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }
}

// MARK: - Camera

enum Control: String, CaseIterable, Identifiable {
    case grain, halation, bloom, contrast, saturation, ev, iso, shutter, focus, wb, zoom
    var id: String { rawValue }
    var title: String {
        switch self {
        case .zoom: return L("زووم", "Zoom")
        case .ev: return L("إضاءة", "EV")
        case .iso: return L("آيزو", "ISO")
        case .shutter: return L("الشتر", "Shutter")
        case .focus: return L("الفوكس", "Focus")
        case .wb: return L("توازن الأبيض", "WB")
        case .grain: return L("الحبيبات", "Grain")
        case .halation: return L("الهالة", "Halation")
        case .bloom: return L("التوهج", "Bloom")
        case .contrast: return L("التباين", "Contrast")
        case .saturation: return L("تشبع الألوان", "Saturation")
        }
    }
}

let shutterSpeeds: [Double] = [8000, 4000, 2000, 1000, 500, 250, 125, 100, 60, 50, 30, 15, 8, 4, 2]

final class Camera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let audioOutput = AVCaptureAudioDataOutput()
    private let queue = DispatchQueue(label: "fidda.session")
    private let frames = DispatchQueue(label: "fidda.frames")
    private let lock = NSLock()
    private let photoContext = CIContext()
    private let videoContext = CIContext()
    private let videoEngine = FilmEngine()
    private let photoEngine = FilmEngine(capacity: 1)
    private var device: AVCaptureDevice?
    private var latestFrame: CIImage?
    private var currentLook = Look(film: films[Camera.savedFilm])
    private var frameCount = 0
    // recording state, touched only on the frames queue
    private var writer: AVAssetWriter?
    private var videoWriter: AVAssetWriterInput?
    private var audioWriter: AVAssetWriterInput?
    private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var wantsRecording = false
    private var writing = false
    // session queue only
    private var activeLens = -1

    @Published var filmIndex = Camera.savedFilm {
        didSet {
            keep(films[filmIndex].name, "lastFilm")
            changeFilm()
        }
    }
    @Published var lastShot: UIImage?

    static var savedFilm: Int {
        let name: String = stored("lastFilm", "")
        return films.firstIndex { $0.name == name } ?? 0
    }

    func refreshLastShot() {
        DispatchQueue.global(qos: .utility).async {
            let image = Recent.list().first.flatMap { Recent.thumbnail($0, size: 150) }
            DispatchQueue.main.async { self.lastShot = image }
        }
    }
    @Published var front = false
    @Published var zoom: Double = 1
    @Published var message = ""
    @Published var flash = false
    @Published var manualExposure = false
    @Published var iso: Float = 100
    @Published var shutter: Double = 60
    @Published var focus: Float = 0.5
    @Published var kelvin: Float = 5200
    @Published var ev: Float = 0
    @Published var grain: Float = 1
    @Published var bloom: Float = 1
    @Published var contrast: Float = 1
    @Published var saturation: Float = 1
    @Published var halation: Float = 1
    @Published var isoRange: ClosedRange<Float> = 50...3200
    @Published var videoMode = false
    @Published var recording = false
    @Published var seconds = 0
    @Published var countdown = 0
    @Published var pro = false
    @Published var busy = false

    var latest: (CIImage?, Look) {
        lock.lock(); defer { lock.unlock() }
        return (latestFrame, currentLook)
    }

    func start() {
        refreshLastShot()
        if !FilmEngine.failure.isEmpty { message = "Metal: " + FilmEngine.failure }
        AVCaptureDevice.requestAccess(for: .video) { granted in
            guard granted else {
                self.show(L("فعّل صلاحية الكاميرا من الإعدادات", "Allow camera access in Settings"))
                return
            }
            DispatchQueue.main.async { self.reload() }
        }
    }

    /// Rebuilds the session with the current mode, side and zoom
    func reload() {
        guard !recording else { return }
        let video = videoMode
        let selfie = front
        let factor = zoom
        queue.async {
            self.activeLens = -1
            self.configure(video: video, selfie: selfie, zoom: factor)
            if !self.session.isRunning { self.session.startRunning() }
        }
    }

    private func lensFor(_ value: Double, selfie: Bool) -> Int {
        if selfie { return 3 }
        if value < 1 { return 0 }
        return value < 3 ? 1 : 2
    }

    private func configure(video: Bool, selfie: Bool, zoom value: Double) {
        let lens = lensFor(value, selfie: selfie)
        let type: AVCaptureDevice.DeviceType
        switch lens {
        case 0: type = .builtInUltraWideCamera
        case 2: type = .builtInTelephotoCamera
        default: type = .builtInWideAngleCamera
        }
        let position: AVCaptureDevice.Position = selfie ? .front : .back
        let found = AVCaptureDevice.default(type, for: .video, position: position)
            ?? AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
        guard let next = found, let input = try? AVCaptureDeviceInput(device: next) else { return }

        session.beginConfiguration()
        session.inputs.forEach { session.removeInput($0) }
        session.sessionPreset = .high
        if session.canAddInput(input) { session.addInput(input) }
        if video {
            if let mic = AVCaptureDevice.default(for: .audio),
               let sound = try? AVCaptureDeviceInput(device: mic),
               session.canAddInput(sound) { session.addInput(sound) }
            let wanted: AVCaptureSession.Preset = stored("use4K", true) ? .hd4K3840x2160 : .hd1920x1080
            session.sessionPreset = session.canSetSessionPreset(wanted) ? wanted : .high
        } else {
            session.sessionPreset = .photo
        }
        if session.outputs.isEmpty {
            videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.setSampleBufferDelegate(self, queue: frames)
            if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }
            if session.canAddOutput(photoOutput) { session.addOutput(photoOutput) }
            audioOutput.setSampleBufferDelegate(self, queue: frames)
            if session.canAddOutput(audioOutput) { session.addOutput(audioOutput) }
        }
        let mirrored = selfie && stored("mirror", true)
        for connection in [videoOutput.connection(with: .video), photoOutput.connection(with: .video)] {
            guard let c = connection else { continue }
            c.videoOrientation = .portrait
            if c.isVideoMirroringSupported {
                c.automaticallyAdjustsVideoMirroring = false
                c.isVideoMirrored = mirrored
            }
        }
        session.commitConfiguration()
        device = next
        activeLens = lens

        if (try? next.lockForConfiguration()) != nil {
            if video {
                let rate: Int = stored("fps", 30)
                let ok = next.activeFormat.videoSupportedFrameRateRanges.contains { $0.maxFrameRate >= Double(rate) }
                if ok {
                    let duration = CMTime(value: 1, timescale: CMTimeScale(rate))
                    next.activeVideoMinFrameDuration = duration
                    next.activeVideoMaxFrameDuration = duration
                }
            }
            next.unlockForConfiguration()
        }
        applyZoomFactor(value, lens: lens)

        let range = next.activeFormat.minISO...next.activeFormat.maxISO
        DispatchQueue.main.async {
            self.isoRange = range
            self.auto()
        }
    }

    private func applyZoomFactor(_ value: Double, lens: Int) {
        guard let d = device, (try? d.lockForConfiguration()) != nil else { return }
        let base: Double = lens == 0 ? 0.5 : (lens == 2 ? 3 : 1)
        let factor = CGFloat(value / base)
        d.videoZoomFactor = min(max(factor, 1), min(d.activeFormat.videoMaxZoomFactor, 16))
        d.unlockForConfiguration()
    }

    var zoomRange: ClosedRange<Double> { front ? 1...5 : 0.5...15 }

    func setZoom(_ raw: Double) {
        var value = min(max(raw, zoomRange.lowerBound), zoomRange.upperBound)
        let selfie = front
        if recording {
            // the lens cannot change while recording
            let lens = lensFor(zoom, selfie: selfie)
            if lens == 0 { value = min(value, 0.99) }
            if lens == 1 { value = min(max(value, 1), 2.99) }
            if lens == 2 { value = max(value, 3) }
        }
        zoom = value
        let video = videoMode
        queue.async {
            let lens = self.lensFor(value, selfie: selfie)
            if lens != self.activeLens {
                self.configure(video: video, selfie: selfie, zoom: value)
            } else {
                self.applyZoomFactor(value, lens: lens)
            }
        }
    }

    func flip() {
        guard !recording else { return }
        front.toggle()
        zoom = 1
        reload()
    }

    func setMode(video: Bool) {
        guard !recording, video != videoMode else { return }
        videoMode = video
        if video {
            AVCaptureDevice.requestAccess(for: .audio) { _ in
                DispatchQueue.main.async { self.reload() }
            }
        } else {
            reload()
        }
    }

    private func withDevice(_ body: @escaping (AVCaptureDevice) -> Void) {
        queue.async {
            guard let d = self.device, (try? d.lockForConfiguration()) != nil else { return }
            body(d)
            d.unlockForConfiguration()
        }
    }

    func applyExposure() {
        manualExposure = true
        let wanted = iso
        let speed = shutter
        withDevice { d in
            guard d.isExposureModeSupported(.custom) else { return }
            let f = d.activeFormat
            var time = CMTime(seconds: 1 / speed, preferredTimescale: 1_000_000)
            time = CMTimeMaximum(f.minExposureDuration, CMTimeMinimum(time, f.maxExposureDuration))
            let value = min(max(wanted, f.minISO), f.maxISO)
            d.setExposureModeCustom(duration: time, iso: value, completionHandler: nil)
        }
    }

    func applyFocus() {
        let value = focus
        withDevice { d in
            guard d.isLockingFocusWithCustomLensPositionSupported else { return }
            d.setFocusModeLocked(lensPosition: value, completionHandler: nil)
        }
    }

    func applyWB() {
        let value = kelvin
        withDevice { d in
            guard d.isLockingWhiteBalanceWithCustomDeviceGainsSupported else { return }
            let wanted = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: value, tint: 0)
            var gains = d.deviceWhiteBalanceGains(for: wanted)
            let top = d.maxWhiteBalanceGain
            gains.redGain = min(max(gains.redGain, 1), top)
            gains.greenGain = min(max(gains.greenGain, 1), top)
            gains.blueGain = min(max(gains.blueGain, 1), top)
            d.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
        }
    }

    func applyEV() {
        let value = ev
        withDevice { d in
            let bias = min(max(value, d.minExposureTargetBias), d.maxExposureTargetBias)
            d.setExposureTargetBias(bias, completionHandler: nil)
        }
    }

    func auto() {
        manualExposure = false
        ev = 0
        withDevice { d in
            if d.isExposureModeSupported(.continuousAutoExposure) { d.exposureMode = .continuousAutoExposure }
            if d.isFocusModeSupported(.continuousAutoFocus) { d.focusMode = .continuousAutoFocus }
            if d.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) { d.whiteBalanceMode = .continuousAutoWhiteBalance }
            d.setExposureTargetBias(0, completionHandler: nil)
        }
    }

    /// point is normalised inside the camera frame
    func tap(_ point: CGPoint) {
        let mirrored = front && stored("mirror", true)
        let target = CGPoint(x: point.y, y: mirrored ? point.x : 1 - point.x)
        let keepExposure = manualExposure
        withDevice { d in
            if d.isFocusPointOfInterestSupported && d.isFocusModeSupported(.autoFocus) {
                d.focusPointOfInterest = target
                d.focusMode = .autoFocus
            }
            if !keepExposure && d.isExposurePointOfInterestSupported {
                d.exposurePointOfInterest = target
                d.exposureMode = .continuousAutoExposure
            }
        }
    }

    private func changeFilm() {
        let film = films[filmIndex]
        lock.lock()
        currentLook.film = film
        lock.unlock()
    }

    func updateEffects() {
        lock.lock()
        currentLook.grain = grain
        currentLook.halation = halation
        currentLook.bloom = bloom
        currentLook.contrast = contrast
        currentLook.saturation = saturation
        lock.unlock()
    }

    func resetAll() {
        grain = 1
        halation = 1
        bloom = 1
        contrast = 1
        saturation = 1
        updateEffects()
        auto()
    }

    // MARK: shutter button

    func shutterPressed(delay: Int) {
        if stored("haptics", true) { UIImpactFeedbackGenerator(style: .medium).impactOccurred() }
        if videoMode {
            toggleRecording()
        } else if countdown == 0 && !busy {
            count(delay)
        }
    }

    private func count(_ left: Int) {
        countdown = left
        if left == 0 {
            capture()
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self.count(left - 1) }
        }
    }

    private func capture() {
        busy = true
        let wantsFlash = flash
        queue.async {
            guard self.session.isRunning else {
                self.done("")
                return
            }
            let settings = AVCapturePhotoSettings()
            if wantsFlash && self.photoOutput.supportedFlashModes.contains(.on) { settings.flashMode = .on }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
        message = L("جاري التحميض…", "Developing…")
    }

    private func toggleRecording() {
        if recording {
            stopRecording()
        } else {
            recording = true
            seconds = 0
            tick()
            frames.async { self.wantsRecording = true }
        }
    }

    private func tick() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
            guard self.recording else { return }
            self.seconds += 1
            self.tick()
        }
    }

    func stopRecording() {
        guard recording else { return }
        recording = false
        frames.async {
            self.wantsRecording = false
            guard let writer = self.writer else { return }
            let started = self.writing
            self.writer = nil
            self.writing = false
            guard started, writer.status == .writing else {
                writer.cancelWriting()
                return
            }
            self.videoWriter?.markAsFinished()
            self.audioWriter?.markAsFinished()
            writer.finishWriting {
                if writer.status == .completed {
                    self.save(video: writer.outputURL)
                } else {
                    self.show(L("ما زبط حفظ الفيديو", "Video failed"))
                }
            }
        }
    }

    private func makeWriter(width: Int, height: Int) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("fidda-\(Int(Date().timeIntervalSince1970)).mov")
        guard let next = try? AVAssetWriter(outputURL: url, fileType: .mov) else { return }
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height
        ])
        video.expectsMediaDataInRealTime = true
        let buffers = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height
        ])
        if next.canAdd(video) { next.add(video) }
        let settings = audioOutput.recommendedAudioSettingsForAssetWriter(writingTo: .mov)
        let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: settings)
        audio.expectsMediaDataInRealTime = true
        if next.canAdd(audio) { next.add(audio) }
        writer = next
        videoWriter = video
        audioWriter = audio
        adaptor = buffers
        writing = false
    }

    private func save(video url: URL) {
        Library.save(.video, file: url) { text in
            Recent.add(video: url)
            self.refreshLastShot()
            self.show(text)
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        if output === audioOutput {
            if writing, let audio = audioWriter, audio.isReadyForMoreMediaData {
                audio.append(sampleBuffer)
            }
            return
        }
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let image = CIImage(cvPixelBuffer: buffer)
        lock.lock(); latestFrame = image; let look = currentLook; lock.unlock()
        if wantsRecording { record(image, look, CMSampleBufferGetPresentationTimeStamp(sampleBuffer)) }
        frameCount += 1
        if frameCount % 10 == 0 { readExposure() }
    }

    /// Keeps the ISO and shutter sliders at the live automatic values,
    /// so switching to manual starts from the brightness on screen
    private func readExposure() {
        queue.async {
            guard let d = self.device else { return }
            let liveISO = d.iso
            let duration = CMTimeGetSeconds(d.exposureDuration)
            guard duration > 0 else { return }
            DispatchQueue.main.async {
                guard !self.manualExposure else { return }
                self.iso = liveISO
                self.shutter = 1 / duration
            }
        }
    }

    private func record(_ image: CIImage, _ look: Look, _ time: CMTime) {
        if writer == nil { makeWriter(width: Int(image.extent.width), height: Int(image.extent.height)) }
        guard let writer = writer, let video = videoWriter, let adaptor = adaptor else { return }
        if !writing {
            guard writer.startWriting() else {
                wantsRecording = false
                self.writer = nil
                show(L("ما قدرت أبدأ التسجيل", "Cannot start recording"))
                DispatchQueue.main.async { self.recording = false }
                return
            }
            writer.startSession(atSourceTime: time)
            writing = true
        }
        guard video.isReadyForMoreMediaData, let pool = adaptor.pixelBufferPool else { return }
        var target: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target)
        guard let out = target else { return }
        let result = finish(videoEngine.develop(image, look), look.film)
        videoContext.render(result, to: out, bounds: result.extent, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        adaptor.append(out, withPresentationTime: time)
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(),
              let original = CIImage(data: data, options: [.applyOrientationProperty: true]),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            done(L("ما زبطت اللقطة", "Capture failed"))
            return
        }
        let base = latest.1
        DispatchQueue.main.async {
            let usePro = self.pro
            if usePro { self.message = L("PRO: عم أحمّض حبّة حبّة…", "PRO: developing grain by grain…") }
            DispatchQueue.global(qos: .userInitiated).async {
                let result: CIImage?
                if usePro {
                    result = self.photoEngine.developPro(original, base) { percent in
                        DispatchQueue.main.async { self.message = "PRO \(percent)%" }
                    }
                } else {
                    result = self.photoEngine.develop(original, base)
                }
                guard let developed = result else {
                    self.done(L("وقف التحميض، خلّي التطبيق مفتوح", "Stopped, keep the app open"))
                    return
                }
                self.store(finish(developed, base.film), space)
            }
        }
    }

    private func store(_ result: CIImage, _ space: CGColorSpace) {
        guard let jpeg = photoContext.jpegRepresentation(of: result, colorSpace: space, options: [:]) else {
            done(L("ما زبط التحميض", "Develop failed"))
            return
        }
        Recent.add(photo: jpeg)
        refreshLastShot()
        Library.save(.photo, data: jpeg) { text in self.done(text) }
    }

    private func done(_ text: String) {
        DispatchQueue.main.async { self.busy = false }
        show(text)
    }

    private func show(_ text: String) {
        DispatchQueue.main.async {
            self.message = text
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.message = "" }
        }
    }
}

// MARK: - Live preview (Metal)

struct Preview: UIViewRepresentable {
    let camera: Camera

    func makeCoordinator() -> Renderer { Renderer(camera: camera) }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: context.coordinator.device)
        view.framebufferOnly = false
        view.preferredFramesPerSecond = 30
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {}
}

final class Renderer: NSObject, MTKViewDelegate {
    let camera: Camera
    let device = MTLCreateSystemDefaultDevice()
    private lazy var commands: MTLCommandQueue? = device?.makeCommandQueue()
    private lazy var context: CIContext? = device.map { CIContext(mtlDevice: $0) }

    private let engine = FilmEngine()

    init(camera: Camera) { self.camera = camera }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let (frame, look) = camera.latest
        guard let frame = frame, let context = context,
              let buffer = commands?.makeCommandBuffer(),
              let drawable = view.currentDrawable else { return }
        let size = view.drawableSize
        let scale = max(size.width / frame.extent.width, size.height / frame.extent.height)
        // develop at no more than 1920 px, then fill the screen
        let limit = min(scale, 1920 / max(frame.extent.width, frame.extent.height))
        let small = frame.transformed(by: CGAffineTransform(scaleX: limit, y: limit))
        let finished = finish(engine.develop(small, look), look.film)
        let developed = finished.transformed(by: CGAffineTransform(scaleX: scale / limit, y: scale / limit))
        let dx = (size.width - developed.extent.width) / 2
        let dy = (size.height - developed.extent.height) / 2
        let image = developed.transformed(by: CGAffineTransform(translationX: dx, y: dy))
        let destination = CIRenderDestination(width: Int(size.width), height: Int(size.height),
                                              pixelFormat: view.colorPixelFormat, commandBuffer: buffer,
                                              mtlTextureProvider: { drawable.texture })
        destination.isFlipped = true
        destination.colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
        _ = try? context.startTask(toRender: image, to: destination)
        buffer.present(drawable)
        buffer.commit()
    }
}

/// Lets the volume buttons act as the shutter
struct VolumeShutter: UIViewRepresentable {
    let enabled: Bool
    let action: () -> Void

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        if #available(iOS 17.2, *) {
            let interaction = AVCaptureEventInteraction { event in
                if event.phase == .ended { action() }
            }
            view.addInteraction(interaction)
        }
        return view
    }

    func updateUIView(_ view: UIView, context: Context) {
        if #available(iOS 17.2, *) {
            for case let interaction as AVCaptureEventInteraction in view.interactions {
                interaction.isEnabled = enabled
            }
        }
    }
}

// MARK: - Main screen

struct Chip: View {
    @EnvironmentObject var settings: Settings
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.footnote)
                .lineLimit(1)
                .fixedSize()
                .foregroundColor(selected ? .black : settings.tint)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(selected ? settings.tint : Color.white.opacity(0.1))
                .cornerRadius(CGFloat(settings.corner))
        }
    }
}

struct CameraScreen: View {
    @EnvironmentObject var settings: Settings
    @StateObject private var camera = Camera()
    @State private var control: Control = .grain
    @State private var adjusting = false
    @State private var showLab = false
    @State private var showShelf = false
    @State private var showSettings = false
    @State private var showRecent = false
    @State private var pinchBase: Double?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        ZStack {
            settings.back.ignoresSafeArea()
            VolumeShutter(enabled: settings.volumeShutter && !showLab && !showShelf && !showSettings && !showRecent) {
                camera.shutterPressed(delay: settings.timer)
            }
            .frame(width: 1, height: 1)
            if settings.layout == 1 { immersive } else { classic }
        }
        .environment(\.layoutDirection, .leftToRight)
        .onAppear { camera.start() }
        .sheet(isPresented: $showLab) { LabWebView().ignoresSafeArea(edges: .bottom) }
        .sheet(isPresented: $showShelf) { Shelf(camera: camera).environmentObject(settings) }
        .sheet(isPresented: $showRecent, onDismiss: { camera.refreshLastShot() }) {
            RecentScreen().environmentObject(settings)
        }
        .sheet(isPresented: $showSettings, onDismiss: { camera.reload() }) {
            SettingsScreen().environmentObject(settings)
        }
        .onChange(of: phase) { value in
            UIApplication.shared.isIdleTimerDisabled = value == .active
            if value != .active { camera.stopRecording() }
        }
    }

    // classic (0) and minimal (2)
    private var classic: some View {
        VStack(spacing: 10) {
            topBar
            preview.aspectRatio(camera.videoMode ? 9.0 / 16.0 : 3.0 / 4.0, contentMode: .fit)
                .cornerRadius(CGFloat(settings.corner) / 2)
            Spacer(minLength: 0)
            controls
            bottomBar
        }
    }

    private var immersive: some View {
        ZStack {
            preview.ignoresSafeArea()
            VStack(spacing: 8) {
                topBar.padding(.vertical, 6).background(settings.back.opacity(0.5))
                Spacer()
                VStack(spacing: 10) {
                    controls
                    bottomBar
                }
                .padding(.top, 10)
                .background(settings.back.opacity(0.55))
            }
        }
    }

    /// zoom, then either the films or the adjustments, then the mode
    private var controls: some View {
        VStack(spacing: 10) {
            if adjusting {
                controlTabs
                slider.frame(minHeight: 34).padding(.horizontal)
            } else if settings.layout != 2 {
                zoomRow
                filmStrip
            }
            modeRow
                .frame(maxWidth: .infinity)
                .overlay(recentButton.padding(.leading, 16), alignment: .leading)
        }
    }

    private var recentButton: some View {
        Button { showRecent = true } label: {
            ZStack {
                RoundedRectangle(cornerRadius: 8).fill(Color.white.opacity(0.1))
                if let image = camera.lastShot {
                    Image(uiImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo.on.rectangle").foregroundColor(settings.tint)
                }
            }
            .frame(width: 42, height: 42)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(settings.tint.opacity(0.6), lineWidth: 1))
        }
    }

    private var topBar: some View {
        HStack(spacing: 0) {
            topButton("gearshape") { showSettings = true }
            topButton(camera.flash ? "bolt.fill" : "bolt.slash") { camera.flash.toggle() }
            Text(title)
                .font(.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundColor(camera.recording ? .red : settings.ink)
                .frame(maxWidth: .infinity)
            Button {
                settings.timer = settings.timer == 0 ? 3 : (settings.timer == 3 ? 10 : 0)
            } label: {
                HStack(spacing: 2) {
                    Image(systemName: "timer")
                    if settings.timer > 0 { Text("\(settings.timer)").font(.caption2.bold()) }
                }
                .frame(width: 44, height: 36)
            }
            topButton(settings.favorites.contains(films[camera.filmIndex].name) ? "star.fill" : "star") {
                settings.toggleFavorite(films[camera.filmIndex].name)
            }
        }
        .foregroundColor(settings.tint)
        .padding(.horizontal, 8)
    }

    private func topButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).frame(width: 44, height: 36)
        }
    }

    private var title: String {
        if camera.recording { return String(format: "● %02d:%02d", camera.seconds / 60, camera.seconds % 60) }
        return camera.message.isEmpty ? filmTitle(films[camera.filmIndex].name) : camera.message
    }

    private var preview: some View {
        GeometryReader { geo in
            Preview(camera: camera)
                .overlay(gridLines.allowsHitTesting(false))
                .overlay(countdownText.allowsHitTesting(false))
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in focus(tap.location, geo.size) })
                .simultaneousGesture(pinch)
        }
    }

    private var countdownText: some View {
        Text(camera.countdown > 0 ? "\(camera.countdown)" : "")
            .font(.system(size: 90, weight: .bold))
            .foregroundColor(.white)
    }

    private var gridLines: some View {
        GeometryReader { geo in
            Path { path in
                guard settings.grid else { return }
                for i in 1...2 {
                    let x = geo.size.width * CGFloat(i) / 3
                    let y = geo.size.height * CGFloat(i) / 3
                    path.move(to: CGPoint(x: x, y: 0))
                    path.addLine(to: CGPoint(x: x, y: geo.size.height))
                    path.move(to: CGPoint(x: 0, y: y))
                    path.addLine(to: CGPoint(x: geo.size.width, y: y))
                }
            }
            .stroke(Color.white.opacity(0.45), lineWidth: 1)
        }
    }

    private func focus(_ point: CGPoint, _ size: CGSize) {
        guard let frame = camera.latest.0 else { return }
        let scale = max(size.width / frame.extent.width, size.height / frame.extent.height)
        let width = frame.extent.width * scale
        let height = frame.extent.height * scale
        let x = (point.x - (size.width - width) / 2) / width
        let y = (point.y - (size.height - height) / 2) / height
        camera.tap(CGPoint(x: x, y: y))
    }

    private var pinch: some Gesture {
        MagnificationGesture()
            .onChanged { amount in
                let base = pinchBase ?? camera.zoom
                pinchBase = base
                camera.setZoom(base * Double(amount))
            }
            .onEnded { _ in pinchBase = nil }
    }

    private var modeRow: some View {
        HStack(spacing: 28) {
            modeButton(L("فيديو", "Video"), camera.videoMode) { camera.setMode(video: true) }
            modeButton(L("صورة", "Photo"), !camera.videoMode) { camera.setMode(video: false) }
            if !camera.videoMode {
                Button { camera.pro.toggle() } label: {
                    Text("PRO")
                        .font(.caption.bold())
                        .foregroundColor(camera.pro ? .black : settings.tint)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(camera.pro ? settings.tint : Color.clear)
                        .overlay(Capsule().stroke(settings.tint, lineWidth: 1))
                        .clipShape(Capsule())
                }
            }
        }
    }

    private func modeButton(_ name: String, _ active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name)
                .font(.subheadline.weight(active ? .bold : .regular))
                .foregroundColor(active ? settings.tint : settings.ink.opacity(0.55))
        }
    }

    private var zoomRow: some View {
        HStack(spacing: 4) {
            ForEach(zoomPresets, id: \.self) { value in zoomButton(value) }
        }
        .padding(3)
        .background(Color.white.opacity(0.07))
        .clipShape(Capsule())
    }

    private var zoomPresets: [Double] { camera.front ? [1, 2] : [0.5, 1, 2, 3] }

    private func zoomButton(_ value: Double) -> some View {
        let active = abs(camera.zoom - value) < 0.05
        return Button(value < 1 ? ".5" : "\(Int(value))×") { camera.setZoom(value) }
            .font(.caption.bold())
            .foregroundColor(active ? .black : settings.ink)
            .frame(width: 32, height: 32)
            .background(active ? settings.tint : Color.clear)
            .clipShape(Circle())
    }

    private var stripIndexes: [Int] {
        let group = films[camera.filmIndex].group
        let favorites = settings.favorites
        let favoriteFirst = films.indices.filter { favorites.contains(films[$0].name) }
        let rest = films.indices.filter { films[$0].group == group && !favorites.contains(films[$0].name) }
        return favoriteFirst + rest
    }

    private var filmStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(stripIndexes, id: \.self) { i in
                        Chip(title: (settings.favorites.contains(films[i].name) ? "★ " : "") + filmTitle(films[i].name),
                             selected: camera.filmIndex == i) { camera.filmIndex = i }
                            .id(i)
                    }
                }
                .padding(.horizontal)
            }
            .onAppear { proxy.scrollTo(camera.filmIndex, anchor: .center) }
        }
    }

    private var controlTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                Chip(title: L("↺ تلقائي", "↺ Reset"), selected: false) { camera.resetAll() }
                ForEach(Control.allCases) { item in
                    Chip(title: item.title, selected: control == item) { control = item }
                }
            }
            .padding(.horizontal)
        }
    }

    @ViewBuilder private var slider: some View {
        switch control {
        case .zoom: row(String(format: "%.1f×", camera.zoom), zoomBinding, 0...1)
        case .ev: row(String(format: "%+.1f", camera.ev), bind($camera.ev) { camera.applyEV() }, -3...3)
        case .iso: row("\(Int(camera.iso))", isoBinding, camera.isoRange)
        case .shutter: row("1/\(Int(max(camera.shutter.rounded(), 1)))", shutterBinding, 0...Float(shutterSpeeds.count - 1))
        case .focus: row(String(format: "%.2f", camera.focus), bind($camera.focus) { camera.applyFocus() }, 0...1)
        case .wb: row("\(Int(camera.kelvin))K", bind($camera.kelvin) { camera.applyWB() }, 2500...9000)
        case .grain: row(String(format: "%.1f", camera.grain), bind($camera.grain) { camera.updateEffects() }, 0...2)
        case .halation: row(String(format: "%.1f", camera.halation), bind($camera.halation) { camera.updateEffects() }, 0...3)
        case .bloom: row(String(format: "%.1f", camera.bloom), bind($camera.bloom) { camera.updateEffects() }, 0...3)
        case .contrast: row(String(format: "%.2f", camera.contrast), bind($camera.contrast) { camera.updateEffects() }, 0.6...1.4)
        case .saturation: row(String(format: "%.2f", camera.saturation), bind($camera.saturation) { camera.updateEffects() }, 0...1.6)
        }
    }

    private func bind(_ value: Binding<Float>, _ changed: @escaping () -> Void) -> Binding<Float> {
        Binding<Float>(get: { value.wrappedValue }, set: { new in
            value.wrappedValue = new
            changed()
        })
    }

    private var isoBinding: Binding<Float> {
        Binding<Float>(get: { min(max(camera.iso, camera.isoRange.lowerBound), camera.isoRange.upperBound) }, set: { new in
            camera.iso = new
            camera.applyExposure()
        })
    }

    private var shutterBinding: Binding<Float> {
        Binding<Float>(get: {
            var best = 0
            var distance = Double.infinity
            for (i, speed) in shutterSpeeds.enumerated() {
                let d = abs(log(speed) - log(max(camera.shutter, 1)))
                if d < distance {
                    distance = d
                    best = i
                }
            }
            return Float(best)
        }, set: { new in
            camera.shutter = shutterSpeeds[Int(new.rounded())]
            camera.applyExposure()
        })
    }

    /// logarithmic zoom slider
    private var zoomBinding: Binding<Float> {
        let low = log(camera.zoomRange.lowerBound)
        let high = log(camera.zoomRange.upperBound)
        return Binding<Float>(get: { Float((log(camera.zoom) - low) / (high - low)) },
                              set: { new in camera.setZoom(exp(low + Double(new) * (high - low))) })
    }

    private func row(_ label: String, _ value: Binding<Float>, _ range: ClosedRange<Float>) -> some View {
        HStack {
            Slider(value: value, in: range).tint(settings.tint)
            Text(label).font(.footnote.monospacedDigit()).foregroundColor(settings.ink).frame(width: 60)
        }
    }

    private var bottomBar: some View {
        HStack {
            sideButton("camera.on.rectangle", L("الكاميرات", "Cameras")) { showShelf = true }
            sideButton(adjusting ? "xmark.circle" : "slider.horizontal.3",
                       adjusting ? L("إغلاق", "Close") : L("ضبط", "Adjust")) { adjusting.toggle() }
            shutterButton
            sideButton("arrow.triangle.2.circlepath.camera", L("سيلفي", "Flip")) { camera.flip() }
            sideButton("wand.and.stars", L("المعمل", "Lab")) { showLab = true }
        }
        .padding(.bottom, 6)
    }

    private func sideButton(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.title3)
                Text(label).font(.caption2).lineLimit(1)
            }
            .foregroundColor(settings.tint)
            .frame(maxWidth: .infinity)
        }
    }

    private var shutterButton: some View {
        let size: CGFloat = camera.recording ? 34 : 62
        return Button { camera.shutterPressed(delay: settings.timer) } label: {
            RoundedRectangle(cornerRadius: camera.recording ? 8 : 31)
                .fill(camera.videoMode ? Color.red : color(settings.shutterColor))
                .frame(width: size, height: size)
                .frame(width: 66, height: 66)
                .overlay(Circle().stroke(settings.tint, lineWidth: 4).padding(-5))
                .opacity(camera.busy ? 0.4 : 1)
        }
    }
}

// MARK: - Settings

struct SettingsScreen: View {
    @EnvironmentObject var settings: Settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    Text(L("الإعدادات", "Settings")).font(.largeTitle.bold()).foregroundColor(settings.ink)
                    Spacer()
                    Chip(title: L("تم", "Done"), selected: true) { dismiss() }
                }
                card(L("اللغة", "Language")) {
                    choices([("العربية", true), ("English", false)], $settings.arabic)
                }
                card(L("ثيمات جاهزة", "Themes")) { themes }
                card(L("الألوان والشكل", "Appearance")) { look }
                card(L("مكان الحفظ", "Save location")) { AlbumPicker() }
                card(L("التصوير", "Shooting")) { shooting }
                card(L("الفيديو", "Video")) { video }
            }
            .padding()
        }
        .background(settings.back.ignoresSafeArea())
        .tint(settings.tint)
        .environment(\.layoutDirection, settings.arabic ? .rightToLeft : .leftToRight)
        .id(settings.arabic)
    }

    private func card<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.subheadline.bold()).foregroundColor(settings.tint)
            VStack(alignment: .leading, spacing: 14) { content() }
                .foregroundColor(settings.ink)
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.07))
                .cornerRadius(14)
        }
    }

    private func choices<Value: Hashable>(_ options: [(String, Value)], _ value: Binding<Value>) -> some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.1) { option in
                Chip(title: option.0, selected: value.wrappedValue == option.1) { value.wrappedValue = option.1 }
            }
        }
    }

    private var themes: some View {
        HStack(alignment: .top) {
            preset(L("ذهبي", "Gold"), "E8CF9A", "17130F", "FFFFFF")
            preset(L("أسود", "Black"), "FFFFFF", "000000", "FFFFFF")
            preset(L("كحلي", "Navy"), "7FB8FF", "0B1426", "FFFFFF")
            preset(L("وردي", "Rose"), "FF9EC0", "22121A", "FFEAF2")
            preset(L("زيتي", "Olive"), "B9D67A", "12160C", "F4F8E8")
        }
    }

    private func preset(_ name: String, _ accent: String, _ back: String, _ text: String) -> some View {
        let selected = settings.accent == accent && settings.background == back
        return Button {
            settings.accent = accent
            settings.background = back
            settings.text = text
        } label: {
            VStack(spacing: 6) {
                Circle().fill(color(back)).frame(width: 40, height: 40)
                    .overlay(Circle().fill(color(accent)).frame(width: 20, height: 20))
                    .overlay(Circle().stroke(selected ? color(accent) : Color.gray.opacity(0.5), lineWidth: selected ? 3 : 1))
                Text(name).font(.caption2).foregroundColor(settings.ink)
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder private var look: some View {
        picker(L("لون الأزرار", "Accent"), $settings.accent)
        picker(L("لون الخلفية", "Background"), $settings.background)
        picker(L("لون الكتابة", "Text"), $settings.text)
        picker(L("لون زر التصوير", "Shutter button"), $settings.shutterColor)
        Text(L("شكل الواجهة", "Layout"))
        choices([(L("كلاسيك", "Classic"), 0), (L("ملء الشاشة", "Full screen"), 1), (L("بسيط", "Minimal"), 2)], $settings.layout)
        Text(L("استدارة الأزرار", "Button roundness"))
        Slider(value: $settings.corner, in: 0...20)
    }

    private func picker(_ name: String, _ hex: Binding<String>) -> some View {
        let binding = Binding<Color>(get: { color(hex.wrappedValue) }, set: { hex.wrappedValue = hexString($0) })
        return ColorPicker(name, selection: binding, supportsOpacity: false)
    }

    @ViewBuilder private var shooting: some View {
        Toggle(L("التصوير بأزرار الصوت", "Volume button shutter"), isOn: $settings.volumeShutter)
        Toggle(L("خطوط الشبكة", "Grid"), isOn: $settings.grid)
        Toggle(L("السيلفي مثل المراية", "Mirror selfie"), isOn: $settings.mirror)
        Toggle(L("اهتزاز عند التصوير", "Haptics"), isOn: $settings.haptics)
        Text(L("المؤقت", "Timer"))
        choices([(L("بدون", "Off"), 0), ("3s", 3), ("10s", 10)], $settings.timer)
    }

    @ViewBuilder private var video: some View {
        Text(L("الدقة", "Resolution"))
        choices([("4K", true), ("1080p", false)], $settings.use4K)
        Text(L("الإطارات", "Frame rate"))
        choices([("24", 24), ("30", 30), ("60", 60)], $settings.fps)
    }
}

// MARK: - Camera shelf

struct Shelf: View {
    @ObservedObject var camera: Camera
    @EnvironmentObject var settings: Settings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                if !settings.favorites.isEmpty {
                    shelfRow(L("★ المفضلة", "★ Favorites"), films.indices.filter { settings.favorites.contains(films[$0].name) })
                }
                ForEach(groups, id: \.self) { group in
                    shelfRow(groupTitle(group), films.indices.filter { films[$0].group == group })
                }
                Text(L("اضغط النجمة لتضيف الكاميرا للمفضلة", "Tap the star to add a favorite"))
                    .font(.caption)
                    .foregroundColor(.gray)
                    .padding(.horizontal)
            }
            .padding(.vertical, 24)
        }
        .background(settings.back.ignoresSafeArea())
        .environment(\.layoutDirection, settings.arabic ? .rightToLeft : .leftToRight)
    }

    private func shelfRow(_ title: String, _ indexes: [Int]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title).font(.headline).foregroundColor(settings.tint).padding(.horizontal)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(indexes, id: \.self) { i in item(i) }
                }
                .padding(.horizontal)
            }
        }
    }

    private func item(_ i: Int) -> some View {
        let selected = camera.filmIndex == i
        let name = films[i].name
        return VStack(spacing: 8) {
            Button {
                camera.filmIndex = i
                dismiss()
            } label: {
                VStack(spacing: 8) {
                    CameraIcon(film: films[i], group: films[i].group, hue: Double(i) * 0.137)
                    Text(filmTitle(name))
                        .font(.caption.bold())
                        .foregroundColor(selected ? .black : settings.ink)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(selected ? settings.tint : Color.clear)
                        .clipShape(Capsule())
                }
            }
            Button { settings.toggleFavorite(name) } label: {
                Image(systemName: settings.favorites.contains(name) ? "star.fill" : "star")
                    .foregroundColor(settings.tint)
                    .frame(width: 44, height: 28)
            }
        }
    }
}

/// Small camera drawings, one shape per group
struct CameraIcon: View {
    let film: Film
    let group: String
    let hue: Double

    var body: some View {
        let accent = Color(hue: hue.truncatingRemainder(dividingBy: 1), saturation: film.mono ? 0 : 0.65, brightness: 0.85)
        let video = group == "8mm و VHS" || group == "سينما"
        let instant = group == "فوري"
        let width: CGFloat = instant ? 70 : 82
        let height: CGFloat = instant ? 70 : 54
        if film.name == "Ruby 2009" { return AnyView(ruby) }
        return AnyView(ZStack {
            RoundedRectangle(cornerRadius: instant ? 18 : 10)
                .fill(LinearGradient(colors: [Color(white: 0.85), Color(white: 0.55)], startPoint: .top, endPoint: .bottom))
                .frame(width: width, height: height)
            Rectangle().fill(accent).frame(width: width, height: 12).offset(y: -height / 2 + 14)
            Circle().fill(Color.black).frame(width: 36, height: 36).offset(x: video ? -14 : 0, y: 6)
            Circle().stroke(Color(white: 0.35), lineWidth: 4).frame(width: 36, height: 36).offset(x: video ? -14 : 0, y: 6)
            Circle().fill(accent.opacity(0.7)).frame(width: 9, height: 9).offset(x: video ? -19 : -5, y: 1)
            if video {
                RoundedRectangle(cornerRadius: 3).fill(Color(white: 0.2)).frame(width: 20, height: 22).offset(x: 24, y: 8)
            } else {
                Circle().fill(Color.red).frame(width: 7, height: 7).offset(x: 27, y: -height / 2 + 4)
            }
        }
        .frame(width: 90, height: 78))
    }

    /// a slim red compact of the late 2000s
    private var ruby: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 7)
                .fill(LinearGradient(colors: [color("D6204E"), color("7E0B28")], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 84, height: 52)
            Rectangle().fill(Color.white.opacity(0.18)).frame(width: 84, height: 1).offset(y: -6)
            Circle().fill(Color.black).frame(width: 17, height: 17)
                .overlay(Circle().stroke(Color(white: 0.8), lineWidth: 2.5))
                .offset(x: 27, y: -15)
            RoundedRectangle(cornerRadius: 2).fill(Color(white: 0.85)).frame(width: 13, height: 5).offset(x: 5, y: -17)
        }
        .frame(width: 90, height: 78)
    }
}

// MARK: - Save location

struct AlbumPicker: View {
    @EnvironmentObject var settings: Settings
    @State private var names: [String] = []
    @State private var typed = ""
    @State private var note = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            row(L("الصور بس (بدون ألبوم)", "Photos only (no album)"), settings.album.isEmpty) { settings.album = "" }
            ForEach(shown, id: \.self) { name in
                row(name, settings.album == name) { choose(name) }
            }
            HStack {
                TextField(L("اسم ألبوم جديد", "New album name"), text: $typed)
                    .textFieldStyle(.roundedBorder)
                    .foregroundColor(.white)
                Chip(title: L("اختار", "Use"), selected: true) {
                    let name = typed.trimmingCharacters(in: .whitespaces)
                    if !name.isEmpty {
                        choose(name)
                        typed = ""
                    }
                }
            }
            Chip(title: L("اعرض ألبوماتي", "Show my albums"), selected: false) { load() }
            if !note.isEmpty { Text(note).font(.caption).foregroundColor(.orange) }
        }
        .onAppear {
            if Library.albumsSupported && PHPhotoLibrary.authorizationStatus(for: .readWrite) == .authorized {
                names = Library.albums()
            }
        }
    }

    private var shown: [String] {
        if settings.album.isEmpty || names.contains(settings.album) { return names }
        return [settings.album] + names
    }

    private func row(_ title: String, _ selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: selected ? "checkmark.circle.fill" : "circle").foregroundColor(settings.tint)
                Text(title).foregroundColor(settings.ink)
                Spacer()
            }
        }
    }

    private func access(_ then: @escaping () -> Void) {
        guard Library.albumsSupported else {
            note = L("ارفع ملف project.yml الجديد وابنِ من جديد", "Upload the new project.yml and rebuild")
            return
        }
        PHPhotoLibrary.requestAuthorization(for: .readWrite) { status in
            DispatchQueue.main.async {
                if status == .authorized {
                    note = ""
                    then()
                } else {
                    note = L("من إعدادات الآيفون، فضّة، الصور: اختار وصول كامل", "iPhone Settings, Fidda, Photos: allow Full Access")
                }
            }
        }
    }

    private func choose(_ name: String) {
        access {
            settings.album = name
            names = Library.albums()
        }
    }

    private func load() {
        access { names = Library.albums() }
    }
}

// MARK: - Last shots

struct RecentScreen: View {
    @EnvironmentObject var settings: Settings
    @Environment(\.dismiss) private var dismiss
    @State private var files: [URL] = []
    @State private var thumbs: [URL: UIImage] = [:]
    @State private var opened: URL?
    @State private var player: AVPlayer?

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text(L("آخر الصور", "Recent")).font(.title2.bold()).foregroundColor(settings.ink)
                Spacer()
                Chip(title: opened == nil ? L("تم", "Done") : L("رجوع", "Back"), selected: true) {
                    if opened == nil { dismiss() } else { close() }
                }
            }
            if let url = opened {
                viewer(url)
            } else if files.isEmpty {
                Spacer()
                Text(L("لسا ما صورت إشي", "Nothing yet")).foregroundColor(.gray)
                Spacer()
            } else {
                grid
            }
        }
        .padding()
        .background(settings.back.ignoresSafeArea())
        .environment(\.layoutDirection, settings.arabic ? .rightToLeft : .leftToRight)
        .onAppear { reload() }
        .onDisappear { player?.pause() }
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 3), spacing: 4) {
                ForEach(files, id: \.self) { url in
                    Button { show(url) } label: { cell(url) }
                }
            }
        }
    }

    private func cell(_ url: URL) -> some View {
        Color.white.opacity(0.08)
            .aspectRatio(1, contentMode: .fit)
            .overlay(Group {
                if let image = thumbs[url] { Image(uiImage: image).resizable().scaledToFill() }
            })
            .overlay(Group {
                if url.pathExtension == "mov" { Image(systemName: "play.circle.fill").font(.title).foregroundColor(.white) }
            })
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }

    @ViewBuilder private func viewer(_ url: URL) -> some View {
        if url.pathExtension == "mov" {
            VideoPlayer(player: player)
        } else if let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image).resizable().scaledToFit().frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        HStack(spacing: 40) {
            ShareLink(item: url) { Image(systemName: "square.and.arrow.up") }
            Button {
                Recent.remove(url)
                close()
                reload()
            } label: { Image(systemName: "trash") }
        }
        .font(.title2)
        .foregroundColor(settings.tint)
        Text(L("الحذف من هون ما بيحذفها من تطبيق الصور", "Deleting here keeps it in Photos"))
            .font(.caption2)
            .foregroundColor(.gray)
    }

    private func show(_ url: URL) {
        if url.pathExtension == "mov" { player = AVPlayer(url: url) }
        opened = url
    }

    private func close() {
        player?.pause()
        player = nil
        opened = nil
    }

    private func reload() {
        let list = Recent.list()
        files = list
        DispatchQueue.global(qos: .userInitiated).async {
            for url in list {
                if let image = Recent.thumbnail(url) {
                    DispatchQueue.main.async { thumbs[url] = image }
                }
            }
        }
    }
}

// MARK: - Lab (the previous web darkroom)

struct LabWebView: UIViewRepresentable {
    func makeCoordinator() -> LabCoordinator { LabCoordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.setURLSchemeHandler(context.coordinator, forURLScheme: "fidda")
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.isOpaque = false
        web.backgroundColor = .clear
        web.load(URLRequest(url: URL(string: "fidda://app/index.html")!))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

final class LabCoordinator: NSObject, WKURLSchemeHandler, WKNavigationDelegate, WKDownloadDelegate {
    private var savedFile: URL?

    // Serve the bundled page
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url,
              let file = Bundle.main.url(forResource: "index", withExtension: "html"),
              let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let response = URLResponse(url: url, mimeType: "text/html",
                                   expectedContentLength: data.count, textEncodingName: "utf-8")
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

    // Turn the page's "save" links into the iOS share sheet
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.shouldPerformDownload ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction,
                 didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(suggestedFilename)
        try? FileManager.default.removeItem(at: url)
        savedFile = url
        completionHandler(url)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let file = savedFile,
              let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              var root = scene.windows.first?.rootViewController else { return }
        while let next = root.presentedViewController { root = next }
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = root.view
        root.present(sheet, animated: true)
    }
}
