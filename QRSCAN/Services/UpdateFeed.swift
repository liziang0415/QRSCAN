import CryptoKit
import Foundation

struct UpdateNotice: Codable, Equatable, Sendable {
    let version: String
    let build: Int
    let minimumOS: String
    let preview: Bool
    let notes: String
    let asset: String
    let digest: String

    // Never use a destination supplied by the feed.
    var releaseURL: URL { URL(string: "https://github.com/liziang0415/QRSCAN/releases/tag/v" + version)! }
}

struct UpdateFeed: Sendable {
    enum Failure: Error { case invalid, unavailable }

    private struct Release: Decodable {
        struct Asset: Decodable {
            let name: String
            let digest: String?
            let state: String
        }
        let tag_name: String
        let draft: Bool
        let prerelease: Bool
        let body: String?
        let assets: [Asset]
    }

    let version: String
    let build: Int
    let os: OperatingSystemVersion
    let publicKey: Data

    static var installed: UpdateFeed {
        let info = Bundle.main.infoDictionary ?? [:]
        return UpdateFeed(version: info["CFBundleShortVersionString"] as? String ?? "",
                          build: Int(info["CFBundleVersion"] as? String ?? "") ?? 0,
                          os: ProcessInfo.processInfo.operatingSystemVersion,
                          publicKey: Data(base64Encoded: info["QRUpdatePublicKey"] as? String ?? "") ?? Data())
    }

    static func fetch() async throws -> Data {
        let url = URL(string: "https://api.github.com/repos/liziang0415/QRSCAN/releases?per_page=100")!
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("QRSCAN-UpdateCheck", forHTTPHeaderField: "User-Agent")
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let config = URLSessionConfiguration.ephemeral
        config.httpShouldSetCookies = false
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.urlCredentialStorage = nil
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.url == url else {
            throw Failure.unavailable
        }
        var data = Data()
        for try await byte in bytes {
            guard data.count < 4_000_000 else { throw Failure.invalid }
            data.append(byte)
        }
        return data
    }

    private func components(_ value: String) -> [Int]? {
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard (2...3).contains(parts.count) else { return nil }
        var numbers: [Int] = []
        for part in parts {
            guard let n = Int(part), n >= 0, String(n) == part else { return nil }
            numbers.append(n)
        }
        return numbers
    }

    func latest(in data: Data, previews: Bool) throws -> UpdateNotice? {
        guard let current = components(version), current.count == 3, build > 0,
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKey),
              let releases = try? JSONDecoder().decode([Release].self, from: data),
              !releases.isEmpty else { throw Failure.invalid }
        var latest: UpdateNotice?
        let system = [os.majorVersion, os.minorVersion, os.patchVersion]
        for release in releases where !release.draft && (previews || !release.prerelease) {
            guard release.tag_name.hasPrefix("v"),
                  let parts = components(String(release.tag_name.dropFirst())), parts.count == 3,
                  current.lexicographicallyPrecedes(parts) else { continue }
            // GitHub also lists the original ZIP and DMG previews without signed metadata.
            // They predate the first updater and are filtered by the installed version above.
            let prefix = "<!-- QRSCAN-UPDATE-V1 "
            let lines = (release.body ?? "").components(separatedBy: .newlines).filter { $0.hasPrefix(prefix) }
            guard lines.count == 1, let line = lines.first, line.hasSuffix(" -->") else { throw Failure.invalid }
            let fields = line.dropFirst(prefix.count).dropLast(4).split(separator: ".")
            guard fields.count == 2, line.utf8.count <= 8192,
                  let payload = Data(base64Encoded: String(fields[0])),
                  let signature = Data(base64Encoded: String(fields[1])),
                  key.isValidSignature(signature, for: payload),
                  let notice = try? JSONDecoder().decode(UpdateNotice.self, from: payload),
                  "v" + notice.version == release.tag_name, notice.preview == release.prerelease,
                  let minimum = components(notice.minimumOS),
                  !notice.notes.isEmpty, notice.notes.utf8.count <= 2000,
                  notice.digest.hasPrefix("sha256:"), notice.digest.count == 71,
                  notice.digest.dropFirst(7).allSatisfy({ $0.isHexDigit }),
                  release.assets.contains(where: {
                      $0.name == notice.asset && $0.name.hasSuffix(".dmg") &&
                      $0.state == "uploaded" && $0.digest == notice.digest
                  }) else { throw Failure.invalid }
            guard !system.lexicographicallyPrecedes(minimum), notice.build > build else { continue }
            if notice.build > (latest?.build ?? 0) { latest = notice }
        }
        return latest
    }
}
