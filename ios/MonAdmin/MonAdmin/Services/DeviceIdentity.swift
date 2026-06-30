import Foundation

enum DeviceIdentity {
    private static let key = "l99.device_id"

    static func id() -> String {
        if let existing = UserDefaults.standard.string(forKey: key), !existing.isEmpty {
            return existing
        }
        let newID = UUID().uuidString.lowercased()
        UserDefaults.standard.set(newID, forKey: key)
        return newID
    }

    /// Mint a brand-new device identity. Used after a full data deletion so the
    /// fresh anonymous session is fully unlinked from the erased data (App Store
    /// Guideline 5.1.1).
    @discardableResult
    static func regenerate() -> String {
        let newID = UUID().uuidString.lowercased()
        UserDefaults.standard.set(newID, forKey: key)
        return newID
    }
}
