import Foundation

/// What to set on the glasses themselves, from Pocket XR for Android 1.1.9's GlassesSetup (issue 31: a One Pro in its
/// own Anchor mode, so windows moved twice as far as the head).
///
/// 0.2.1: the first iPhone report (6 Dec 2026, an XREAL One) had the same picture: in the glasses' Anchor mode the
/// windows moved the wrong way at about twice the head's turn, nodding and tilting too. The glasses hold the picture
/// in the room themselves and Pocket XR's head tracking turns it back as well, so it is turned back twice. Until 0.2.1
/// the One's steps were only in Settings > Glasses setup check; now they show by themselves the first time head
/// tracking finds One family glasses, as Android shows its setup page when a model is first plugged in.
public enum GlassesSetup {
    /// The One family's steps (the setup check's picks "one", "onepro" and "oneproplus").
    public static let oneSteps: [String] = [
        "Press X on the glasses once and pick Follow mode, not Anchor.",
        "Press X twice for the glasses' menu: Spatial Screen, Stabilizer, off.",
        "Without head tracking on this iPhone, use Anchor mode instead and turn on Steady mode in Pocket XR: the glasses hold the picture.",
    ]

    /// Android 1.1.9's quick self-check under the steps.
    public static let oneCheck = "Check: look left and right. The windows should stay put. If they move twice as far, the glasses are still in Anchor mode."

    /// The title of the card on the phone.
    public static let cardTitle = "Set up your glasses"

    /// Kept once the user has closed the One family's card.
    public static let seenKey = "setup.seen.one"

    /// Whether the phone shows the setup card now that head tracking has found glasses of [family]: the One family only
    /// (the Aura's settings are put right by Pocket XR over its control link, so it has nothing to set by hand), and
    /// only until the card has been closed once ([seen]).
    public static func showOnPlug(family: Glasses.Family, seen: Bool) -> Bool {
        family == .one && !seen
    }
}
