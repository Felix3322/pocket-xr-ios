import PocketXRCore
import SwiftUI

/// Settings: each PC screen's Screen size (Android 1.6.14) and Screen, a new one or its own (Android 1.6.51). Saved
/// with that PC screen; a change applies when it next connects, as on Android.
struct PcScreensSection: View {
    var body: some View {
        Section {
            ForEach(0..<SpaceWindows.pcScreens, id: \.self) { slot in
                NavigationLink {
                    PcScreenOptions(slot: slot)
                } label: {
                    let s = PcScreenStore.load(slot)
                    LabeledContent(String(format: L("PC screen %@"), "\(slot + 1)"),
                                   value: s.pcName ?? (s.address.isEmpty ? L("Not set up") : s.address))
                }
            }
        } header: {
            Text("PC screens")
        } footer: {
            Text("Up to six PC screens at once, each from its own computer or its own screen there.")
        }
    }
}

private struct PcScreenOptions: View {
    let slot: Int
    @State private var store: PcScreenStore

    init(slot: Int) {
        self.slot = slot
        _store = State(initialValue: PcScreenStore.load(slot))
    }

    var body: some View {
        Form {
            Section {
                Picker("Screen size", selection: Binding(get: { store.screenSize }, set: { v in
                    store.screenSize = v
                    save("size \(v)")
                })) {
                    ForEach(PcScreenShape.sizes, id: \.self) { k in
                        Text(k == "window" ? L("Window") : k.replacingOccurrences(of: "x", with: "×")).tag(k)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(store.ownScreen)
            } header: {
                Text("Screen size")
            } footer: {
                Text("The size your computer makes this screen at. Window follows the window's shape. Needs Pocket XR on the computer, or Apollo; changes apply when the screen next connects.")
            }
            Section {
                Picker("Screen", selection: Binding(get: { store.ownScreen }, set: { v in
                    store.ownScreen = v
                    save(v ? "screen its own" : "screen a new one")
                })) {
                    Text("A new one").tag(false)
                    Text("Its own").tag(true)
                }
                .pickerStyle(.segmented)
            } header: {
                Text("Screen")
            } footer: {
                Text("A new one adds a screen to your computer, beside its own. Its own shows the computer's main screen, as it is (Windows, Mac and Linux). Changes apply when the screen next connects.")
            }
        }
        .navigationTitle(String(format: L("PC screen %@"), "\(slot + 1)"))
    }

    private func save(_ what: String) {
        // Read again first: the PC screen may have paired since this page opened.
        var s = PcScreenStore.load(slot)
        s.screenSize = store.screenSize
        s.ownScreen = store.ownScreen
        s.save(slot)
        AppLog.line("pc screen \(slot + 1): \(what) (applies at the next connect)")
    }
}
