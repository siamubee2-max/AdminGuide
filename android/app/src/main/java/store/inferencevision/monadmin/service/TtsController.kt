package store.inferencevision.monadmin.service

import android.content.Context
import android.speech.tts.TextToSpeech
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.platform.LocalContext
import java.util.Locale

/**
 * Text-to-speech reader. Android analogue of the iOS `AVSpeechSynthesizer` used
 * in the document detail / voice screens (fr-FR, slow senior-friendly rate).
 */
class TtsController(context: Context) {
    private var tts: TextToSpeech? = null
    var isSpeaking by mutableStateOf(false)
        private set

    init {
        tts = TextToSpeech(context.applicationContext) { status ->
            if (status == TextToSpeech.SUCCESS) {
                tts?.language = Locale.FRANCE
                tts?.setSpeechRate(0.85f)
            }
        }
    }

    fun toggle(text: String) {
        if (isSpeaking) stop() else speak(text)
    }

    fun speak(text: String) {
        tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "l99.read")
        isSpeaking = true
    }

    fun stop() {
        tts?.stop()
        isSpeaking = false
    }

    fun shutdown() {
        tts?.stop(); tts?.shutdown(); tts = null
    }
}

/** Remembers a [TtsController] tied to the composition lifecycle. */
@Composable
fun rememberTts(): TtsController {
    val context = LocalContext.current
    val controller = remember { TtsController(context) }
    DisposableEffect(Unit) { onDispose { controller.shutdown() } }
    return controller
}
