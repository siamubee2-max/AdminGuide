package store.inferencevision.monadmin.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.weight
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.InkField
import store.inferencevision.monadmin.design.InkPrimaryButton
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.service.LinkingService

private enum class OnbRoute { CHOICE, SENIOR, HELPER, CODE }

/** Onboarding flow. Port of iOS `OnboardingFlowView` + child views. */
@Composable
fun OnboardingFlow(env: AppEnvironment) {
    var route by remember { mutableStateOf(OnbRoute.CHOICE) }
    when (route) {
        OnbRoute.CHOICE -> OnboardingChoice(env, onPick = { route = it })
        OnbRoute.SENIOR -> OnboardingSenior(env)
        OnbRoute.HELPER -> OnboardingHelper(env)
        OnbRoute.CODE -> OnboardingSeniorCode(env)
    }
}

@Composable
private fun OnboardingChoice(env: AppEnvironment, onPick: (OnbRoute) -> Unit) {
    val ink = LocalInk.current
    val lang = env.settings.language
    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.lg),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
            Box(
                Modifier.size(38.dp).clip(RoundedCornerShape(Ink.Radius.tile)).background(ink.foreground),
                contentAlignment = Alignment.Center,
            ) { Icon(SfSymbols.icon("envelope.fill"), null, tint = ink.paper, modifier = Modifier.size(20.dp)) }
            Text("AdminGuide", style = appFont(18, FontWeight.SemiBold), color = ink.foreground)
        }
        Text(L10n.t("onboarding.welcome_short", lang), style = appFont(26, FontWeight.Bold), color = ink.foreground)
        Text(L10n.t("home.subtitle", lang), style = appFont(15), color = ink.secondary)

        ChoiceCard("person.fill", L10n.t("onboarding.role_senior", lang), L10n.t("onboarding.role_senior_sub", lang),
            emphasized = true, badge = L10n.t("onboarding.recommended", lang)) { onPick(OnbRoute.SENIOR) }
        ChoiceCard("person.2.fill", L10n.t("onboarding.role_helper", lang), L10n.t("onboarding.role_helper_sub", lang)) { onPick(OnbRoute.HELPER) }
        ChoiceCard("link", L10n.t("onboarding.role_code", lang), L10n.t("onboarding.role_code_sub", lang)) { onPick(OnbRoute.CODE) }

        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
            Icon(SfSymbols.icon("checkmark.shield.fill"), null, tint = Ink.Accent, modifier = Modifier.size(18.dp))
            Text(L10n.t("onboarding.data_protected", lang), style = appFont(13), color = ink.secondary)
        }
    }
}

@Composable
private fun ChoiceCard(
    symbol: String, title: String, sub: String,
    emphasized: Boolean = false, badge: String? = null, onClick: () -> Unit,
) {
    val ink = LocalInk.current
    Row(
        Modifier.fillMaxWidth().inkCard(ink, emphasized).clickable(onClick = onClick).padding(Ink.Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        store.inferencevision.monadmin.design.IconTile(symbol, if (emphasized) Ink.Accent else ink.secondary, tileSize = 48)
        Column(Modifier.weight(1f)) {
            Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
                Text(title, style = appFont(18, FontWeight.SemiBold), color = ink.foreground)
                if (badge != null) {
                    Text(
                        badge, style = appFont(12, FontWeight.SemiBold), color = ink.paper,
                        modifier = Modifier.clip(RoundedCornerShape(999.dp)).background(Ink.Accent).padding(horizontal = 8.dp, vertical = 2.dp),
                    )
                }
            }
            Text(sub, style = appFont(14), color = ink.secondary)
        }
    }
}

@Composable
private fun OnboardingSenior(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf("") }
    Column(
        Modifier.fillMaxSize().padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        Text(L10n.t("onboarding.your_firstname", lang), style = appFont(18, FontWeight.SemiBold), color = ink.foreground)
        InkField(name, { name = it }, L10n.t("common.firstname", lang))
        Text(L10n.t("onboarding.firstname_optional", lang), style = appFont(13), color = ink.secondary)
        Spacer(Modifier.weight(1f))
        InkPrimaryButton(L10n.t("onboarding.start", lang)) {
            scope.launch { env.settings.completeOnboarding(name) }
        }
    }
}

@Composable
private fun OnboardingHelper(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val scope = rememberCoroutineScope()
    var name by remember { mutableStateOf("") }
    var code by remember { mutableStateOf<String?>(null) }
    var error by remember { mutableStateOf<String?>(null) }
    Column(
        Modifier.fillMaxSize().padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        Text(L10n.t("onboarding.your_firstname", lang), style = appFont(18, FontWeight.SemiBold), color = ink.foreground)
        InkField(name, { name = it }, L10n.t("common.firstname", lang))
        code?.let { c ->
            Column(
                Modifier.fillMaxWidth().clip(RoundedCornerShape(Ink.Radius.card)).background(Ink.AccentTint).padding(Ink.Spacing.md),
                horizontalAlignment = Alignment.CenterHorizontally,
                verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm),
            ) {
                Text(L10n.t("onboarding.code_to_share", lang), style = appFont(14), color = ink.secondary)
                Text(c, style = appFont(30, FontWeight.Bold).copy(fontFamily = FontFamily.Monospace), color = Ink.Accent)
                Text(L10n.t("onboarding.share_code_with_senior", lang), style = appFont(13), color = ink.secondary)
            }
        }
        error?.let { Text(it, style = appFont(14), color = Ink.Destructive) }
        Spacer(Modifier.weight(1f))
        if (code == null) {
            InkPrimaryButton(L10n.t("onboarding.generate_code", lang), enabled = name.isNotBlank(), trailingIcon = null) {
                scope.launch {
                    runCatching { LinkingService.generateCode(name) }
                        .onSuccess { r -> if (r.success && r.code != null) code = r.code else error = L10n.t("onboarding.generate_code_failed", lang) }
                        .onFailure { error = L10n.t("onboarding.generate_code_failed", lang) }
                }
            }
        } else {
            InkPrimaryButton(L10n.t("onboarding.continue", lang)) { scope.launch { env.settings.completeOnboarding(name) } }
        }
    }
}

@Composable
private fun OnboardingSeniorCode(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val scope = rememberCoroutineScope()
    var code by remember { mutableStateOf("") }
    var message by remember { mutableStateOf<String?>(null) }
    Column(
        Modifier.fillMaxSize().padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        Text(L10n.t("onboarding.linking_code", lang), style = appFont(18, FontWeight.SemiBold), color = ink.foreground)
        InkField(code, { code = it.uppercase() }, L10n.t("onboarding.code_6chars", lang))
        message?.let { Text(it, style = appFont(14), color = ink.secondary) }
        Spacer(Modifier.weight(1f))
        InkPrimaryButton(L10n.t("onboarding.validate", lang), enabled = code.isNotBlank()) {
            scope.launch {
                runCatching { LinkingService.validateCode(code) }
                    .onSuccess { r ->
                        if (r.success) {
                            val helper = r.helperName ?: L10n.t("onboarding.your_helper", lang)
                            message = "${L10n.t("onboarding.linked_to", lang)} $helper"
                            env.settings.completeOnboarding("")
                        } else message = L10n.t("onboarding.code_invalid", lang)
                    }
                    .onFailure { message = L10n.t("onboarding.validation_error", lang) }
            }
        }
    }
}
