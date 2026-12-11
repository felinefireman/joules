import AppKit
import CryptoKit

/// Updates from GitHub Releases. Checks the latest release at launch and every six hours, and when
/// asked, downloads Joules.zip, checks it against the SHA-256 GitHub publishes for the file, swaps
/// the app in place and relaunches. Files a program downloads itself are not quarantined, so the
/// new version opens without Gatekeeper asking again.
@MainActor final class Updater: ObservableObject {
  static let shared = Updater()
  static let repo = "felinefireman/joules"

  struct Release: Equatable {
    let version: String
    let zip: URL
    let sha256: String?
    let page: URL
  }

  @Published private(set) var available: Release?
  @Published private(set) var status: String?
  @Published private(set) var busy = false
  private var timer: Timer?

  var current: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0" }

  func start() {
    timer?.invalidate()
    let t = Timer(timeInterval: 6 * 3600, repeats: true) { [weak self] _ in
      MainActor.assumeIsolated { self?.checkIfEnabled() }
    }
    RunLoop.main.add(t, forMode: .common)
    timer = t
    checkIfEnabled()
  }

  private func checkIfEnabled() {
    if UserDefaults.standard.bool(forKey: Key.autoUpdate) { check(quiet: true) }
  }

  func check(quiet: Bool = false) {
    guard !busy else { return }
    if !quiet { status = "Checking…" }
    Task {
      do {
        var req = URLRequest(url: URL(string: "https://api.github.com/repos/\(Self.repo)/releases/latest")!)
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, _) = try await URLSession.shared.data(for: req)
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String,
              let page = (json["html_url"] as? String).flatMap(URL.init(string:)),
              let assets = json["assets"] as? [[String: Any]],
              let asset = assets.first(where: { ($0["name"] as? String) == "Joules.zip" }),
              let zip = (asset["browser_download_url"] as? String).flatMap(URL.init(string:)) else {
          throw Failure("GitHub didn't list a Joules.zip")
        }
        let version = tag.hasPrefix("v") ? String(tag.dropFirst()) : tag
        let digest = (asset["digest"] as? String).map { $0.replacingOccurrences(of: "sha256:", with: "") }
        if Self.newer(version, than: current) {
          available = Release(version: version, zip: zip, sha256: digest, page: page)
          status = nil
        } else {
          available = nil
          status = quiet ? nil : "Joules! \(current) is the latest."
        }
      } catch {
        if !quiet { status = "Couldn't check: \(error.localizedDescription)" }
      }
    }
  }

  func install() {
    guard let release = available, !busy else { return }
    let app = Bundle.main.bundleURL
    // Running from a build folder, or somewhere we can't write: send them to the release page.
    guard app.pathExtension == "app",
          FileManager.default.isWritableFile(atPath: app.deletingLastPathComponent().path) else {
      NSWorkspace.shared.open(release.page)
      return
    }
    busy = true
    status = "Downloading \(release.version)…"
    Task {
      do {
        let (file, _) = try await URLSession.shared.download(from: release.zip)
        if let want = release.sha256 {
          let got = SHA256.hash(data: try Data(contentsOf: file)).map { String(format: "%02x", $0) }.joined()
          guard got == want.lowercased() else { throw Failure("the download doesn't match GitHub's checksum") }
        }
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("joules-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try Self.run("/usr/bin/ditto", ["-x", "-k", file.path, dir.path])
        let fresh = dir.appendingPathComponent("Joules.app")
        guard Bundle(url: fresh)?.bundleIdentifier == Bundle.main.bundleIdentifier else {
          throw Failure("the download isn't Joules!")
        }
        _ = try FileManager.default.replaceItemAt(app, withItemAt: fresh)
        status = "Restarting…"
        // Reopen once this copy has quit.
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "sleep 1; /usr/bin/open \"$0\"", app.path]
        try p.run()
        NSApp.terminate(nil)
      } catch {
        busy = false
        status = "Update failed: \(error.localizedDescription)"
      }
    }
  }

  /// "1.10" is newer than "1.9".
  static func newer(_ a: String, than b: String) -> Bool {
    let x = a.split(separator: ".").map { Int($0) ?? 0 }, y = b.split(separator: ".").map { Int($0) ?? 0 }
    for i in 0..<max(x.count, y.count) {
      let l = i < x.count ? x[i] : 0, r = i < y.count ? y[i] : 0
      if l != r { return l > r }
    }
    return false
  }

  private static func run(_ exe: String, _ args: [String]) throws {
    let p = Process()
    p.executableURL = URL(fileURLWithPath: exe)
    p.arguments = args
    try p.run()
    p.waitUntilExit()
    guard p.terminationStatus == 0 else { throw Failure("\(exe) failed") }
  }

  struct Failure: LocalizedError {
    let message: String
    init(_ m: String) { message = m }
    var errorDescription: String? { message }
  }
}
