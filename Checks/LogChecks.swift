import Foundation

/// "Send logs to Mike" (Android 1.1.14): what is taken out of a log line, and what the email and about.txt say.
func logChecks() {
    let L = LogScrub.self
    check(L.line("signed in as jo.bloggs+test@example.co.uk today") == "signed in as <email> today", "an email address")
    check(L.line("account=jo_b, other") == "account=<account>, other", "an account name")
    check(L.line("Account {name=Jo Bloggs, type=x}") == "Account {name=<account>, type=x}", "an account in braces")
    check(L.line("SSID: \"Bloggs Home\" next") == "SSID: <wifi> next", "a Wi-Fi name by key")
    check(L.line("Wifi is connected to \"Bloggs Home\"") == "Wifi is connected to \"<wifi>\"", "the connected Wi-Fi")
    check(L.line("joined Bloggs Home 5G", secrets: ["Bloggs Home 5G"]) == "joined <wifi>", "a known Wi-Fi name anywhere")
    check(L.line("joined Hub", secrets: ["Hub"]) == "joined Hub", "too short a secret stays")
    check(L.line("device a4:83:e7:12:34:56 up") == "device <mac> up", "a MAC address")
    check(L.line("interfaces: lo0 127.0.0.1, en0 192.168.1.23, en5 169.254.2.10") == "interfaces: lo0 127.0.0.1, en0 <ip>, en5 169.254.2.10",
          "a home address goes, the glasses' link and loopback stay")
    check(L.line("pc screen 1: 100.101.102.103:47989") == "pc screen 1: <ip>:47989", "a Tailscale address with its port")
    check(L.line("mask 255.255.255.0, any 0.0.0.0") == "mask 255.255.255.0, any 0.0.0.0", "a netmask and 0.0.0.0 stay")
    check(L.line("iOS 26.4.1, Pocket XR 0.2.0, count 300.1.2.3") == "iOS 26.4.1, Pocket XR 0.2.0, count 300.1.2.3",
          "version numbers stay, and four numbers past 255 are no address")
    check(L.line("at 12:34:56 it started") == "at 12:34:56 it started", "a clock time stays")
    check(L.line("v6 2a02:c7f:1234:5600::1 and fe80::1%en5 and ::1") == "v6 <ip> and fe80::1%en5 and ::1",
          "a global IPv6 address goes, link-local and loopback stay")
    check(L.text("a 192.168.0.2\nb x@y.com") == "a <ip>\nb <email>", "every line of a text")

    let info = LogBundle.Info(appVersion: "0.2.1", build: "6", device: "iPhone17,1", system: "iOS 26.6",
                              glasses: "XREAL One", timeUtc: "2026-12-04 19:00")
    check(LogBundle.subject(info) == "Pocket XR logs 0.2.1 iPhone17,1", "the subject")
    check(LogBundle.body(info).hasPrefix("Hi Mike,\n\nWhat happened"), "the email leaves room for the user's words first")
    check(LogBundle.body(info).contains("Glasses: XREAL One"), "the email says the glasses")
    check(LogBundle.about(info, files: ["report.txt"]).contains("Files: report.txt"), "about.txt lists the files")
    check(LogBundle.email == "connect@mikehaye.com", "Android's address")
    let long = (0..<1000).map { "line \($0)" }.joined(separator: "\n")
    let cut = LogBundle.tail(long, maxBytes: 100)
    check(cut.hasPrefix("(older lines left out") && cut.hasSuffix("line 999") && Data(cut.utf8).count < 160, "a long log keeps its last lines")
    check(LogBundle.tail("short") == "short", "a short log is whole")
}
