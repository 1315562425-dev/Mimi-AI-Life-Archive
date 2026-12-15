import Foundation
import LocalAuthentication
import CryptoKit

@MainActor
final class SecurityManager: ObservableObject {
    static let shared = SecurityManager()

    @Published var isLocked: Bool = false
    @Published var faceIDEnabled: Bool {
        didSet { UserDefaults.standard.set(faceIDEnabled, forKey: "mimi_faceid_enabled") }
    }

    private init() {
        let enabled = UserDefaults.standard.bool(forKey: "mimi_faceid_enabled")
        self.faceIDEnabled = enabled
        self.isLocked = enabled
    }

    func authenticateWithBiometrics() {
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: "解锁咪咪 AI 人生档案") { success, _ in
                Task { @MainActor in
                    if success {
                        self.isLocked = false
                    }
                }
            }
        } else {
            self.isLocked = false
        }
    }

    static func deriveKey(password: String, salt: Data) -> SymmetricKey {
        let combined = Data(password.utf8) + salt
        let hash = SHA256.hash(data: combined)
        return SymmetricKey(data: hash)
    }

    static func encrypt(text: String, password: String) throws -> String {
        let salt = Data((0..<16).map { _ in UInt8.random(in: 0...255) })
        let key = deriveKey(password: password, salt: salt)
        let sealed = try AES.GCM.seal(Data(text.utf8), using: key)
        guard let combined = sealed.combined else { throw NSError(domain: "MimiCrypto", code: -1) }
        let dict: [String: String] = [
            "v": "1",
            "salt": salt.base64EncodedString(),
            "data": combined.base64EncodedString()
        ]
        let json = try JSONSerialization.data(withJSONObject: dict)
        return String(data: json, encoding: .utf8) ?? ""
    }

    static func decrypt(payload: String, password: String) throws -> String {
        guard let raw = payload.data(using: .utf8),
              let dict = try JSONSerialization.jsonObject(with: raw) as? [String: String],
              let saltB64 = dict["salt"], let salt = Data(base64Encoded: saltB64),
              let dataB64 = dict["data"], let combined = Data(base64Encoded: dataB64) else {
            throw NSError(domain: "MimiCrypto", code: -2)
        }
        let key = deriveKey(password: password, salt: salt)
        let box = try AES.GCM.SealedBox(combined: combined)
        let decrypted = try AES.GCM.open(box, using: key)
        return String(data: decrypted, encoding: .utf8) ?? ""
    }
}
