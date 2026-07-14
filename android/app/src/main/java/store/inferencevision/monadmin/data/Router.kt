package store.inferencevision.monadmin.data

import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import store.inferencevision.monadmin.model.AdminDocument
import store.inferencevision.monadmin.model.AnalysisResult

/** The three bottom-nav tabs. Port of iOS `MainTab`. */
enum class MainTab { HOME, SCANNER, DOCUMENTS }

/** Every modal sheet the app can present. Port of iOS `AppSheet`. */
sealed interface AppSheet {
    data object Settings : AppSheet
    data object Vocal : AppSheet
    data object Premium : AppSheet
    data object Dashboard : AppSheet
    data object History : AppSheet
    data object Family : AppSheet
    data class Result(val document: AdminDocument) : AppSheet
    data class Analysis(val result: AnalysisResult, val imagePath: String?) : AppSheet
    data object Confidentialite : AppSheet
    data object Cgu : AppSheet
    data object Faq : AppSheet
    data object ProB2B : AppSheet
    data object Confiance : AppSheet
    data object FranceConnect : AppSheet
    data object Communaute : AppSheet
    data class Article(val id: String) : AppSheet
}

/** Holds the selected tab and the single active sheet. Port of iOS `AppRouter`. */
class Router {
    var selectedTab by mutableStateOf(MainTab.HOME)
    var sheet by mutableStateOf<AppSheet?>(null)

    fun present(sheet: AppSheet) { this.sheet = sheet }
    fun dismissSheet() { sheet = null }
}
