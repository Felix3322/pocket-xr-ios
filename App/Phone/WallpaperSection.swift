import PhotosUI
import PocketXRCore
import SwiftUI

/// Android 1.6.37's Wallpaper card, in Settings: a row of the scenes to choose from, the brightness, and your own
/// picture (a 360 panorama all around, any other picture a big screen ahead as wide as you set).
struct WallpaperSection: View {
    @ObservedObject var space = SpaceController.shared
    @ObservedObject private var store = WallpaperStore.shared
    @State private var photo: PhotosPickerItem?
    @State private var saved: String?
    @State private var havePicture = FileManager.default.fileExists(atPath: WallpaperStore.pictureURL.path)

    private var w: Wallpaper.Settings { space.tracking.wallpaper }

    var body: some View {
        Section {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(Wallpaper.Scene.shown, id: \.self) { scene in
                        tile(scene)
                    }
                }
                .padding(.vertical, 4)
            }
            if w.on {
                VStack(alignment: .leading) {
                    Text(String(format: L("Brightness: %d %%"), w.brightness))
                    Slider(value: Binding(get: { Double(w.brightness) }, set: { v in
                        var n = w
                        n.brightness = Int(v.rounded())
                        space.setWallpaper(n)
                    }), in: Double(Wallpaper.minBrightness)...Double(Wallpaper.maxBrightness), step: 5)
                }
            }
            if w.scene == .picture {
                if !panorama {
                    VStack(alignment: .leading) {
                        Text(String(format: L("Picture width: %d°"), w.pictureDeg))
                        Slider(value: Binding(get: { Double(w.pictureDeg) }, set: { v in
                            var n = w
                            n.pictureDeg = Int(v.rounded())
                            space.setWallpaper(n)
                        }), in: Double(Wallpaper.minPictureDeg)...Double(Wallpaper.maxPictureDeg), step: 5)
                    }
                }
                Text("A 360° panorama (twice as wide as it is tall) goes all around you. Any other picture is a big screen ahead, lit by its own colours.")
                    .font(.footnote).foregroundStyle(.secondary)
                PhotosPicker(selection: $photo, matching: .images) {
                    Text(havePicture ? "Choose another picture" : "Choose a picture")
                }
                if let saved { Text(saved).font(.footnote).foregroundStyle(.secondary) }
            }
        } header: {
            Text("Wallpaper")
        } footer: {
            Text("A place behind your windows, far away, that hides the room you see through the glasses. Off until you choose one.")
        }
        .onChange(of: photo) { _, item in
            guard let item else { return }
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                let size = await Task.detached { data.flatMap { WallpaperStore.savePicture($0) } }.value
                photo = nil
                if let size {
                    let (pw, ph) = size
                    havePicture = true
                    saved = Wallpaper.isPanorama(width: pw, height: ph)
                        ? String(format: L("Panorama ready: %d × %d, all around you"), pw, ph)
                        : String(format: L("Picture ready: %d × %d"), pw, ph)
                    AppLog.line("wallpaper: picture saved, \(pw)x\(ph)")
                    store.forgetPictureThumbnail()
                    var n = w
                    n.scene = .picture
                    space.setWallpaper(n, force: true)
                } else {
                    saved = L("That picture could not be opened")
                    AppLog.line("wallpaper: the picture chosen could not be opened")
                }
            }
        }
    }

    private var panorama: Bool {
        if case .picture(_, let p, _, _, _) = store.loaded { return p }
        return false
    }

    private func tile(_ scene: Wallpaper.Scene) -> some View {
        let chosen = w.scene == scene
        return Button {
            var n = w
            n.scene = scene
            space.setWallpaper(n)
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10).fill(Color.black)
                    if let img = store.thumbnail(scene) {
                        Image(uiImage: img).resizable().aspectRatio(contentMode: .fill)
                    } else if scene == .picture {
                        Text("+").font(.title).foregroundStyle(.white.opacity(0.8))
                    }
                }
                .frame(width: 96, height: 54)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(chosen ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: chosen ? 3 : 1))
                Text(L(scene.title)).font(.caption).foregroundStyle(chosen ? Color.primary : Color.secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(chosen ? String(format: L("%@, chosen"), L(scene.title)) : L(scene.title))
    }
}
