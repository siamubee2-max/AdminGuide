package store.inferencevision.monadmin.ui.screens

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.Image
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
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
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.asImageBitmap
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.data.AppSheet
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.InkPrimaryButton
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.service.AIService
import java.io.File
import java.io.FileOutputStream
import java.util.UUID

/** Scanner tab. Port of iOS `ScannerView`. */
@Composable
fun ScannerScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val context = LocalContext.current
    val scope = rememberCoroutineScope()

    var captured by remember { mutableStateOf<Bitmap?>(null) }
    var analyzing by remember { mutableStateOf(false) }
    var error by remember { mutableStateOf<String?>(null) }

    fun persistAndAnalyze(bitmap: Bitmap) {
        captured = bitmap
        error = null
        val path = runCatching {
            val dir = File(context.cacheDir, "scans").apply { mkdirs() }
            val file = File(dir, "scan-${UUID.randomUUID()}.jpg")
            FileOutputStream(file).use { bitmap.compress(Bitmap.CompressFormat.JPEG, 85, it) }
            file.absolutePath
        }.getOrNull()

        scope.launch {
            if (!env.usage.consume(env.premium.tier)) {
                env.router.present(AppSheet.Premium)
                return@launch
            }
            analyzing = true
            runCatching { AIService.analyze(bitmap, lang) }
                .onSuccess { result ->
                    analyzing = false
                    env.router.present(AppSheet.Analysis(result, path))
                }
                .onFailure {
                    analyzing = false
                    error = "Impossible d'analyser le document."
                }
        }
    }

    val cameraLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.TakePicturePreview(),
    ) { bitmap -> bitmap?.let { persistAndAnalyze(it) } }

    val galleryLauncher = rememberLauncherForActivityResult(
        ActivityResultContracts.PickVisualMedia(),
    ) { uri ->
        uri?.let {
            runCatching {
                context.contentResolver.openInputStream(it)?.use { stream ->
                    BitmapFactory.decodeStream(stream)
                }
            }.getOrNull()?.let(::persistAndAnalyze)
        }
    }

    Column(
        Modifier
            .fillMaxWidth()
            .verticalScroll(rememberScrollState())
            .padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.lg),
    ) {
        // Instruction card
        Row(
            Modifier.fillMaxWidth().inkCard(ink).padding(Ink.Spacing.md),
            verticalAlignment = Alignment.CenterVertically,
            horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
        ) {
            Icon(SfSymbols.icon("lightbulb.fill"), null, tint = Ink.Accent, modifier = Modifier.size(24.dp))
            Text(L10n.t("scanner.hint", lang), style = appFont(16, minFloor = true), color = ink.foreground)
        }

        captured?.let {
            Image(
                it.asImageBitmap(),
                contentDescription = null,
                modifier = Modifier.fillMaxWidth().height(220.dp).clip(RoundedCornerShape(Ink.Radius.card)),
            )
        }

        if (analyzing) {
            Row(
                Modifier.fillMaxWidth(),
                horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm, Alignment.CenterHorizontally),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                CircularProgressIndicator(color = Ink.Accent, modifier = Modifier.size(22.dp))
                Text(L10n.t("common.loading", lang), style = appFont(16, minFloor = true), color = ink.secondary)
            }
        }

        error?.let {
            Text(it, style = appFont(16, minFloor = true), color = Ink.Destructive,
                textAlign = TextAlign.Center, modifier = Modifier.fillMaxWidth())
        }

        InkPrimaryButton(
            title = L10n.t("scanner.camera", lang),
            leadingIcon = "camera.fill",
            trailingIcon = null,
        ) {
            if (env.usage.canScan(env.premium.tier)) cameraLauncher.launch(null)
            else env.router.present(AppSheet.Premium)
        }

        OutlinedButton(
            onClick = {
                galleryLauncher.launch(
                    androidx.activity.result.PickVisualMediaRequest(
                        ActivityResultContracts.PickVisualMedia.ImageOnly,
                    ),
                )
            },
            modifier = Modifier.fillMaxWidth().height(56.dp),
        ) {
            Icon(SfSymbols.icon("photo.on.rectangle"), null, tint = Ink.Accent, modifier = Modifier.size(20.dp))
            Text("  " + L10n.t("scanner.gallery", lang), style = appFont(17, FontWeight.SemiBold), color = Ink.Accent)
        }
    }
}
