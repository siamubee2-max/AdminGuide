package store.inferencevision.monadmin.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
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
import java.util.Calendar

/** Home tab. Port of iOS `HomeView`. */
@Composable
fun HomeScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val profile = env.settings.profile
    val docs = env.documents.documents
    val urgent = env.documents.urgentCount

    Column(
        Modifier
            .fillMaxWidth()
            .verticalScroll(rememberScrollState())
            .padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.lg),
    ) {
        // Header
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.Top) {
            Column(Modifier.weight(1f)) {
                Text(greeting(lang), style = appFont(26, FontWeight.SemiBold), color = ink.secondary)
                Text("${profile.prenom} !", style = appFont(32, FontWeight.Bold), color = ink.foreground)
                Spacer(Modifier.size(4.dp))
                Text(L10n.t("home.subtitle", lang), style = appFont(16, minFloor = true), color = ink.secondary)
            }
            Box(
                Modifier
                    .size(64.dp)
                    .clip(RoundedCornerShape(Ink.Radius.card))
                    .clickable { env.router.present(AppSheet.Settings) },
                contentAlignment = Alignment.Center,
            ) {
                IconTile(profile.avatarSymbol, Ink.Accent, tileSize = 64, iconSize = 34)
            }
        }

        // Mail alert card
        if (docs.isNotEmpty()) {
            Row(
                Modifier
                    .fillMaxWidth()
                    .inkCard(ink)
                    .clickable { env.router.present(AppSheet.Dashboard) }
                    .padding(Ink.Spacing.md),
                verticalAlignment = Alignment.CenterVertically,
                horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
            ) {
                IconTile(
                    if (urgent > 0) "exclamationmark.triangle.fill" else "tray.full.fill",
                    if (urgent > 0) Ink.Amber else Ink.Accent,
                )
                Column(Modifier.weight(1f)) {
                    Text("${docs.size} courrier(s)", style = appFont(17, FontWeight.Medium), color = ink.foreground)
                    if (urgent > 0) {
                        Text("$urgent urgent(s)", style = appFont(15), color = Ink.Destructive)
                    }
                }
                Icon(SfSymbols.icon("chevron.right"), null, tint = ink.secondary, modifier = Modifier.size(20.dp))
            }
        }

        // Scan button (large CTA)
        Row(
            Modifier
                .fillMaxWidth()
                .clip(RoundedCornerShape(Ink.Radius.card))
                .clickable {
                    if (env.usage.canScan(env.premium.tier)) env.router.selectedTab = MainTab.SCANNER
                    else env.router.present(AppSheet.Premium)
                }
                .padding(0.dp),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Box(
                Modifier
                    .fillMaxWidth()
                    .clip(RoundedCornerShape(Ink.Radius.card))
                    .background(ink.foreground)
                    .padding(Ink.Spacing.lg),
            ) {
                Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md)) {
                    Box(
                        Modifier.size(54.dp).clip(RoundedCornerShape(Ink.Radius.tile))
                            .background(ink.paper.copy(alpha = 0.14f)),
                        contentAlignment = Alignment.Center,
                    ) {
                        Icon(SfSymbols.icon("camera.fill"), null, tint = ink.paper, modifier = Modifier.size(26.dp))
                    }
                    Column(Modifier.weight(1f)) {
                        Text(L10n.t("home.scan", lang), style = appFont(19, FontWeight.SemiBold), color = ink.paper)
                        Text(L10n.t("home.scan_sub", lang), style = appFont(14), color = ink.paper.copy(alpha = 0.7f))
                    }
                    Icon(SfSymbols.icon("arrow.right"), null, tint = ink.paper, modifier = Modifier.size(22.dp))
                }
            }
        }

        // Quick actions
        Text(L10n.t("home.quick", lang), style = appFont(18, FontWeight.SemiBold), color = ink.foreground)
        QuickRow("mic.fill", L10n.t("home.voice", lang)) { env.router.present(AppSheet.Vocal) }
        QuickRow("person.2.fill", L10n.t("home.family", lang)) {
            if (env.premium.tier.isFamily) env.router.present(AppSheet.Family)
            else env.router.present(AppSheet.Premium)
        }
        QuickRow("clock.fill", L10n.t("home.history", lang)) { env.router.present(AppSheet.History) }
        QuickRow("chart.bar.fill", L10n.t("home.dashboard", lang)) { env.router.present(AppSheet.Dashboard) }
    }
}

@Composable
private fun QuickRow(symbol: String, title: String, onClick: () -> Unit) {
    val ink = LocalInk.current
    Row(
        Modifier
            .fillMaxWidth()
            .inkCard(ink)
            .clickable(onClick = onClick)
            .padding(Ink.Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        IconTile(symbol, Ink.Accent, tileSize = 44, iconSize = 22)
        Text(title, style = appFont(17, FontWeight.Medium), color = ink.foreground, modifier = Modifier.weight(1f))
        Icon(SfSymbols.icon("chevron.right"), null, tint = ink.secondary, modifier = Modifier.size(20.dp))
    }
}

private fun greeting(lang: store.inferencevision.monadmin.model.AppLanguage): String {
    val hour = Calendar.getInstance().get(Calendar.HOUR_OF_DAY)
    val key = when {
        hour < 12 -> "home.greeting_morning"
        hour < 18 -> "home.greeting_afternoon"
        else -> "home.greeting_evening"
    }
    return L10n.t(key, lang)
}
