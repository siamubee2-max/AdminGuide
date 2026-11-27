package store.inferencevision.monadmin.ui.screens

import androidx.compose.foundation.background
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
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedButton
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.InkPrimaryButton
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.model.AdminDocument
import store.inferencevision.monadmin.model.AnalysisResult
import store.inferencevision.monadmin.model.GeneratedResponse
import store.inferencevision.monadmin.service.AIService
import store.inferencevision.monadmin.ui.components.UrgenceBadge

/** AI analysis result sheet (pre-save). Port of iOS `AnalysisResultView`. */
@Composable
fun AnalysisResultScreen(env: AppEnvironment, result: AnalysisResult, imagePath: String?) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val scope = rememberCoroutineScope()

    var saved by remember { mutableStateOf<AdminDocument?>(null) }
    var generating by remember { mutableStateOf(false) }
    var reply by remember { mutableStateOf<GeneratedResponse?>(null) }

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.lg),
    ) {
        UrgenceBadge(result.urgence, lang)
        Text(result.titre, style = appFont(27, FontWeight.Bold), color = ink.foreground)
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
            Icon(SfSymbols.icon("building.2"), null, tint = ink.secondary, modifier = Modifier.size(18.dp))
            Text(result.organisme, style = appFont(16, minFloor = true), color = ink.secondary)
        }

        if (result.montant != null || result.dateLimite != null) {
            Row(horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
                result.montant?.let { Chip("eurosign.circle.fill", it, Ink.Amber) }
                result.dateLimite?.let { Chip("calendar.badge.exclamationmark", it, Ink.Destructive) }
            }
        }

        Section(L10n.t("result.explain", lang), "text.book.closed.fill", result.explication)
        Section(L10n.t("result.action", lang), "checkmark.circle.fill", result.action)

        reply?.let { r ->
            Section(L10n.t("result.proposed", lang), "envelope.fill", "${r.objet}\n\n${r.corps}\n\n${r.signature}")
        }

        val savedDoc = saved
        if (savedDoc == null) {
            InkPrimaryButton(L10n.t("result.save", lang), leadingIcon = "square.and.arrow.down.fill", trailingIcon = null) {
                scope.launch { saved = env.documents.addFromAnalysis(result, imagePath, env.history) }
            }
        } else {
            InkPrimaryButton("${L10n.t("result.saved", lang)} ✓", leadingIcon = "checkmark.circle.fill", trailingIcon = null) {
                env.router.dismissSheet()
            }
        }

        OutlinedButton(
            onClick = {
                generating = true
                scope.launch {
                    val doc = saved ?: AdminDocument.make(
                        type = result.type, organisme = result.organisme, titre = result.titre,
                        urgence = result.urgence, urgenceLabel = result.urgenceLabel, montant = result.montant,
                        dateLimite = result.dateLimite, explication = result.explication, action = result.action,
                        categorie = result.categorie, imagePath = imagePath, contenuBrut = result.contenuBrut,
                    )
                    reply = runCatching { AIService.generateResponse(doc, env.settings.profile, lang) }.getOrNull()
                    generating = false
                }
            },
            enabled = !generating,
            modifier = Modifier.fillMaxWidth(),
        ) {
            if (generating) {
                CircularProgressIndicator(color = Ink.Accent, modifier = Modifier.size(18.dp))
            } else {
                Icon(SfSymbols.icon("envelope.badge.fill"), null, tint = Ink.Accent, modifier = Modifier.size(20.dp))
                Text("  " + L10n.t("result.generate_ai", lang), style = appFont(16, FontWeight.SemiBold), color = Ink.Accent)
            }
        }
    }
}

@Composable
private fun Chip(symbol: String, value: String, color: Color) {
    Row(
        Modifier.background(color.copy(alpha = 0.12f), RoundedCornerShape(Ink.Radius.tile)).padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(SfSymbols.icon(symbol), null, tint = color, modifier = Modifier.size(18.dp))
        Text(value, style = appFont(15, FontWeight.SemiBold), color = color)
    }
}

@Composable
private fun Section(title: String, symbol: String, body: String) {
    val ink = LocalInk.current
    Column(
        Modifier.fillMaxWidth().inkCard(ink).padding(Ink.Spacing.md),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm),
    ) {
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
            Icon(SfSymbols.icon(symbol), null, tint = Ink.Accent, modifier = Modifier.size(20.dp))
            Text(title, style = appFont(16, FontWeight.SemiBold), color = ink.foreground)
        }
        Text(body, style = appFont(18, minFloor = true), color = ink.foreground)
    }
}
