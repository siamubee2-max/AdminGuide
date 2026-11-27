package store.inferencevision.monadmin.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.data.AppSheet
import store.inferencevision.monadmin.data.MainTab
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.IconTile
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.model.UrgenceLevel

/** Dashboard sheet with stat cards. Port of iOS `DashboardView`. */
@Composable
fun DashboardScreen(env: AppEnvironment) {
    val lang = env.settings.language
    val docs = env.documents.documents
    val urgent = env.documents.urgentCount
    val thisWeek = docs.count { it.urgence == UrgenceLevel.ORANGE }
    val remaining = env.usage.scansRemaining(env.premium.tier)

    fun openDocuments() { env.router.selectedTab = MainTab.DOCUMENTS; env.router.dismissSheet() }

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        StatCard(L10n.t("docs.title", lang), docs.size.toString(), "doc.fill", Ink.Accent) { openDocuments() }
        StatCard(L10n.t("dashboard.urgent", lang), urgent.toString(), "exclamationmark.triangle.fill", Ink.Destructive) { openDocuments() }
        StatCard(L10n.t("dashboard.this_week", lang), thisWeek.toString(), "clock.fill", Ink.Amber) { openDocuments() }
        if (remaining != null) {
            StatCard(L10n.t("dashboard.scans_remaining", lang), remaining.toString(), "camera.fill", Ink.Accent) { env.router.present(AppSheet.Premium) }
        }
    }
}

@Composable
private fun StatCard(title: String, value: String, symbol: String, tint: Color, onClick: () -> Unit) {
    val ink = LocalInk.current
    Row(
        Modifier.fillMaxWidth().inkCard(ink).clickable(onClick = onClick).padding(Ink.Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        IconTile(symbol, tint, tileSize = 52, iconSize = 24)
        Column(Modifier.weight(1f)) {
            Text(title, style = appFont(15, FontWeight.Medium), color = ink.secondary)
            Text(value, style = appFont(32, FontWeight.Bold), color = ink.foreground)
        }
        Icon(SfSymbols.icon("chevron.right"), null, tint = ink.secondary, modifier = Modifier.size(20.dp))
    }
}
