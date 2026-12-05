import Foundation

/// Android's LogScrub (1.1.14), for "Send logs to Mike": personal details taken out of a log line before it leaves the
/// phone. Email addresses, account names, Wi-Fi names, MAC addresses and IP addresses become a marker. The glasses' own
/// link stays (169.254.x.x and fe80:: link-local addresses), as do 127.x, 0.0.0.0 and netmasks, which say nothing about
/// where the phone is. [secrets] are extra words to take out wherever they appear.
public enum LogScrub {
    public static let emailMark = "<email>"
    public static let accountMark = "<account>"
    public static let wifiMark = "<wifi>"
    public static let ipMark = "<ip>"
    public static let macMark = "<mac>"

    /// Shorter words are not taken out as secrets: "Home" would take whole log lines with it.
    public static let minSecret = 4

    private static func re(_ p: String) -> NSRegularExpression { try! NSRegularExpression(pattern: p) }
    private static let email = re("[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\\.[A-Za-z0-9-]+)*\\.[A-Za-z]{2,}")
    private static let accountBrace = re("(Account \\{name=)([^,}]*)")
    private static let account = re("(?i)(\\b(?:account|accountName|account name|user ?name)\\s*[:=]\\s*)(\"[^\"]*\"|[^,;\\s}\\]]+)")
    private static let wifiConnected = re("(Wifi is connected to )\"[^\"]*\"")
    // Not BSSID: that is the router's MAC address, taken out as one.
    private static let wifiKey = re("(?i)(\\bSSID\\b\"?\\s*[:=]\\s*)(\"[^\"]*\"|'[^']*'|[^,;\\s}\\]]+)")
    private static let mac = re("(?<![0-9A-Fa-f:-])(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f:-])")
    private static let ipv4 = re("(?<![\\d.])(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})\\.(\\d{1,3})(?!\\.?\\d)")
    private static let ipv6 = re("(?<![0-9A-Fa-f:])(?:[0-9A-Fa-f]{0,4}:){2,7}[0-9A-Fa-f]{0,4}(?:%[\\w.]+)?(?![0-9A-Fa-f:])")

    public static func line(_ text: String, secrets: [String] = []) -> String {
        var s = text
        for w in secrets where w.count >= minSecret && s.contains(w) { s = s.replacingOccurrences(of: w, with: wifiMark) }
        if s.contains("@") { s = replace(email, in: s) { _ in emailMark } }
        if s.range(of: "ccount", options: .caseInsensitive) != nil || s.range(of: "name", options: .caseInsensitive) != nil {
            s = replace(accountBrace, in: s) { $0[1] + accountMark }
            s = replace(account, in: s) { $0[2].contains("<") ? $0[0] : $0[1] + accountMark }
        }
        if s.range(of: "SSID", options: .caseInsensitive) != nil || s.contains("Wifi") {
            s = replace(wifiConnected, in: s) { $0[1] + "\"\(wifiMark)\"" }
            s = replace(wifiKey, in: s) { $0[1] + wifiMark }
        }
        if s.contains(":") || s.contains("-") { s = replace(mac, in: s) { _ in macMark } }
        if s.contains(".") { s = replace(ipv4, in: s) { g in keepIpv4(g[1...4].map { Int($0) ?? 0 }) ? g[0] : ipMark } }
        if s.contains(":") { s = replace(ipv6, in: s) { keepIpv6($0[0]) ? $0[0] : ipMark } }
        return s
    }

    /// The whole text, line by line.
    public static func text(_ text: String, secrets: [String] = []) -> String {
        text.split(separator: "\n", omittingEmptySubsequences: false).map { line(String($0), secrets: secrets) }.joined(separator: "\n")
    }

    static func keepIpv4(_ o: [Int]) -> Bool {
        if o.contains(where: { $0 > 255 }) { return true } // not an address (a version or a count)
        if o[0] == 169 && o[1] == 254 { return true } // the glasses' link-local network
        if o[0] == 127 { return true }
        if o.allSatisfy({ $0 == 0 }) { return true }
        if o[0] == 255 { return true } // a netmask
        return false
    }

    static func keepIpv6(_ a: String) -> Bool {
        let colons = a.filter { $0 == ":" }.count
        // A clock time ("12:34:56") is not an address: an address has "::" or all eight groups.
        if !a.contains("::") && colons < 7 { return true }
        let bare = (a.split(separator: "%", maxSplits: 1).first.map(String.init) ?? a).lowercased()
        return bare.trimmingCharacters(in: CharacterSet(charactersIn: ":")).isEmpty || bare == "::1" || bare.hasPrefix("fe80:")
    }

    /// Each match of [re] in [s] replaced by [with] of its groups (group 0 the whole match; a missing group is "").
    private static func replace(_ re: NSRegularExpression, in s: String, with: ([String]) -> String) -> String {
        let ns = s as NSString
        let matches = re.matches(in: s, range: NSRange(location: 0, length: ns.length))
        if matches.isEmpty { return s }
        var out = ""
        var last = 0
        for m in matches {
            out += ns.substring(with: NSRange(location: last, length: m.range.location - last))
            let groups = (0..<m.numberOfRanges).map { i -> String in
                let r = m.range(at: i)
                return r.location == NSNotFound ? "" : ns.substring(with: r)
            }
            out += with(groups)
            last = m.range.location + m.range.length
        }
        return out + ns.substring(from: last)
    }
}

/// Android's LogBundle (1.1.14), "Send logs to Mike": what goes in the email and its zip. The app (App/SendLogs.swift)
/// puts the scrubbed files in one zip and opens an email to [email] for the user to read, add to and send.
public enum LogBundle {
    public static let email = "connect@mikehaye.com"

    /// Each log file is cut to its last this many bytes, so the zip fits an email.
    public static let maxLogBytes = 8 * 1024 * 1024

    public struct Info: Equatable {
        public var appVersion: String
        public var build: String
        public var device: String
        public var system: String
        public var glasses: String
        public var timeUtc: String

        public init(appVersion: String, build: String, device: String, system: String, glasses: String, timeUtc: String) {
            self.appVersion = appVersion
            self.build = build
            self.device = device
            self.system = system
            self.glasses = glasses
            self.timeUtc = timeUtc
        }
    }

    public static func subject(_ info: Info) -> String { "Pocket XR logs \(info.appVersion) \(info.device)" }

    /// The email's text: room for the user's own words first, then the facts.
    public static func body(_ info: Info) -> String {
        "Hi Mike,\n\nWhat happened (and roughly when):\n\n\n----\n" + facts(info) + "The logs are in the attached zip.\n"
    }

    static func facts(_ info: Info) -> String {
        "Pocket XR for iOS \(info.appVersion) (build \(info.build))\nDevice: \(info.device)\nSystem: \(info.system)\n"
            + "Glasses: \(info.glasses)\nMade: \(info.timeUtc) UTC\n"
    }

    /// about.txt: the facts, the files in the zip and what was taken out.
    public static func about(_ info: Info, files: [String]) -> String {
        "Pocket XR logs, sent with Send logs to Mike\n" + facts(info)
            + "Files: " + (files.isEmpty ? "none" : files.joined(separator: ", ")) + "\n"
            + "Taken out of every line: email addresses, account names, Wi-Fi names, MAC addresses, and IP addresses other than the glasses' own link.\n"
    }

    /// The last [maxBytes] of [text], from a line start, with a note when it was cut.
    public static func tail(_ text: String, maxBytes: Int = maxLogBytes) -> String {
        let data = Data(text.utf8)
        guard data.count > maxBytes else { return text }
        var cut = String(decoding: data.suffix(maxBytes), as: UTF8.self)
        if let nl = cut.firstIndex(of: "\n") { cut = String(cut[cut.index(after: nl)...]) }
        return "(older lines left out to keep the email small)\n" + cut
    }
}
