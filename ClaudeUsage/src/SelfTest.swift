import AppKit
import CryptoKit

// Built-in checks for the logic that must not silently break: version compare, response parsing, pricing, forecasting.
// Run with `ClaudeUsage --selftest` (CI does this after every build). Exits non-zero if anything fails.

private var failures = 0, checks = 0

private func check(_ ok: Bool, _ what: String, line: Int = #line) {
    checks += 1
    if !ok { failures += 1; print("FAIL (line \(line)): \(what)") }
}

private func json(_ s: String) -> [String: Any] { (try? JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any]) ?? [:] }

func runSelfTests() -> Int32 {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    // Versions
    check(isNewer("0.9.2", than: "0.9.1"), "patch bump is newer")
    check(isNewer("0.10.0", than: "0.9.9"), "0.10.0 is newer than 0.9.9 (numeric, not text)")
    check(!isNewer("0.9.1", than: "0.9.1"), "same version is not newer")
    check(!isNewer("0.9", than: "0.9.0"), "0.9 equals 0.9.0")
    check(isNewer("1.0.0", than: "0.99.99"), "major bump is newer")

    // Changelog notes only include versions newer than the installed one
    let log = "# Changelog\n\n## 0.9.2 – alpha (2026-10-06)\n- new thing\n- other thing\n\n## 0.9.1 – alpha (2026-10-05)\n- old thing\n"
    check(Updater.notes(from: log, newerThan: "0.9.1") == ["new thing", "other thing"], "notes since 0.9.1")
    check(Updater.notes(from: log, newerThan: "0.9.2").isEmpty, "no notes when up to date")
    let entries = Changelog.parse(log)
    check(entries.count == 2 && entries[0].version == "0.9.2" && entries[0].stage == "alpha" && entries[0].items.count == 2, "changelog parses")

    // Claude usage response
    let claude = parseClaudeLimits(json("""
    {"five_hour":{"utilization":42.5,"resets_at":"2026-10-06T12:00:00.123456+00:00"},
     "seven_day":{"utilization":10,"resets_at":"2026-10-10T00:00:00Z"},
     "seven_day_opus":null,"something_new":{"x":1}}
    """))
    check(claude.count == 2, "only known sections are read (got \(claude.count))")
    check(claude.first?.name == "Current session" && claude.first?.percent == 42.5, "session percent")
    check(claude.first?.resets != nil, "fractional-second reset date parses")
    check(parseClaudeLimits(json("{}")).isEmpty && parseClaudeLimits(json("{\"five_hour\":{\"utilization\":\"x\"}}")).isEmpty, "malformed response gives no limits, no crash")

    // Real-shaped fixtures (see Fixtures.swift)
    let cur = parseClaudeLimits(json(Fixtures.claudeCurrent))
    check(cur.map { $0.name } == ["Current session", "Weekly – all models"] && cur[0].percent == 42.5 && cur[1].percent == 18, "current Claude response: session and weekly read from the classic sections (the list isn't double-counted)")
    check(cur[0].resets != nil && cur[1].resets != nil, "current Claude response: reset times parse")
    let only = parseClaudeLimits(json(Fixtures.claudeLimitsOnly))
    check(only.map { $0.name } == ["Current session", "Weekly – all models", "Weekly – Opus"] && only[0].percent == 61 && only[2].percent == 12, "if the classic sections vanish, the limits list is used (unknown kinds ignored)")
    check(parseClaudeLimits(json(Fixtures.claudeUnrecognised)).isEmpty, "an unrecognised Claude response gives no limits (the app then keeps the last reading)")
    let gFree = ChatGPT.parse(json(Fixtures.chatgptFree), now: now)
    check(gFree.isFree && gFree.limits.isEmpty && gFree.signedIn, "real free-plan ChatGPT response is recognised and blanked")
    let gPlus = ChatGPT.parse(json(Fixtures.chatgptPlus), now: now)
    check(gPlus.limits.map { $0.name } == ["ChatGPT 5-hour", "ChatGPT weekly", "Code review weekly", "GPT-5-Codex-Mini 5-hour"], "paid ChatGPT response: main, code-review and additional limits (got \(gPlus.limits.map { $0.name }))")

    // ChatGPT (Codex) response
    check(ChatGPT.windowName(seconds: 18000) == "5-hour", "5h window name")
    check(ChatGPT.windowName(seconds: 604800) == "weekly", "weekly window name")
    check(ChatGPT.windowName(seconds: 2_592_000) == "monthly", "30-day window name")
    check(ChatGPT.windowName(seconds: 86400) == "daily", "daily window name")
    let plus = ChatGPT.parse(json("""
    {"plan_type":"plus","email":"a@b.c","rate_limit":{
      "primary_window":{"used_percent":12.5,"limit_window_seconds":18000,"reset_after_seconds":3600},
      "secondary_window":{"used_percent":40,"limit_window_seconds":604800,"reset_at":1800100000}}}
    """), now: now)
    check(plus.signedIn && !plus.isFree && plus.limits.count == 2, "paid plan keeps both windows")
    check(plus.limits.first?.name == "ChatGPT 5-hour" && plus.limits.first?.percent == 12.5, "primary window")
    check(plus.limits.first?.resets == now.addingTimeInterval(3600), "reset_after_seconds is relative to now")
    check(plus.limits.last?.resets == Date(timeIntervalSince1970: 1_800_100_000), "reset_at is absolute")
    let free = ChatGPT.parse(json("{\"plan_type\":\"free\",\"rate_limit\":{\"primary_window\":{\"used_percent\":0,\"limit_window_seconds\":2592000,\"reset_after_seconds\":10}}}"), now: now)
    check(free.isFree && free.limits.isEmpty && free.error != nil, "free plan is blanked")
    check(ChatGPT.parse(json("{\"plan_type\":\"pro\"}"), now: now).error?.hasPrefix("ChatGPT usage response not recognised") == true, "paid plan without windows reports it")
    check(ChatGPT.parse([:], now: now).limits.isEmpty, "empty response does not crash")

    // Pricing
    check(Pricing.forModel("claude-haiku-4-5-20251001") != nil, "dated snapshot id resolves by prefix")
    check(Pricing.forModel("claude-opus-5-5")?.input == 4, "longest prefix wins (opus-5-5 over opus-5)")
    check(Pricing.cost(model: "no-such-model", Usage(input: 1)) == nil, "unknown model is unpriced, not zero")
    let c = Pricing.cost(model: "claude-opus-5", Usage(input: 1_000_000, output: 1_000_000))
    check(c == 30, "1M in + 1M out on opus-5 = $30 (got \(String(describing: c)))")

    let good = Pricing.parse(json("{\"models\":[{\"prefix\":\"claude-test-1\",\"input\":3,\"output\":15,\"cacheRead\":0.3}]}"))
    check(good?.count == 1 && good?.first?.1.output == 15, "valid pricing file parses")
    check(Pricing.parse(json("{\"models\":[{\"prefix\":\"claude-x\",\"input\":-1,\"output\":15,\"cacheRead\":0}]}")) == nil, "negative price rejected")
    check(Pricing.parse(json("{\"models\":[{\"prefix\":\"claude-x\",\"input\":99999,\"output\":15,\"cacheRead\":0}]}")) == nil, "absurd price rejected")
    check(Pricing.parse(json("{\"models\":[{\"prefix\":\"evil\",\"input\":1,\"output\":1,\"cacheRead\":0}]}")) == nil, "non-claude prefix rejected")
    check(Pricing.parse(json("{}")) == nil && Pricing.parse(json("{\"models\":[]}")) == nil, "empty pricing file rejected")
    let hs = Pricing.cost(model: "claude-haiku-5-5", Usage(input: 50_000, output: 1_000_000)), hl = Pricing.cost(model: "claude-haiku-5-5", Usage(input: 200_000, output: 1_000_000))
    check(abs((hs ?? 0) - 0.505) < 1e-9 && abs((hl ?? 0) - 2.6) < 1e-9, "haiku-5-5 priced, x5 over 100k prompt")
    check(Pricing.builtIn.count >= 8, "built-in prices present")

    // Forecasting
    let session: (Double, TimeInterval) -> Limit = { pct, remaining in Limit(name: "Current session", percent: pct, resets: now.addingTimeInterval(remaining)) }
    if case .reached = Predictor.forecast(session(100, 3600), samples: [], now: now) {} else { check(false, "100% is reached") }
    if case .none = Predictor.forecast(Limit(name: "Weekly – Opus", percent: 5, resets: now.addingTimeInterval(3600)), samples: [], now: now) {} else { check(false, "other limits aren't forecast") }
    if case .none = Predictor.forecast(Limit(name: "Current session", percent: 5, resets: now.addingTimeInterval(-60)), samples: [], now: now) {} else { check(false, "stale reset waits") }
    if case .hits(let at, _, _) = Predictor.forecast(session(85, 3600), samples: [], now: now) {
        check(at < now.addingTimeInterval(3600), "projected hit is before reset")
    } else { check(false, "85% with 1h left should hit before reset") }
    if case .safe = Predictor.forecast(session(10, 3600), samples: [], now: now) {} else { check(false, "10% with 1h left is safe") }
    // Little use late in the week must not predict a limit hit
    let calm = Limit(name: "Weekly – all models", percent: 20, resets: now.addingTimeInterval(86400))
    if case .hits = Predictor.forecast(calm, samples: [], now: now) { check(false, "20% with 6 days elapsed must not predict a limit hit") }

    // Prices: Sonnet 5.5 reads cache at half Sonnet 5's rate; Opus 4/4.1 cost three times Opus 4.5+
    check(Pricing.forModel("claude-sonnet-5-5-20260101")?.cacheRead == 0.10 && Pricing.forModel("claude-sonnet-5-1")?.cacheRead == 0.20, "Sonnet 5.5 has its own cache price")
    check(Pricing.forModel("claude-opus-4-1-20250805")?.input == 15 && Pricing.forModel("claude-opus-4-8")?.input == 5, "Opus 4.1 is priced above Opus 4.8")

    let hour = Date(timeIntervalSince1970: 1_790_999_600 - Double(1_790_999_600 % 3600))
    check(windowKey(hour) == windowKey(hour.addingTimeInterval(-1)) && windowKey(hour) != windowKey(hour.addingTimeInterval(1200)), "a reset wobbling across the hour stays one window")
    // Saved history: a finished day never shrinks when old log files are pruned; today is always refreshed
    var big = DayRecord(); big.input = 5000; var small = DayRecord(); small.input = 100
    check(ActivityStore.reconcile(saved: big, scanned: small, isToday: false) == nil, "a finished day keeps its larger saved total")
    check(ActivityStore.reconcile(saved: big, scanned: small, isToday: true)?.input == 100, "today is refreshed from the logs")
    check(ActivityStore.reconcile(saved: small, scanned: big, isToday: false)?.input == 5000, "a finished day can grow")
    var repriced = big; repriced.cost = 3
    check(ActivityStore.reconcile(saved: big, scanned: repriced, isToday: false)?.cost == 3, "a new price updates a saved day's cost")
    check(ActivityStore.reconcile(saved: nil, scanned: small, isToday: false)?.input == 100, "a new day is saved")

    // Diagnostics: only fixed-vocabulary lines, no identity (the provider's lines are checked in the app; here the shape of the text)
    let diagText = Legal.diagnostics
    check(!diagText.contains("@") && !diagText.lowercased().contains("token") && !diagText.contains("/Users/"), "diagnostics hold no email, token or user path")
    check(diagText.split(separator: "\n").count < 40, "diagnostics stay short")

    let issue = Legal.newIssueURL.absoluteString
    check(!issue.contains("+") && !issue.contains(" ") && !issue.contains("\n") && issue.count < 8000, "the bug-report link is fully encoded and short")
    check(Legal.issueTemplate.components(separatedBy: "```").count == 3, "diagnostics can't break out of the issue's code block")

    // Diagnostics never carry the home folder path
    check(!Legal.diagnostics.contains(NSHomeDirectory()), "diagnostics hide the home folder")

    if Dev.env("CUB_SUPPORT_DIR") != nil {          // only against a throwaway folder, never the real log
        AppLog.write("Test: \(NSHomeDirectory())/x"); AppLog.write("Test: \(NSHomeDirectory())/x")
        let r = AppLog.recent()
        check(r.contains("Test: ~/x") && !r.contains(NSHomeDirectory()), "log shortens the home folder")
        check(r.components(separatedBy: "Test:").count == 2, "identical consecutive messages are written once")
        AppLog.write("Other: a"); AppLog.write("Test: \(NSHomeDirectory())/x"); AppLog.write("Other: a")
        check(AppLog.recent(50).components(separatedBy: "Other:").count == 2 && AppLog.recent(50).components(separatedBy: "Test:").count == 2, "alternating repeats are written once too")
        check(((try? FileManager.default.attributesOfItem(atPath: AppLog.url.path))?[.posixPermissions] as? NSNumber)?.intValue == 0o600, "the log file is private (mode 600)")
    }

    // Claude Code log parsing, from a small fixture file
    let fixture = """
    {"type":"user","uuid":"u1","timestamp":"2026-10-06T10:00:00.000Z","sessionId":"s1","message":{"role":"user","content":"hello"}}
    {"type":"user","uuid":"u2","timestamp":"2026-10-06T10:00:01.000Z","sessionId":"s1","message":{"role":"user","content":[{"type":"tool_result","content":"x"}]}}
    {"type":"user","uuid":"u3","isMeta":true,"timestamp":"2026-10-06T10:00:02.000Z","sessionId":"s1","message":{"role":"user","content":"meta"}}
    {"type":"assistant","requestId":"r1","timestamp":"2026-10-06T10:00:05.000Z","sessionId":"s1","message":{"id":"m1","model":"claude-opus-5-5","content":[{"type":"text","text":"hi"}],"usage":{"input_tokens":10,"output_tokens":20,"cache_creation_input_tokens":30,"cache_read_input_tokens":400}}}
    {"type":"assistant","requestId":"r1","timestamp":"2026-10-06T10:00:06.000Z","sessionId":"s1","message":{"id":"m1","model":"claude-opus-5-5","content":[{"type":"tool_use","id":"t1","name":"Bash"}],"usage":{"input_tokens":10,"output_tokens":20,"cache_creation_input_tokens":30,"cache_read_input_tokens":400}}}
    this line is not json but mentions "usage"
    {"type":"system","timestamp":"2026-10-06T10:00:07.000Z"}
    """
    let fx = FileManager.default.temporaryDirectory.appendingPathComponent("cub-selftest-\(ProcessInfo.processInfo.processIdentifier)/-Users-\(NSUserName().replacingOccurrences(of: ".", with: "-"))-Projects-Demo/log.jsonl")
    try? FileManager.default.createDirectory(at: fx.deletingLastPathComponent(), withIntermediateDirectories: true)
    try? fixture.write(to: fx, atomically: true, encoding: .utf8)
    let parsed = parseLog(fx, oldest: Date(timeIntervalSince1970: 0))
    let recs = parsed.recs + parsed.tail
    // Reading a growing log in two steps must give the same records as reading it whole (and never double-count a half-written line)
    let lines = fixture.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
    let firstHalf = lines.prefix(5).joined(separator: "\n") + "\n" + String(lines[5].prefix(30))        // ends mid-line
    try? firstHalf.write(to: fx, atomically: true, encoding: .utf8)
    let part1 = parseLog(fx, oldest: Date(timeIntervalSince1970: 0))
    try? fixture.write(to: fx, atomically: true, encoding: .utf8)
    let part2 = parseLog(fx, oldest: Date(timeIntervalSince1970: 0), from: part1.consumed)
    check((part1.recs + part2.recs + part2.tail).count == recs.count && part2.consumed > part1.consumed, "incremental log parsing equals a full parse (\((part1.recs + part2.recs + part2.tail).count) vs \(recs.count))")
    try? FileManager.default.removeItem(at: fx.deletingLastPathComponent())
    check(recs.filter { $0.promptId != nil }.count == 1, "only the real prompt counts (not tool results or meta) – got \(recs.filter { $0.promptId != nil }.count)")
    check(recs.filter { !$0.key.isEmpty }.count == 2 && Set(recs.filter { !$0.key.isEmpty }.map { $0.key }).count == 1, "split assistant lines share one message key, so tokens count once")
    check(recs.flatMap { $0.toolIds } == ["t1"], "tool call found")
    check(recs.first { !$0.key.isEmpty }?.u.cacheRead == 400 && recs.first { !$0.key.isEmpty }?.u.output == 20, "token counts read")
    check(recs.first { !$0.key.isEmpty }?.model == "claude-opus-5-5", "model read")
    check(recs.first?.project == "Projects-Demo", "project name from folder (got \(recs.first?.project ?? "nil"))")

    // A crafted log (huge counts, far-future date) must neither overflow the totals nor reach the saved activity
    let evil = """
    {"type":"assistant","requestId":"e1","timestamp":"2026-10-06T10:00:00.000Z","sessionId":"s","message":{"id":"e1","model":"x","usage":{"input_tokens":9223372036854775807,"output_tokens":-5,"cache_read_input_tokens":9000000000000000000}}}
    {"type":"assistant","requestId":"e2","timestamp":"2099-01-01T10:00:00.000Z","sessionId":"s","message":{"id":"e2","model":"x","usage":{"input_tokens":1}}}
    """
    let ev = FileManager.default.temporaryDirectory.appendingPathComponent("cub-selftest-evil-\(ProcessInfo.processInfo.processIdentifier).jsonl")
    try? evil.write(to: ev, atomically: true, encoding: .utf8)
    let er = parseLog(ev, oldest: Date(timeIntervalSince1970: 0)); let erecs = er.recs + er.tail
    try? FileManager.default.removeItem(at: ev)
    check(erecs.count == 1 && erecs[0].u.input == 100_000_000_000 && erecs[0].u.output == 0 && erecs[0].u.cacheRead == 100_000_000_000, "crafted log: counts are clamped and a far-future date is dropped (got \(erecs.count) records)")
    var sum = Usage(); for _ in 0..<1000 { sum.add(erecs[0].u) }
    check(sum.input == 100_000_000_000_000, "clamped counts can be summed many times without overflowing")

    // Update authenticity
    let key = Curve25519.Signing.PrivateKey()
    let pubB64 = key.publicKey.rawRepresentation.base64EncodedString()
    let payload = Data("pretend this is a disk image".utf8)
    let goodSig = (try? key.signature(for: payload))?.base64EncodedString() ?? ""
    check(Updater.verifySignature(payload, base64Signature: goodSig, publicKey: pubB64), "a valid release signature verifies")
    check(!Updater.verifySignature(Data("tampered".utf8), base64Signature: goodSig, publicKey: pubB64), "a changed file fails verification")
    check(!Updater.verifySignature(payload, base64Signature: goodSig, publicKey: Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()), "a different key fails verification")
    check(!Updater.verifySignature(payload, base64Signature: "", publicKey: pubB64) && !Updater.verifySignature(payload, base64Signature: "not base64!!", publicKey: pubB64), "missing or garbage signature fails")
    check(!Updater.verifySignature(payload, base64Signature: goodSig), "a signature from another key doesn't pass the built-in key")
    check(Updater.isTrustedAsset(URL(string: "https://github.com/Ol775/Claude-Usage/releases/download/v1/x.dmg")!), "release asset URL accepted")
    check(!Updater.isTrustedAsset(URL(string: "https://evil.example/Ol775/Claude-Usage/releases/download/v1/x.dmg")!)
          && !Updater.isTrustedAsset(URL(string: "http://github.com/Ol775/Claude-Usage/releases/download/v1/x.dmg")!)
          && !Updater.isTrustedAsset(URL(string: "https://github.com/Other/Repo/releases/download/v1/x.dmg")!), "other hosts, http and other repos are refused")

    // The signature is bound to the version: an older signed image can't pass as a newer release
    let signedOld = (try? key.signature(for: Updater.signedMessage(version: "1.0.0", dmg: payload)))?.base64EncodedString() ?? ""
    check(Updater.verifySignature(Updater.signedMessage(version: "1.0.0", dmg: payload), base64Signature: signedOld, publicKey: pubB64), "version-bound signature verifies for its own version")
    check(!Updater.verifySignature(Updater.signedMessage(version: "1.0.1", dmg: payload), base64Signature: signedOld, publicKey: pubB64), "the same image under a different version fails")
    check(Updater.isPlainVersion("0.9.13") && !Updater.isPlainVersion("9.9/../x") && !Updater.isPlainVersion("1.2.3\u{202E}") && !Updater.isPlainVersion("1.2") && !Updater.isPlainVersion(""), "only plain x.y.z versions are accepted")
    check(Updater.isAllowedRedirectHost("github.com") && Updater.isAllowedRedirectHost("objects.githubusercontent.com") && !Updater.isAllowedRedirectHost("evil.example") && !Updater.isAllowedRedirectHost("githubusercontent.com.evil.example") && !Updater.isAllowedRedirectHost(nil), "redirects only to GitHub's hosts")

    // Programs we will run must not be writable by others
    let tdir = FileManager.default.temporaryDirectory.appendingPathComponent("cub-exec-\(ProcessInfo.processInfo.processIdentifier)")
    try? FileManager.default.createDirectory(at: tdir, withIntermediateDirectories: true)
    let okBin = tdir.appendingPathComponent("ok"), badBin = tdir.appendingPathComponent("bad")
    for u in [okBin, badBin] { FileManager.default.createFile(atPath: u.path, contents: Data("#!/bin/sh\n".utf8)) }
    try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: okBin.path)
    try? FileManager.default.setAttributes([.posixPermissions: 0o777], ofItemAtPath: badBin.path)
    check(trustedExecutable([okBin.path]) == okBin.path, "an executable only you can write is accepted")
    check(trustedExecutable([badBin.path]) == nil, "a world-writable executable is refused")
    check(trustedExecutable([badBin.path, okBin.path]) == okBin.path, "a refused one is skipped in favour of a safe one")
    try? FileManager.default.removeItem(at: tdir)

    // The shipped app ignores developer overrides
    if Dev.production { check(Dev.env("PATH") == nil && !Dev.flag("--selftest"), "production build ignores CUB_* variables and dev flags") }

    // Alerts fire once per window even if the server's reset time wobbles
    check(stableWindow(previous: nil, new: 1000) == 1000, "first reading starts a window")
    check(stableWindow(previous: 1000, new: 1001) == 1000 && stableWindow(previous: 1000, new: 999) == 1000, "a minute of wobble is the same window")
    check(stableWindow(previous: 1000, new: 1000 + 300) == 1300, "a new session window (hours later) is a new id")
    check(stableWindow(previous: 1000, new: 1000 + 7 * 24 * 60) == 1000 + 7 * 24 * 60, "a new weekly window is a new id")

    // Screenshot comparison: a clock-sized change passes, a missing card or a different theme fails
    func pagePNG(card: Bool, clock: Bool) -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 600, pixelsHigh: 900, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor(white: 0.12, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: 600, height: 900).fill()
        if card { NSColor(white: 0.55, alpha: 1).setFill(); NSRect(x: 40, y: 500, width: 520, height: 180).fill() }       // a bright card
        if clock { NSColor(white: 0.9, alpha: 1).setFill(); NSRect(x: 40, y: 800, width: 70, height: 12).fill() }        // a small text change
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:]) ?? Data()
    }
    let basePage = pagePNG(card: true, clock: false)
    let same = screenDifference(basePage, basePage)
    check(same?.changedCells == 0 && same?.mean == 0, "identical screenshots show no difference")
    let clockChange = screenDifference(basePage, pagePNG(card: true, clock: true))
    check((clockChange?.changedCells ?? 99) <= App.screenMaxChangedCells && (clockChange?.mean ?? 1) <= App.screenMaxMean, "a small text-sized change stays within the limits")
    let noCard = screenDifference(basePage, pagePNG(card: false, clock: false))
    check((noCard?.changedCells ?? 0) > App.screenMaxChangedCells, "a missing card is caught (\(noCard?.changedCells ?? 0) cells)")

    // Personalisation
    AppFont.registerBundled()
    if Bundle.main.resourceURL?.appendingPathComponent("Fonts/OpenDyslexic-Regular.otf") != nil, FileManager.default.fileExists(atPath: Bundle.main.resourceURL!.appendingPathComponent("Fonts/OpenDyslexic-Regular.otf").path) {
        check(NSFont(name: "OpenDyslexic-Regular", size: 12) != nil && NSFont(name: "OpenDyslexic-Bold", size: 12) != nil, "the bundled OpenDyslexic fonts register and load")
        check(FileManager.default.fileExists(atPath: Bundle.main.resourceURL!.appendingPathComponent("Fonts/OFL.txt").path), "the OpenDyslexic licence ships with the app")
    }
    check(hexFromColor(colorFromHex("#7C5CFF")!) == "#7C5CFF" && colorFromHex("nonsense") == nil && colorFromHex("#12345") == nil, "colour hex round-trips and bad values are refused")
    check(TextSize.standard.scale == 1 && TextSize.small.scale < 1 && TextSize.xlarge.scale > TextSize.large.scale, "text sizes scale up and down from standard")
    check(FontChoice.allCases.count == 5 && FontChoice.dyslexic.label == "OpenDyslexic", "OpenDyslexic is one of the font choices")

    // Menu bar icon colour: the picture really takes the chosen colour
    Settings.persist = false                       // never write test choices to the real preferences
    func centrePixel(_ img: NSImage) -> (r: CGFloat, g: CGFloat, b: CGFloat)? {
        guard let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff), let c = rep.colorAt(x: rep.pixelsWide / 2, y: rep.pixelsHigh / 2 + 3)?.usingColorSpace(.sRGB) else { return nil }
        return (c.redComponent, c.greenComponent, c.blueComponent)
    }
    let savedStyle = Settings.shared.menuIconStyle, savedHex = Settings.shared.menuIconHex
    Settings.shared.menuIconStyle = .custom; Settings.shared.menuIconHex = "#00C040"
    if let px = centrePixel(Settings.shared.menuIconImage()) { check(px.g > 0.5 && px.g > px.r && px.g > px.b, "a custom menu icon colour is drawn (centre pixel \(px))") }
    Settings.shared.menuIconStyle = .match
    check(Settings.shared.menuIconImage().isTemplate, "'match the menu bar' makes a template icon macOS tints")
    Settings.shared.menuIconStyle = savedStyle; Settings.shared.menuIconHex = savedHex

    // Quiet hours, including a window that crosses midnight
    let st = Settings.shared, saved = (st.quietHoursOn, st.quietStart, st.quietEnd)
    func at(_ h: Int) -> Date { Calendar.current.date(bySettingHour: h, minute: 30, second: 0, of: now)! }
    st.quietHoursOn = true; st.quietStart = 22; st.quietEnd = 8
    check(st.inQuietHours(at(23)) && st.inQuietHours(at(3)) && !st.inQuietHours(at(8)) && !st.inQuietHours(at(15)), "overnight quiet hours 22–8")
    st.quietStart = 13; st.quietEnd = 14
    check(st.inQuietHours(at(13)) && !st.inQuietHours(at(14)) && !st.inQuietHours(at(12)), "daytime quiet hours 13–14")
    st.quietHoursOn = false
    check(!st.inQuietHours(at(13)), "quiet hours off never pauses")
    (st.quietHoursOn, st.quietStart, st.quietEnd) = saved
    Settings.persist = true

    // Settings import keeps only known keys with plain, short values
    let imported = Settings.validated(["theme": "ocean", "warnThreshold": 70, "quietHoursOn": true, "evil": "x", "notifiedKeys": ["a"],
                                       "displayName": String(repeating: "a", count: 500), "refreshMinutes": 1e9, "menuIconHex": ["#fff"]])
    check(Set(imported.keys) == ["theme", "warnThreshold", "quietHoursOn"], "settings import drops unknown keys, long text, huge numbers and lists (\(imported.keys.sorted()))")

    // Translations: every language has the same table and keeps the %@ placeholders of the English text
    for lang in ["de", "fr", "es"] {
        guard let path = Bundle.main.path(forResource: "Localizable", ofType: "strings", inDirectory: nil, forLocalization: lang),
              let table = NSDictionary(contentsOfFile: path) as? [String: String] else { check(false, "\(lang) translations are bundled"); continue }
        check(table.count > 200, "\(lang) has a full table (\(table.count))")
        let bad = table.filter { $0.key.components(separatedBy: "%@").count != $0.value.components(separatedBy: "%@").count }.map(\.key)
        check(bad.isEmpty, "\(lang) translations keep their placeholders (\(bad))")
    }

    // Accessibility: every accent meets WCAG AA (4.5:1) as text in light and dark mode, including a pale custom colour
    Settings.persist = false                       // never write test choices to the real preferences
    let savedAccent = Settings.shared.customAccentHex
    Settings.shared.customAccentHex = "#E6FF80"        // pale lime: unreadable on white unless adjusted
    let darkCard = NSColor(srgbRed: 0.16, green: 0.16, blue: 0.16, alpha: 1)
    for t in AccentTheme.allCases {
        check(contrastRatio(t.colors.1, .white) >= 4.5 && contrastRatio(t.colors.0, darkCard) >= 4.5, "\(t.label) accent is readable (\(contrastRatio(t.colors.1, .white)), \(contrastRatio(t.colors.0, darkCard)))")
    }
    Settings.shared.customAccentHex = savedAccent
    Settings.persist = true

    check(AppInfo.installCommand.hasPrefix("curl -fsSL https://raw.githubusercontent.com/Ol775/Claude-Usage/main/install.sh"), "the copied update command is the official installer, not a local path")

    check(Set(Settings.shared.exported.keys) == Set(Settings.keys) && Settings.validated(Settings.shared.exported).count == Settings.keys.count,
          "settings export covers every key, and its own output passes import validation")

    // Beta channel: the highest plain version wins, drafts and odd tags are skipped
    let rels: [[String: Any]] = [["tag_name": "v0.12.0"], ["tag_name": "v0.13.0", "prerelease": true], ["tag_name": "v0.14.0", "draft": true],
                                 ["tag_name": "v9.9.9-evil"], ["tag_name": "v0.12.1"]]
    check(Updater.newestRelease(rels)?["tag_name"] as? String == "v0.13.0", "beta channel picks the newest non-draft release")
    check(Updater.newestRelease([]) == nil, "no releases, no update")

    // Profile picture: transparent padding is trimmed so the picture fills the round frame
    let padded = NSImage(size: NSSize(width: 100, height: 100), flipped: false) { r in
        NSColor(srgbRed: 1, green: 0.5, blue: 0.2, alpha: 1).setFill(); NSBezierPath(roundedRect: NSRect(x: 20, y: 20, width: 60, height: 60), xRadius: 10, yRadius: 10).fill(); return true }
    let fitted = trimmedToContent(padded)
    check(fitted.size.width <= 62 && fitted.size.width >= 58 && fitted.size.height == fitted.size.width, "a padded picture is trimmed to its content and made square (\(fitted.size))")
    let full = NSImage(size: NSSize(width: 100, height: 100), flipped: false) { r in NSColor.red.setFill(); r.fill(); return true }
    check(trimmedToContent(full).size.width == 100, "a picture with no transparent margin is left alone")

    // Formatting helpers
    check(fmt(999) == "999" && fmt(1500) == "1.5K" && fmt(2_500_000) == "2.5M" && fmt(1_107_400_000) == "1.1B", "token formatting")
    check(money(8042) == "$8,042" && money(21.391) == "$21.39" && money(0.651) == "$0.65" && money(0.004) == "<$0.01" && money(0) == "$0.00", "money formatting (\(money(8042)), \(money(0.651)))")
    check(modelName("claude-haiku-4-5-20251001") == "haiku-4-5" && modelName("claude-opus-5-5") == "opus-5-5", "model names drop the prefix and release date")
    check(plural(1, "response") == "1 response" && plural(2, "response") == "2 responses", "plural")
    check(dayKey(Date(timeIntervalSince1970: 0)).count == 10, "day key shape")

    // A command that never finishes is given up on, also when a child of it keeps the output open
    let began = Date()
    let stuck = runCaptured("/bin/sh", ["-c", "sleep 5 & wait"], timeout: 1)
    check(stuck.timedOut && !stuck.ok && Date().timeIntervalSince(began) < 4, "a stuck command times out")
    let echoed = runCaptured("/bin/echo", ["hi"], timeout: 5)
    check(echoed.ok && !echoed.timedOut && echoed.out == Data("hi\n".utf8), "a normal command returns its output")

    // A damaged history file is set aside, not overwritten; older records with fewer fields still load
    let fm = FileManager.default, tmp = fm.temporaryDirectory.appendingPathComponent("cub-selftest-\(UUID().uuidString)")
    try? fm.createDirectory(at: tmp, withIntermediateDirectories: true)
    defer { try? fm.removeItem(at: tmp) }
    let bad = tmp.appendingPathComponent("activity.json")
    try? Data("{not json".utf8).write(to: bad)
    check(loadSaved([String: DayRecord].self, from: bad) == nil, "a damaged file loads as nothing")
    let kept = ((try? fm.contentsOfDirectory(atPath: tmp.path)) ?? []).first { $0.hasPrefix("activity.json.damaged-") }
    check(!fm.fileExists(atPath: bad.path) && kept.flatMap { try? String(contentsOf: tmp.appendingPathComponent($0), encoding: .utf8) } == "{not json", "the damaged file is kept under another name")
    try? Data(#"{"2026-01-01":{"input":7}}"#.utf8).write(to: bad)
    check(loadSaved([String: DayRecord].self, from: bad)?["2026-01-01"]?.input == 7, "a record with missing fields still loads")

    // Update swap: a copy that fails partway leaves the old app where it was
    let new = tmp.appendingPathComponent("new.app"), dest = tmp.appendingPathComponent("dest.app"), backup = tmp.appendingPathComponent("backup.app")
    for d in [new, dest] { try? fm.createDirectory(at: d, withIntermediateDirectories: true) }
    try? Data("old".utf8).write(to: dest.appendingPathComponent("old"))
    try? Data("a".utf8).write(to: new.appendingPathComponent("a"))
    try? Data("z".utf8).write(to: new.appendingPathComponent("z"))
    try? fm.setAttributes([.posixPermissions: 0], ofItemAtPath: new.appendingPathComponent("z").path)        // makes the copy fail
    let swap = tmp.appendingPathComponent("swap.sh")
    try? Updater.swapScript.write(to: swap, atomically: true, encoding: .utf8)
    _ = runCaptured("/bin/zsh", [swap.path, "999999", new.path, dest.path, backup.path, "0"], timeout: 20)
    check((try? fm.contentsOfDirectory(atPath: dest.path)) == ["old"], "a failed update restores the old app")

    print(failures == 0 ? "OK – \(checks) checks passed" : "\(failures) of \(checks) checks FAILED")
    return failures == 0 ? 0 : 1
}
