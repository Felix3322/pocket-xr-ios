import Foundation
import MessageUI
import PocketXRCore
import UIKit

/// "Send logs to Mike" (Android 1.1.14, the Mac's SendLogs): one zip of this run's log, the run before's, and the
/// glasses and head tracking report, every line through LogScrub, on an email to Mike for the user to read, add to and
/// send. With no Mail account set up, the share sheet opens with the zip and Mike's address is copied. Nothing leaves
/// the phone unless the user sends it.
@MainActor
final class SendLogs: NSObject, MFMailComposeViewControllerDelegate {
    static let shared = SendLogs()

    /// The line under the button: what goes, and that the user sends it.
    static var whatIsSent: String {
        L("Emails Mike one zip of Pocket XR's logs and head tracking details, with your app version, iPhone or iPad, iOS version and glasses. Email addresses, account and Wi-Fi names and IP addresses are taken out. Nothing goes until you tap send.")
    }

    /// From the buttons: the report and the glasses line from what the app knows now.
    func send(display: DisplayInfo, probe: ProbeState, status: @escaping @MainActor (String) -> Void) {
        let screen = display.connected ? "a \(Int(display.nativeWidth))x\(Int(display.nativeHeight)) screen plugged in now" : "none plugged in now"
        let glasses = "\(GlassesChoice.model)\(GlassesChoice.picked ? " (picked)" : ""), \(screen), head tracking \(probe.link.rawValue)"
        send(report: Report.make(display: display, probe: probe).text, glasses: glasses, status: status)
    }

    /// [report]: Report.text, the glasses and head tracking details. [status]: a line for the screen, as it goes.
    func send(report: String, glasses: String, status: @escaping @MainActor (String) -> Void) {
        status(L("Getting the logs ready..."))
        let info = LogBundle.Info(appVersion: AppInfo.version, build: AppInfo.build, device: Report.deviceModel(),
                                  system: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)",
                                  glasses: glasses, timeUtc: Self.utcNow())
        DispatchQueue.global(qos: .userInitiated).async {
            let made = Result { try Self.build(info: info, report: report) }
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    switch made {
                    case .success(let zip): self.open(zip, info: info, status: status)
                    case .failure(let e):
                        AppLog.line("send logs: not zipped: \(e.localizedDescription)")
                        status(String(format: L("Could not put the logs together: %@"), e.localizedDescription))
                    }
                }
            }
        }
    }

    nonisolated private static func utcNow() -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy-MM-dd HH:mm"
        return f.string(from: Date())
    }

    /// The zip in the temporary folder: pocketxr-logs-<time>/ with about.txt, report.txt and logs/.
    nonisolated private static func build(info: LogBundle.Info, report: String) throws -> URL {
        let fm = FileManager.default
        let stamp = utcNow().replacingOccurrences(of: "-", with: "").replacingOccurrences(of: " ", with: "-").replacingOccurrences(of: ":", with: "")
        let name = "pocketxr-ios-logs-\(stamp)"
        let work = fm.temporaryDirectory.appendingPathComponent(name, isDirectory: true)
        try? fm.removeItem(at: work)
        try fm.createDirectory(at: work.appendingPathComponent("logs"), withIntermediateDirectories: true)
        var files = ["report.txt"]
        try LogScrub.text(report).write(to: work.appendingPathComponent("report.txt"), atomically: true, encoding: .utf8)
        for url in [AppLog.fileURL, AppLog.previousURL] {
            guard let data = fm.contents(atPath: url.path) else { continue }
            let text = LogBundle.tail(String(decoding: data, as: UTF8.self))
            try LogScrub.text(text).write(to: work.appendingPathComponent("logs").appendingPathComponent(url.lastPathComponent),
                                          atomically: true, encoding: .utf8)
            files.append("logs/" + url.lastPathComponent)
        }
        try LogScrub.text(LogBundle.about(info, files: files)).write(to: work.appendingPathComponent("about.txt"), atomically: true, encoding: .utf8)

        // iOS zips a folder for us when it is read "for uploading".
        let zip = fm.temporaryDirectory.appendingPathComponent(name + ".zip")
        try? fm.removeItem(at: zip)
        var coordinatorError: NSError?
        var copyError: Error?
        NSFileCoordinator().coordinate(readingItemAt: work, options: .forUploading, error: &coordinatorError) { zipped in
            do { try fm.copyItem(at: zipped, to: zip) } catch { copyError = error }
        }
        try? fm.removeItem(at: work)
        if let e = coordinatorError ?? copyError { throw e }
        return zip
    }

    private func open(_ zip: URL, info: LogBundle.Info, status: @escaping @MainActor (String) -> Void) {
        let size = (try? FileManager.default.attributesOfItem(atPath: zip.path)[.size] as? Int) ?? 0
        AppLog.line("send logs: \(zip.lastPathComponent), \(size / 1024) KB")
        guard let top = Self.topViewController() else {
            status(String(format: L("No email app found. The logs are saved as %@."), zip.lastPathComponent))
            return
        }
        if MFMailComposeViewController.canSendMail(), let data = try? Data(contentsOf: zip) {
            let mail = MFMailComposeViewController()
            mail.mailComposeDelegate = self
            mail.setToRecipients([LogBundle.email])
            mail.setSubject(LogBundle.subject(info))
            mail.setMessageBody(LogBundle.body(info), isHTML: false)
            mail.addAttachmentData(data, mimeType: "application/zip", fileName: zip.lastPathComponent)
            self.status = status
            top.present(mail, animated: true)
            status("")
            return
        }
        // Android 1.6.19 (a tester with no email app did not know where to send the zip): the address copied and said.
        UIPasteboard.general.string = LogBundle.email
        AppLog.line("send logs: no Mail account; the share sheet opens with Mike's address copied")
        let share = UIActivityViewController(activityItems: [zip], applicationActivities: nil)
        if let pop = share.popoverPresentationController {
            pop.sourceView = top.view
            pop.sourceRect = CGRect(x: top.view.bounds.midX, y: top.view.bounds.midY, width: 1, height: 1)
            pop.permittedArrowDirections = []
        }
        top.present(share, animated: true)
        status(String(format: L("Send it to %@ (the address is copied)"), LogBundle.email))
    }

    private var status: (@MainActor (String) -> Void)?

    nonisolated func mailComposeController(_ controller: MFMailComposeViewController, didFinishWith result: MFMailComposeResult, error: Error?) {
        MainActor.assumeIsolated {
            AppLog.line("send logs: email \(result == .sent ? "sent" : result == .saved ? "saved as a draft" : result == .failed ? "failed" : "cancelled")")
            switch result {
            case .sent: status?(L("The logs are on their way to Mike."))
            case .failed: status?(String(format: L("Could not put the logs together: %@"), error?.localizedDescription ?? "?"))
            default: status?("")
            }
            status = nil
            controller.dismiss(animated: true)
        }
    }

    /// The phone screen's front-most view controller (the glasses' screen takes no touches).
    static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .filter { $0.session.role == .windowApplication }
        let windows = scenes.flatMap(\.windows)
        guard var vc = (windows.first(where: \.isKeyWindow) ?? windows.first)?.rootViewController else { return nil }
        while let shown = vc.presentedViewController { vc = shown }
        return vc
    }
}
