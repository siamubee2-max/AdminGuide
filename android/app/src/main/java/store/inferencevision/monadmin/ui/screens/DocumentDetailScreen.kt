package store.inferencevision.monadmin.ui.screens

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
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
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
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
import store.inferencevision.monadmin.model.AdminDocument
import store.inferencevision.monadmin.model.HistoryActionType
import store.inferencevision.monadmin.service.NotificationService
import store.inferencevision.monadmin.service.rememberTts
import store.inferencevision.monadmin.ui.components.UrgenceBadge

/** Document detail sheet. Port of iOS `DocumentDetailView`. */
@Composable
fun DocumentDetailScreen(env: AppEnvironment, document: AdminDocument) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val tts = rememberTts()

    var showDelete by remember { mutableStateOf(false) }
    var showReminder by remember { mutableStateOf(false) }
    var showTemplates by remember { mutableStateOf(false) }
    var showShare by remember { mutableStateOf(false) }

    // Log a view action on first composition.
    remember { scope.launch { env.history.log(HistoryActionType.VIEW, "Document consulté", desc = document.titre, document = document) }; 0 }

    val shareText = buildShareText(document)

    Column(
        Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.lg),
    ) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            UrgenceBadge(document.urgence, lang)
            Text(document.dateAjout, style = appFont(13), color = ink.secondary,
                modifier = Modifier.weight(1f), textAlign = androidx.compose.ui.text.style.TextAlign.End)
        }
        Text(document.titre, style = appFont(27, FontWeight.Bold), color = ink.foreground)
        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
            Icon(SfSymbols.icon("building.2"), null, tint = ink.secondary, modifier = Modifier.size(18.dp))
            Text(document.organisme, style = appFont(16, minFloor = true), color = ink.secondary)
        }

        if (document.montant != null || document.dateLimite != null) {
            Row(horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
                document.montant?.let { MetaChip("eurosign.circle.fill", it, Ink.Amber) }
                document.dateLimite?.let { MetaChip("calendar.badge.exclamationmark", it, Ink.Destructive) }
            }
        }

        InfoCard(L10n.t("doc.explanation", lang), "text.book.closed.fill", document.explication)
        InfoCard(L10n.t("doc.recommended_action", lang), "checkmark.circle.fill", document.action)

        // Action bar
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
            TinyButton(if (tts.isSpeaking) "stop.circle.fill" else "speaker.wave.2.fill",
                if (tts.isSpeaking) L10n.t("voice.stop", lang) else L10n.t("result.read", lang)) {
                tts.toggle("${document.titre}. ${document.explication}. ${document.action}")
            }
            TinyButton("doc.on.doc.fill", L10n.t("common.copy", lang)) { copyToClipboard(context, shareText) }
            TinyButton("square.and.arrow.up.fill", L10n.t("common.share", lang)) { shareTextIntent(context, shareText) }
            if (document.dateLimite != null) {
                TinyButton("bell.fill", L10n.t("result.reminder", lang), tint = Ink.Amber) { showReminder = true }
            }
        }

        // Secondary actions
        SecondaryButton(L10n.t("result.templates", lang), "pencil.and.list.clipboard") { showTemplates = true }
        if (env.premium.tier.isFamily) {
            SecondaryButton(L10n.t("result.share_family", lang), "person.2.fill") { showShare = true }
        }
        SecondaryButton(L10n.t("common.delete", lang), "trash", tint = Ink.Destructive) { showDelete = true }
    }

    if (showDelete) {
        AlertDialog(
            onDismissRequest = { showDelete = false },
            title = { Text(L10n.t("doc.delete_title", lang)) },
            text = { Text(L10n.t("doc.delete_irreversible", lang)) },
            confirmButton = {
                TextButton(onClick = {
                    showDelete = false
                    scope.launch { env.documents.remove(document.id); env.router.dismissSheet() }
                }) { Text(L10n.t("common.delete", lang), color = Ink.Destructive) }
            },
            dismissButton = { TextButton(onClick = { showDelete = false }) { Text(L10n.t("common.cancel", lang)) } },
        )
    }

    if (showReminder) {
        AlertDialog(
            onDismissRequest = { showReminder = false },
            title = { Text(L10n.t("doc.reminder_schedule_title", lang)) },
            text = {
                Column {
                    listOf(
                        L10n.t("doc.reminder_day_before", lang) to 1,
                        L10n.t("doc.reminder_3days", lang) to 3,
                        L10n.t("doc.reminder_1week", lang) to 7,
                    ).forEach { (label, days) ->
                        Text(label, style = appFont(17), modifier = Modifier.fillMaxWidth().clickable {
                            NotificationService.scheduleReminder(context, document, days)
                            scope.launch { env.history.log(HistoryActionType.REMINDER_SET, L10n.t("doc.reminder_scheduled", lang), desc = document.titre, document = document) }
                            showReminder = false
                        }.padding(vertical = 12.dp))
                    }
                }
            },
            confirmButton = {},
            dismissButton = { TextButton(onClick = { showReminder = false }) { Text(L10n.t("common.cancel", lang)) } },
        )
    }

    if (showTemplates) {
        ResponseTemplatesOverlay(env, document) { showTemplates = false }
    }
    if (showShare) {
        ShareDocumentOverlay(env, document) { showShare = false }
    }
}

private fun buildShareText(doc: AdminDocument): String {
    val parts = mutableListOf(doc.organisme, doc.titre)
    doc.dateLimite?.let { parts.add("Échéance: $it") }
    doc.montant?.let { parts.add("Montant: $it") }
    parts.add(doc.explication)
    parts.add("Action : ${doc.action}")
    return parts.joinToString("\n\n")
}

@Composable
private fun MetaChip(symbol: String, value: String, color: Color) {
    Row(
        Modifier.background(color.copy(alpha = 0.12f), RoundedCornerShape(Ink.Radius.tile)).padding(horizontal = 14.dp, vertical = 10.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(SfSymbols.icon(symbol), null, tint = color, modifier = Modifier.size(18.dp))
        Text(value, style = appFont(15, FontWeight.SemiBold), color = color)
    }
}

@Composable
private fun InfoCard(title: String, symbol: String, body: String) {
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

@Composable
private fun androidx.compose.foundation.layout.RowScope.TinyButton(symbol: String, label: String, tint: Color = Ink.Accent, onClick: () -> Unit) {
    val ink = LocalInk.current
    Column(
        Modifier.weight(1f).inkCard(ink).clickable(onClick = onClick).padding(vertical = 12.dp),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(4.dp),
    ) {
        Icon(SfSymbols.icon(symbol), null, tint = tint, modifier = Modifier.size(22.dp))
        Text(label, style = appFont(12), color = ink.secondary)
    }
}

@Composable
private fun SecondaryButton(label: String, symbol: String, tint: Color = LocalInk.current.foreground, onClick: () -> Unit) {
    val ink = LocalInk.current
    Row(
        Modifier.fillMaxWidth().inkCard(ink).clickable(onClick = onClick).padding(Ink.Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm),
    ) {
        Icon(SfSymbols.icon(symbol), null, tint = tint, modifier = Modifier.size(20.dp))
        Text(label, style = appFont(16, FontWeight.Medium), color = tint)
    }
}

private fun copyToClipboard(context: Context, text: String) {
    val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
    cm.setPrimaryClip(ClipData.newPlainText("AdminGuide", text))
}

private fun shareTextIntent(context: Context, text: String) {
    val intent = Intent(Intent.ACTION_SEND).apply {
        type = "text/plain"
        putExtra(Intent.EXTRA_TEXT, text)
    }
    context.startActivity(Intent.createChooser(intent, null))
}
