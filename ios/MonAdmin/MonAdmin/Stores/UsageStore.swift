import Foundation

@MainActor
@Observable
final class UsageStore {
    var scansThisMonth = 0
    var monthlyResetDate = ""

    private let freeScanLimit = 2

    func recordScan() {
        resetMonthIfNeeded()
        scansThisMonth += 1
        persist()
    }

    func canScan(tier: PlanTier) -> Bool {
        if tier.isPremium { return true }
        resetMonthIfNeeded()
        return scansThisMonth < freeScanLimit
    }

    func scansRemaining(tier: PlanTier) -> Int? {
        guard !tier.isPremium else { return nil }
        resetMonthIfNeeded()
        return max(0, freeScanLimit - scansThisMonth)
    }

    private func resetMonthIfNeeded() {
        let current = monthKey()
        if monthlyResetDate != current {
            monthlyResetDate = current
            scansThisMonth = 0
        }
    }

    private func monthKey() -> String {
        let f = DateFormatter()
        f.dateFormat = "yyyy-MM"
        return f.string(from: .now)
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
}
