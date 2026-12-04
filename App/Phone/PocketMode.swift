import SwiftUI
import UIKit

/// Android's Pocket mode: a black, locked phone screen while the glasses keep running, for a phone in a pocket. The
/// phone's screen goes to its lowest brightness and takes no touches but a long hold on the lock. The app stays open
/// (iOS stops the glasses' picture when the phone locks), so the phone does not sleep while it is on.
struct PocketModeView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var brightnessBefore: CGFloat = 0.5
    @State private var holding = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 14) {
                Spacer()
                Image(systemName: holding ? "lock.open.fill" : "lock.fill")
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white.opacity(holding ? 0.6 : 0.25))
                    .frame(width: 96, height: 96)
                    .background(Circle().fill(Color.white.opacity(holding ? 0.12 : 0.05)))
                    .onLongPressGesture(minimumDuration: 1.2, pressing: { holding = $0 }) { leave() }
                    .accessibilityLabel("Hold to leave Pocket mode")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { leave() }
                Text("A black, locked phone screen. The glasses keep running. Hold the lock to leave.")
                    .multilineTextAlignment(.center)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.25))
                Spacer().frame(height: 60)
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear {
            brightnessBefore = UIScreen.main.brightness
            UIScreen.main.brightness = 0
            UIApplication.shared.isIdleTimerDisabled = true
            AppLog.line("pocket mode: on, the phone's screen black at its lowest brightness (it was \(Int(brightnessBefore * 100)) %)")
        }
        .onDisappear {
            UIScreen.main.brightness = brightnessBefore
            // The glasses keep the phone awake while they are connected (Glasses.swift); without them it may sleep again.
            UIApplication.shared.isIdleTimerDisabled = SpaceController.shared.onGlasses
            AppLog.line("pocket mode: off")
        }
    }

    private func leave() {
        UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        dismiss()
    }
}
