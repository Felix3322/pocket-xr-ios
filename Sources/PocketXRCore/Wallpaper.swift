import Foundation
import simd

/// Android 1.6.37 (Crr66: "Can the space have a wallpaper? So you have a virtual room"): what is drawn behind the
/// windows. The glasses show only light, so black is the real room; a wallpaper covers the room with a scene of Pocket
/// XR's own, or a picture of yours, far away at infinity. It is off (`.none`) until chosen, and the windows sit in front
/// of it as always.
///
/// The scenes are painted here, in code, as a whole sphere (an equirectangular picture, `Painter`): nothing is bundled
/// or downloaded, every pixel is Pocket XR's own, and a scene looks the same on every phone, Android or iPhone (this is
/// a line for line port of Android's Wallpaper.kt). They are dark on purpose: the windows stay the brightest thing in
/// view, the glasses run cooler, and the room behind is hidden without glare.
public enum Wallpaper {
    /// What is behind the windows. The raw value is what is saved; never renamed.
    public enum Scene: String, CaseIterable, Codable, Sendable {
        /// Nothing: the real room through the glasses (black is see-through).
        case none
        /// A clear night far from town: hills, the Milky Way and stars.
        case nightSky = "night_sky"
        /// The last light after sunset over layered hills, a few first stars.
        case dusk
        /// The northern lights over a snowfield.
        case aurora
        /// A quiet dark studio: one smooth curve of floor and wall, a warm light ahead. For films.
        case studio
        /// A picture of yours: a 360 panorama all around, any other picture as a big screen ahead.
        case picture

        /// One of Pocket XR's own scenes, painted by `Painter`.
        public var painted: Bool { self != .none && self != .picture }

        public static func of(_ key: String?) -> Scene { Scene(rawValue: key ?? "") ?? .none }

        /// The order the phone shows them in.
        public static let shown: [Scene] = [.none, .nightSky, .dusk, .aurora, .studio, .picture]

        /// Its name on the phone (English; the app translates it).
        public var title: String {
            switch self {
            case .none: return "None"
            case .nightSky: return "Night sky"
            case .dusk: return "Dusk"
            case .aurora: return "Aurora"
            case .studio: return "Studio"
            case .picture: return "Your picture"
            }
        }
    }

    /// Brightness in percent: the scene's light scaled down to this. Dimmed by default, so the windows stand out.
    public static let minBrightness = 10
    public static let maxBrightness = 100
    public static let defaultBrightness = 70

    public static func brightness(_ percent: Int) -> Int { min(max(percent, minBrightness), maxBrightness) }

    /// A picture that is not a panorama is a screen ahead this many degrees wide, by default and at most.
    public static let minPictureDeg = 60
    public static let maxPictureDeg = 160
    public static let defaultPictureDeg = 110

    public static func pictureDeg(_ deg: Int) -> Int { min(max(deg, minPictureDeg), maxPictureDeg) }

    /// A picture whose width is twice its height, within this, is a 360 by 180 degree panorama.
    static let panoramaMin = 1.9
    static let panoramaMax = 2.1

    public static func isPanorama(width: Int, height: Int) -> Bool {
        guard height > 0 else { return false }
        let a = Double(width) / Double(height)
        return a >= panoramaMin && a <= panoramaMax
    }

    /// Where a picture that is not a panorama sits: a curved screen ahead, part of a cylinder around you (like a curved
    /// cinema screen seen from its middle), `widthDeg` of arc wide and `heightDeg` from its bottom edge to its top as
    /// you look at it straight ahead. The picture keeps its shape on the cylinder: its arc and its height are in its own
    /// proportion. Never taller than `maxPictureHeightDeg` (a tall portrait is then narrower instead).
    public struct Frame: Equatable, Sendable {
        public var widthDeg: Double
        public var heightDeg: Double
    }

    public static let maxPictureHeightDeg = 120.0

    public static func frame(width: Int, height: Int, widthDeg: Int) -> Frame {
        let aspect = height > 0 ? Double(width) / Double(height) : 1
        // On a cylinder of radius 1: the arc is 2 x halfW long, the screen 2 x tan(halfH) tall.
        var halfW = Double(pictureDeg(widthDeg)) / 2 * .pi / 180
        var halfH = atan(halfW / aspect)
        let maxHalfH = maxPictureHeightDeg / 2 * .pi / 180
        if halfH > maxHalfH {
            halfH = maxHalfH
            halfW = tan(halfH) * aspect
        }
        return Frame(widthDeg: halfW * 2 * 180 / .pi, heightDeg: halfH * 2 * 180 / .pi)
    }

    /// The settings, as saved.
    public struct Settings: Codable, Equatable, Sendable {
        public var scene: Scene = .none
        public var brightness: Int = Wallpaper.defaultBrightness
        public var pictureDeg: Int = Wallpaper.defaultPictureDeg

        public init(scene: Scene = .none, brightness: Int = Wallpaper.defaultBrightness, pictureDeg: Int = Wallpaper.defaultPictureDeg) {
            self.scene = scene
            self.brightness = brightness
            self.pictureDeg = pictureDeg
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            scene = Scene.of(try c.decodeIfPresent(String.self, forKey: .scene))
            brightness = Wallpaper.brightness(try c.decodeIfPresent(Int.self, forKey: .brightness) ?? Wallpaper.defaultBrightness)
            pictureDeg = Wallpaper.pictureDeg(try c.decodeIfPresent(Int.self, forKey: .pictureDeg) ?? Wallpaper.defaultPictureDeg)
        }

        public var on: Bool { scene != .none }
    }

    /// The log line for `s`, with what the picture is when there is one.
    public static func line(_ s: Settings, picture: String? = nil) -> String {
        switch s.scene {
        case .none: return "wallpaper: none (the room through the glasses)"
        case .picture:
            return "wallpaper: your picture (\(picture ?? "none chosen")), brightness \(s.brightness) %"
                + ((picture?.contains("panorama") ?? false) ? "" : ", \(s.pictureDeg) degrees wide")
        default: return "wallpaper: \(s.scene.rawValue), painted by Pocket XR, brightness \(s.brightness) %"
        }
    }

    /// Paints the scenes. Every pixel is a direction (x right, y up, z back, as the Space's own), so a scene has no
    /// seam where its picture wraps and no pinch at the poles: everything is drawn from 3D noise on the direction
    /// itself. The colours are sRGB, 0 to 1, before the brightness.
    public enum Painter {
        /// The size the glasses get: wide enough for the smooth scenes (gradients and soft light; stars are apart).
        public static let width = 2048
        public static let height = 1024

        /// Bumped whenever a scene's look changes, so a cached copy is painted again (Android's VERSION).
        public static let version = 3

        /// The least light a scene has anywhere. The glasses show black as the real room, so a scene darker than this
        /// would let the room show through its ground and break the place it makes.
        public static let floor: Float = 0.022

        /// The colour of `scene` at the equirectangular point `u` (0 to 1, left to right, wrapping) and `v` (0 top):
        /// red, green, blue, and in index 3 how clear the sky is for stars there (0 behind hills or below the horizon).
        public static func sample(_ scene: Scene, u: Float, v: Float) -> SIMD4<Float> {
            let yaw = (u - 0.5) * 2 * Float.pi
            let pitch = (0.5 - v) * Float.pi
            let c = cos(pitch)
            return colour(scene, x: sin(yaw) * c, y: sin(pitch), z: -cos(yaw) * c)
        }

        /// As `sample`, toward the unit direction (x, y, z). Stars are not in it: see `stars`.
        public static func colour(_ scene: Scene, x: Float, y: Float, z: Float) -> SIMD4<Float> {
            var out = SIMD4<Float>(0, 0, 0, 0)
            switch scene {
            case .nightSky: nightSky(x, y, z, &out)
            case .dusk: dusk(x, y, z, &out)
            case .aurora: aurora(x, y, z, &out)
            case .studio: studio(x, y, z, &out)
            case .none, .picture: out = .zero
            }
            return simd_clamp(out, SIMD4(repeating: 0), SIMD4(repeating: 1))
        }

        /// How many stars a scene has: bright ones in cells `density` to a radian, `fill` of which hold one, and
        /// fainter ones as many again in a finer grid. `gain` 0: no stars.
        public struct StarField: Sendable {
            public var density: Float, fill: Float, faintDensity: Float, faintFill: Float, gain: Float
        }

        public static func starField(_ scene: Scene) -> StarField {
            switch scene {
            case .nightSky: return StarField(density: 160, fill: 0.06, faintDensity: 330, faintFill: 0.014, gain: 1)
            case .dusk: return StarField(density: 160, fill: 0.02, faintDensity: 330, faintFill: 0.004, gain: 0.6)
            case .aurora: return StarField(density: 160, fill: 0.035, faintDensity: 330, faintFill: 0.008, gain: 0.8)
            default: return StarField(density: 0, fill: 0, faintDensity: 0, faintFill: 0, gain: 0)
            }
        }

        private static let starLock = NSLock()
        private static var catalogs = [Scene: [SIMD4<Float>]]()

        /// A scene's stars, as points: x, y, z (a unit direction) and brightness (0 to 1). They are drawn apart from the
        /// scene's picture, as points at the glasses' own resolution: in the 2048 wide picture a star would be a blur 8
        /// pixels of the glasses across. Made once a scene from the same integer hash on every phone: each cell of a
        /// grid `density` to a radian whose star falls within half a cell of the sphere holds one, if its hash is under
        /// `fill`.
        public static func stars(_ scene: Scene) -> [SIMD4<Float>] {
            starLock.lock()
            if let s = catalogs[scene] { starLock.unlock(); return s }
            starLock.unlock()
            let f = starField(scene)
            var out = [SIMD4<Float>]()
            if f.gain > 0 {
                starLayer(f.density, f.fill, f.gain, &out)
                starLayer(f.faintDensity, f.faintFill, f.gain * 0.5, &out)
            }
            starLock.lock()
            catalogs[scene] = out
            starLock.unlock()
            return out
        }

        private static func starLayer(_ density: Float, _ fill: Float, _ gain: Float, _ out: inout [SIMD4<Float>]) {
            let d = Int(density)
            var zs = Set<Int>()
            for ix in (-d - 1)...d {
                for iy in (-d - 1)...d {
                    let cx = Float(ix) + 0.5
                    let cy = Float(iy) + 0.5
                    let r2 = density * density - cx * cx - cy * cy
                    if r2 < -2 * density { continue }
                    let zc = max(r2, 0).squareRoot()
                    zs.removeAll(keepingCapacity: true)
                    for c in [Int(zc.rounded(.down)), Int((-zc).rounded(.down))] {
                        for k in -1...1 { zs.insert(c + k) }
                    }
                    // Android iterates a HashSet; the order does not matter to the points, only to their order.
                    for iz in zs.sorted() {
                        let h = hash(Float(ix), Float(iy), Float(iz))
                        if h >= fill { continue }
                        let px = Float(ix) + 0.2 + 0.6 * hash(Float(iy), Float(iz), Float(ix) + 101)
                        let py = Float(iy) + 0.2 + 0.6 * hash(Float(iz), Float(ix), Float(iy) + 211)
                        let pz = Float(iz) + 0.2 + 0.6 * hash(Float(ix), Float(iz), Float(iy) + 307)
                        let len = (px * px + py * py + pz * pz).squareRoot()
                        if abs(len - density) >= 0.5 { continue }
                        // Brightness falls steeply: most stars are faint, a few stand out.
                        let b = (pow(1 - h / fill, 2.5) * 0.94 + 0.06) * gain
                        out.append(SIMD4(px / len, py / len, pz / len, b))
                    }
                }
            }
        }

        /// The size up to which a star keeps its full brightness, radians (about a pixel of the glasses).
        public static let starPointRad: Float = 0.0005

        /// How bright a star of `brightness` looks drawn over pixels `pixelRad` radians across: its light is the same
        /// however it is drawn, so spread over the big pixels of a preview it is dimmer. On the glasses, its full value.
        public static func starPeak(_ brightness: Float, pixelRad: Float) -> Float {
            let k = starPointRad / max(pixelRad, 1e-6)
            return brightness * min(1, k * k)
        }

        /// The whole picture, `width` by `height`, 4 floats a pixel (r, g, b, and where stars may show), rows from the
        /// top. Rows are painted on all the cores.
        public static func rgba(_ scene: Scene, width: Int, height: Int) -> [Float] {
            var px = [Float](repeating: 0, count: width * height * 4)
            px.withUnsafeMutableBufferPointer { buf in
                let out = buf.baseAddress!
                DispatchQueue.concurrentPerform(iterations: height) { j in
                    let v = (Float(j) + 0.5) / Float(height)
                    for i in 0..<width {
                        let c = sample(scene, u: (Float(i) + 0.5) / Float(width), v: v)
                        let o = (j * width + i) * 4
                        out[o] = c.x; out[o + 1] = c.y; out[o + 2] = c.z; out[o + 3] = c.w
                    }
                }
            }
            return px
        }

        /// The whole picture with its stars in, as 8 bit RGBA (alpha 255), rows from the top: the phone's previews.
        public static func rgba8(_ scene: Scene, width: Int, height: Int) -> [UInt8] {
            var rgb = rgba(scene, width: width, height: height)
            // Each star added to the pixel it falls in, where the sky is clear.
            let pix = 2 * Float.pi / Float(width)
            for s in stars(scene) {
                let (u, v) = uv(s.x, s.y, s.z)
                let i = min(max(Int(u * Float(width)), 0), width - 1)
                let j = min(max(Int(v * Float(height)), 0), height - 1)
                let o = (j * width + i) * 4
                let l = starPeak(s.w, pixelRad: pix) * rgb[o + 3]
                rgb[o] += l
                rgb[o + 1] += l
                rgb[o + 2] += l * 1.05
            }
            var out = [UInt8](repeating: 255, count: width * height * 4)
            for o in 0..<(width * height) {
                let i = o % width, j = o / width
                for ch in 0..<3 { out[o * 4 + ch] = to8(rgb[o * 4 + ch], i, j, ch) }
            }
            return out
        }

        /// The whole picture for the glasses: 4 half floats a pixel (rgba16Float), the dark gradients would show steps
        /// at 8 bits on the glasses' panels. Alpha is where stars may show.
        public static func rgba16f(_ scene: Scene, width: Int = width, height: Int = height) -> [UInt16] {
            rgba(scene, width: width, height: height).map(half)
        }

        /// `f` (0 to 1) as an IEEE half float's bits, rounded to nearest.
        public static func half(_ f: Float) -> UInt16 {
            if !(f > 0) { return 0 }
            let bits = f.bitPattern
            let exp = Int((bits >> 23) & 0xFF) - 127 + 15
            let mant = bits & 0x7FFFFF
            if exp <= 0 { return UInt16(truncatingIfNeeded: (((mant | 0x800000) >> UInt32(14 - exp)) + 1) >> 1) }
            if exp >= 31 { return 0x7C00 }
            return UInt16(truncatingIfNeeded: ((UInt32(exp) << 10) | (mant >> 13)) + ((mant >> 12) & 1))
        }

        /// 8 bits with a little ordered dither, so a preview's dark gradient shows no bands.
        private static func to8(_ c: Float, _ i: Int, _ j: Int, _ ch: Int) -> UInt8 {
            let d = (bayer[((j + ch) & 3) * 4 + ((i + ch * 2) & 3)] + 0.5) / 16 - 0.5
            return UInt8(min(max((c * 255 + d).rounded(), 0), 255))
        }

        private static let bayer: [Float] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

        // ---- the scenes ----

        private static func nightSky(_ x: Float, _ y: Float, _ z: Float, _ out: inout SIMD4<Float>) {
            let az = atan2(x, -z)
            let hills = 0.03 + 0.07 * fbm(cos(az) * 2.2, sin(az) * 2.2, 4.1, 4) + 0.015 * fbm(cos(az) * 9, sin(az) * 9, 1.3, 3)
            // Sky: a faint teal glow at the horizon into a deep blue overhead.
            mix3(0.055, 0.085, 0.125, 0.017, 0.024, 0.058, smooth(0, 0.7, y), &out)
            // The Milky Way: a soft band arching over the sky ahead, broken up by dark dust lanes.
            let n = dot(x, y, z, 0.8, 0.52, 0.3)
            let band = exp(-n * n / 0.03)
            let clouds = smooth(0.35, 0.8, fbm(x * 5, y * 5, z * 5, 5))
            let lanes = 1 - 0.8 * smooth(0.5, 0.8, fbm(x * 13 + 3, y * 13, z * 13, 4)) * exp(-n * n / 0.006)
            let glow = band * (0.3 + 0.7 * clouds) * lanes
            add(&out, 0.075 * glow, 0.072 * glow, 0.095 * glow)
            out.w = smooth(0, 0.25, y - hills)
            // The hills: dark blue grey, never black (the room would show through), a lighter haze along their tops.
            let hill = cover(y, hills)
            if hill > 0 {
                let haze = smooth(hills - 0.04, hills, y)
                let ground = 0.028 + 0.006 * fbm(x * 20, y * 20, z * 20, 3)
                let r = lerp(ground * 0.85, 0.045, haze * 0.7)
                let g = lerp(ground * 0.95, 0.06, haze * 0.7)
                let b = lerp(ground * 1.3, 0.08, haze * 0.7)
                mix3(out.x, out.y, out.z, r, g, b, hill, &out)
            }
        }

        private static func dusk(_ x: Float, _ y: Float, _ z: Float, _ out: inout SIMD4<Float>) {
            let az = atan2(x, -z)
            // The sun went down to the left of ahead; its glow is strongest there and low.
            let toSun = cos(az + 0.9)
            // Sky bands from the horizon up: amber, rose, violet, then night.
            if y < 0.06 {
                mix3(0.42, 0.21, 0.11, 0.30, 0.13, 0.15, smooth(0, 0.06, y), &out)
            } else if y < 0.25 {
                mix3(0.30, 0.13, 0.15, 0.11, 0.07, 0.17, smooth(0.06, 0.25, y), &out)
            } else {
                mix3(0.11, 0.07, 0.17, 0.018, 0.022, 0.06, smooth(0.25, 0.85, y), &out)
            }
            // The horizon dims away from the sun, and its glow spreads around it.
            let away = 0.4 + 0.6 * (0.5 + 0.5 * toSun)
            let low = 1 - smooth(0, 0.45, y)
            scale(&out, 1 - low * (1 - away))
            let g = exp(-(1 - toSun) * 7) * exp(-max(y, 0) * 6)
            add(&out, 0.26 * g, 0.11 * g, 0.035 * g)
            // Thin clouds, lit warm from below on the sun's side.
            if y > 0.02 && y < 0.32 {
                let c = fbm(cos(az) * 3, y * 22, sin(az) * 3, 5)
                let cloud = smooth(0.52, 0.72, c) * smooth(0.02, 0.08, y) * (1 - smooth(0.18, 0.32, y))
                let lit = 0.5 + 0.5 * toSun
                mix3(out.x, out.y, out.z, 0.26 + 0.22 * lit, 0.10 + 0.07 * lit, 0.12, cloud * 0.5, &out)
            }
            out.w = smooth(0.35, 0.85, y)
            // Three layers of hills, the far ones in haze, the middle one lit a little along its top.
            let far = 0.04 + 0.08 * fbm(cos(az) * 2.4, sin(az) * 2.4, 2.0, 5)
            let mid = 0.01 + 0.06 * fbm(cos(az) * 3.6, sin(az) * 3.6, 7.0, 5)
            let near = -0.03 + 0.06 * fbm(cos(az) * 5.3, sin(az) * 5.3, 11.0, 4)
            // The hills keep some light away from the sun too: black would let the room show through.
            let lit = max(away, 0.75)
            mix3(out.x, out.y, out.z, 0.10 * lit, 0.055 * lit, 0.10 * lit, 0.85 * cover(y, far), &out)
            let m = cover(y, mid)
            if m > 0 {
                let rim = smooth(mid - 0.008, mid, y)
                mix3(out.x, out.y, out.z, lerp(0.045, 0.08, rim) * lit, lerp(0.028, 0.045, rim) * lit, lerp(0.058, 0.07, rim) * lit, m, &out)
            }
            let nc = cover(y, near)
            if nc > 0 {
                let ground = 0.024 + 0.008 * smooth(-0.4, near, y)
                mix3(out.x, out.y, out.z, ground * 1.1, ground * 0.8, ground * 1.35, nc, &out)
            }
        }

        private static func aurora(_ x: Float, _ y: Float, _ z: Float, _ out: inout SIMD4<Float>) {
            let az = atan2(x, -z)
            // Polar night: deep blue overhead, a cold glow at the horizon.
            mix3(0.03, 0.055, 0.075, 0.012, 0.022, 0.045, smooth(0, 0.75, abs(y)), &out)
            out.w = y > 0 ? smooth(0, 0.15, y) : 0
            // Curtains, mostly ahead: a bright lower edge that wavers, rays rising from it, green into violet at the top.
            let ahead = smooth(-0.6, 0.4, cos(az))
            // Below the horizon the snow holds only a soft glow of it, no rays.
            let a = y > 0 ? curtain(az, y) * ahead : glowOnSnow(az, y) * ahead
            if a > 0 {
                let top = smooth(0.06, 0.45, abs(y) - curtainBase(az))
                add(&out, (0.05 + 0.20 * top) * a, (0.50 - 0.40 * top) * a, (0.22 + 0.12 * top) * a)
                // A bright aurora outshines the faint stars behind it.
                out.w *= 1 - 0.7 * min(a * 2, 1)
            }
            // The snowfield: a dim, bluish white with soft drifts, holding the aurora's light near the horizon.
            if y < 0 {
                let snow = 0.04 + 0.018 * fbm(x * 6, 0, z * 6, 4)
                mix3(out.x, out.y, out.z, snow * 0.85, snow, snow * 1.25, (0.75 - 0.35 * smooth(0, 0.08, -y)) * smooth(0, 0.015, -y), &out)
            }
        }

        private static func curtainBase(_ az: Float) -> Float {
            0.1 + 0.045 * sin(az * 2.3 + 1.1) + 0.09 * fbm(cos(az) * 3.5, sin(az) * 3.5, 3.3, 4)
        }

        private static func curtain(_ az: Float, _ y: Float) -> Float {
            let h = y - curtainBase(az)
            if h < -0.12 { return 0 }
            // Sharp and brightest at the lower edge, fading slowly upward, with a faint glow just under it.
            let edge = smooth(-0.012, 0.004, h) + (h < 0 ? 0.12 * exp(h * 30) : 0)
            let body = exp(-max(h, 0) * 3.2)
            // Vertical rays: streaks of different strength along the curtain, each several texels of the picture wide,
            // so the glasses (which enlarge each texel about 8 times) show soft rays, not blocks.
            let r = fbm(cos(az) * 22, sin(az) * 22, 5.5, 3)
            let rays = 0.25 + 1.2 * r * r
            // The curtain folds: its strength rises and falls along it.
            let fold = 0.4 + 0.6 * smooth(0.3, 0.7, fbm(cos(az) * 4, sin(az) * 4, 9.1, 3))
            return edge * body * rays * fold
        }

        /// The aurora's light on the snow below it: a soft band near the horizon, following the curtain's folds.
        private static func glowOnSnow(_ az: Float, _ y: Float) -> Float {
            let fold = 0.4 + 0.6 * smooth(0.3, 0.7, fbm(cos(az) * 4, sin(az) * 4, 9.1, 3))
            return 0.22 * fold * exp(y * 14)
        }

        private static func studio(_ x: Float, _ y: Float, _ z: Float, _ out: inout SIMD4<Float>) {
            let az = atan2(x, -z)
            let front = 0.5 + 0.5 * cos(az)
            // One smooth curve from floor to wall to ceiling (a cyclorama: no corner line), lightest just below eye
            // level, where the floor turns up, and toward ahead.
            let t = (y + 0.06) / 0.38
            let l = 0.022 + 0.075 * exp(-t * t) * (0.35 + 0.65 * front * front)
            set(&out, l * 1.06, l, l * 0.94)
            // A warm spotlight on the wall ahead, above and behind the windows.
            let spot = exp(-(1 - dot(x, y, z, 0, 0.3, -1)) / 0.012)
            add(&out, 0.075 * spot, 0.058 * spot, 0.04 * spot)
            // Its pool on the floor ahead.
            if y < 0 {
                let dz = z + 0.6
                let pool = exp(-(x * x + dz * dz) / 0.07) * smooth(0.15, 0.5, -y)
                add(&out, 0.05 * pool, 0.038 * pool, 0.025 * pool)
            }
            // A very slight grain, so the large dark areas do not look flat.
            let g = (fbm(x * 90, y * 90, z * 90, 2) - 0.5) * 0.005
            add(&out, g, g, g)
        }

        // ---- stars and noise ----

        /// 0 to 1 from integer-valued x, y and z (an integer hash: cheap, and the same on every phone, Android's too).
        public static func hash(_ x: Float, _ y: Float, _ z: Float) -> Float {
            var h = Int32(x) &* 374761393 &+ Int32(y) &* 668265263 &+ Int32(z) &* 1274126177
            h = (h ^ Int32(bitPattern: UInt32(bitPattern: h) >> 13)) &* 1274126177
            h = h ^ Int32(bitPattern: UInt32(bitPattern: h) >> 16)
            return Float(h & 0xFFFFFF) / 16777216
        }

        private static func noise(_ x: Float, _ y: Float, _ z: Float) -> Float {
            let ix = x.rounded(.down), iy = y.rounded(.down), iz = z.rounded(.down)
            let fx = x - ix, fy = y - iy, fz = z - iz
            let ux = fx * fx * (3 - 2 * fx)
            let uy = fy * fy * (3 - 2 * fy)
            let uz = fz * fz * (3 - 2 * fz)
            let x00 = lerp(hash(ix, iy, iz), hash(ix + 1, iy, iz), ux)
            let x10 = lerp(hash(ix, iy + 1, iz), hash(ix + 1, iy + 1, iz), ux)
            let x01 = lerp(hash(ix, iy, iz + 1), hash(ix + 1, iy, iz + 1), ux)
            let x11 = lerp(hash(ix, iy + 1, iz + 1), hash(ix + 1, iy + 1, iz + 1), ux)
            return lerp(lerp(x00, x10, uy), lerp(x01, x11, uy), uz)
        }

        /// Fractal noise, 0 to 1, over `octaves`.
        public static func fbm(_ x: Float, _ y: Float, _ z: Float, _ octaves: Int) -> Float {
            var sum: Float = 0, amp: Float = 0.5, f: Float = 1, norm: Float = 0
            for _ in 0..<octaves {
                sum += amp * noise(x * f, y * f, z * f)
                norm += amp
                amp *= 0.5
                f *= 2.03
            }
            return sum / norm
        }

        private static func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

        /// How much of a point at height `y` a hill whose top is at `edge` covers: 1 below, 0 above, smoothed over about
        /// a texel of the picture, so the glasses (which enlarge each texel about 8 times) show a clean line, not steps.
        private static func cover(_ y: Float, _ edge: Float) -> Float { 1 - smooth(edge - edgeSoft, edge + edgeSoft, y) }

        private static let edgeSoft: Float = 0.0022

        private static func smooth(_ e0: Float, _ e1: Float, _ v: Float) -> Float {
            let t = min(max((v - e0) / (e1 - e0), 0), 1)
            return t * t * (3 - 2 * t)
        }

        private static func dot(_ x: Float, _ y: Float, _ z: Float, _ a: Float, _ b: Float, _ c: Float) -> Float {
            let l = (a * a + b * b + c * c).squareRoot()
            return (x * a + y * b + z * c) / l
        }

        private static func mix3(_ r0: Float, _ g0: Float, _ b0: Float, _ r1: Float, _ g1: Float, _ b1: Float, _ t: Float, _ out: inout SIMD4<Float>) {
            out.x = lerp(r0, r1, t)
            out.y = lerp(g0, g1, t)
            out.z = lerp(b0, b1, t)
        }

        private static func add(_ out: inout SIMD4<Float>, _ r: Float, _ g: Float, _ b: Float) {
            out.x += r; out.y += g; out.z += b
        }

        private static func set(_ out: inout SIMD4<Float>, _ r: Float, _ g: Float, _ b: Float) {
            out.x = r; out.y = g; out.z = b
        }

        private static func scale(_ out: inout SIMD4<Float>, _ k: Float) {
            out.x *= k; out.y *= k; out.z *= k
        }

        /// The equirectangular point (u, v) of the unit direction (x, y, z); `sample`'s inverse.
        public static func uv(_ x: Float, _ y: Float, _ z: Float) -> (Float, Float) {
            let yaw = atan2(x, -z)
            let pitch = asin(min(max(y, -1), 1))
            return (yaw / (2 * Float.pi) + 0.5, 0.5 - pitch / Float.pi)
        }
    }
}
