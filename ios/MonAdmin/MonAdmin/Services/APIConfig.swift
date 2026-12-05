import Foundation

enum APIConfig {
    static var backendBaseURL: URL? {
        let raw = Bundle.main.object(forInfoDictionaryKey: "ADMIN_API_BASE_URL") as? String
        guard let raw, !raw.isEmpty, let url = URL(string: raw) else { return nil }
        return url
    }

    /// Base for the AI endpoints (`ai/*`), served by the Supabase Edge
    /// Function (`…/functions/v1`). Distinct from `backendBaseURL` — the Bun
    /// backend serves `api/linking` / `api/b2b` under a different path scheme,
    /// so a single base URL can never satisfy both. Falls back to
    /// `backendBaseURL` for older single-host configurations.
    static var aiBaseURL: URL? {
        let raw = Bundle.main.object(forInfoDictionaryKey: "AI_API_BASE_URL") as? String
        if let raw, !raw.isEmpty, let url = URL(string: raw) { return url }
        return backendBaseURL
    }

    static var appAPIKey: String? {
        let key = Bundle.main.object(forInfoDictionaryKey: "APP_API_KEY") as? String
        guard let key, !key.isEmpty else { return nil }
        return key
    }

    static var supabaseURL: URL? {
        let raw = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String
        guard let raw, !raw.isEmpty, let url = URL(string: raw) else { return nil }
        return url
    }

    static var supabaseAnonKey: String? {
        let key = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String
        guard let key, !key.isEmpty else { return nil }
        return key
    }

    static var revenueCatAPIKey: String? {
        let key = Bundle.main.object(forInfoDictionaryKey: "REVENUECAT_API_KEY") as? String
        guard let key, !key.isEmpty else { return nil }
        return key
    }

    static var isSupabaseEnabled: Bool {
        supabaseURL != nil && supabaseAnonKey != nil
    }

    /// L'IA ne dépend pas du backend Bun : `AI_API_BASE_URL` suffit.
    static var isAIEnabled: Bool {
        aiBaseURL != nil
    }
}
