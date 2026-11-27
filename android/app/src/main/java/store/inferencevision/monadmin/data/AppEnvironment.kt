package store.inferencevision.monadmin.data

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import kotlinx.coroutines.launch
import store.inferencevision.monadmin.model.LocalId

/**
 * Root app state — composes every store plus the router, and runs the startup
 * bootstrap. Port of iOS `AppEnvironment`.
 */
class AppEnvironment : ViewModel() {
    val settings = SettingsStore()
    val documents = DocumentStore()
    val history = HistoryStore()
    val family = FamilyStore()
    val usage = UsageStore()
    val premium = PremiumStore()
    val router = Router()

    /** true → force dark, false → force light (driven by the in-app toggle). */
    val forceDark: Boolean get() = settings.modeSombre

    private var bootstrapped = false

    fun bootstrap() {
        if (bootstrapped) return
        bootstrapped = true

        // Wire the decrementing local-id generator to persisted storage.
        LocalId.attach(Persistence.getLong(Persistence.KEY_LOCAL_ID, -1)) {
            Persistence.putLong(Persistence.KEY_LOCAL_ID, it)
        }

        viewModelScope.launch {
            premium.configure()
            usage.load()
            settings.load()
            documents.load(settings.language)
            history.load()
            family.load()
            premium.refreshTier()
            usage.refreshRemaining(premium.tier)
        }
    }

    // Convenience coroutine launchers used by the UI.
    fun launch(block: suspend () -> Unit) { viewModelScope.launch { block() } }
}
