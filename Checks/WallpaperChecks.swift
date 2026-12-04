import Foundation
import simd

/// Android 1.6.37 and 1.6.41: the wallpaper's scenes, stars, pictures and settings (Android's WallpaperTest, ported).
func wallpaperChecks() {
    typealias P = Wallpaper.Painter
    check(!Wallpaper.Settings().on, "the wallpaper is off until chosen")
    for s in Wallpaper.Scene.allCases { check(Wallpaper.Scene.of(s.rawValue) == s, "\(s) saved by its key") }
    check(Wallpaper.Scene.of("gone in a later version") == .none && Wallpaper.Scene.of(nil) == .none, "an unknown key is none")
    check(Set(Wallpaper.Scene.shown) == Set(Wallpaper.Scene.allCases), "every scene is shown")
    check(Wallpaper.Scene.nightSky.rawValue == "night_sky", "the keys are Android's")

    let painted: [Wallpaper.Scene] = [.nightSky, .dusk, .aurora, .studio]
    // No seam where the picture wraps.
    for scene in painted {
        for v: Float in [0.2, 0.45, 0.5, 0.55, 0.8] {
            let a = P.sample(scene, u: 0.0001, v: v), b = P.sample(scene, u: 0.9999, v: v)
            check(abs(a.x - b.x) < 0.02 && abs(a.y - b.y) < 0.02 && abs(a.z - b.z) < 0.02, "\(scene) has no seam at v \(v)")
        }
    }
    // Dark enough that the windows stay brightest, and never black, so the room does not show through.
    for scene in painted {
        let w = 64, h = 32
        let px = P.rgba(scene, width: w, height: h)
        var sum: Float = 0
        var darkest: Float = 1
        for o in 0..<(w * h) {
            let l = (px[o * 4] + px[o * 4 + 1] + px[o * 4 + 2]) / 3
            sum += l
            darkest = min(darkest, max(px[o * 4], px[o * 4 + 1], px[o * 4 + 2]))
        }
        let mean = sum / Float(w * h)
        check(mean < 0.12, "\(scene) is dark (mean \(mean))")
        check(darkest > P.floor * 0.75, "\(scene) is never black (darkest \(darkest))")
    }
    // Half floats for the glasses.
    check(P.half(1) == 0x3C00 && P.half(0.5) == 0x3800 && P.half(0) == 0, "half floats")
    check(P.rgba16f(.dusk, width: 64, height: 32).count == 64 * 32 * 4, "four half floats a pixel")
    // The same integer hash as Android's.
    check(P.hash(1, 2, 3) == P.hash(1, 2, 3) && P.hash(1, 2, 3) >= 0 && P.hash(1, 2, 3) < 1, "the hash is 0 to 1")
    // Stars: unit directions, brightness 0 to 1; none in the studio.
    let stars = P.stars(.nightSky)
    check(stars.count > 1000, "the night sky has stars (\(stars.count))")
    check(stars.allSatisfy { abs(simd_length(SIMD3($0.x, $0.y, $0.z)) - 1) < 1e-4 && $0.w >= 0 && $0.w <= 1 }, "each star a unit direction and a brightness")
    check(P.stars(.studio).isEmpty, "the studio has no stars")
    check(abs(P.starPeak(0.8, pixelRad: 0.0004) - 0.8) < 1e-6 && P.starPeak(0.8, pixelRad: 0.02) < 0.001, "a star's light spreads over big pixels")
    // Pictures: panoramas all around, others a screen ahead in their own shape.
    check(Wallpaper.isPanorama(width: 8000, height: 4000) && Wallpaper.isPanorama(width: 4096, height: 2048), "2:1 is a panorama")
    check(!Wallpaper.isPanorama(width: 4000, height: 3000) && !Wallpaper.isPanorama(width: 1920, height: 1080), "others are not")
    let f = Wallpaper.frame(width: 1920, height: 1080, widthDeg: 110)
    let arc = f.widthDeg * .pi / 180
    let tall = 2 * tan(f.heightDeg / 2 * .pi / 180)
    check(near(f.widthDeg, 110, 0.01) && near(arc / tall, 16.0 / 9, 0.001), "a 16:9 picture keeps its shape on the cylinder")
    let portrait = Wallpaper.frame(width: 1000, height: 2000, widthDeg: 160)
    check(near(portrait.heightDeg, Wallpaper.maxPictureHeightDeg, 0.01), "a tall portrait is no taller than 120 degrees")
    check(Wallpaper.pictureDeg(500) == Wallpaper.maxPictureDeg && Wallpaper.brightness(0) == Wallpaper.minBrightness, "settings kept in range")
    // uv is the sample's inverse.
    for (u, v): (Float, Float) in [(0.1, 0.3), (0.5, 0.5), (0.8, 0.7)] {
        let yaw = (u - 0.5) * 2 * Float.pi, pitch = (0.5 - v) * Float.pi
        let (u2, v2) = P.uv(sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
        check(abs(u - u2) < 1e-4 && abs(v - v2) < 1e-4, "uv inverts the sample at \(u), \(v)")
    }
    // Saved with the settings, and an old settings file without it reads as none.
    var s = SpaceSettings()
    s.wallpaper = Wallpaper.Settings(scene: .aurora, brightness: 40, pictureDeg: 90)
    if let data = try? JSONEncoder().encode(s), let back = try? JSONDecoder().decode(SpaceSettings.self, from: data) {
        check(back.wallpaper == s.wallpaper, "the wallpaper is saved with the settings")
    } else {
        check(false, "the settings with a wallpaper encode and decode")
    }
    if let old = try? JSONDecoder().decode(SpaceSettings.self, from: Data("{}".utf8)) {
        check(old.wallpaper.scene == .none, "settings from before have no wallpaper")
    }
}
