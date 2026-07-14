package store.inferencevision.monadmin.ui.screens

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
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.InkPrimaryButton
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n

/** Premium sheet. Port of iOS `PremiumView` (billing not wired — see PremiumStore). */
@Composable
fun PremiumScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val tier = env.premium.tier

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.lg),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        if (tier.isPremium) {
            Icon(SfSymbols.icon("checkmark.seal.fill"), null, tint = Ink.Accent, modifier = Modifier.size(56.dp))
            Text(L10n.t("premium.title", lang), style = appFont(24, FontWeight.Bold), color = ink.foreground)
            Text("${L10n.t("premium.current_plan", lang)} : ${L10n.t(env.premium.tierLabel(), lang)}",
                style = appFont(16, minFloor = true), color = ink.secondary)
            Feature("camera.fill", L10n.t("premium.feature_unlimited_scans", lang))
            Feature("speaker.wave.2.fill", L10n.t("premium.feature_voice", lang))
            Feature("person.2.fill", L10n.t("premium.feature_family", lang))
            InkPrimaryButton(L10n.t("premium.restore", lang), trailingIcon = null) { env.premium.restorePurchases() }
        } else {
            Icon(SfSymbols.icon("crown.fill"), null, tint = Ink.Amber, modifier = Modifier.size(56.dp))
            Text(L10n.t("premium.title", lang), style = appFont(24, FontWeight.Bold), color = ink.foreground)
            Text(L10n.t("premium.pitch", lang), style = appFont(16, minFloor = true), color = ink.secondary, textAlign = TextAlign.Center)
            Feature("camera.fill", L10n.t("premium.feature_unlimited_scans", lang))
            Feature("speaker.wave.2.fill", L10n.t("premium.feature_voice", lang))
            Feature("person.2.fill", L10n.t("premium.feature_family", lang))
            Text(
                "Configurez la facturation (RevenueCat / Play Billing) pour activer les achats.",
                style = appFont(13), color = ink.secondary, textAlign = TextAlign.Center,
            )
        }
    }
}

@Composable
private fun Feature(symbol: String, label: String) {
    val ink = LocalInk.current
    Row(
        Modifier.fillMaxWidth().inkCard(ink).padding(Ink.Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        Icon(SfSymbols.icon(symbol), null, tint = Ink.Accent, modifier = Modifier.size(24.dp))
        Text(label, style = appFont(16, minFloor = true), color = ink.foreground, modifier = Modifier.weight(1f))
        Icon(SfSymbols.icon("checkmark.circle.fill"), null, tint = Ink.Accent, modifier = Modifier.size(20.dp))
    }
}
