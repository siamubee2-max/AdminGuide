package store.inferencevision.monadmin.service

import store.inferencevision.monadmin.BuildConfig

/**
 * App configuration, sourced from Gradle `buildConfigField`s (the Android
 * analogue of the iOS `Config.xcconfig` / Info.plist keys). Port of `APIConfig`.
 *
 * Without a backend the AI analysis falls back to a local mock; without Supabase
 * the app uses on-device DataStore caching + samples.
 */
object AppConfig {
    val backendBaseURL: String? = BuildConfig.ADMIN_API_BASE_URL.ifBlank { null }
    val appAPIKey: String? = BuildConfig.APP_API_KEY.ifBlank { null }
    val supabaseURL: String? = BuildConfig.SUPABASE_URL.ifBlank { null }
    val supabaseAnonKey: String? = BuildConfig.SUPABASE_ANON_KEY.ifBlank { null }

    val isBackendEnabled: Boolean get() = backendBaseURL != null
    val isSupabaseEnabled: Boolean get() = supabaseURL != null && supabaseAnonKey != null
}
