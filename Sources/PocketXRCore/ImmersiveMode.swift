import Foundation

/// Android 0.5.24 and 0.5.27's Fit video, for a web window: the window snaps to 16:9 at its own height, and the page
/// gets a phone's width (`smallestCss`, under the 600 px where sites take their tablet layout), so a video site lays
/// out as on a phone held sideways: the player full width, no chat beside it. A second press puts the window back.
public enum VideoFit {
    public static let aspect = 16.0 / 9
    /// A phone's smallest width, CSS pixels (Android's 520 dp).
    public static let smallestCss = 520.0

    /// The layout size for a 16:9 page at a phone's width, with the window's keys (`barHeight`) under it.
    public static func layout(barHeight: Double) -> (width: Double, height: Double) {
        ((smallestCss * aspect).rounded(), smallestCss + barHeight)
    }

    /// The width, degrees, that keeps a window's height at a new shape `aspect` (its whole layout's width over height),
    /// inside the window limits.
    public static func widthKeepingHeight(_ w: SpaceWindow, aspect: Double) -> Double {
        let h = w.heightDeg * .pi / 360
        let width = 2 * atan(tan(h) * aspect) * 180 / .pi
        return min(max(width, SpaceLayout.minWidthDeg), SpaceLayout.maxWidthDeg)
    }
}

/// Android 0.5.37 to 1.6.63's Immersive: one window becomes a movie screen ahead, as big as fits in 90 % of the view
/// (its own shape kept, or the view's when its shape is far from it), while the others recede and fade to nothing,
/// one after the other. Pressed again, all comes back. iOS draws windows flat, so the cinema is flat (Android 1.6.63
/// curves it).
public struct ImmersiveMode: Sendable {
    public enum Phase: Sendable { case idle, entering, on, exiting }

    public private(set) var phase = Phase.idle
    public private(set) var heroId: UUID?
    private var start = 0.0
    private var from = [UUID: SpaceWindow]()
    private var cinema: SpaceWindow?
    private var order = [UUID]()

    public var active: Bool { phase != .idle }

    public init() {}

    // 0.5.38: far, and inside FIT of the view each way. 1.6.1: 0.90 nearly fills it with a small margin all round.
    public static let cinemaDistance = 5.0
    public static let fit = 0.90
    /// 1.6.0: how far a window's shape may be from the view's before Immersive gives it the view's shape.
    public static let reshapeRatio = 1.2
    public static let recede = 1.35
    public static let enterS = 0.70, exitS = 0.55, leaveS = 0.45, returnS = 0.40, returnDelayS = 0.15, staggerS = 0.06

    /// Enters with `heroId`'s window, the cinema in front of `gazeYawDeg`, for a view `viewWDeg` by `viewHDeg`. False if
    /// it is not there.
    public mutating func enter(_ windows: [SpaceWindow], heroId: UUID, gazeYawDeg: Double, viewWDeg: Double, viewHDeg: Double, now: Double) -> Bool {
        guard let hero = windows.first(where: { $0.id == heroId }) else { return false }
        self.heroId = heroId
        from = Dictionary(uniqueKeysWithValues: windows.map { ($0.id, $0) })
        cinema = Self.cinema(hero, gazeYawDeg: gazeYawDeg, viewWDeg: viewWDeg, viewHDeg: viewHDeg)
        // The others leave nearest first from the hero outward, so the room empties away from it.
        order = windows.filter { $0.id != heroId }
            .sorted { abs(Self.wrap($0.yawDeg - hero.yawDeg)) < abs(Self.wrap($1.yawDeg - hero.yawDeg)) }.map { $0.id }
        phase = .entering
        start = now
        return true
    }

    public mutating func exit(now: Double) {
        if phase == .entering || phase == .on {
            phase = .exiting
            start = now
        }
    }

    /// The windows to show at `now` from the current ones (windows opened or closed meanwhile are left as they are),
    /// and whether this step ends a phase; nil while idle or on.
    public mutating func step(_ windows: [SpaceWindow], now: Double) -> (windows: [SpaceWindow], done: Bool)? {
        guard let hero = heroId, let c = cinema, let home = from[hero] else { return nil }
        let t = now - start
        var out = windows
        switch phase {
        case .idle, .on:
            return nil
        case .entering:
            let k = Self.easeInOut(t / Self.enterS)
            for i in out.indices {
                let id = out[i].id
                if id == hero {
                    out[i] = Self.blend(home, c, k, keeping: out[i])
                } else if let o = from[id], let n = order.firstIndex(of: id) {
                    let e = Self.easeIn((t - Double(n) * Self.staggerS) / Self.leaveS)
                    out[i].distance = o.distance * (1 + (Self.recede - 1) * e)
                }
            }
            let done = t >= enterTotal
            if done { phase = .on }
            return (out, done)
        case .exiting:
            let k = Self.easeInOut(t / Self.exitS)
            for i in out.indices {
                let id = out[i].id
                if id == hero {
                    out[i] = Self.blend(c, home, k, keeping: out[i])
                    if k >= 1 {
                        out[i].layoutWidth = home.layoutWidth
                        out[i].layoutHeight = home.layoutHeight
                    }
                } else if let o = from[id], let n = order.firstIndex(of: id) {
                    let e = Self.easeOut((t - Self.returnDelayS - Double(n) * Self.staggerS) / Self.returnS)
                    out[i].distance = o.distance * (Self.recede - (Self.recede - 1) * e)
                }
            }
            let done = t >= exitTotal
            if done {
                phase = .idle
                heroId = nil
                cinema = nil
                from = [:]
                order = []
            }
            return (out, done)
        }
    }

    /// How visible window `id` is at `now`: 1 for the hero and while idle, fading for the others.
    public func alpha(_ id: UUID, now: Double) -> Double {
        guard active, id != heroId, let n = order.firstIndex(of: id) else { return 1 }
        let t = now - start
        switch phase {
        case .entering: return 1 - Self.easeIn((t - Double(n) * Self.staggerS) / Self.leaveS)
        case .on: return 0
        case .exiting: return Self.easeOut((t - Self.returnDelayS - Double(n) * Self.staggerS) / Self.returnS)
        case .idle: return 1
        }
    }

    /// Windows that take no presses now: the others while entering, on, and until they have mostly faded back in.
    public func hidden(now: Double) -> Set<UUID> {
        guard active else { return [] }
        return Set(order.filter { alpha($0, now: now) < 0.5 })
    }

    /// 1.6.63: the windows as they are to be saved. While Immersive runs, each window it moves is saved where it was
    /// before (the movie's own place and size; the others at their own distance), so a Space that ends in Immersive
    /// opens as it was before it. Idle, the windows themselves.
    public func home(_ windows: [SpaceWindow]) -> [SpaceWindow] {
        guard active else { return windows }
        return windows.map { w in
            guard let o = from[w.id] else { return w }
            var n = w
            n.yawDeg = o.yawDeg
            n.pitchDeg = o.pitchDeg
            n.distance = o.distance
            n.widthDeg = o.widthDeg
            n.layoutWidth = o.layoutWidth
            n.layoutHeight = o.layoutHeight
            return n
        }
    }

    private var enterTotal: Double { max(Self.enterS, Double(max(order.count - 1, 0)) * Self.staggerS + Self.leaveS) }
    private var exitTotal: Double { max(Self.exitS, Self.returnDelayS + Double(max(order.count - 1, 0)) * Self.staggerS + Self.returnS) }

    /// The cinema screen for `w`: in front of the gaze at the window's own height (1.6.1), as big as fits in `fit` of
    /// the view with its shape kept; a window whose shape is far from the view's takes the view's (1.6.0), so the page
    /// lays itself out to fill it.
    public static func cinema(_ w: SpaceWindow, gazeYawDeg: Double, viewWDeg: Double, viewHDeg: Double) -> SpaceWindow {
        let d = cinemaDistance
        let viewAspect = tan(viewWDeg * .pi / 360) / max(tan(viewHDeg * .pi / 360), 1e-3)
        let ratio = w.aspect / max(viewAspect, 1e-3)
        var c = w
        if ratio > reshapeRatio || ratio < 1 / reshapeRatio {
            // The same area of page, in the view's shape.
            let area = w.layoutWidth * w.layoutHeight
            c.layoutWidth = (area * viewAspect).squareRoot().rounded()
            c.layoutHeight = (c.layoutWidth / viewAspect).rounded()
        }
        let aspect = c.aspect
        func metres(_ deg: Double) -> Double { 2 * d * tan(deg * .pi / 360) }
        var wM = metres(fit * viewWDeg)
        let room = metres(fit * viewHDeg)
        if wM / aspect > room { wM = room * aspect }
        c.widthDeg = 2 * atan(wM / (2 * d)) * 180 / .pi
        c.yawDeg = wrap(gazeYawDeg)
        c.distance = d
        return c
    }

    /// `a` to `b` at `k`: direction the short way round, distance and size eased together; the layout is `b`'s from the
    /// start (the page lays out once, not every frame). Anything else is `keeping`'s.
    static func blend(_ a: SpaceWindow, _ b: SpaceWindow, _ k: Double, keeping: SpaceWindow) -> SpaceWindow {
        var n = keeping
        n.yawDeg = wrap(a.yawDeg + wrap(b.yawDeg - a.yawDeg) * k)
        n.pitchDeg = a.pitchDeg + (b.pitchDeg - a.pitchDeg) * k
        n.distance = a.distance + (b.distance - a.distance) * k
        n.widthDeg = a.widthDeg + (b.widthDeg - a.widthDeg) * k
        n.layoutWidth = b.layoutWidth
        n.layoutHeight = b.layoutHeight
        return n
    }

    static func wrap(_ deg: Double) -> Double {
        var d = deg.truncatingRemainder(dividingBy: 360)
        if d > 180 { d -= 360 }
        if d < -180 { d += 360 }
        return d
    }

    /// Cubic ease in and out (a smooth start and landing, no overshoot).
    public static func easeInOut(_ x: Double) -> Double {
        let t = min(max(x, 0), 1)
        return t < 0.5 ? 4 * t * t * t : 1 - pow(-2 * t + 2, 3) / 2
    }

    public static func easeIn(_ x: Double) -> Double { pow(min(max(x, 0), 1), 3) }
    public static func easeOut(_ x: Double) -> Double { 1 - pow(1 - min(max(x, 0), 1), 3) }
}
