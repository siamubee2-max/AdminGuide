package store.inferencevision.monadmin.data

import android.content.Context
import android.content.SharedPreferences
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json

/**
 * Local key-value + JSON persistence, the Android analogue of iOS `UserDefaults`.
 * Keys mirror the iOS store exactly (`l99.*`) so behaviour is 1:1.
 */
object Persistence {
    // Same key names as iOS
    const val KEY_SETTINGS = "l99.settings"
    const val KEY_DOCUMENTS = "l99.documents"
    const val KEY_HISTORY = "l99.history"
    const val KEY_FAMILY = "l99.family"
    const val KEY_SHARES = "l99.shares"
    const val KEY_SCANS = "l99.scans"
    const val KEY_SCAN_MONTH = "l99.scanMonth"
    const val KEY_LOCAL_ID = "l99.doc.local_id"
    const val KEY_DEVICE_ID = "l99.device_id"
    const val KEY_SB_ACCESS = "l99.sb_access_token"
    const val KEY_SB_REFRESH = "l99.sb_refresh_token"
    const val KEY_SB_EXPIRES = "l99.sb_expires_at"

    val json = Json {
        ignoreUnknownKeys = true
        encodeDefaults = true
        isLenient = true
    }

    private lateinit var prefs: SharedPreferences

    fun init(context: Context) {
        prefs = context.applicationContext.getSharedPreferences("monadmin", Context.MODE_PRIVATE)
    }

    fun getString(key: String): String? = prefs.getString(key, null)
    fun putString(key: String, value: String?) = prefs.edit().putString(key, value).apply()
    fun getLong(key: String, default: Long): Long = prefs.getLong(key, default)
    fun putLong(key: String, value: Long) = prefs.edit().putLong(key, value).apply()
    fun getInt(key: String, default: Int): Int = prefs.getInt(key, default)
    fun putInt(key: String, value: Int) = prefs.edit().putInt(key, value).apply()
    fun remove(key: String) = prefs.edit().remove(key).apply()

    inline fun <reified T> decode(key: String): T? =
        getString(key)?.let { runCatching { json.decodeFromString<T>(it) }.getOrNull() }

    inline fun <reified T> encode(key: String, value: T) =
        putString(key, json.encodeToString(value))
}
