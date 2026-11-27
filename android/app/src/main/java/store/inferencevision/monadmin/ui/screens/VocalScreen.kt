package store.inferencevision.monadmin.ui.screens

import android.Manifest
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.data.AppSheet
import store.inferencevision.monadmin.data.MainTab
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.model.HistoryActionType
import store.inferencevision.monadmin.service.AIService
import store.inferencevision.monadmin.service.SpeechController
import store.inferencevision.monadmin.service.VoiceNavigation

/** Voice-mode sheet. Port of iOS `VocalView`. */
@Composable
fun VocalScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val context = LocalContext.current
    val speech = remember { SpeechController(context) }

    var listening by remember { mutableStateOf(false) }
    var transcript by remember { mutableStateOf("") }
    var response by remember { mutableStateOf("Appuyez sur le micro et parlez.") }

    fun processTranscript() {
        val trimmed = transcript.trim()
        if (trimmed.isEmpty()) { response = L10n.t("voice.nothing_heard", lang); return }
        val result = AIService.processVoiceCommand(trimmed, env.documents.documents.size, lang)
        response = result.response
        env.launch { env.history.log(HistoryActionType.VOICE_QUERY, "Commande vocale", desc = trimmed) }
        when (result.navigation) {
            VoiceNavigation.OPEN_SCANNER -> { env.router.selectedTab = MainTab.SCANNER; env.router.dismissSheet() }
            VoiceNavigation.OPEN_LAST_DOCUMENT -> env.documents.documents.firstOrNull()?.let { env.router.present(AppSheet.Result(it)) }
            null -> {}
        }
    }

    fun startListening() {
        transcript = ""
        response = L10n.t("voice.listening", lang)
        listening = true
        speech.start(
            onPartial = { transcript = it },
            onError = { response = L10n.t("voice.unavailable", lang); listening = false },
        )
    }

    fun stopListening() {
        speech.stop()
        listening = false
        processTranscript()
    }

    val permission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) startListening() else response = L10n.t("voice.permission", lang)
    }

    DisposableEffect(Unit) { onDispose { speech.stop() } }

    Column(
        Modifier.fillMaxSize().padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.lg),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Text(L10n.t("voice.title", lang), style = appFont(28, FontWeight.Bold), color = ink.foreground)
        Column(Modifier.fillMaxWidth().inkCard(ink).padding(Ink.Spacing.lg), horizontalAlignment = Alignment.CenterHorizontally) {
            Text(response, style = appFont(20, minFloor = true), color = ink.foreground, textAlign = TextAlign.Center)
        }
        if (transcript.isNotEmpty()) {
            Text("« $transcript »", style = appFont(14), color = ink.secondary)
        }
        Icon(
            SfSymbols.icon(if (listening) "stop.circle.fill" else "mic.circle.fill"),
            contentDescription = if (listening) L10n.t("voice.stop", lang) else L10n.t("voice.speak", lang),
            tint = if (listening) Ink.Destructive else Ink.Accent,
            modifier = Modifier
                .padding(Ink.Spacing.lg)
                .size(96.dp)
                .clickable {
                    if (listening) stopListening()
                    else permission.launch(Manifest.permission.RECORD_AUDIO)
                },
        )
    }
}
