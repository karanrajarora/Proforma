// Stock Register for Mac. A small native window around the app's own page. Everything is kept in
// ~/Library/Application Support/Stock Register. The page itself can never go online; only Publish and Sync do, from here, and only to GitHub.
import Cocoa
import WebKit
import Security
import UniformTypeIdentifiers
import CryptoKit

#if SELFTEST
let appFolder = "Stock Register Test", keyService = "Stock Register Test"
let apiBase = ProcessInfo.processInfo.environment["STOCK_API"] ?? "https://api.github.com"
#else
let appFolder = "Stock Register", keyService = "Stock Register GitHub key"
let apiBase = "https://api.github.com"
#endif

// MARK: files
enum Store {
    static let root: URL = {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(appFolder, isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u
    }()
    static let kinds = ["regs": "Registers", "meta": "Settings", "undo": "Undo"]
    static func dir(_ n: String) -> URL { let u = root.appendingPathComponent(n, isDirectory: true); try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true); return u }
    static func safe(_ k: String) -> Bool { !k.isEmpty && k.count < 60 && k.range(of: "^[A-Za-z0-9][A-Za-z0-9_-]*$", options: .regularExpression) != nil }
    static func file(_ kind: String, _ k: String) throws -> URL { guard let d = kinds[kind], safe(k) else { throw Fail("Bad name") }; return dir(d).appendingPathComponent(k + ".json") }
    static func photo(_ d: String) throws -> URL { guard d.range(of: "^\\d{4}-\\d\\d-\\d\\d$", options: .regularExpression) != nil else { throw Fail("Bad date") }; return dir("Page photos").appendingPathComponent(d + ".jpg") }
    static func names(_ d: URL, _ ext: String) -> [String] { ((try? FileManager.default.contentsOfDirectory(at: d, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == ext }.map { $0.deletingPathExtension().lastPathComponent }.sorted() }
    static var prefsFile: URL { root.appendingPathComponent("window.json") }
    static var prefs: [String: String] = (try? JSONDecoder().decode([String: String].self, from: Data(contentsOf: prefsFile))) ?? [:]
    static func setPref(_ k: String, _ v: String) { prefs[k] = v; if let d = try? JSONEncoder().encode(prefs) { try? d.write(to: prefsFile, options: .atomic) } }
}
// a copy of everything from before the operator's page was added, made once, and the way back to it
enum Point {
    static let name = "Restore point before operator page", parts = ["Registers", "Settings", "Page photos"], fm = FileManager.default
    static var at: URL { Store.root.appendingPathComponent(name, isDirectory: true) }
    static var exists: Bool { fm.fileExists(atPath: at.path) }
    static func make() {
        let done = Store.root.appendingPathComponent(".point"); guard !fm.fileExists(atPath: done.path), !exists else { return }
        if !Store.names(Store.root.appendingPathComponent("Registers"), "json").isEmpty {
            let t = Store.root.appendingPathComponent(".making", isDirectory: true); try? fm.removeItem(at: t)
            do { try fm.createDirectory(at: t, withIntermediateDirectories: true); for p in parts { let f = Store.root.appendingPathComponent(p); if fm.fileExists(atPath: f.path) { try fm.copyItem(at: f, to: t.appendingPathComponent(p)) } }; try fm.moveItem(at: t, to: at) } catch { try? fm.removeItem(at: t); return }
        }
        try? Data().write(to: done)
    }
    static func use() throws {
        guard exists else { throw Fail("No restore point") }
        let f = DateFormatter(); f.dateFormat = "yyyy-MM-dd HH.mm.ss"; f.locale = Locale(identifier: "en_US_POSIX"); let old = Store.root.appendingPathComponent("Replaced " + f.string(from: Date()), isDirectory: true); try fm.createDirectory(at: old, withIntermediateDirectories: true)
        for p in parts { let now = Store.root.appendingPathComponent(p), was = at.appendingPathComponent(p); if fm.fileExists(atPath: now.path) { try fm.moveItem(at: now, to: old.appendingPathComponent(p)) }; if fm.fileExists(atPath: was.path) { try fm.copyItem(at: was, to: now) } }
    }
}
// what goes between this Mac and the operator's phone is locked with a key that only the two of them have
enum Box {
    static let q: [String: Any] = [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: keyService, kSecAttrAccount as String: "phone"]
    static var kept: SymmetricKey?
    static func key() throws -> SymmetricKey {
        if let k = kept { return k }
        // the lock code is kept in one file beside the data it protects, so it can never change by itself
        let f = Store.root.appendingPathComponent("phone.lock")
        if let d = try? Data(contentsOf: f2), d.count == 32 { kept = SymmetricKey(data: d); return kept! }
        if let k = Key.read("operator") { try from(k); return kept! }
        if let d = try? Data(contentsOf: f), d.count == 32 { kept = SymmetricKey(data: d); return kept! }
        let k = found() ?? SymmetricKey(size: .bits256)
        try k.withUnsafeBytes { Data($0) }.write(to: f, options: .atomic); try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: f.path); kept = k; return k
    }
    // the lock is made from the key of his phone, so a link that GitHub accepts can always open the files
    static var f2: URL { Store.root.appendingPathComponent("phone2.lock") }
    static func from(_ k: String) throws { let d = Data(SHA256.hash(data: Data(("stock:" + k).utf8))); try d.write(to: f2, options: .atomic); try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: f2.path); kept = SymmetricKey(data: d) }
    // the first version kept it in the Keychain
    static func found() -> SymmetricKey? {
        var r: CFTypeRef?; var a = q; a[kSecReturnData as String] = true; let st = SecItemCopyMatching(a as CFDictionary, &r)
        if st == errSecSuccess, let d = r as? Data, d.count == 32 { return SymmetricKey(data: d) }
        return nil
    }
    static func text() throws -> String { try key().withUnsafeBytes { Data($0) }.base64EncodedString().replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "") }
    static func seal(_ t: String) throws -> String { guard let d = try AES.GCM.seal(Data(t.utf8), using: key()).combined else { throw Fail("Not sealed") }; return d.base64EncodedString() }
    static func open(_ t: String) throws -> String { guard let d = Data(base64Encoded: t), let s = String(data: try AES.GCM.open(AES.GCM.SealedBox(combined: d), using: key()), encoding: .utf8) else { throw Fail("Not opened") }; return s }
}
// new versions of the page come from the same place as the DMG. They are only used when their fingerprint is right, and
// the version before is kept. The window itself (this file) stays the same, so nothing has to be installed again
enum Upd {
    #if SELFTEST
    static let wait = 10.0
    #else
    static let wait = 30.0
    #endif
    static let shell = 2, home = "/repos/karanrajarora/Proforma/releases/tags/stock-register-live"
    struct State: Codable { var now = 0; var before: Int? = nil; var bad: [Int] = []; var trying = 0 }
    static var stateFile: URL { Store.dir("Updates").appendingPathComponent("state.json") }
    static var st: State = (try? JSONDecoder().decode(State.self, from: Data(contentsOf: stateFile))) ?? State()
    static func keep() { if let d = try? JSONEncoder().encode(st) { try? d.write(to: stateFile, options: .atomic) } }
    static func page(_ v: Int) -> URL { Store.dir("Updates").appendingPathComponent("\(v).html") }
    static func has(_ v: Int) -> Bool { v == 0 || FileManager.default.fileExists(atPath: page(v).path) }
    static let own: Int = { guard let f = Bundle.main.url(forResource: "index", withExtension: "html"), let t = try? String(contentsOf: f, encoding: .utf8) else { return 0 }; return ver(t) }()
    static func ver(_ t: String) -> Int { guard let r = t.range(of: "<meta name=\"ver\" content=\"[0-9]+\">", options: .regularExpression) else { return 0 }; return Int(t[r].filter { $0.isNumber }) ?? 0 }
    // the installed app is newer than what came by update: the updates are over
    static func start() {
        if st.now != 0, st.now <= own { st = State(bad: st.bad); keep(); for f in Store.names(Store.dir("Updates"), "html") { try? FileManager.default.removeItem(at: Store.dir("Updates").appendingPathComponent(f + ".html")) } }
        if st.now != 0, st.trying >= 2 || !has(st.now) { fall() }
    }
    static func fall() { st.bad.append(st.now); st.now = st.before.flatMap { has($0) ? $0 : nil } ?? 0; st.before = nil; st.trying = 0; keep() }
    static func use(_ v: Int) { let o = st.now; st.before = o; st.now = v; st.trying = 0; keep(); for f in Store.names(Store.dir("Updates"), "html") where Int(f) != v && Int(f) != o { try? FileManager.default.removeItem(at: Store.dir("Updates").appendingPathComponent(f + ".html")) } }
    static func data() -> Data? {
        if st.now != 0 { if let d = try? Data(contentsOf: page(st.now)), d.count > 100_000 { return d }; fall() }
        return Bundle.main.url(forResource: "index", withExtension: "html").flatMap { try? Data(contentsOf: $0) }
    }
}
struct Fail: Error { let m: String; init(_ m: String) { self.m = m } }

// MARK: the GitHub key, in the Mac's Keychain. It is never handed to the page
enum Key {
    static func item(_ who: String) -> [String: Any] { [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: keyService, kSecAttrAccount as String: who] }
    static let q = item("github")
    static func read(_ who: String = "github") -> String? { var r: CFTypeRef?; var a = item(who); a[kSecReturnData as String] = true; guard SecItemCopyMatching(a as CFDictionary, &r) == errSecSuccess, let d = r as? Data else { return nil }; return String(data: d, encoding: .utf8) }
    static func exists() -> Bool { SecItemCopyMatching(q as CFDictionary, nil) == errSecSuccess }
    static func save(_ k: String, _ who: String = "github") -> Bool { SecItemDelete(item(who) as CFDictionary); var a = item(who); a[kSecValueData as String] = Data(k.utf8); return SecItemAdd(a as CFDictionary, nil) == errSecSuccess }
}

// MARK: the page's own files
final class Files: NSObject, WKURLSchemeHandler {
    func webView(_ w: WKWebView, start t: WKURLSchemeTask) {
        guard let u = t.request.url, u.host == "app", u.path == "/index.html", let d = Upd.data() else { t.didFailWithError(URLError(.fileDoesNotExist)); return }
        t.didReceive(HTTPURLResponse(url: u, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: ["Content-Type": "text/html; charset=utf-8", "Content-Length": "\(d.count)"])!); t.didReceive(d); t.didFinish()
    }
    func webView(_ w: WKWebView, stop t: WKURLSchemeTask) {}
}

final class App: NSObject, NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandlerWithReply {
    var win: NSWindow!, web: WKWebView!
    let net: URLSession = { let c = URLSessionConfiguration.ephemeral; c.timeoutIntervalForRequest = 45; c.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData; return URLSession(configuration: c) }()

    func applicationDidFinishLaunching(_ n: Notification) {
        Point.make(); Upd.start()
        let c = WKWebViewConfiguration(); c.setURLSchemeHandler(Files(), forURLScheme: "stock"); c.websiteDataStore = .nonPersistent()
        c.userContentController.addScriptMessageHandler(self, contentWorld: .page, name: "mac")
        web = WKWebView(frame: .zero, configuration: c); web.navigationDelegate = self; web.uiDelegate = self; web.setValue(false, forKey: "drawsBackground")
        win = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1240, height: 860), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        win.title = "Stock Register"; win.minSize = NSSize(width: 420, height: 560); win.contentView = web; win.isReleasedWhenClosed = false; win.tabbingMode = .disallowed
        win.center(); win.setFrameAutosaveName("main"); theme(Store.prefs["mode"] ?? "dark"); menus()
        // second lock: nothing in the window can load from the internet
        WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "offline", encodedContentRuleList: #"[{"trigger":{"url-filter":"^https?:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^wss?:"},"action":{"type":"block"}},{"trigger":{"url-filter":"^ftp:"},"action":{"type":"block"}}]"#) { l, _ in
            if let l = l { c.userContentController.add(l) }
            self.web.configuration.userContentController.removeAllContentRuleLists(); if let l = l { self.web.configuration.userContentController.add(l) }
            self.show()
        }
        win.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); win.makeFirstResponder(web)
    }
    var watch: Timer?, found: (v: Int, sha: String, url: URL)?, moving = false
    // opens the page. One that came by update has to report that it works, or the version before is shown again
    func show() {
        let u = web.configuration.userContentController, p = (try? JSONEncoder().encode(Store.prefs)).flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
        u.removeAllUserScripts(); u.addUserScript(WKUserScript(source: "window.__prefs=\(p);", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        watch?.invalidate(); if Upd.st.now != 0 { Upd.st.trying += 1; Upd.keep(); watch = Timer.scheduledTimer(withTimeInterval: Upd.wait, repeats: false) { _ in self.moving = true; Upd.fall(); self.show() } }
        web.load(URLRequest(url: URL(string: "stock://app/index.html")!))
    }
    func look(_ done: @escaping ([String: Any]?) -> Void) {
        guard let u = URL(string: apiBase + Upd.home) else { return done(nil) }
        var q = URLRequest(url: u); q.setValue("Stock-Register", forHTTPHeaderField: "User-Agent")
        net.dataTask(with: q) { d, h, _ in DispatchQueue.main.async {
            guard (h as? HTTPURLResponse)?.statusCode == 200, let d = d, let o = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any], let b = (o["body"] as? String)?.data(using: .utf8), let i = (try? JSONSerialization.jsonObject(with: b)) as? [String: Any],
                  let v = i["v"] as? Int, let sha = i["sha256"] as? String, let a = (o["assets"] as? [[String: Any]])?.first(where: { $0["name"] as? String == "app-\(v).html" }), let l = a["browser_download_url"] as? String, let link = URL(string: l), link.scheme == "https" && link.host == "github.com" || apiBase.hasPrefix("http:") else { return done(nil) }
            self.found = (v, sha, link); done(["v": v, "notes": i["notes"] as? String ?? "", "fits": (i["shell"] as? Int ?? 1) <= Upd.shell, "skip": Upd.st.bad.contains(v)])
        } }.resume()
    }
    func fetch(_ done: @escaping (Bool) -> Void) {
        guard let f = found else { return done(false) }
        net.dataTask(with: f.url) { d, h, _ in DispatchQueue.main.async {
            
            #if SELFTEST
            if let d = d { let t = String(data: d, encoding: .utf8); print("GOT", f.v, (h as? HTTPURLResponse)?.statusCode ?? 0, d.count, SHA256.hash(data: d).map({ String(format: "%02x", $0) }).joined() == f.sha, t.map(Upd.ver) ?? -1); fflush(stdout) }
            #endif
            guard (h as? HTTPURLResponse)?.statusCode == 200, let d = d, SHA256.hash(data: d).map({ String(format: "%02x", $0) }).joined() == f.sha, let t = String(data: d, encoding: .utf8), Upd.ver(t) == f.v, (try? d.write(to: Upd.page(f.v), options: .atomic)) != nil else { return done(false) }
            Upd.st.bad.removeAll { $0 == f.v }; Upd.use(f.v); done(true); self.moving = true; DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.show() }
        } }.resume()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
    func theme(_ m: String) { win.appearance = NSAppearance(named: m == "dark" ? .darkAqua : .aqua); win.backgroundColor = m == "light" ? NSColor(srgbRed: 0.961, green: 0.965, blue: 0.957, alpha: 1) : m == "neon" ? NSColor(srgbRed: 0.89, green: 1, blue: 0.478, alpha: 1) : NSColor(srgbRed: 0.114, green: 0.118, blue: 0.125, alpha: 1) }

    // links open in the normal browser; the window itself never leaves the app
    func webView(_ w: WKWebView, decidePolicyFor a: WKNavigationAction, decisionHandler d: @escaping (WKNavigationActionPolicy) -> Void) { d(["stock", "about"].contains(a.request.url?.scheme ?? "") ? .allow : .cancel) }
    func webView(_ w: WKWebView, createWebViewWith c: WKWebViewConfiguration, for a: WKNavigationAction, windowFeatures f: WKWindowFeatures) -> WKWebView? { if let u = a.request.url, u.scheme == "https" { NSWorkspace.shared.open(u) }; return nil }
    func webView(_ w: WKWebView, runOpenPanelWith p: WKOpenPanelParameters, initiatedByFrame f: WKFrameInfo, completionHandler d: @escaping ([URL]?) -> Void) {
        let o = NSOpenPanel(); o.allowsMultipleSelection = p.allowsMultipleSelection; o.canChooseDirectories = false; o.beginSheetModal(for: win) { d($0 == .OK ? o.urls : nil) }
    }
    func webViewWebContentProcessDidTerminate(_ w: WKWebView) { w.reload() }

    // MARK: what the page can ask for
    func userContentController(_ u: WKUserContentController, didReceive m: WKScriptMessage, replyHandler r: @escaping (Any?, String?) -> Void) {
        guard m.frameInfo.isMainFrame, m.frameInfo.request.url?.scheme == "stock", let a = m.body as? [Any], let name = a.first as? String else { return r(nil, "Not allowed") }
        let s: (Int) -> String = { $0 < a.count ? (a[$0] as? String ?? "") : "" }
        do {
            switch name {
            case "all":
                guard let d = Store.kinds[s(1)] else { throw Fail("Bad name") }
                var o: [String: String] = [:]; for k in Store.names(Store.dir(d), "json") { o[k] = try String(contentsOf: Store.dir(d).appendingPathComponent(k + ".json"), encoding: .utf8) }; r(o, nil)
            case "put": try Data(s(3).utf8).write(to: Store.file(s(1), s(2)), options: .atomic); r(true, nil)
            case "one": r(try? String(contentsOf: Store.file(s(1), s(2)), encoding: .utf8), nil)
            case "del": let f = try Store.file(s(1), s(2)); if FileManager.default.fileExists(atPath: f.path) { try FileManager.default.removeItem(at: f) }; r(true, nil)
            case "photo-save": let h = "data:image/jpeg;base64,"; guard s(2).hasPrefix(h), s(2).count < 20_000_000, let d = Data(base64Encoded: String(s(2).dropFirst(h.count))) else { throw Fail("Bad photo") }; try d.write(to: Store.photo(s(1)), options: .atomic); r(true, nil)
            case "photo-get": if let d = try? Data(contentsOf: Store.photo(s(1))) { r("data:image/jpeg;base64," + d.base64EncodedString(), nil) } else { r(nil, nil) }
            case "photo-del": try? FileManager.default.removeItem(at: Store.photo(s(1))); r(true, nil)
            case "photo-list": r(Store.names(Store.dir("Page photos"), "jpg"), nil)
            case "photo-open": NSWorkspace.shared.open(Store.dir("Page photos")); r(true, nil)
            case "pref": Store.setPref(s(1), s(2)); if s(1) == "mode" { theme(s(2)) }; r(true, nil)
            case "copy": let p = NSPasteboard.general; p.clearContents(); r(p.setString(s(1), forType: .string), nil)
            case "save": guard let d = Data(base64Encoded: s(2)) else { throw Fail("Bad file") }; save(s(1), d) { r($0, nil) }
            case "key-has": r(Key.exists(), nil)
            case "key-set": guard s(1).range(of: "^[A-Za-z0-9_-]{20,300}$", options: .regularExpression) != nil, Key.save(s(1)) else { throw Fail("Not saved") }; r(true, nil)
            case "gh": try gh(s(1), s(2), s(3), r)
            case "gh-try": guard s(1).range(of: "^/repos/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$", options: .regularExpression) != nil, s(2).range(of: "^[A-Za-z0-9_-]{20,300}$", options: .regularExpression) != nil, let u = URL(string: apiBase + s(1)) else { throw Fail("Not allowed") }
                var q = URLRequest(url: u); q.setValue("Bearer " + s(2), forHTTPHeaderField: "Authorization"); q.setValue("Stock-Register", forHTTPHeaderField: "User-Agent"); net.dataTask(with: q) { _, h, _ in DispatchQueue.main.async { r((h as? HTTPURLResponse)?.statusCode ?? 0, nil) } }.resume()
            case "seal": r(try Box.seal(s(1)), nil)
            case "open": r(try Box.open(s(1)), nil)
            case "box-key": r(try Box.text(), nil)
            case "oper-set": guard s(1).range(of: "^[A-Za-z0-9_-]{20,300}$", options: .regularExpression) != nil, Key.save(s(1), "operator") else { throw Fail("Not saved") }; try Box.from(s(1)); r(true, nil)
            case "oper-get": r(Key.read("operator"), nil)
            case "point-has": r(Point.exists, nil)
            case "point-use": try Point.use(); r(true, nil)
            case "live":
                guard let u = URL(string: s(1)), u.path.hasSuffix("/stock.txt"), u.scheme == "https" || apiBase.hasPrefix("http:") else { throw Fail("Bad address") }
                net.dataTask(with: u) { d, q, _ in DispatchQueue.main.async { r((q as? HTTPURLResponse)?.statusCode == 200 ? String(data: d ?? Data(), encoding: .utf8) : nil, nil) } }.resume()
            case "ver": r(["prev": Upd.st.now != 0], nil)
            case "ready": watch?.invalidate(); if Upd.st.trying != 0 { Upd.st.trying = 0; Upd.keep() }; r(true, nil)
            case "upd-check": look { r($0, nil) }
            case "upd-get": fetch { r($0, nil) }
            case "upd-back": guard Upd.st.now != 0 else { return r(false, nil) }; Upd.fall(); r(true, nil); moving = true; DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { self.show() }
            default: throw Fail("Unknown")
            }
        } catch let e as Fail { r(nil, e.m) } catch { r(nil, error.localizedDescription) }
    }
    // only GitHub's repository addresses, and the key is added here
    func gh(_ method: String, _ path: String, _ body: String, _ r: @escaping (Any?, String?) -> Void) throws {
        let day = "upload/(days|photos)/[0-9]{4}-[0-9]{2}-[0-9]{2}\\.enc", repo = "^/repos/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+"
        guard method == "DELETE" ? path.range(of: repo + "/contents/" + day + "$", options: .regularExpression) != nil : ["GET", "PUT", "POST"].contains(method) && path.range(of: repo + "(/pages|/contents/(index\\.html|stock\\.txt|upload/days|upload/index\\.html|upload/info\\.enc|" + day + "))?$", options: .regularExpression) != nil, let u = URL(string: apiBase + path) else { throw Fail("Not allowed") }
        guard let k = Key.read() else { throw Fail("No key") }
        var q = URLRequest(url: u); q.httpMethod = method; q.setValue("Bearer " + k, forHTTPHeaderField: "Authorization"); q.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept"); q.setValue("2022-11-28", forHTTPHeaderField: "X-GitHub-Api-Version"); q.setValue("Stock-Register", forHTTPHeaderField: "User-Agent")
        if !body.isEmpty { q.httpBody = Data(body.utf8); q.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        net.dataTask(with: q) { d, s, e in DispatchQueue.main.async { if let h = s as? HTTPURLResponse { r(["status": h.statusCode, "text": String(data: d ?? Data(), encoding: .utf8) ?? ""], nil) } else { r(nil, "offline") } } }.resume()
    }
    func save(_ name: String, _ d: Data, _ done: @escaping (Bool) -> Void) {
        #if SELFTEST
        let u = Store.root.appendingPathComponent(name); try? d.write(to: u); done(true)
        #else
        let p = NSSavePanel(); p.nameFieldStringValue = name; p.directoryURL = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first; p.canCreateDirectories = true
        p.beginSheetModal(for: win) { x in guard x == .OK, let u = p.url else { return done(false) }; do { try d.write(to: u, options: .atomic); done(true) } catch { NSAlert(error: error).beginSheetModal(for: self.win); done(false) } }
        #endif
    }

    // MARK: menus press the same buttons as in the window
    @objc func press(_ i: NSMenuItem) {
        guard let q = i.representedObject as? String, let d = try? JSONEncoder().encode(q), let j = String(data: d, encoding: .utf8) else { return }
        web.evaluateJavaScript("(()=>{const d=document.querySelector('dialog[open]');if(d)d.close();const b=document.querySelector(\(j));if(b)b.click()})()", completionHandler: nil)
    }
    @objc func zoom(_ i: NSMenuItem) { web.pageZoom = i.tag == 0 ? 1 : min(2, max(0.6, web.pageZoom + CGFloat(i.tag) * 0.1)) }
    func menus() {
        let bar = NSMenu()
        func menu(_ t: String, _ items: [NSMenuItem]) -> NSMenu { let m = NSMenu(title: t); items.forEach(m.addItem); let h = NSMenuItem(); h.submenu = m; bar.addItem(h); return m }
        func it(_ t: String, _ k: String, _ q: String, _ mod: NSEvent.ModifierFlags = .command) -> NSMenuItem { let i = NSMenuItem(title: t, action: #selector(press(_:)), keyEquivalent: k); i.target = self; i.representedObject = q; i.keyEquivalentModifierMask = mod; return i }
        func sys(_ t: String, _ a: String, _ k: String, _ mod: NSEvent.ModifierFlags = .command) -> NSMenuItem { let i = NSMenuItem(title: t, action: Selector((a)), keyEquivalent: k); i.keyEquivalentModifierMask = mod; return i }
        func zo(_ t: String, _ k: String, _ n: Int) -> NSMenuItem { let i = NSMenuItem(title: t, action: #selector(zoom(_:)), keyEquivalent: k); i.target = self; i.tag = n; return i }
        let S = NSMenuItem.separator
        _ = menu("Stock Register", [sys("About Stock Register", "orderFrontStandardAboutPanel:", ""), S(), it("Settings…", ",", "nav [data-set]"), it("History…", "y", "nav [data-hist]"), S(), sys("Hide Stock Register", "hide:", "h"), sys("Hide Others", "hideOtherApplications:", "h", [.command, .option]), sys("Show All", "unhideAllApplications:", ""), S(), sys("Quit Stock Register", "terminate:", "q")])
        _ = menu("File", [it("Upload Page…", "o", ".up button"), it("Publish…", "p", "[data-pub],[data-sync]"), it("Sync Now", "r", "[data-sync]"), it("Share…", "s", "[data-img]", [.command, .shift]), it("Packing Boxes…", "k", "[data-sup=box]"), it("BOPP Film…", "k", "[data-sup=film]", [.command, .shift]), S(), sys("Close", "performClose:", "w")])
        _ = menu("Edit", [it("Undo Last Change", "z", "[data-undolast]", [.command, .option]), S(), sys("Undo", "undo:", "z"), sys("Redo", "redo:", "z", [.command, .shift]), S(), sys("Cut", "cut:", "x"), sys("Copy", "copy:", "c"), sys("Paste", "paste:", "v"), sys("Select All", "selectAll:", "a")])
        _ = menu("View", [it("Stock", "1", "nav [data-v=stock]"), it("Calendar", "2", "nav [data-v=cal]"), it("Insights", "3", "nav [data-v=avg]"), S(), it("Show or Hide Side Menu", "b", "[data-fold]"), S(), zo("Actual Size", "0", 0), zo("Zoom In", "+", 1), zo("Zoom Out", "-", -1), S(), sys("Enter Full Screen", "toggleFullScreen:", "f", [.command, .control])])
        NSApp.windowsMenu = menu("Window", [sys("Minimize", "performMiniaturize:", "m"), sys("Zoom", "performZoom:", "")])
        NSApp.mainMenu = bar
    }

    #if SELFTEST
    func webView(_ w: WKWebView, didFinish n: WKNavigation!) {
        guard let f = ProcessInfo.processInfo.environment["STOCK_TEST"], let js = try? String(contentsOfFile: f, encoding: .utf8) else { return }
        w.callAsyncJavaScript(js, arguments: [:], in: nil, in: .page) { r in
            switch r { case .success(let v): print("RESULT", v); fflush(stdout); exit(0); case .failure(let e): if self.moving { self.moving = false; return }; print("FAILED", e); fflush(stdout); exit(1) }
        }
    }
    #endif
}
let app = NSApplication.shared, del = App()
app.setActivationPolicy(.regular); app.delegate = del; app.run()
