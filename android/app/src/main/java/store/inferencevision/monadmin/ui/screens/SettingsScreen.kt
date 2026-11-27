package store.inferencevision.monadmin.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Switch
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.data.AppSheet
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.model.AppLanguage
import store.inferencevision.monadmin.model.FontSizeSetting

/** Settings sheet. Port of iOS `SettingsView`. */
@Composable
fun SettingsScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val s = env.settings
    val lang = s.language

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.lg),
    ) {
        // Profile
        Group(L10n.t("settings.profile", lang)) {
            Field(s.profile.prenom, L10n.t("common.firstname", lang)) { s.profile = s.profile.copy(prenom = it) }
            Field(s.profile.nom, L10n.t("settings.lastname", lang)) { s.profile = s.profile.copy(nom = it) }
            Field(s.profile.telephone, L10n.t("settings.phone", lang)) { s.profile = s.profile.copy(telephone = it) }
            Field(s.profile.adresse, L10n.t("settings.address", lang)) { s.profile = s.profile.copy(adresse = it) }
            SegPicker(L10n.t("settings.language_picker", lang), AppLanguage.entries.map { it to it.displayName }, s.language) { s.setLanguage(it) }
        }

        // Display
        Group(L10n.t("settings.display", lang)) {
            SegPicker(L10n.t("settings.text_size", lang), FontSizeSetting.entries.map { it to it.localizedLabel(lang) }, s.fontSize) { s.fontSize = it }
            ToggleRow(L10n.t("settings.dark_mode", lang), s.modeSombre) { s.modeSombre = it }
            ToggleRow(L10n.t("settings.high_contrast", lang), s.contrasteEleve) { s.contrasteEleve = it }
            ToggleRow(L10n.t("settings.notifications", lang), s.notificationsActives) { s.notificationsActives = it }
        }

        // About
        Group(L10n.t("settings.about", lang)) {
            LinkRow(L10n.t("settings.faq", lang)) { env.router.present(AppSheet.Faq) }
            LinkRow(L10n.t("settings.privacy", lang)) { env.router.present(AppSheet.Confidentialite) }
            LinkRow(L10n.t("settings.cgu", lang)) { env.router.present(AppSheet.Cgu) }
            LinkRow(L10n.t("settings.trust_security", lang)) { env.router.present(AppSheet.Confiance) }
            LinkRow(L10n.t("settings.pro_offer", lang)) { env.router.present(AppSheet.ProB2B) }
        }

        LinkRow(L10n.t("settings.reset_onboarding", lang), tint = Ink.Destructive) {
            s.onboardingComplete = false
            env.launch { s.persist() }
            env.router.dismissSheet()
        }
    }

    // Persist on leaving the sheet.
    androidx.compose.runtime.DisposableEffect(Unit) {
        onDispose { env.launch { s.persist() } }
    }
}

@Composable
private fun Group(title: String, content: @Composable () -> Unit) {
    val ink = LocalInk.current
    Column(verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
        Text(title.uppercase(), style = appFont(13, FontWeight.SemiBold), color = ink.secondary)
        content()
    }
}

@Composable
private fun Field(value: String, label: String, onChange: (String) -> Unit) {
    OutlinedTextField(
        value = value, onValueChange = onChange,
        label = { Text(label) }, singleLine = true,
        modifier = Modifier.fillMaxWidth(),
    )
}

@Composable
private fun ToggleRow(label: String, checked: Boolean, onChange: (Boolean) -> Unit) {
    val ink = LocalInk.current
    Row(
        Modifier.fillMaxWidth().inkCard(ink).padding(Ink.Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, style = appFont(16, minFloor = true), color = ink.foreground, modifier = Modifier.weight(1f))
        Switch(checked = checked, onCheckedChange = onChange)
    }
}

@Composable
private fun <T> SegPicker(label: String, options: List<Pair<T, String>>, selected: T, onSelect: (T) -> Unit) {
    val ink = LocalInk.current
    Column(Modifier.fillMaxWidth().inkCard(ink).padding(Ink.Spacing.md), verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
        Text(label, style = appFont(14, FontWeight.Medium), color = ink.secondary)
        Row(horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
            options.forEach { (value, title) ->
                val isSel = value == selected
                Text(
                    title, style = appFont(14, FontWeight.Medium),
                    color = if (isSel) ink.paper else ink.secondary,
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (isSel) ink.foreground else ink.tile)
                        .clickable { onSelect(value) }
                        .padding(horizontal = 12.dp, vertical = 8.dp),
                )
            }
        }
    }
}

@Composable
private fun LinkRow(label: String, tint: Color = LocalInk.current.foreground, onClick: () -> Unit) {
    val ink = LocalInk.current
    Row(
        Modifier.fillMaxWidth().inkCard(ink).clickable(onClick = onClick).padding(Ink.Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(label, style = appFont(16, minFloor = true), color = tint, modifier = Modifier.weight(1f))
        Icon(SfSymbols.icon("chevron.right"), null, tint = ink.secondary, modifier = Modifier.size(20.dp))
    }
}
