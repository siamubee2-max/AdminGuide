import Foundation

/// Free-tier scan accounting.
///
/// The enforced limit lives **server-side** in the `consume_scan()` SQL
/// function (keyed on the Supabase anonymous `auth.uid()`), so it can't be
/// reset by editing local storage or by a patched client. The local counter
/// below is a display cache and an offline fallback only — when Supabase is
/// unreachable the app still works, but the authoritative gate is the server.
///
/// Note: anonymous auth means a full reinstall mints a new user and resets the
/// server count. Reinstall-proofing needs a stable device identity
/// (DeviceCheck / App Attest) — tracked as a follow-up.
@MainActor
@Observable
final class UsageStore {
    var scansThisMonth = 0
    var monthlyResetDate = ""

    /// Last known server-authoritative remaining count. nil until first sync or
    /// when Supabase is unconfigured/offline (then the local cache is used).
    private(set) var serverRemaining: Int?

    /// Display + offline-fallback limit. The *enforced* value is the constant in
    /// the `consume_scan()` SQL function; keep the two in sync.
    private let freeScanLimit = 2

    /// Advisory, synchronous gate for routing to the paywall before a scan.
    /// Prefers server truth; falls back to the local cache. The authoritative
    /// check-and-increment happens in `consume(tier:)`.
    func canScan(tier: PlanTier) -> Bool {
        if tier.isPremium { return true }
        if let remaining = serverRemaining { return remaining > 0 }
        resetMonthIfNeeded()
        return scansThisMonth < freeScanLimit
    }

    func scansRemaining(tier: PlanTier) -> Int? {
        guard !tier.isPremium else { return nil }
        if let remaining = serverRemaining { return max(0, remaining) }
        resetMonthIfNeeded()
        return max(0, freeScanLimit - scansThisMonth)
    }

    /// Authoritative consume at the moment a scan is committed. Returns whether
    /// the scan is allowed, incrementing the server counter atomically. Premium
    /// bypasses. Falls back to the local counter when Supabase is unreachable so
    /// the app still works offline.
    func consume(tier: PlanTier) async -> Bool {
        if tier.isPremium { return true }
        do {
            if let remaining = try await SupabaseRESTClient.shared.consumeScan() {
                serverRemaining = max(0, remaining)
                scansThisMonth = freeScanLimit - serverRemaining!   // mirror for display
                persist()
                return remaining >= 0
            }
        } catch {
            // Network/Supabase failure → fall back to local enforcement.
        }
        resetMonthIfNeeded()
        guard scansThisMonth < freeScanLimit else { return false }
        scansThisMonth += 1
        persist()
        return true
    }

    /// Sync remaining from the server for display, without consuming.
    func refreshRemaining(tier: PlanTier) async {
        guard !tier.isPremium else { serverRemaining = nil; return }
        if let remaining = try? await SupabaseRESTClient.shared.scanRemaining() {
            serverRemaining = max(0, remaining)
            scansThisMonth = freeScanLimit - serverRemaining!
            persist()
        }
    }

    private func resetMonthIfNeeded() {
        let current = monthKey()
        if monthlyResetDate != current {
            monthlyResetDate = current
            scansThisMonth = 0
        }
    }

    private func monthKey() -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        let c = calendar.dateComponents([.year, .month], from: .now)
        return String(format: "%04d-%02d", c.year ?? 0, c.month ?? 0)
    }

    private func persist() {
        UserDefaults.standard.set(scansThisMonth, forKey: "l99.scans")
        UserDefaults.standard.set(monthlyResetDate, forKey: "l99.scanMonth")
    }

    func load() {
        scansThisMonth = UserDefaults.standard.integer(forKey: "l99.scans")
        monthlyResetDate = UserDefaults.standard.string(forKey: "l99.scanMonth") ?? ""
        resetMonthIfNeeded()
    }

    /// Clear the local scan counter after a data deletion (App Store 5.1.1).
    /// The server counter is bound to the anonymous user, which is itself reset.
    func reset() {
        scansThisMonth = 0
        monthlyResetDate = ""
        serverRemaining = nil
        UserDefaults.standard.removeObject(forKey: "l99.scans")
        UserDefaults.standard.removeObject(forKey: "l99.scanMonth")
    }
}
