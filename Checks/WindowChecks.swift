import Foundation

// The iOS Space's windows and pointer (Sources/PocketXRCore/SpaceWindows.swift).

func windowChecks() {
    // Aims and directions agree with the panels' own frame: yaw left positive, -z ahead.
    let ahead = SpaceAim(yawDeg: 0, pitchDeg: 0).direction
    check(near(ahead.z, -1) && near(ahead.x, 0), "straight ahead is -z")
    let left = SpaceAim(yawDeg: 90, pitchDeg: 0).direction
    check(near(left.x, -1, 1e-9), "yaw 90 is to the left (-x)")
    let back = SpaceAim.of(SpaceAim(yawDeg: 33, pitchDeg: -12).direction)
    check(near(back.yawDeg, 33, 1e-9) && near(back.pitchDeg, -12, 1e-9), "aim round trip")
    let panelCentre = PanelCurve.point(PanelPlacement(yawDeg: 25, pitchDeg: 10, widthDeg: 40, aspect: 1.6, distance: 1.4), x: 0, y: 0)
    let centreAim = SpaceAim.of(panelCentre)
    check(near(centreAim.yawDeg, 25, 1e-9) && near(centreAim.pitchDeg, 10, 1e-9), "a panel's centre is at its yaw and pitch")
    check(near(SpaceAim.wrap(190), -170) && near(SpaceAim.wrap(-190), 170), "wrap")

    // Opening: the first window goes where you look; the next goes beside it, not on top.
    var s = SpaceWindows()
    let a = s.open(.web(url: "https://example.com"), title: "A", layoutWidth: 1280, layoutHeight: 800, at: SpaceAim(yawDeg: 0, pitchDeg: 0))!
    check(near(a.yawDeg, 0) && s.focused == a.id, "first window at the aim and focused")
    let b = s.open(.launcher, title: "B", layoutWidth: 960, layoutHeight: 600, at: SpaceAim(yawDeg: 2, pitchDeg: 0))!
    check(s.overlapping(b) == nil, "second window does not overlap the first")
    check(abs(b.yawDeg) > 20, "second window moved beside the first")
    check(s.focused == b.id, "the new window is focused")

    // The pointer finds the window it is on, with u, v from the top left.
    let hitA = s.hit(SpaceAim(yawDeg: 0, pitchDeg: 0))
    check(hitA?.id == a.id && near(hitA?.u ?? -1, 0.5, 1e-9) && near(hitA?.v ?? -1, 0.5, 1e-9), "hit in the middle of A")
    let upperLeft = s.hit(SpaceAim(yawDeg: 10, pitchDeg: 5))
    check(upperLeft?.id == a.id && (upperLeft?.u ?? 1) < 0.5 && (upperLeft?.v ?? 1) < 0.5, "up and left of the middle is u, v < 0.5")
    check(s.hit(SpaceAim(yawDeg: 180, pitchDeg: 0)) == nil, "nothing behind")
    if let p = s.point(a.id, u: 0.25, v: 0.75) {
        let h = s.hit(SpaceAim.of(p))
        check(h?.id == a.id && near(h?.u ?? 0, 0.25, 1e-9) && near(h?.v ?? 0, 0.75, 1e-9), "point and hit agree")
    } else {
        check(false, "point on A")
    }

    // Moving, resizing, pushing, bending; nothing while locked.
    s.move(a.id, dYawDeg: 5, dPitchDeg: 100)
    check(near(s.window(a.id)!.yawDeg, 5) && near(s.window(a.id)!.pitchDeg, SpaceLayout.maxPitchDeg), "move, pitch clamped")
    s.resize(a.id, dWidthDeg: -100)
    check(near(s.window(a.id)!.widthDeg, SpaceLayout.minWidthDeg), "resize clamped to the minimum")
    let d0 = s.window(a.id)!.distance
    s.push(a.id, steps: 1)
    check(near(s.window(a.id)!.distance, d0 * SpaceWindows.pushStep), "push one step")
    s.push(a.id, steps: -50)
    check(near(s.window(a.id)!.distance, SpaceLayout.minDistance), "pull clamped")
    s.bend(a.id, dCurve: 10)
    check(near(s.window(a.id)!.curve, PanelCurve.maxCurve), "bend clamped")
    s.locked = true
    let before = s
    s.move(a.id, dYawDeg: 10, dPitchDeg: 0)
    s.resize(a.id, dWidthDeg: 10)
    s.push(a.id, steps: 2)
    s.moveAll(dYawDeg: 3, dPitchDeg: 3)
    s.arrange(.row)
    check(s == before, "locked: nothing moves or resizes")
    s.locked = false

    // Snapping: a window dropped near another's edge lines up one gap away at the same pitch.
    var t = SpaceWindows()
    let l = t.open(.web(url: "x"), title: "L", layoutWidth: 1280, layoutHeight: 800, at: SpaceAim(yawDeg: 0, pitchDeg: 0))!
    var r = t.open(.web(url: "y"), title: "R", layoutWidth: 1280, layoutHeight: 800, at: SpaceAim(yawDeg: -60, pitchDeg: 0))!
    t.move(r.id, dYawDeg: 60 - 40 - SpaceLayout.gapDeg - 1.5, dPitchDeg: 2) // its left edge 1.5 deg past where it snaps
    check(t.snap(r.id), "snaps when close")
    r = t.window(r.id)!
    check(near(SpaceAim.wrap(l.yawDeg - r.yawDeg), 40 + SpaceLayout.gapDeg, 1e-9) && near(r.pitchDeg, 0), "snapped one gap to the right, level")
    t.move(r.id, dYawDeg: -20, dPitchDeg: 0)
    check(!t.snap(r.id), "no snap when far")

    // Arranging: three across, centred.
    var u = SpaceWindows()
    for k in 0..<3 {
        u.open(.web(url: "\(k)"), title: "\(k)", layoutWidth: 1280, layoutHeight: 800, at: SpaceAim(yawDeg: Double(k) * 80, pitchDeg: 0))
    }
    u.arrange(.row)
    let yaws = u.windows.map { $0.yawDeg }.sorted()
    check(yaws.count == 3 && near(yaws[1], 0, 1e-9) && near(yaws[0], -yaws[2], 1e-9), "row arrangement is centred")
    check(u.windows.allSatisfy { u.overlapping($0) == nil }, "arranged windows do not overlap")

    // Making room: a window dropped on another moves beside it.
    var room = u
    let extra = room.open(.launcher, title: "L", layoutWidth: 960, layoutHeight: 600, widthDeg: 30, at: SpaceAim(yawDeg: 90, pitchDeg: 0))!
    if let i = room.index(extra.id) { room.windows[i].yawDeg = 0 }
    room.makeRoom(for: extra.id)
    check(room.overlapping(room.window(extra.id)!) == nil, "makeRoom clears the overlap")

    // Shapes: the content gets the ratio, about the same area, unchanged when locked.
    var sh = SpaceWindows()
    let sw = sh.open(.web(url: "s"), title: "S", layoutWidth: 1280, layoutHeight: 856, at: SpaceAim(yawDeg: 0, pitchDeg: 0))!
    sh.shape(sw.id, .phone, barHeight: 56)
    let shaped = sh.window(sw.id)!
    check(WindowShape.current(width: shaped.layoutWidth, height: shaped.layoutHeight - 56) == .phone, "shape gives 9:16 content")
    check(abs(shaped.layoutWidth * (shaped.layoutHeight - 56) / (1280 * 800) - 1) < 0.01, "shape keeps the area")
    check(shaped.widthDeg < sw.widthDeg, "a portrait window is narrower in degrees")
    sh.shape(sw.id, .wide, barHeight: 56)
    check(WindowShape.current(width: sh.window(sw.id)!.layoutWidth, height: sh.window(sw.id)!.layoutHeight - 56) == .wide, "back to 16:9")
    sh.locked = true
    let shBefore = sh
    sh.shape(sw.id, .square, barHeight: 56)
    check(sh == shBefore, "no shape change while locked")
    check(WindowShape.current(width: 1280, height: 800) == nil && WindowShape.current(width: 1920, height: 1080) == .wide, "current shape")

    // PC screen slots: the lowest free one, none past six.
    var pcs = SpaceWindows()
    check(pcs.freePcSlot() == 0, "first PC screen is slot 0")
    pcs.open(.pcScreen(slot: 0), title: "PC 1", layoutWidth: 1600, layoutHeight: 956, at: SpaceAim(yawDeg: 0, pitchDeg: 0))
    pcs.open(.pcScreen(slot: 2), title: "PC 3", layoutWidth: 1600, layoutHeight: 956, at: SpaceAim(yawDeg: 0, pitchDeg: 0))
    check(pcs.freePcSlot() == 1, "a gap is filled first")
    pcs.open(.pcScreen(slot: 1), title: "PC 2", layoutWidth: 1600, layoutHeight: 956, at: SpaceAim(yawDeg: 0, pitchDeg: 0))
    check(pcs.freePcSlot() == 3, "a fourth PC screen (Android 1.6.20: up to six)")
    for slot in 3..<SpaceWindows.pcScreens {
        pcs.open(.pcScreen(slot: slot), title: "PC \(slot + 1)", layoutWidth: 1600, layoutHeight: 956, at: SpaceAim(yawDeg: 0, pitchDeg: 0))
    }
    check(pcs.freePcSlot() == nil, "no seventh PC screen")
    let pcData = try? JSONEncoder().encode(pcs)
    check(pcData.flatMap { try? JSONDecoder().decode(SpaceWindows.self, from: $0) } == pcs, "PC screens survive a save and load")

    // Focus order follows the windows left to right (yaw falling), wrapping.
    var f = u
    let leftmost = f.windows.max { $0.yawDeg < $1.yawDeg }!.id
    let rightmost = f.windows.min { $0.yawDeg < $1.yawDeg }!.id
    f.focused = rightmost
    f.focusNext(forward: true)
    check(f.focused == leftmost, "focus wraps from the right end to the left")

    // Closing moves the focus to another window.
    f.close(f.focused!)
    check(f.windows.count == 2 && f.focused != nil, "close keeps a focus")

    // At most maxWindows.
    var m = SpaceWindows()
    for k in 0..<(SpaceWindows.maxWindows + 2) {
        m.open(.web(url: "\(k)"), title: "\(k)", layoutWidth: 800, layoutHeight: 600, widthDeg: 20, at: SpaceAim(yawDeg: 0, pitchDeg: 0))
    }
    check(m.windows.count == SpaceWindows.maxWindows, "no more than maxWindows")

    // Android 1.6.20: Windows in the Space up to 12.
    let usual = SpaceWindows.maxWindows
    SpaceWindows.maxWindows = 12
    var twelve = SpaceWindows()
    for k in 0..<14 {
        twelve.open(.web(url: "\(k)"), title: "\(k)", layoutWidth: 800, layoutHeight: 600, widthDeg: 20, at: SpaceAim(yawDeg: 0, pitchDeg: 0))
    }
    check(twelve.windows.count == 12, "Windows in the Space at 12 holds 12")
    SpaceWindows.maxWindows = usual

    // Android 1.6.61: a new window at its own distance.
    var fadeSpace = SpaceWindows()
    let w1 = fadeSpace.open(.web(url: "a"), title: "a", layoutWidth: 800, layoutHeight: 600, widthDeg: 30, distance: 0.8, at: SpaceAim(yawDeg: 0, pitchDeg: 0))
    check(w1?.distance == 0.8, "a new window opens at the distance asked")

    // Android 1.6.53: with the launcher open, the nearer window fades and the pointer goes through it.
    fadeSpace.open(.launcher, title: "Apps", layoutWidth: 960, layoutHeight: 656, widthDeg: 30, at: SpaceAim(yawDeg: 0, pitchDeg: 0))
    if let l = fadeSpace.windows.firstIndex(where: { $0.kind == .launcher }), let a = fadeSpace.windows.firstIndex(where: { $0.title == "a" }) {
        // Put both straight ahead, the window nearer than the launcher.
        fadeSpace.windows[l].yawDeg = 0
        fadeSpace.windows[a].yawDeg = 0
        let launcherId = fadeSpace.windows[l].id
        check(fadeSpace.faded == [fadeSpace.windows[a].id], "the window nearer than the launcher fades")
        check(fadeSpace.hit(SpaceAim(yawDeg: 0, pitchDeg: 0))?.id == launcherId, "and the pointer reaches the launcher through it")
        fadeSpace.close(launcherId)
        check(fadeSpace.faded.isEmpty, "closing the launcher brings it back")
    } else {
        check(false, "the launcher and the window are open")
    }

    // Codable round trip (saved layouts).
    let data = try? JSONEncoder().encode(u)
    let again = data.flatMap { try? JSONDecoder().decode(SpaceWindows.self, from: $0) }
    check(again == u, "windows survive a save and load")

    // The pointer: drags move it, the view keeps it inside and says how far it went past.
    var p = SpacePointer()
    p.drag(dx: SpacePointer.pointsPerDeg * 10, dy: SpacePointer.pointsPerDeg * -5)
    check(near(p.aim.yawDeg, -10) && near(p.aim.pitchDeg, 5), "drag right and up moves right and up")
    let over = p.keep(inside: SpaceAim(yawDeg: 0, pitchDeg: 0), halfWidthDeg: 6, halfHeightDeg: 20)
    check(near(p.aim.yawDeg, -4) && near(over.yawDeg, -6), "kept inside, overshoot reported")
}

/// Android 0.5.24 Fit video and 0.5.37 to 1.6.63 Immersive, flat on iOS.
func immersiveChecks() {
    let bar = 56.0
    let l = VideoFit.layout(barHeight: bar)
    check(l.width == 924 && l.height == 520 + bar, "Fit video gives the page a phone's width at 16:9 (\(l.width)x\(l.height))")
    let tall = SpaceWindow(kind: .web(url: "v"), title: "v", widthDeg: 30, layoutWidth: 1280, layoutHeight: 800)
    let fitted = VideoFit.widthKeepingHeight(tall, aspect: l.width / l.height)
    var after = tall
    after.widthDeg = fitted
    after.layoutWidth = l.width
    after.layoutHeight = l.height
    check(near(after.heightDeg, tall.heightDeg, 0.01), "Fit video keeps the window's height")

    // A 16:9 window in a 52.2 by 30.8 degree view: its own shape, 90 % of the view's height.
    let hero = SpaceWindow(kind: .web(url: "a"), title: "a", yawDeg: 30, pitchDeg: -5, widthDeg: 30, layoutWidth: 1600, layoutHeight: 900)
    let c = ImmersiveMode.cinema(hero, gazeYawDeg: 10, viewWDeg: 52.2, viewHDeg: 30.8)
    let roomTan = tan(0.9 * 30.8 * .pi / 360)
    check(c.layoutWidth == 1600 && c.layoutHeight == 900, "a 16:9 window keeps its shape")
    check(near(tan(c.heightDeg * .pi / 360), roomTan, 1e-6) || c.widthDeg <= 0.9 * 52.2 + 1e-6, "it fits in 90 % of the view")
    check(c.yawDeg == 10 && c.pitchDeg == -5 && c.distance == ImmersiveMode.cinemaDistance, "ahead of the gaze, at its own height, 5 m away")
    let phoneShaped = SpaceWindow(kind: .web(url: "b"), title: "b", widthDeg: 20, layoutWidth: 600, layoutHeight: 1000)
    let r = ImmersiveMode.cinema(phoneShaped, gazeYawDeg: 0, viewWDeg: 52.2, viewHDeg: 30.8)
    let viewAspect = tan(52.2 * .pi / 360) / tan(30.8 * .pi / 360)
    check(abs(r.aspect - viewAspect) < 0.01, "a tall window takes the view's shape (\(r.aspect))")

    // Entering: the others fade and step back; leaving puts everything back.
    let other = SpaceWindow(kind: .web(url: "o"), title: "o", yawDeg: -40, widthDeg: 30, distance: 1.4, layoutWidth: 1280, layoutHeight: 800)
    var m = ImmersiveMode()
    var ws = [hero, other]
    check(m.enter(ws, heroId: hero.id, gazeYawDeg: 10, viewWDeg: 52.2, viewHDeg: 30.8, now: 0), "Immersive starts")
    var t = 0.0
    while m.phase != .on, t < 5 { t += 1.0 / 60; if let s = m.step(ws, now: t) { ws = s.windows } }
    check(m.phase == .on && m.alpha(other.id, now: t) == 0 && m.hidden(now: t) == [other.id], "the other window is gone and takes no presses")
    check(near(ws[0].widthDeg, c.widthDeg, 1e-9) && near(ws[1].distance, 1.4 * ImmersiveMode.recede, 1e-9), "the movie screen is up, the other stepped back")
    check(m.home(ws)[0].widthDeg == hero.widthDeg && m.home(ws)[1].distance == 1.4, "saved as it was before")
    m.exit(now: t)
    let t0 = t
    while m.active, t < t0 + 5 { t += 1.0 / 60; if let s = m.step(ws, now: t) { ws = s.windows } }
    check(!m.active && near(ws[0].widthDeg, hero.widthDeg, 1e-9) && near(ws[0].yawDeg, 30, 1e-9) && near(ws[1].distance, 1.4, 1e-9), "leaving puts every window back")
}
