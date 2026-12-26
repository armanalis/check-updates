import SwiftUI
import AppKit
import CryptoKit

// MARK: - Language (English + Turkish)

/// "system" follows the Mac's language; "en" / "tr" force one.
func isTurkish() -> Bool {
    switch UserDefaults.standard.string(forKey: "lang") ?? "system" {
    case "tr": return true
    case "en": return false
    default: return Locale.preferredLanguages.first?.hasPrefix("tr") ?? false
    }
}

let strings: [String: (en: String, tr: String)] = [
    "checking": ("Checking…", "Kontrol ediliyor…"),
    "updates": ("%d updates available", "%d güncelleme var"),
    "update1": ("1 update available", "1 güncelleme var"),
    "allUpToDate": ("All up to date", "Hepsi güncel"),
    "checkFailed": ("Couldn't check. Look at your internet connection", "Kontrol edilemedi. İnternet bağlantına bak"),
    "updating": ("Updating %d/%d", "Güncelleniyor %d/%d"),
    "check": ("Check", "Kontrol Et"),
    "updateAll": ("Update All", "Hepsini Güncelle"),
    "update": ("Update", "Güncelle"),
    "preparing": ("Preparing…", "Hazırlanıyor…"),
    "installing": ("Installing…", "Kuruluyor…"),
    "updated": ("Updated", "Güncellendi"),
    "inAppStore": ("In App Store", "App Store'da"),
    "inApp": ("Update in app", "Uygulamada güncelle"),
    "unknown": ("Unknown", "Bilinmiyor"),
    "appFeed": ("App", "Uygulama"),
    "confirmTitle": ("Update %d apps?", "%d uygulama güncellensin mi?"),
    "confirmMsg": ("Open apps are closed, updated and reopened. Save any unsaved work first.",
                   "Açık olan uygulamalar kapatılıp güncellendikten sonra yeniden açılır. Kaydedilmemiş işin varsa önce kaydet."),
    "needsAdmin": ("Needs an administrator's Mac password", "Yönetici Mac şifresi gerekiyor"),
    "needsPermission": ("macOS blocked the change. Turn on Check Updates in App Management (already on? Turn it off and on), then retry",
                        "macOS engelledi. Uygulama Yönetimi'nde Check Updates'i aç (zaten açıksa kapatıp aç), sonra tekrar dene"),
    "allow": ("Allow…", "İzin Ver…"),
    "notApplied": ("The installer finished, but the app is still the old version", "Kurulum bitti ama uygulama hâlâ eski sürüm"),
    "needsBrew": ("Homebrew is not installed, so Update only opens each app's own page.",
                  "Homebrew yüklü değil; bu yüzden Güncelle sadece uygulamanın kendi sayfasını açar."),
    "getBrew": ("Get Homebrew", "Homebrew'u kur"),
    "couldNotQuit": ("Couldn't quit the app. Close it and retry.", "Uygulama kapatılamadı. Kapatıp tekrar dene."),
    "network": ("No internet connection", "İnternet bağlantısı yok"),
    "cancelled": ("Password was not entered", "Şifre girilmedi"),
    "failed": ("Update failed", "Güncellenemedi"),
    "retry": ("Retry", "Tekrar Dene"),
    "hide": ("Hide from List", "Listeden Kaldır"),
    "hiddenList": ("Not checked (hidden): %@", "Kontrol edilmiyor (gizli): %@"),
    "showAgain": ("Show Again", "Tekrar Göster"),
    "hideShort": ("Hide", "Kaldır"),
    "hideHelp": ("Stops checking this app. Turn it back on in Settings.", "Bu uygulama artık kontrol edilmez. Ayarlar'dan tekrar açabilirsin."),
    "openSite": ("Website", "Siteyi Aç"),
    "askpass": ("Check Updates needs your Mac password to update %@.", "Check Updates, %@ güncellemesi için Mac şifreni istiyor."),
    "settings": ("Settings", "Ayarlar"),
    "whatToCheck": ("What to check", "Neler kontrol edilsin"),
    "masApps": ("Apps from the App Store", "App Store'dan yüklenen uygulamalar"),
    "webApps": ("Apps downloaded from the web (DMG, ZIP)", "İnternetten indirilen uygulamalar (DMG, ZIP)"),
    "showUnknown": ("Show apps whose latest version can't be found", "En son sürümü bulunamayan uygulamaları da göster"),
    "apps": ("Apps", "Uygulamalar"),
    "appsHint": ("Turn off apps you don't want checked.", "Kontrol edilmesini istemediğin uygulamaları kapat."),
    "language": ("Language", "Dil"),
    "system": ("System", "Sistem"),
    "about": ("About", "Hakkında"),
    "done": ("Done", "Bitti"),
    "selfUpdate": ("Check Updates %@ is available", "Check Updates %@ çıktı"),
    "selfUpdating": ("Updating Check Updates…", "Check Updates güncelleniyor…"),
    "selfFailed": ("Couldn't update Check Updates", "Check Updates güncellenemedi"),
    "selfMove": ("Move Check Updates to the Applications folder, then update",
                 "Check Updates'i Uygulamalar klasörüne taşı, sonra güncelle"),
    "selfRetry": ("Retry", "Tekrar Dene"),
]

func L(_ key: String) -> String {
    guard let s = strings[key] else { return key }
    return isTurkish() ? s.tr : s.en
}
func L(_ key: String, _ args: CVarArg...) -> String { String(format: L(key), arguments: args) }
func pctText(_ p: Double) -> String { isTurkish() ? "%\(Int(p))" : "\(Int(p))%" }

let repoURL = URL(string: "https://github.com/armanalis/check-updates")!
let siteURL = URL(string: "https://check-updates.armanalis.workers.dev")!
let ownBundleID = "com.armanalis.checkupdates"

func ownVersion() -> String {
    Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
}

// MARK: - Model

enum Source { case appStore, web, sparkle, unknown
    var label: String {
        switch self { case .appStore: "App Store"; case .web: "Web"; case .sparkle: L("appFeed"); case .unknown: L("unknown") }
    }
}

struct AppInfo: Identifiable {
    let id = UUID()
    let name: String, url: URL, bundleID: String
    var version: String, build: String
    let isMAS: Bool, feedURL: String?
    var latest: String? = nil // catalog versions keep their second part: "1.101.68.0,201.68"
    var source = Source.unknown
    var link: URL? = nil
    var cask: Cask? = nil // set only when Homebrew can safely install the new version over this app
    var applied = false // we already installed exactly this catalog version (see Checker.landed)
    var sources: [String: String] = [:] // every version found, by source name (for --audit)

    var latestText: String { latest?.split(separator: ",").first.map(String.init) ?? "—" }
    /// What "applied" remembers: this app on disk = that catalog version.
    var stamp: String { "\(version)|\(build)|\(latest ?? "")" }

    // shortcut: an app whose short version lacks a patch number (e.g. "1.2" + build "500") can hide a "1.2.1" update; fine for real-world apps.
    var hasUpdate: Bool {
        guard let l = latest, !applied else { return false }
        // the App Store reports the same short version the app shows, so the build number must not count
        // (Excel: 16.115 + build 16.115.26110837 would hide store version 16.115.2)
        if source == .appStore { return isNewer(l, than: version) }
        // Brave puts the Chromium number first ("159.1.101.67", catalog "1.101.68.0,201.68"), so it always looks newer
        // than the catalog. The catalog's second number has the same form as the app's build number: compare those.
        let parts = l.split(separator: ",").map(String.init)
        if parts.count > 1, isNewer(version, than: l), versionParts(build).count > 1,
           versionParts(parts[1]).count == versionParts(build).count { return isNewer(parts[1], than: build) }
        var installed = [version, "\(version).\(build)"]
        // some apps keep the full version only in the build number (Opera: "140.0" + "140.0.6074.36")
        // only when the build extends the short version ("140.0" → "140.0.6074.36"), not Prime Video's "10.157" + "10.15700.144"
        let v = versionParts(version), b = versionParts(build)
        if b.count > v.count, Array(b.prefix(v.count)) == v { installed.append(build) }
        return installed.allSatisfy { isNewer(l, than: $0) }
    }
}

/// "26.46.21" > "26.46.17". Ignores suffixes like ",hash", " (123)", ".g1a2b".
func versionParts(_ s: String) -> [Int] {
    let head = s.split(separator: ",").first.map(String.init) ?? s
    let core = head.split(separator: " ").first.map(String.init) ?? head
    var out: [Int] = []
    for comp in core.split(separator: ".") {
        let digits = comp.prefix { $0.isNumber }
        guard let n = Int(digits) else { break }
        out.append(n)
        if digits.count != comp.count { break }
    }
    return out
}

func isNewer(_ a: String, than b: String) -> Bool {
    let x = versionParts(a), y = versionParts(b)
    guard !x.isEmpty, !y.isEmpty else { return false }
    for i in 0..<max(x.count, y.count) {
        let p = i < x.count ? x[i] : 0, q = i < y.count ? y[i] : 0
        if p != q { return p > q }
    }
    return false
}

// MARK: - Scanning

func scanApps() -> [AppInfo] {
    let fm = FileManager.default
    let roots = [URL(fileURLWithPath: "/Applications"), fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
    var bundles: [URL] = []
    for root in roots {
        for item in (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? [] {
            if item.pathExtension == "app" { bundles.append(item); continue }
            // one level deeper, e.g. "/Applications/Corsair iCUE5 Software/iCUE.app"
            for sub in (try? fm.contentsOfDirectory(at: item, includingPropertiesForKeys: nil)) ?? [] where sub.pathExtension == "app" {
                bundles.append(sub)
            }
        }
    }
    return bundles.compactMap(readApp).sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
}

func readApp(_ url: URL) -> AppInfo? {
    // read the plist from disk: Bundle(url:) caches it, so a just-updated app would still show its old version
    guard let info = NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist")) as? [String: Any],
          let id = info["CFBundleIdentifier"] as? String else { return nil }
    let isMAS = FileManager.default.fileExists(atPath: url.appendingPathComponent("Contents/_MASReceipt").path)
    if id.hasPrefix("com.apple.") && !isMAS { return nil } // system apps update with macOS
    if id == Bundle.main.bundleIdentifier { return nil } // not ourselves
    return AppInfo(
        name: url.deletingPathExtension().lastPathComponent, url: url, bundleID: id,
        version: info["CFBundleShortVersionString"] as? String ?? "?",
        build: info["CFBundleVersion"] as? String ?? "0",
        isMAS: isMAS, feedURL: info["SUFeedURL"] as? String)
}

// MARK: - Update sources

/// No cache: an old saved answer would hide a new version.
let web: URLSession = {
    let c = URLSessionConfiguration.ephemeral
    c.urlCache = nil
    c.timeoutIntervalForRequest = 30
    return URLSession(configuration: c)
}()

struct Cask {
    let token: String, version: String, homepage: URL?, url: URL?
    let disabled: Bool // Homebrew refuses to install it
    let text: String // lowercased install/uninstall steps; they name the bundle IDs of the app
}

/// The catalog lists other versions for other Macs under keys like "sequoia" (Intel) and "arm64_sequoia".
let thisMac: String = {
    let name = [13: "ventura", 14: "sonoma", 15: "sequoia", 26: "tahoe", 27: "golden_gate"][ProcessInfo.processInfo.operatingSystemVersion.majorVersion]
    #if arch(arm64)
    return "arm64_" + (name ?? "")
    #else
    return name ?? ""
    #endif
}()

/// False = this version needs a newer macOS or another processor, so the update could never succeed here.
func runsHere(_ needs: [String: Any]?) -> Bool {
    let macOS = (needs?["macos"] as? [String: [String]])?[">="]?.first.flatMap { versionParts($0).first } ?? 0
    let chips = (needs?["arch"] as? [[String: Any]])?.compactMap { $0["type"] as? String } ?? []
    return macOS <= ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        && (chips.isEmpty || chips.contains(thisMac.hasPrefix("arm64") ? "arm" : "intel"))
}

/// "Microsoft Excel" → "microsoft-excel", the usual form of a cask name.
func slug(_ name: String) -> String { name.lowercased().replacingOccurrences(of: " ", with: "-") }

/// Homebrew's public cask index knows the latest version of ~7000 Mac apps. Returns the casks that can belong to
/// these apps, keyed by "WhatsApp.app" and by cask name. nil = the index could not be loaded.
// shortcut: downloads the ~20 MB index on every check; cache it on disk if checks become frequent.
func loadCasks(for apps: [AppInfo]) async -> [String: [Cask]]? {
    guard let (data, _) = try? await web.data(from: URL(string: "https://formulae.brew.sh/api/cask.json")!),
          let list = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else { return nil }
    return caskIndex(list, wanted: Set(apps.flatMap { [$0.url.lastPathComponent, slug($0.name)] }))
}

func caskIndex(_ list: [[String: Any]], wanted: Set<String>) -> [String: [Cask]] {
    var out: [String: [Cask]] = [:], fromPkg: [String: [Cask]] = [:]
    for c in list {
        let here = (c["variations"] as? [String: [String: Any]])?[thisMac]
        guard let token = c["token"] as? String, let version = (here?["version"] ?? c["version"]) as? String, version != "latest",
              runsHere((here?["depends_on"] ?? c["depends_on"]) as? [String: Any]) else { continue }
        var names = Set<String>(), pkgNames = Set<String>()
        for art in c["artifacts"] as? [[String: Any]] ?? [] {
            // "target" is the name after the install: telegram-desktop puts its Telegram.app at "Telegram Desktop.app"
            if let app = (art["app"] as? [Any])?.first as? String {
                names.insert(((art["target"] as? String ?? app) as NSString).lastPathComponent)
            }
            // pkg installers (Zoom, Teams) have no "app" entry, but their uninstall step names the app they put in /Applications
            for key in ["uninstall", "zap"] {
                for step in art[key] as? [[String: Any]] ?? [] {
                    let deletes = (step["delete"] as? [String]) ?? (step["delete"] as? String).map { [$0] } ?? []
                    for path in deletes where path.hasPrefix("/Applications/") && path.hasSuffix(".app") && !path.contains("*") {
                        pkgNames.insert(String(path.dropFirst("/Applications/".count)))
                    }
                }
            }
        }
        guard wanted.contains(token) || !wanted.isDisjoint(with: names.union(pkgNames)) else { continue }
        let steps = (try? JSONSerialization.data(withJSONObject: c["artifacts"] ?? [])) ?? Data()
        let cask = Cask(token: token, version: version, homepage: (c["homepage"] as? String).flatMap(URL.init(string:)),
                        url: ((here?["url"] ?? c["url"]) as? String).flatMap(URL.init(string:)),
                        disabled: c["disabled"] as? Bool ?? false, text: String(decoding: steps, as: UTF8.self).lowercased())
        out[token, default: []].append(cask)
        for n in names { out[n, default: []].append(cask) }
        for n in pkgNames { fromPkg[n, default: []].append(cask) }
    }
    return out.merging(fromPkg) { app, _ in app } // a real "app" entry wins over an uninstall path
}

/// Picks the catalog entry for an installed app. A name is not proof: Telegram.app is in two casks, and an app you made
/// yourself can have the name of a stranger's app. "safe" = brew installed it, or the cask names this app's bundle ID.
func pickCask(_ app: AppInfo, _ index: [String: [Cask]], inBrew: (String) -> Bool = { inCaskroom($0) }) -> (cask: Cask, safe: Bool)? {
    let token = slug(app.name), id = app.bundleID.lowercased()
    func score(_ c: Cask) -> [Int] {
        [inBrew(c.token) ? 1 : 0, c.text.contains(id) ? 1 : 0, c.token == token ? 1 : 0, c.token.contains("@") ? 0 : 1, -c.token.count]
    }
    // by cask name only with proof: Excel's own cask lists no app file, only the Office suites do
    let found = (index[app.url.lastPathComponent] ?? []) + (index[token] ?? []).filter { $0.text.contains(id) }
    guard let best = found.max(by: { score($0).lexicographicallyPrecedes(score($1)) }) else { return nil }
    return (best, !best.disabled && (inBrew(best.token) || best.text.contains(id)))
}

func appStoreLatest(_ bundleID: String) async -> (String, URL?)? {
    let country = Locale.current.region?.identifier ?? "US"
    var comps = URLComponents(string: "https://itunes.apple.com/lookup")!
    comps.queryItems = [.init(name: "bundleId", value: bundleID), .init(name: "country", value: country)]
    guard let (data, _) = try? await web.data(from: comps.url!),
          let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let r = (json["results"] as? [[String: Any]])?.first,
          let v = r["version"] as? String else { return nil }
    let link = (r["trackViewUrl"] as? String).flatMap(URL.init(string:))
    // Universal (iPhone + Mac) apps: lookup returns the newest version on ANY platform, and the Mac build can lag
    // (Prime Video: 10.158 on iPhone, 10.157 on Mac). Ask the Mac store page instead.
    let devices = r["supportedDevices"] as? [String] ?? []
    if devices.contains(where: { !$0.hasPrefix("Mac") }), let id = r["trackId"] as? Int,
       let mac = await macStoreVersion(id: id, country: country) {
        return (mac, link)
    }
    return (v, link)
}

// shortcut: reads the version history on the App Store web page; if Apple changes that HTML we fall back to the lookup version.
func macStoreVersion(id: Int, country: String) async -> String? {
    guard let url = URL(string: "https://apps.apple.com/\(country.lowercased())/app/id\(id)?platform=mac"),
          let (data, _) = try? await web.data(from: url),
          let html = String(data: data, encoding: .utf8) else { return nil }
    let re = try! NSRegularExpression(pattern: #">(?:Version |Sürüm )?(\d+(?:\.\d+)+)</span>\s*<time"#)
    let found = re.matches(in: html, range: NSRange(html.startIndex..., in: html)).compactMap {
        Range($0.range(at: 1), in: html).map { String(html[$0]) }
    }
    return found.max { isNewer($1, than: $0) }
}

/// Sparkle is the updater most non-App-Store Mac apps use; its feed lists released versions.
// shortcut: ignores Sparkle beta channels, so an app might report a beta as "latest".
func sparkleLatest(_ feed: String) async -> String? {
    guard let url = URL(string: feed), let (data, _) = try? await web.data(from: url),
          let text = String(data: data, encoding: .utf8) else { return nil }
    return sparkleLatest(xml: text)
}

/// Newest release in a Sparkle feed, ignoring beta/nightly items (they carry <sparkle:channel>).
func sparkleLatest(xml text: String) -> String? {
    guard text.contains("<rss") || text.contains("sparkle") else { return nil }
    let re = try! NSRegularExpression(pattern: #"shortVersionString(?:="|>)([^"<]+)"#)
    let looksLikeVersion = try! NSRegularExpression(pattern: #"^\d+(\.\d+)+"#) // skips nightlies like "663205b5 (2024-12-20)"
    let found = text.components(separatedBy: "<item").dropFirst()
        .filter { !$0.contains("<sparkle:channel>") && !$0.contains("sparkle:channel=") }
        .flatMap { item in
            re.matches(in: item, range: NSRange(item.startIndex..., in: item)).compactMap {
                Range($0.range(at: 1), in: item).map { String(item[$0]).trimmingCharacters(in: .whitespaces) }
            }
        }
        .filter { looksLikeVersion.firstMatch(in: $0, range: NSRange($0.startIndex..., in: $0)) != nil }
    return found.max { isNewer($1, than: $0) }
}

// MARK: - Finding an app's own update feed

/// Every "https://..." string inside a binary file.
func httpsURLs(in data: Data) -> Set<String> {
    let needle = Array("https://".utf8)
    let allowed = Set("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~:/?#@!$&'()*+,;=%".utf8)
    var out = Set<String>()
    data.withUnsafeBytes { (buf: UnsafeRawBufferPointer) in
        guard let base = buf.baseAddress else { return }
        let n = buf.count
        var i = 0
        while i + needle.count < n {
            guard let hit = memchr(base + i, Int32(needle[0]), n - i - needle.count) else { break }
            i = base.distance(to: UnsafeRawPointer(hit))
            if memcmp(base + i, needle, needle.count) == 0 {
                var j = i + needle.count
                while j < n, allowed.contains(buf[j]) { j += 1 }
                if (12...300).contains(j - i) { out.insert(String(decoding: buf[i..<j], as: UTF8.self)) }
                i = j
            } else { i += 1 }
        }
    }
    return out
}

/// URLs in the app's binaries that look like update feeds, best guesses first.
func feedCandidates(in appURL: URL) -> [String] {
    let contents = appURL.appendingPathComponent("Contents")
    var files: [URL] = []
    if let exe = NSDictionary(contentsOf: contents.appendingPathComponent("Info.plist"))?["CFBundleExecutable"] as? String {
        files.append(contents.appendingPathComponent("MacOS/" + exe))
    }
    let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey]
    if let e = FileManager.default.enumerator(at: contents.appendingPathComponent("Frameworks"), includingPropertiesForKeys: keys) {
        for case let f as URL in e where files.count < 60 {
            if e.level > 5 { e.skipDescendants(); continue }
            guard let v = try? f.resourceValues(forKeys: Set(keys)), v.isRegularFile == true,
                  let size = v.fileSize, (100_000...400_000_000).contains(size) else { continue }
            files.append(f)
        }
    }
    var urls = Set<String>()
    for f in files {
        if let d = try? Data(contentsOf: f, options: .alwaysMapped) { urls.formUnion(httpsURLs(in: d)) }
    }
    func score(_ u: String) -> Int {
        let l = u.lowercased()
        return (l.contains("appcast") ? 4 : 0) + (l.contains("update") ? 2 : 0) + (l.hasSuffix(".xml") ? 1 : 0) + (l.contains("feed") ? 1 : 0)
    }
    return urls
        .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ".,;:)'")) }
        .filter { score($0) > 0 && !$0.contains("sparkle-project.org") && !$0.contains("apple.com/DTDs") && !$0.contains("%") }
        .sorted { (score($0), $1) > (score($1), $0) }
}

/// Finds a Sparkle feed even when the app keeps it out of Info.plist (WhatsApp, Ghostty) and remembers the answer
/// per app version, so each app's files are only read once.
func discoverFeed(_ app: AppInfo, online: Bool) async -> String? {
    let key = "feed2.\(app.bundleID).\(app.version)"
    if let cached = UserDefaults.standard.string(forKey: key) { return cached.isEmpty ? nil : cached }
    let candidates = await Task.detached(priority: .utility) { feedCandidates(in: app.url) }.value
    var found: String?
    for url in candidates.prefix(6) {
        // must answer like a feed AND be about this app: same major version family, not some bundled library's feed
        if let v = await sparkleLatest(url), let new = versionParts(v).first, let old = versionParts(app.version).first,
           (old...old + 2).contains(new) { found = url; break }
    }
    if found != nil || online { UserDefaults.standard.set(found ?? "", forKey: key) } // offline proves nothing
    return found
}

/// Electron apps built with electron-builder ship app-update.yml, which says where their releases live.
func electronFeedURL(yml: String) -> URL? {
    func val(_ k: String) -> String? {
        yml.split(whereSeparator: \.isNewline).first { $0.hasPrefix(k + ":") }
            .map { $0.dropFirst(k.count + 1).trimmingCharacters(in: CharacterSet(charactersIn: " '\"")) }
    }
    let file = (val("channel") ?? "latest") + "-mac.yml"
    switch val("provider") {
    case "generic": return val("url").flatMap { URL(string: $0.hasSuffix("/") ? $0 + file : $0 + "/" + file) }
    case "github":
        guard let o = val("owner"), let r = val("repo") else { return nil }
        return URL(string: "https://github.com/\(o)/\(r)/releases/latest/download/\(file)")
    default: return nil
    }
}

func electronLatest(_ app: AppInfo) async -> String? {
    guard let yml = try? String(contentsOf: app.url.appendingPathComponent("Contents/Resources/app-update.yml"), encoding: .utf8),
          let url = electronFeedURL(yml: yml),
          let (data, resp) = try? await web.data(from: url), (resp as? HTTPURLResponse)?.statusCode == 200,
          let text = String(data: data, encoding: .utf8),
          let line = text.split(whereSeparator: \.isNewline).first(where: { $0.hasPrefix("version:") }) else { return nil }
    return line.dropFirst("version:".count).trimmingCharacters(in: CharacterSet(charactersIn: " '\""))
}

func check(_ app: AppInfo, casks: [String: [Cask]]) async -> AppInfo {
    var a = app
    guard !versionParts(a.version).isEmpty else { return a } // no version of its own (Steam): "up to date" would be a guess
    if a.isMAS {
        if let (v, link) = await appStoreLatest(a.bundleID) {
            (a.latest, a.source, a.link) = (v, .appStore, link)
            a.sources["App Store"] = v
        }
        return a
    }
    if let (c, safe) = pickCask(a, casks) {
        (a.latest, a.source, a.link, a.cask) = (c.version, .web, c.homepage, safe ? c : nil)
        a.sources["Homebrew"] = a.latestText
    }
    // Homebrew's catalog can lag an app's own updater by days (WhatsApp: brew 26.46.21, app 26.47.12),
    // so also ask the app itself and keep whichever is newer.
    var own: String?
    if let feed = a.feedURL, let v = await sparkleLatest(feed) { own = v; a.sources["Sparkle (Info.plist)"] = v }
    else if let feed = await discoverFeed(a, online: !casks.isEmpty), let v = await sparkleLatest(feed) { own = v; a.sources["Sparkle (found in app)"] = v }
    if own == nil, let v = await electronLatest(a) { own = v; a.sources["Electron app-update.yml"] = v }
    if let v = own, a.latest.map({ isNewer(v, than: $0) }) ?? true {
        a.latest = v
        a.source = .sparkle
        a.cask = nil // brew would install its older version; the app's own updater gets the new one
    }
    a.applied = UserDefaults.standard.string(forKey: "applied." + a.bundleID) == a.stamp
    return a
}

// MARK: - Updating Check Updates itself

struct SiteRelease {
    let version: String
    let mac: String
}

func isSHA256(_ s: String) -> Bool { s.count == 64 && s.allSatisfy(\.isHexDigit) }

/// {"version":"1.3","mac":"<sha256>","windows":"<sha256>"}. A missing hash is ignored, so a bad deploy cannot push a random download.
func parseSiteRelease(_ data: Data) -> SiteRelease? {
    guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
          let v = json["version"] as? String, !versionParts(v).isEmpty,
          let mac = (json["mac"] as? String)?.lowercased(), isSHA256(mac) else { return nil }
    return SiteRelease(version: v, mac: mac)
}

func sha256Hex(_ url: URL) -> String? {
    guard let data = try? Data(contentsOf: url) else { return nil }
    return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

func bundleLooksValid(_ url: URL) -> Bool {
    guard let info = NSDictionary(contentsOf: url.appendingPathComponent("Contents/Info.plist")) as? [String: Any],
          info["CFBundleIdentifier"] as? String == ownBundleID,
          let exe = info["CFBundleExecutable"] as? String else { return false }
    return FileManager.default.isExecutableFile(atPath: url.appendingPathComponent("Contents/MacOS/" + exe).path)
}

enum SelfUpdateError: Error {
    case network, moveToApps, notWritable, blocked, badDownload, other(String)
    var message: String {
        switch self {
        case .network: L("network")
        case .moveToApps, .notWritable: L("selfMove")
        case .blocked: L("needsPermission")
        case .badDownload, .other: L("selfFailed")
        }
    }
}

func siteRelease() async -> SiteRelease? {
    guard let (data, resp) = try? await web.data(from: siteURL.appendingPathComponent("version.json")),
          (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
    return parseSiteRelease(data)
}

func downloadFile(_ url: URL, to dest: URL, progress: @escaping @MainActor (Double?) -> Void) async throws {
    await progress(nil)
    let (file, resp) = try await web.download(from: url)
    guard (resp as? HTTPURLResponse)?.statusCode == 200 else { throw SelfUpdateError.network }
    try? FileManager.default.removeItem(at: dest)
    try FileManager.default.moveItem(at: file, to: dest)
    await progress(100)
}

func runDitto(_ args: [String]) async -> Bool {
    await withCheckedContinuation { cont in
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        p.arguments = args
        p.terminationHandler = { cont.resume(returning: $0.terminationStatus == 0) }
        do { try p.run() } catch { cont.resume(returning: false) }
    }
}

/// After a self-update the previous bundle sits next to the new one until this launch proves the new copy works.
func repairSelf() {
    let dest = Bundle.main.bundleURL
    let parent = dest.deletingLastPathComponent()
    let bak = parent.appendingPathComponent(dest.lastPathComponent + ".cu-old")
    if bundleLooksValid(dest) { return }
    guard FileManager.default.fileExists(atPath: bak.path) else { return }
    try? FileManager.default.removeItem(at: dest)
    try? FileManager.default.moveItem(at: bak, to: dest)
}

/// Drop the previous bundle only after this copy has started far enough to show its window.
func commitSelfUpdate() {
    let dest = Bundle.main.bundleURL
    guard bundleLooksValid(dest) else { return }
    let parent = dest.deletingLastPathComponent()
    try? FileManager.default.removeItem(at: parent.appendingPathComponent(dest.lastPathComponent + ".cu-old"))
    try? FileManager.default.removeItem(at: parent.appendingPathComponent(dest.lastPathComponent + ".cu-new"))
}

/// Downloads the zip, stages the new app beside the current one, then quits so a helper can swap and reopen.
/// Staging first means /Applications never sits without a Check Updates.app if the copy is interrupted.
func installSelfUpdate(release: SiteRelease, progress: @escaping @MainActor (Double?) -> Void) async throws {
    let dest = Bundle.main.bundleURL
    if dest.path.contains("/AppTranslocation/") { throw SelfUpdateError.moveToApps }
    let parent = dest.deletingLastPathComponent()
    guard FileManager.default.isWritableFile(atPath: parent.path) else { throw SelfUpdateError.notWritable }
    guard changeAllowed(dest) else { throw SelfUpdateError.blocked } // macOS can protect our own bundle too

    let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("check-updates-self-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
    var handedOff = false
    defer { if !handedOff { try? FileManager.default.removeItem(at: tmp) } }
    let zip = tmp.appendingPathComponent("CheckUpdates.zip")
    do {
        try await downloadFile(siteURL.appendingPathComponent("CheckUpdates.zip"), to: zip, progress: progress)
    } catch { throw SelfUpdateError.network }
    guard sha256Hex(zip) == release.mac else { throw SelfUpdateError.badDownload }

    let out = tmp.appendingPathComponent("out")
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    guard await runDitto(["-x", "-k", zip.path, out.path]) else { throw SelfUpdateError.badDownload }
    let newApp = out.appendingPathComponent("Check Updates.app")
    guard bundleLooksValid(newApp),
          let info = NSDictionary(contentsOf: newApp.appendingPathComponent("Contents/Info.plist")) as? [String: Any],
          let got = info["CFBundleShortVersionString"] as? String,
          isNewer(got, than: ownVersion()), !isNewer(release.version, than: got) else { throw SelfUpdateError.badDownload }

    await progress(nil) // installing
    let staging = parent.appendingPathComponent(dest.lastPathComponent + ".cu-new")
    try? FileManager.default.removeItem(at: staging)
    guard await runDitto([newApp.path, staging.path]), bundleLooksValid(staging) else {
        try? FileManager.default.removeItem(at: staging)
        throw SelfUpdateError.badDownload
    }

    let bak = parent.appendingPathComponent(dest.lastPathComponent + ".cu-old")
    let script = tmp.appendingPathComponent("apply.sh")
    let body = """
    #!/bin/sh
    pid=$1; dest=$2; staging=$3; bak=$4; tmp=$5
    n=0
    while kill -0 "$pid" 2>/dev/null; do
      n=$((n+1)); [ "$n" -gt 150 ] && exit 1
      sleep 0.2
    done
    rm -rf "$bak"
    if ! mv "$dest" "$bak"; then rm -rf "$staging" "$tmp"; /usr/bin/open "$dest"; exit 1; fi
    if mv "$staging" "$dest"; then
      /usr/bin/xattr -dr com.apple.quarantine "$dest" 2>/dev/null || true
      /usr/bin/open "$dest"
    else
      rm -rf "$dest"
      mv "$bak" "$dest"
      /usr/bin/open "$dest" 2>/dev/null || true
      rm -rf "$tmp"
      exit 1
    fi
    rm -rf "$tmp"
    """
    try body.write(to: script, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)

    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/bin/sh")
    p.arguments = [script.path, String(ProcessInfo.processInfo.processIdentifier), dest.path, staging.path, bak.path, tmp.path]
    p.standardInput = FileHandle.nullDevice
    p.standardOutput = FileHandle.nullDevice
    p.standardError = FileHandle.nullDevice
    try p.run()
    handedOff = true
    await MainActor.run { NSApp.terminate(nil) }
}

// MARK: - Settings

enum Pref {
    static var d: UserDefaults { .standard }
    // bool(forKey:) also understands "YES"/"NO" strings (e.g. from command-line arguments); default is on
    static func flag(_ k: String) -> Bool { d.object(forKey: k) == nil ? true : d.bool(forKey: k) }
    static var checkMAS: Bool { flag("checkMAS") }
    static var checkWeb: Bool { flag("checkWeb") }
    static var showUnknown: Bool { flag("showUnknown") }
    static var ignored: Set<String> { Set((d.string(forKey: "ignored") ?? "").split(separator: "\n").map(String.init)) }
}

// MARK: - Updating

func brewPath() -> String? {
    ["/opt/homebrew/bin/brew", "/usr/local/bin/brew"].first { FileManager.default.isExecutableFile(atPath: $0) }
}

/// Homebrew's own record: <prefix>/Caskroom/<cask>/<version> exists when brew installed that cask (and version).
func inCaskroom(_ token: String, version: String = "") -> Bool {
    guard let brew = brewPath() else { return false }
    let prefix = (brew as NSString).deletingLastPathComponent + "/.."
    return FileManager.default.fileExists(atPath: "\(prefix)/Caskroom/\(token)/\(version)")
}

func runBrew(_ args: [String], askpass: String? = nil) async -> (ok: Bool, log: String) {
    guard let brew = brewPath() else { return (false, "Homebrew not found") }
    // a file, not a pipe: brew leaves helpers running that can hold a pipe open, and the last (error) lines could get lost
    let logURL = FileManager.default.temporaryDirectory.appendingPathComponent("check-updates-brew-\(UUID().uuidString).log")
    FileManager.default.createFile(atPath: logURL.path, contents: nil)
    defer { try? FileManager.default.removeItem(at: logURL) }
    let ok = await withCheckedContinuation { (cont: CheckedContinuation<Bool, Never>) in
        let p = Process()
        p.executableURL = URL(fileURLWithPath: brew)
        p.arguments = args
        var env = ProcessInfo.processInfo.environment
        // updateList refreshes the index once, before the first app
        env["HOMEBREW_NO_AUTO_UPDATE"] = "1"; env["HOMEBREW_NO_ENV_HINTS"] = "1"; env["NONINTERACTIVE"] = "1"
        if let askpass { env["SUDO_ASKPASS"] = askpass } // brew then runs `sudo -A`, which asks via this helper
        p.environment = env
        let out = FileHandle(forWritingAtPath: logURL.path)
        p.standardOutput = out; p.standardError = out; p.standardInput = FileHandle.nullDevice
        p.terminationHandler = { cont.resume(returning: $0.terminationStatus == 0) }
        do { try p.run() } catch { cont.resume(returning: false) }
    }
    return (ok, String(decoding: (try? Data(contentsOf: logURL)) ?? Data(), as: UTF8.self))
}

func downloadSize(_ url: URL?) async -> Double? {
    guard let url else { return nil }
    var req = URLRequest(url: url); req.httpMethod = "HEAD"
    guard let (_, resp) = try? await web.data(for: req), resp.expectedContentLength > 0 else { return nil }
    return Double(resp.expectedContentLength)
}

func fileSize(_ path: String) -> Double? {
    (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)?.doubleValue
}

/// Download % = size of brew's "<cache>.incomplete" file / server-reported size.
func percent(cache: String, total: Double?) -> Double? {
    guard let total else { return nil }
    if let part = fileSize(cache + ".incomplete") { return min(99, part / total * 100) }
    return fileSize(cache) != nil ? 100 : nil
}

/// Identity of the app's Info.plist on disk. It changes when an installer puts new files there, even for the same version.
func fileID(_ app: URL) -> UInt64? {
    (try? FileManager.default.attributesOfItem(atPath: app.path + "/Contents/Info.plist")[.systemFileNumber] as? NSNumber)?.uint64Value
}

/// macOS blocks changes to other apps until the user allows them in Privacy & Security → App Management.
/// Writing a test file (Homebrew does the same) shows that prompt and gives the answer before any app is closed.
func changeAllowed(_ app: URL) -> Bool {
    let path = app.path + "/.check-updates-write-test"
    let fd = open(path, O_CREAT | O_WRONLY, 0o600)
    if fd >= 0 { close(fd); unlink(path); return true }
    return errno != EPERM // EACCES only means "owned by root": sudo handles that
}

/// Politely quits an app (it can still ask to save). Never force-kills, to avoid losing unsaved work.
func quitApp(_ bundleID: String) async -> (wasRunning: Bool, ok: Bool) {
    let running = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID)
    if running.isEmpty { return (false, true) }
    running.forEach { $0.terminate() }
    for _ in 0..<60 {
        if running.allSatisfy(\.isTerminated) { return (true, true) }
        try? await Task.sleep(for: .milliseconds(250))
    }
    return (true, false)
}

/// A tiny helper sudo runs to ask for the password with a standard macOS dialog. The password goes
/// straight from the dialog to sudo; this app never sees or stores it.
func makeAskpass(appName: String) -> String? {
    let safe = appName.filter { $0 != "\"" && $0 != "\\" && $0 != "'" }
    let prompt = L("askpass", safe).filter { $0 != "\"" && $0 != "\\" && $0 != "'" }
    let script = """
    #!/bin/sh
    exec /usr/bin/osascript -e 'text returned of (display dialog "\(prompt)" default answer "" with hidden answer with title "Check Updates" with icon caution)'
    """
    let path = NSTemporaryDirectory() + "check-updates-askpass.sh"
    guard FileManager.default.createFile(atPath: path, contents: Data(script.utf8), attributes: [.posixPermissions: 0o700]) else { return nil }
    return path
}

enum Failure: Equatable {
    case needsAdmin, needsPermission, couldNotQuit, network, cancelled, notApplied, other(String)
    var message: String {
        switch self {
        case .needsAdmin: L("needsAdmin")
        case .needsPermission: L("needsPermission")
        case .couldNotQuit: L("couldNotQuit")
        case .network: L("network")
        case .cancelled: L("cancelled")
        case .notApplied: L("notApplied")
        case .other(let s): s.isEmpty ? L("failed") : L("failed") + ": " + s
        }
    }
}

/// Turns brew's log into a reason the user can act on.
func classify(_ log: String) -> Failure {
    let l = log.lowercased()
    if l.contains("app management") { return .needsPermission }
    if l.contains("(-128)") || l.contains("no password was provided") { return .cancelled } // -128 = Cancel in the password dialog
    if ["a terminal is required", "password is required", "incorrect password", "not in the sudoers", "permission denied"].contains(where: l.contains) { return .needsAdmin }
    if ["could not resolve host", "curl: (6)", "curl: (7)", "curl: (28)", "network is unreachable"].contains(where: l.contains) { return .network }
    let err = log.split(whereSeparator: \.isNewline).last { $0.contains("Error:") }
    return .other(err.map { String($0).replacingOccurrences(of: "Error: ", with: "") } ?? "")
}

enum UpdateState { case working(Double?), installing, updated, inAppStore, inApp, failed(Failure) }

// MARK: - UI

@MainActor final class Checker: ObservableObject {
    @Published var installed: [AppInfo] = [] // everything found, for Settings
    @Published var apps: [AppInfo] = []      // what the main list shows
    @Published var busy = false
    @Published var offline = false // no answer from any source, so "All up to date" would be a guess
    @Published var state: [String: UpdateState] = [:] // by bundle ID, so it survives a re-check
    @Published var updating: (done: Int, total: Int)?
    @Published var selfLatest: String? // newer Check Updates on the website, if any
    @Published var selfBusy = false
    @Published var selfPct: Double?
    @Published var selfError: String?
    var selfRelease: SiteRelease?

    func checkSelf() async {
        guard !selfBusy else { return }
        if let remote = await siteRelease(), isNewer(remote.version, than: ownVersion()) {
            selfRelease = remote
            selfLatest = remote.version
        } else {
            selfRelease = nil
            selfLatest = nil
            selfError = nil
        }
    }

    func installSelf() async {
        guard let release = selfRelease, !selfBusy else { return }
        selfBusy = true; selfError = nil; selfPct = nil
        do {
            try await installSelfUpdate(release: release) { pct in self.selfPct = pct }
        } catch {
            selfError = (error as? SelfUpdateError)?.message ?? L("selfFailed")
            selfBusy = false
        }
    }

    func run() async {
        busy = true
        let scanned = scanApps()
        installed = scanned
        let ignored = Pref.ignored
        let wanted = scanned.filter { !ignored.contains($0.bundleID) && ($0.isMAS ? Pref.checkMAS : Pref.checkWeb) }
        apps = wanted
        let casks = Pref.checkWeb ? await loadCasks(for: wanted) : [:]
        let showUnknown = Pref.showUnknown
        apps = await withTaskGroup(of: AppInfo.self) { group in
            for app in wanted { group.addTask { await check(app, casks: casks ?? [:]) } }
            var done: [AppInfo] = []
            for await a in group { done.append(a) }
            return done
        }
        offline = casks == nil || (!apps.isEmpty && apps.allSatisfy { $0.latest == nil })
        apps = apps.filter { showUnknown || $0.latest != nil }
        .sorted { (rank($0), $0.name.lowercased()) < (rank($1), $1.name.lowercased()) }
        busy = false
    }

    /// Updates first, then up-to-date apps, then apps whose latest version couldn't be found.
    func rank(_ a: AppInfo) -> Int { a.hasUpdate ? 0 : a.latest != nil ? 1 : 2 }

    func updateAll() async { await updateList(apps.filter(\.hasUpdate)) }

    /// Same list Settings → Apps edits, so the user can bring it back there.
    func hide(_ app: AppInfo) {
        let d = UserDefaults.standard
        var set = Pref.ignored
        set.insert(app.bundleID)
        d.set(set.sorted().joined(separator: "\n"), forKey: "ignored")
        apps.removeAll { $0.bundleID == app.bundleID }
        state[app.bundleID] = nil
    }

    func unhide(_ app: AppInfo) async {
        UserDefaults.standard.set(Pref.ignored.subtracting([app.bundleID]).sorted().joined(separator: "\n"), forKey: "ignored")
        await run()
    }

    func updateList(_ list: [AppInfo]) async {
        guard updating == nil else { return }
        list.forEach { state[$0.bundleID] = nil }
        updating = (0, list.count)
        var openedStore = false, indexIsFresh = false
        for (i, app) in list.enumerated() {
            if app.source == .appStore {
                // App Store apps can only be updated by the App Store itself
                if !openedStore { NSWorkspace.shared.open(URL(string: "macappstore://showUpdatesPage")!); openedStore = true }
                state[app.bundleID] = .inAppStore
            } else if let cask = app.cask, brewPath() != nil {
                state[app.bundleID] = .working(nil)
                if !changeAllowed(app.url) {
                    state[app.bundleID] = .failed(.needsPermission)
                } else {
                    // brew installs from its own saved copy of the index. With an old copy it finds nothing newer, installs
                    // nothing, and still reports success. If this fails (offline), the download reports the reason.
                    if !indexIsFresh { _ = await runBrew(["update"]); indexIsFresh = true }
                    await brewUpdate(app, cask)
                }
            } else {
                NSWorkspace.shared.open(app.url) // the app's own updater takes over
                if let link = app.link { NSWorkspace.shared.open(link) }
                state[app.bundleID] = .inApp
            }
            updating = (i + 1, list.count)
        }
        updating = nil
        await run()
    }

    private func brewUpdate(_ app: AppInfo, _ cask: Cask) async {
        let id = app.bundleID
        // Download first: the app stays open until the new version is ready, and a failed download closes nothing.
        let cache = (await runBrew(["--cache", "--cask", cask.token])).log.trimmingCharacters(in: .whitespacesAndNewlines)
        let total = await downloadSize(cask.url)
        let poller = Task { @MainActor in
            while !Task.isCancelled {
                if let pct = percent(cache: cache, total: total) { state[id] = .working(pct) }
                try? await Task.sleep(for: .milliseconds(300))
            }
        }
        let (fetched, log) = await runBrew(["fetch", "--cask", cask.token])
        poller.cancel()
        guard fetched else { state[id] = .failed(classify(log)); return }

        state[id] = .installing
        let q = await quitApp(id)
        guard q.ok else { state[id] = .failed(.couldNotQuit); return }
        state[id] = await install(app, cask)
        if q.wasRunning {
            // not open(url): that waits (and freezes the window) while macOS asks about a newly downloaded app
            let quietly = NSWorkspace.OpenConfiguration()
            quietly.activates = false
            NSWorkspace.shared.openApplication(at: app.url, configuration: quietly, completionHandler: nil)
        }
    }

    private func install(_ app: AppInfo, _ cask: Cask) async -> UpdateState {
        // the dialog appears only if brew needs sudo (apps owned by root, pkg installers: Zoom, Teams)
        let askpass = makeAskpass(appName: app.name)
        defer { if let askpass { try? FileManager.default.removeItem(atPath: askpass) } }
        let before = fileID(app.url)
        let folder = app.url.deletingLastPathComponent().path
        let place = folder == "/Applications" ? [] : ["--appdir=" + folder] // else brew adds a second copy in /Applications
        // --force replaces the existing app even if it was installed by hand; settings in ~/Library are kept.
        // "install" upgrades an app that brew knows and keeps its macOS approval, but does nothing (and reports success)
        // when brew's own record is wrong. "reinstall" always replaces the files.
        for command in ["install", "reinstall"] {
            let (ok, log) = await runBrew([command, "--cask", "--force"] + place + [cask.token], askpass: askpass)
            guard ok else { return .failed(classify(log)) }
            if landed(app, cask, before: before) { return .updated }
        }
        return .failed(.notApplied)
    }

    /// True only when the new version is really on disk: an installer's "success" is not proof.
    private func landed(_ app: AppInfo, _ cask: Cask, before: UInt64?) -> Bool {
        guard var now = readApp(app.url) else { return false }
        (now.latest, now.source) = (app.latest, app.source)
        if now.hasUpdate {
            // Some apps number themselves differently from the catalog (Android Studio "2026.2", catalog "2026.2.3.7").
            // New files plus brew's record of exactly this version prove the install; remember it, or it is offered forever.
            guard fileID(app.url) != before, inCaskroom(cask.token, version: cask.version) else { return false }
            now.applied = true
            UserDefaults.standard.set(now.stamp, forKey: "applied." + app.bundleID)
        }
        if let i = apps.firstIndex(where: { $0.id == app.id }) {
            (apps[i].version, apps[i].build, apps[i].applied) = (now.version, now.build, now.applied)
        }
        return true
    }
}

struct ContentView: View {
    @StateObject var checker = Checker()
    @State var confirmAll = false
    @State var showSettings = false
    @AppStorage("lang") var lang = "system"

    var body: some View {
        let pending = checker.apps.filter(\.hasUpdate)
        let locked = checker.busy || checker.updating != nil || checker.selfBusy
        VStack(alignment: .leading, spacing: 0) {
            if let remote = checker.selfLatest {
                HStack {
                    if checker.selfBusy {
                        ProgressView().controlSize(.small)
                        Text(checker.selfPct.map(pctText) ?? L("selfUpdating")).monospacedDigit()
                    } else {
                        Text(checker.selfError ?? L("selfUpdate", remote))
                            .foregroundStyle(checker.selfError == nil ? Color.primary : Color.orange)
                        Spacer()
                        Button(checker.selfError == nil ? L("update") : L("selfRetry")) {
                            Task { await checker.installSelf() }
                        }.buttonStyle(.borderedProminent).disabled(locked)
                    }
                }.padding([.horizontal, .top])
            }
            HStack {
                if let u = checker.updating {
                    ProgressView().controlSize(.small)
                    Text(L("updating", u.done, u.total)).font(.title2.bold())
                } else {
                    Text(checker.busy ? L("checking")
                         : checker.offline ? L("checkFailed")
                         : pending.isEmpty ? L("allUpToDate")
                         : pending.count == 1 ? L("update1") : L("updates", pending.count)).font(.title2.bold())
                    if checker.busy { ProgressView().controlSize(.small) }
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    // small repo link above the buttons, not a button of its own
                    Link("github.com/armanalis/check-updates", destination: repoURL)
                        .font(.caption).foregroundStyle(.secondary)
                    HStack {
                        Button(L("check")) { checker.state = [:]; Task { await checker.checkSelf(); await checker.run() } }
                            .keyboardShortcut("r").disabled(locked)
                        Button(L("updateAll")) { confirmAll = true }
                            .buttonStyle(.borderedProminent).disabled(locked || pending.isEmpty)
                        Button { showSettings = true } label: { Image(systemName: "gearshape") }
                            .keyboardShortcut(",").help(L("settings")).disabled(locked)
                    }
                }
            }.padding()
            if brewPath() == nil, pending.contains(where: { $0.cask != nil }) {
                HStack {
                    Text(L("needsBrew")).foregroundStyle(.secondary)
                    Link(L("getBrew"), destination: URL(string: "https://brew.sh")!)
                }.font(.callout).padding([.horizontal, .bottom])
            }
            // without this line, "All up to date" is wrong when a hidden app has an update
            let hidden = checker.installed.filter { Pref.ignored.contains($0.bundleID) }
            if !hidden.isEmpty {
                HStack {
                    Text(L("hiddenList", hidden.map(\.name).joined(separator: ", "))).foregroundStyle(.secondary).lineLimit(2)
                    Menu(L("showAgain")) {
                        ForEach(hidden) { app in Button(app.name) { Task { await checker.unhide(app) } } }
                    }.fixedSize().disabled(locked)
                }.font(.callout).padding([.horizontal, .bottom])
            }
            List(checker.apps) { app in
                HStack(spacing: 10) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path)).resizable().frame(width: 32, height: 32)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(app.name).font(.headline)
                        Text("\(app.version)  →  \(app.latestText)  ·  \(app.source.label)")
                            .font(.caption).foregroundStyle(.secondary)
                        if case .failed(let f) = checker.state[app.bundleID], app.hasUpdate {
                            Label(f.message, systemImage: "exclamationmark.triangle.fill")
                                .font(.caption).foregroundStyle(.orange).lineLimit(2)
                        }
                    }
                    Spacer()
                    status(app, locked: locked)
                }
                .padding(.vertical, 2)
                .alignmentGuide(.listRowSeparatorLeading) { _ in 42 } // else the line starts at the last label ("Updated")
                .contextMenu {
                    Button(L("hide")) { checker.hide(app) }.disabled(locked)
                }
            }
        }
        .id(lang) // redraw every string when the language changes
        .frame(minWidth: 600, minHeight: 560)
        .task {
            commitSelfUpdate()
            await checker.checkSelf()
            await checker.run()
            await snapshotIfAsked()
        }
        .sheet(isPresented: $showSettings, onDismiss: { Task { await checker.run() } }) {
            SettingsView(checker: checker)
        }
        .confirmationDialog(L("confirmTitle", pending.count), isPresented: $confirmAll) {
            Button(L("updateAll")) { Task { await checker.updateAll() } }
        } message: {
            Text(L("confirmMsg"))
        }
    }

    /// For README screenshots: `--snapshot-dir=/path` saves main.png and settings.png there and quits.
    /// The app draws its own windows, so no screen-recording permission is needed.
    /// (One dash-prefixed argument on purpose: macOS treats a bare path argument as a document to open
    /// and then skips creating the main window.)
    func snapshotIfAsked() async {
        guard let arg = CommandLine.arguments.first(where: { $0.hasPrefix("--snapshot-dir=") }) else { return }
        let dir = String(arg.dropFirst("--snapshot-dir=".count))
        try? await Task.sleep(for: .seconds(1))
        guard let win = NSApp.windows.first(where: { $0.isVisible }) else { exit(1) }
        NSApp.activate(ignoringOtherApps: true) // inactive windows draw gray buttons
        win.makeKeyAndOrderFront(nil)
        try? await Task.sleep(for: .seconds(0.5))
        savePNG(win, to: dir + "/main.png")
        showSettings = true
        try? await Task.sleep(for: .seconds(1.5))
        if let sheet = win.attachedSheet { savePNG(sheet, to: dir + "/settings.png") }
        exit(0)
    }

    @ViewBuilder func status(_ app: AppInfo, locked: Bool) -> some View {
        switch checker.state[app.bundleID] {
        case .working(let pct):
            HStack(spacing: 6) {
                ProgressView().controlSize(.small)
                Text(pct.map(pctText) ?? L("preparing")).monospacedDigit().frame(minWidth: 44, alignment: .trailing)
            }
        case .installing:
            HStack(spacing: 6) { ProgressView().controlSize(.small); Text(L("installing")) }
        case .updated where !app.hasUpdate:
            Label(L("updated"), systemImage: "checkmark").foregroundStyle(.secondary)
        case .inAppStore where app.hasUpdate:
            Label(L("inAppStore"), systemImage: "arrow.up.forward.app").foregroundStyle(.secondary)
        case .inApp where app.hasUpdate:
            Label(L("inApp"), systemImage: "arrow.up.forward.app").foregroundStyle(.secondary)
        case .failed(let f) where app.hasUpdate:
            HStack(spacing: 6) {
                Button(L("hideShort")) { checker.hide(app) }
                    .help(L("hideHelp")).disabled(locked)
                if f == .needsPermission {
                    Button(L("allow")) {
                        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AppBundles")!)
                    }
                } else if let link = app.link {
                    Button(L("openSite")) { NSWorkspace.shared.open(link) }
                }
                Button(L("retry")) { Task { await checker.updateList([app]) } }
                    .buttonStyle(.borderedProminent).disabled(locked)
            }
        default:
            if app.hasUpdate {
                Button(L("update")) { Task { await checker.updateList([app]) } }
                    .buttonStyle(.borderedProminent).disabled(locked)
            } else if app.latest != nil {
                Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
            }
        }
    }
}

struct SettingsView: View {
    @ObservedObject var checker: Checker
    @AppStorage("checkMAS") var checkMAS = true
    @AppStorage("checkWeb") var checkWeb = true
    @AppStorage("showUnknown") var showUnknown = true
    @AppStorage("ignored") var ignoredRaw = ""
    @AppStorage("lang") var lang = "system"
    @Environment(\.dismiss) var dismiss

    func isOn(_ id: String) -> Binding<Bool> {
        Binding(
            get: { !ignoredRaw.split(separator: "\n").contains(Substring(id)) },
            set: { on in
                var set = Set(ignoredRaw.split(separator: "\n").map(String.init))
                if on { set.remove(id) } else { set.insert(id) }
                ignoredRaw = set.sorted().joined(separator: "\n")
            })
    }

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section(L("whatToCheck")) {
                    Toggle(L("masApps"), isOn: $checkMAS)
                    Toggle(L("webApps"), isOn: $checkWeb)
                    Toggle(L("showUnknown"), isOn: $showUnknown)
                }
                Section(L("language")) {
                    Picker(L("language"), selection: $lang) {
                        Text(L("system")).tag("system")
                        Text("English").tag("en")
                        Text("Türkçe").tag("tr")
                    }.labelsHidden().pickerStyle(.segmented)
                }
                Section {
                    ForEach(checker.installed) { app in
                        Toggle(isOn: isOn(app.bundleID)) {
                            HStack(spacing: 8) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: app.url.path)).resizable().frame(width: 20, height: 20)
                                Text(app.name)
                                Text(app.isMAS ? "App Store" : "Web").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .disabled(app.isMAS ? !checkMAS : !checkWeb)
                    }
                } header: { Text(L("apps")) } footer: { Text(L("appsHint")) }
                Section(L("about")) {
                    LabeledContent("Check Updates", value: Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "")
                    Link("github.com/armanalis/check-updates", destination: repoURL)
                }
            }
            .formStyle(.grouped)
            HStack { Spacer(); Button(L("done")) { dismiss() }.keyboardShortcut(.defaultAction) }.padding()
        }
        .id(lang)
        .frame(width: 480, height: 620)
    }
}

@main struct CheckUpdatesApp: App {
    init() {
        repairSelf()
        if CommandLine.arguments.contains("--selftest") { selfTest(); exit(0) }
        if CommandLine.arguments.contains("--audit") { // which sources answered for each app, and where they disagree
            Task { @MainActor in
                let c = Checker(); await c.run()
                for a in c.apps.sorted(by: { $0.name < $1.name }) {
                    let vals = Set(a.sources.values.map { versionParts($0) })
                    let flag = a.sources.isEmpty ? "NONE    " : vals.count > 1 ? "DIFFER  " : a.sources.count == 1 ? "1 source" : "agree   "
                    let detail = a.sources.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: "  ")
                    print(flag, a.hasUpdate ? "⬆️" : "  ", a.name, a.version, "→", a.latestText, " |", detail)
                }
                exit(0)
            }
            RunLoop.main.run()
        }
        if CommandLine.arguments.contains("--list") { // terminal output, for debugging
            Task { @MainActor in
                let c = Checker(); await c.run()
                for a in c.apps { print(a.hasUpdate ? "⬆️" : "  ", a.name, a.version, "->", a.latestText, "(\(a.source.label))") }
                exit(0)
            }
            RunLoop.main.run()
        }
        if let i = CommandLine.arguments.firstIndex(of: "--update"), i + 1 < CommandLine.arguments.count { // debug: update one app
            let name = CommandLine.arguments[i + 1]
            Task { @MainActor in
                let c = Checker(); await c.run()
                guard let app = c.apps.first(where: { $0.name == name || $0.url.path == name }) else { print("not found"); exit(1) }
                let watcher = Task { while !Task.isCancelled { print(c.state[app.bundleID] as Any); try? await Task.sleep(for: .seconds(2)) } }
                await c.updateList([app]); watcher.cancel()
                let now = c.apps.first { $0.url == app.url }
                print("result:", c.state[app.bundleID] as Any, "version now:", now?.version ?? "?", "hasUpdate:", now?.hasUpdate ?? false)
                exit(0)
            }
            RunLoop.main.run()
        }
    }
    var body: some Scene {
        WindowGroup("Check Updates") { ContentView() }
    }
}

func selfTest() {
    precondition(isNewer("26.46.21", than: "26.46.17"))
    precondition(!isNewer("0.40.17", than: "0.40.17"))
    precondition(isNewer("1.10", than: "1.9"))
    precondition(!isNewer("1.3.10.2586,abc", than: "1.3.10.2586.g1a2b"))
    precondition(!isNewer("16.103.25111410", than: "16.103.25111410"))
    var a = AppInfo(name: "W", url: URL(fileURLWithPath: "/x"), bundleID: "x", version: "16.103", build: "25111410", isMAS: false, feedURL: nil)
    a.latest = "16.103.25111410"; precondition(!a.hasUpdate)
    a.latest = "16.104.1"; precondition(a.hasUpdate)
    var o = AppInfo(name: "Opera", url: URL(fileURLWithPath: "/x"), bundleID: "o", version: "140.0", build: "140.0.6074.36", isMAS: false, feedURL: nil)
    o.latest = "140.0.6074.36"; precondition(!o.hasUpdate)
    o.latest = "141.0.1"; precondition(o.hasUpdate)
    var pv = AppInfo(name: "Prime Video", url: URL(fileURLWithPath: "/x"), bundleID: "p", version: "10.157", build: "10.15700.144", isMAS: true, feedURL: nil)
    pv.latest = "10.158"; precondition(pv.hasUpdate)
    pv.latest = "10.157"; precondition(!pv.hasUpdate)
    var xl = AppInfo(name: "Excel", url: URL(fileURLWithPath: "/x"), bundleID: "e", version: "16.115", build: "16.115.26110837", isMAS: true, feedURL: nil)
    xl.source = .appStore
    xl.latest = "16.115.2"; precondition(xl.hasUpdate)
    xl.latest = "16.115"; precondition(!xl.hasUpdate)
    var zm = AppInfo(name: "zoom", url: URL(fileURLWithPath: "/x"), bundleID: "z", version: "7.2.5 (90525)", build: "7.2.5.90525", isMAS: false, feedURL: nil)
    zm.latest = "7.2.5.90525"; precondition(!zm.hasUpdate)
    zm.latest = "7.3.0.1"; precondition(zm.hasUpdate)
    var sh = AppInfo(name: "Shottr", url: URL(fileURLWithPath: "/x"), bundleID: "s", version: "1.9.3", build: "137", isMAS: false, feedURL: nil)
    sh.latest = "1.10.0"; precondition(sh.hasUpdate)
    precondition(classify("sudo: a terminal is required to read the password") == .needsAdmin)
    precondition(classify("curl: (6) Could not resolve host: github.com") == .network)
    precondition(classify("Error: shottr: something odd") == .other("shottr: something odd"))
    precondition(classify("Error: Cannot upgrade '/Applications/X.app' because your terminal does not have App Management permissions.") == .needsPermission)
    precondition(classify("63:68: execution error: Kullanıcı iptal etti. (-128)\nsudo: a password is required") == .cancelled)

    // Brave: the short version starts with the Chromium number, so only the build numbers can be compared
    var br = AppInfo(name: "Brave Browser", url: URL(fileURLWithPath: "/x"), bundleID: "b", version: "159.1.101.67", build: "201.67", isMAS: false, feedURL: nil)
    br.latest = "1.101.68.0,201.68"; precondition(br.hasUpdate && br.latestText == "1.101.68.0")
    br.latest = "1.101.67.0,201.67"; precondition(!br.hasUpdate)
    // a version we installed ourselves is not offered again; a newer one is
    var an = AppInfo(name: "Android Studio", url: URL(fileURLWithPath: "/x"), bundleID: "a", version: "2026.2", build: "AI-262.1", isMAS: false, feedURL: nil)
    an.latest = "2026.2.3.7,rabbit3-patch1"; precondition(an.hasUpdate)
    an.applied = true; precondition(!an.hasUpdate)

    // same app name in two casks; a stranger's app with the same name; an Office app next to the Office suite
    let index = caskIndex([
        ["token": "telegram", "version": "13.5.0,283726", "artifacts": [["uninstall": [["quit": "ru.keepcoder.Telegram"]]], ["app": ["Telegram.app"], "target": "/Applications/Telegram.app"]]],
        ["token": "telegram-desktop", "version": "7.5.3", "artifacts": [["app": ["Telegram.app", ["target": "Telegram Desktop.app"]] as [Any], "target": "/Applications/Telegram Desktop.app"], ["zap": [["trash": ["~/Library/Preferences/com.tdesktop.Telegram.plist"]]]]]],
        ["token": "microsoft-office", "version": "16.118", "artifacts": [["uninstall": [["delete": ["/Applications/Microsoft Excel.app", "/Applications/Microsoft Word.app"]]]], ["zap": [["trash": ["~/Library/Containers/com.microsoft.Excel"]]]]]],
        ["token": "microsoft-excel", "version": "16.118", "artifacts": [["zap": [["trash": ["~/Library/Containers/com.microsoft.Excel"]]]]]],
        ["token": "old", "version": "1", "variations": [thisMac: ["version": "0.9"]], "artifacts": [["app": ["Old.app"]]]],
        ["token": "future", "version": "1", "depends_on": ["macos": [">=": ["99"]]], "artifacts": [["app": ["Future.app"]]]],
        ["token": "chip", "version": "1", "depends_on": ["arch": [["type": "riscv", "bits": 64] as [String: Any]]], "artifacts": [["app": ["Chip.app"]]]],
        ["token": "fine", "version": "1", "depends_on": ["macos": [">=": ["13"]], "arch": [["type": "arm"], ["type": "intel"]]] as [String: Any], "artifacts": [["app": ["Fine.app"]]]],
    ], wanted: ["Telegram.app", "Telegram Desktop.app", "Microsoft Excel.app", "microsoft-excel", "Old.app", "Future.app", "Chip.app", "Fine.app"])
    precondition(index["Future.app"] == nil && index["Chip.app"] == nil && index["Fine.app"] != nil)
    func pick(_ name: String, _ id: String, inBrew: String = "") -> String {
        let app = AppInfo(name: name, url: URL(fileURLWithPath: "/Applications/\(name).app"), bundleID: id, version: "1", build: "1", isMAS: false, feedURL: nil)
        return pickCask(app, index) { $0 == inBrew }.map { "\($0.cask.token) \($0.cask.version) \($0.safe ? "safe" : "unsafe")" } ?? "none"
    }
    precondition(pick("Telegram", "ru.keepcoder.Telegram") == "telegram 13.5.0,283726 safe")
    precondition(pick("Telegram Desktop", "com.tdesktop.Telegram") == "telegram-desktop 7.5.3 safe")
    precondition(pick("Telegram", "com.me.mytelegram") == "telegram 13.5.0,283726 unsafe") // never install over it
    precondition(pick("Microsoft Excel", "com.microsoft.Excel") == "microsoft-excel 16.118 safe")
    precondition(pick("Microsoft Excel", "com.microsoft.Excel", inBrew: "microsoft-office") == "microsoft-office 16.118 safe")
    precondition(pick("Old", "x.y.old") == "old 0.9 unsafe") // the version for this Mac wins
    precondition(changeAllowed(FileManager.default.temporaryDirectory))
    precondition(httpsURLs(in: Data("xx\0https://web.whatsapp.com/desktop/mac_native/updates\0yy https://a.b/c".utf8))
                 == ["https://web.whatsapp.com/desktop/mac_native/updates", "https://a.b/c"])
    let feedXML = """
    <rss><channel><item><sparkle:shortVersionString>2.0</sparkle:shortVersionString></item>
    <item><sparkle:channel>beta</sparkle:channel><sparkle:shortVersionString>3.0-beta</sparkle:shortVersionString></item>
    <item><enclosure sparkle:shortVersionString="1.9"/></item></channel></rss>
    """
    precondition(sparkleLatest(xml: feedXML) == "2.0")
    precondition(sparkleLatest(xml: "<rss><item><sparkle:shortVersionString>663205b5 (2024-12-20)</sparkle:shortVersionString></item><item><sparkle:shortVersionString>1.4.0</sparkle:shortVersionString></item></rss>") == "1.4.0")
    precondition(electronFeedURL(yml: "provider: generic\nurl: 'https://desktop-release.notion-static.com'\nchannel: arm64\n")?.absoluteString
                 == "https://desktop-release.notion-static.com/arm64-mac.yml")
    precondition(electronFeedURL(yml: "owner: acme\nrepo: app\nprovider: github\n")?.absoluteString
                 == "https://github.com/acme/app/releases/latest/download/latest-mac.yml")
    let tmp = NSTemporaryDirectory() + "cu-selftest"
    FileManager.default.createFile(atPath: tmp + ".incomplete", contents: Data(count: 250))
    precondition(percent(cache: tmp, total: 1000) == 25)
    try? FileManager.default.removeItem(atPath: tmp + ".incomplete")
    precondition(percent(cache: tmp, total: 1000) == nil)
    let macHash = String(repeating: "a", count: 64)
    precondition(parseSiteRelease(Data(#"{"version":"1.3","mac":"\#(macHash)","windows":"\#(macHash)"}"#.utf8))?.version == "1.3")
    precondition(parseSiteRelease(Data(#"{"version":"1.3"}"#.utf8)) == nil)
    precondition(parseSiteRelease(Data(#"{"version":"nope","mac":"\#(macHash)"}"#.utf8)) == nil)
    precondition(parseSiteRelease(Data("not json".utf8)) == nil)
    precondition(isNewer("1.3", than: "1.2"))
    precondition(!isNewer("1.3", than: "1.3"))
    print("selftest ok")
}

/// Renders a window (title bar included) into a PNG file.
func savePNG(_ window: NSWindow, to path: String) {
    guard let view = window.contentView?.superview ?? window.contentView,
          let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
    view.cacheDisplay(in: view.bounds, to: rep)
    try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
}
