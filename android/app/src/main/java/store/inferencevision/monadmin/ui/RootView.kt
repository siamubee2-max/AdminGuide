package store.inferencevision.monadmin.ui

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Icon
import androidx.compose.material3.NavigationBar
import androidx.compose.material3.NavigationBarItem
import androidx.compose.material3.NavigationBarItemDefaults
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.data.AppSheet
import store.inferencevision.monadmin.data.MainTab
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.ui.screens.DocumentsScreen
import store.inferencevision.monadmin.ui.screens.HomeScreen
import store.inferencevision.monadmin.ui.screens.OnboardingFlow
import store.inferencevision.monadmin.ui.screens.ScannerScreen

/**
 * Root of the UI tree. Shows onboarding until complete, then the tabbed app;
 * overlays the active sheet on top. Port of iOS `RootView` + `SheetHost`.
 */
@Composable
fun RootView(env: AppEnvironment) {
    val ink = LocalInk.current
    Surface(Modifier.fillMaxSize(), color = ink.paper) {
        Box(Modifier.fillMaxSize()) {
            if (!env.settings.onboardingComplete) {
                OnboardingFlow(env)
            } else {
                MainScaffold(env)
            }

            // Single active sheet, presented as a full-screen modal (iOS sheet).
            val sheet = env.router.sheet
            AnimatedVisibility(
                visible = sheet != null,
                enter = slideInVertically { it },
                exit = slideOutVertically { it },
            ) {
                if (sheet != null) SheetHost(env, sheet)
            }
        }
    }
}

@Composable
private fun MainScaffold(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val selected = env.router.selectedTab

    Scaffold(
        containerColor = ink.paper,
        bottomBar = {
            NavigationBar(containerColor = ink.surface) {
                TabItem(selected == MainTab.HOME, "house.fill",
                    label = "Accueil", onClick = { env.router.selectedTab = MainTab.HOME })
                TabItem(selected == MainTab.SCANNER, "camera.fill",
                    label = L10n.t("scanner.title", lang), onClick = { env.router.selectedTab = MainTab.SCANNER })
                TabItem(selected == MainTab.DOCUMENTS, "folder.fill",
                    label = L10n.t("docs.title", lang), onClick = { env.router.selectedTab = MainTab.DOCUMENTS })
            }
        },
    ) { padding ->
        Box(Modifier.fillMaxSize().padding(padding)) {
            when (selected) {
                MainTab.HOME -> HomeScreen(env)
                MainTab.SCANNER -> ScannerScreen(env)
                MainTab.DOCUMENTS -> DocumentsScreen(env)
            }
        }
    }
}

@Composable
private fun androidx.compose.foundation.layout.RowScope.TabItem(
    selected: Boolean,
    symbol: String,
    label: String,
    onClick: () -> Unit,
) {
    val ink = LocalInk.current
    NavigationBarItem(
        selected = selected,
        onClick = onClick,
        icon = { Icon(SfSymbols.icon(symbol), contentDescription = label) },
        label = { Text(label, style = appFont(12)) },
        colors = NavigationBarItemDefaults.colors(
            selectedIconColor = Ink.Accent,
            selectedTextColor = Ink.Accent,
            indicatorColor = Ink.AccentTint,
            unselectedIconColor = ink.secondary,
            unselectedTextColor = ink.secondary,
        ),
    )
}
