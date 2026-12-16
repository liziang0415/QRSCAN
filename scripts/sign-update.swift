// Maintainer tool. Only the public key and signed release metadata go to stdout.
import CryptoKit
import Foundation
import Security

func stop(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "io.github.liziang0415.QRSCAN.update-signing",
    kSecAttrAccount as String: "ed25519-v1"
]
let args = CommandLine.arguments
if args.count == 2 && args[1] == "create" {
    let key = Curve25519.Signing.PrivateKey()
    var record = query
    record[kSecValueData as String] = key.rawRepresentation
    record[kSecAttrLabel as String] = "QRSCAN release signing (Ed25519)"
    let status = SecItemAdd(record as CFDictionary, nil)
    guard status == errSecSuccess else { stop("Keychain creation failed (\(status)). Existing keys are never replaced.") }
    print(key.publicKey.rawRepresentation.base64EncodedString())
    exit(0)
}

guard args.count == 6, ["preview", "stable"].contains(args[1]) else {
    stop("Usage: sign-update.swift preview|stable AppInfo.plist DMG notes.txt GitHubSHA256")
}
var lookup = query
lookup[kSecReturnData as String] = true
var item: CFTypeRef?
guard SecItemCopyMatching(lookup as CFDictionary, &item) == errSecSuccess,
      let secret = item as? Data else { stop("No accessible update signing key in the login Keychain.") }
let key = try Curve25519.Signing.PrivateKey(rawRepresentation: secret)
guard let info = NSDictionary(contentsOfFile: args[2]),
      info["CFBundleIdentifier"] as? String == "io.github.liziang0415.QRSCAN",
      info["QRUpdatePublicKey"] as? String == key.publicKey.rawRepresentation.base64EncodedString(),
      let version = info["CFBundleShortVersionString"] as? String,
      let number = info["CFBundleVersion"] as? String, let build = Int(number),
      let minimum = info["LSMinimumSystemVersion"] as? String,
      args[1] == info["QRUpdateChannel"] as? String else { stop("Unexpected app, channel or public key.") }
let dmg = URL(fileURLWithPath: args[3])
let hash = SHA256.hash(data: try Data(contentsOf: dmg, options: .mappedIfSafe))
    .map { String(format: "%02x", $0) }.joined()
guard args[5] == "sha256:" + hash else { stop("GitHub digest does not match the final DMG.") }
let notes = try String(contentsOfFile: args[4], encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
guard !notes.isEmpty, notes.utf8.count <= 2000 else { stop("Supply 1–2000 bytes of plain-text release notes.") }
let payload = try JSONSerialization.data(withJSONObject: [
    "version": version, "build": build, "minimumOS": minimum, "preview": args[1] == "preview",
    "notes": notes, "asset": dmg.lastPathComponent, "digest": "sha256:" + hash
], options: .sortedKeys)
let signature = try key.signature(for: payload)
guard key.publicKey.isValidSignature(signature, for: payload) else { stop("Self-check failed.") }
print("<!-- QRSCAN-UPDATE-V1 \(payload.base64EncodedString()).\(signature.base64EncodedString()) -->")
