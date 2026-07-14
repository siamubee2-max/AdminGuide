package store.inferencevision.monadmin.ui

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.data.AppSheet
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.ui.screens.AnalysisResultScreen
import store.inferencevision.monadmin.ui.screens.ArticleScreen
import store.inferencevision.monadmin.ui.screens.CommunauteScreen
import store.inferencevision.monadmin.ui.screens.ConfianceScreen
import store.inferencevision.monadmin.ui.screens.DashboardScreen
import store.inferencevision.monadmin.ui.screens.DocumentDetailScreen
import store.inferencevision.monadmin.ui.screens.FamilyScreen
import store.inferencevision.monadmin.ui.screens.FranceConnectScreen
import store.inferencevision.monadmin.ui.screens.HistoryScreen
import store.inferencevision.monadmin.ui.screens.LegalPage
import store.inferencevision.monadmin.ui.screens.LegalScreen
import store.inferencevision.monadmin.ui.screens.PremiumScreen
import store.inferencevision.monadmin.ui.screens.ProB2BScreen
import store.inferencevision.monadmin.ui.screens.SettingsScreen
import store.inferencevision.monadmin.ui.screens.VocalScreen

/**
 * Full-screen modal that renders the active [AppSheet] with a top bar + close
 * button. Port of iOS `SheetHost` (NavigationStack + cancellation toolbar).
 */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun SheetHost(env: AppEnvironment, sheet: AppSheet) {
    val ink = LocalInk.current
    val lang = env.settings.language

    val title = when (sheet) {
        AppSheet.Settings -> L10n.t("settings.title", lang)
        AppSheet.Vocal -> L10n.t("voice.title", lang)
        AppSheet.Premium -> L10n.t("premium.title", lang)
        AppSheet.Dashboard -> L10n.t("dashboard.title", lang)
        AppSheet.History -> L10n.t("history.title", lang)
        AppSheet.Family -> L10n.t("family.title", lang)
        is AppSheet.Result -> sheet.document.organisme
        is AppSheet.Analysis -> L10n.t("result.screen_title", lang)
        AppSheet.Confidentialite -> L10n.t("settings.privacy", lang)
        AppSheet.Cgu -> L10n.t("settings.cgu", lang)
        AppSheet.Faq -> L10n.t("settings.faq", lang)
        AppSheet.ProB2B -> "Offre Pro"
        AppSheet.Confiance -> "Confiance"
        AppSheet.FranceConnect -> "FranceConnect"
        AppSheet.Communaute -> "Communauté"
        is AppSheet.Article -> "Article"
    }

    Surface(Modifier.fillMaxSize(), color = ink.paper) {
        androidx.compose.material3.Scaffold(
            containerColor = ink.paper,
            topBar = {
                TopAppBar(
                    title = { Text(title, style = appFont(18, FontWeight.SemiBold)) },
                    navigationIcon = {
                        IconButton(onClick = { env.router.dismissSheet() }) {
                            Icon(Icons.Filled.Close, contentDescription = L10n.t("common.cancel", lang))
                        }
                    },
                    colors = TopAppBarDefaults.topAppBarColors(
                        containerColor = ink.paper,
                        titleContentColor = ink.foreground,
                        navigationIconContentColor = ink.foreground,
                    ),
                )
            },
        ) { padding ->
            Box(Modifier.fillMaxSize().padding(padding)) {
                when (sheet) {
                    AppSheet.Settings -> SettingsScreen(env)
                    AppSheet.Vocal -> VocalScreen(env)
                    AppSheet.Premium -> PremiumScreen(env)
                    AppSheet.Dashboard -> DashboardScreen(env)
                    AppSheet.History -> HistoryScreen(env)
                    AppSheet.Family -> FamilyScreen(env)
                    is AppSheet.Result -> DocumentDetailScreen(env, sheet.document)
                    is AppSheet.Analysis -> AnalysisResultScreen(env, sheet.result, sheet.imagePath)
                    AppSheet.Confidentialite -> LegalScreen(env, LegalPage.PRIVACY)
                    AppSheet.Cgu -> LegalScreen(env, LegalPage.TERMS)
                    AppSheet.Faq -> LegalScreen(env, LegalPage.FAQ)
                    AppSheet.ProB2B -> ProB2BScreen(env)
                    AppSheet.Confiance -> ConfianceScreen(env)
                    AppSheet.FranceConnect -> FranceConnectScreen(env)
                    AppSheet.Communaute -> CommunauteScreen(env)
                    is AppSheet.Article -> ArticleScreen(env, sheet.id)
                }
            }
        }
    }
}
