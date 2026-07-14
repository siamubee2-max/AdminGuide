package store.inferencevision.monadmin.ui.screens

import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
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
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowBack
import androidx.compose.material.icons.filled.Close
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.Scaffold
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.material3.TopAppBar
import androidx.compose.material3.TopAppBarDefaults
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.launch
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.IconTile
import store.inferencevision.monadmin.design.InkPrimaryButton
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.model.AdminDocument
import store.inferencevision.monadmin.model.HistoryActionType
import store.inferencevision.monadmin.service.AIService
import store.inferencevision.monadmin.service.ResponseTemplate

/** Response-template picker + preview. Port of iOS `ResponseTemplatesView`. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ResponseTemplatesOverlay(env: AppEnvironment, document: AdminDocument, onClose: () -> Unit) {
    val ink = LocalInk.current
    val templates = remember { AIService.generateTemplates(document, env.settings.profile) }
    var selected by remember { mutableStateOf<ResponseTemplate?>(null) }

    Surface(Modifier.fillMaxSize(), color = ink.paper) {
        Scaffold(
            containerColor = ink.paper,
            topBar = {
                TopAppBar(
                    title = { Text(selected?.label ?: "Modèles de réponse", style = appFont(18, FontWeight.SemiBold)) },
                    navigationIcon = {
                        IconButton(onClick = { if (selected != null) selected = null else onClose() }) {
                            Icon(
                                if (selected != null) Icons.AutoMirrored.Filled.ArrowBack else Icons.Filled.Close,
                                contentDescription = null,
                            )
                        }
                    },
                    colors = TopAppBarDefaults.topAppBarColors(containerColor = ink.paper, titleContentColor = ink.foreground, navigationIconContentColor = ink.foreground),
                )
            },
        ) { padding ->
            val sel = selected
            if (sel == null) {
                Column(
                    Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg),
                    verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm),
                ) {
                    Text("Choisissez un modèle adapté à votre situation", style = appFont(17, minFloor = true), color = ink.secondary)
                    templates.forEach { t ->
                        Row(
                            Modifier.fillMaxWidth().inkCard(ink).clickable { selected = t }.padding(Ink.Spacing.md),
                            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
                        ) {
                            IconTile(t.symbolName, Ink.Accent, tileSize = 46)
                            Column(Modifier.weight(1f)) {
                                Text(t.label, style = appFont(17, FontWeight.SemiBold), color = ink.foreground)
                                Text(t.description, style = appFont(15), color = ink.secondary)
                            }
                            Icon(SfSymbols.icon("chevron.right"), null, tint = ink.secondary, modifier = Modifier.size(20.dp))
                        }
                    }
                }
            } else {
                TemplatePreview(Modifier.padding(padding), sel)
            }
        }
    }
}

@Composable
private fun TemplatePreview(modifier: Modifier, template: ResponseTemplate) {
    val ink = LocalInk.current
    val context = LocalContext.current
    var copied by remember { mutableStateOf(false) }
    Column(
        modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg),
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        Text(template.description, style = appFont(15), color = ink.secondary)
        Text("OBJET", style = appFont(12, FontWeight.SemiBold), color = ink.secondary)
        Text(template.subject, style = appFont(17, FontWeight.Medium), color = ink.foreground)
        Text("CONTENU", style = appFont(12, FontWeight.SemiBold), color = ink.secondary)
        Text(template.body, style = appFont(16, minFloor = true), color = ink.foreground)
        Row(
            Modifier.fillMaxWidth().background(Ink.AccentTint, RoundedCornerShape(Ink.Radius.card)).padding(Ink.Spacing.md),
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm),
        ) {
            Icon(SfSymbols.icon("lightbulb.fill"), null, tint = Ink.Accent, modifier = Modifier.size(18.dp))
            Text("Personnalisez les parties entre crochets [ ] avant d'envoyer.", style = appFont(14), color = ink.foreground)
        }
        InkPrimaryButton(if (copied) "Copié !" else "Copier la réponse", trailingIcon = null) {
            val cm = context.getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
            cm.setPrimaryClip(ClipData.newPlainText("AdminGuide", "Objet : ${template.subject}\n\n${template.body}"))
            copied = true
        }
    }
}

/** Share a document with selected family members. Port of iOS `ShareDocumentView`. */
@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ShareDocumentOverlay(env: AppEnvironment, document: AdminDocument, onClose: () -> Unit) {
    val ink = LocalInk.current
    val scope = rememberCoroutineScope()
    val selected = remember { mutableStateListOf<String>() }
    var message by remember { mutableStateOf("") }
    var done by remember { mutableStateOf(false) }

    Surface(Modifier.fillMaxSize(), color = ink.paper) {
        Scaffold(
            containerColor = ink.paper,
            topBar = {
                TopAppBar(
                    title = { Text("Partager avec la famille", style = appFont(18, FontWeight.SemiBold)) },
                    navigationIcon = { IconButton(onClick = onClose) { Icon(Icons.Filled.Close, null) } },
                    colors = TopAppBarDefaults.topAppBarColors(containerColor = ink.paper, titleContentColor = ink.foreground, navigationIconContentColor = ink.foreground),
                )
            },
        ) { padding ->
            if (env.family.members.isEmpty()) {
                store.inferencevision.monadmin.design.EmptyState(
                    "Ajoutez des membres depuis l'écran Famille pour pouvoir partager des documents.", "person.2.fill",
                    Modifier.padding(padding),
                )
            } else {
                Column(
                    Modifier.fillMaxSize().padding(padding).verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg),
                    verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm),
                ) {
                    Text("Membres", style = appFont(14, FontWeight.SemiBold), color = ink.secondary)
                    env.family.members.forEach { m ->
                        val isSel = selected.contains(m.id)
                        Row(
                            Modifier.fillMaxWidth().inkCard(ink).clickable {
                                if (isSel) selected.remove(m.id) else selected.add(m.id)
                            }.padding(Ink.Spacing.md),
                            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
                        ) {
                            IconTile(m.avatarSymbol, Ink.Accent, tileSize = 40)
                            Text(m.prenom, style = appFont(17), color = ink.foreground, modifier = Modifier.weight(1f))
                            Icon(SfSymbols.icon(if (isSel) "checkmark.circle.fill" else "circle"), null,
                                tint = if (isSel) Ink.Accent else ink.secondary, modifier = Modifier.size(22.dp))
                        }
                    }
                    androidx.compose.material3.OutlinedTextField(
                        value = message, onValueChange = { message = it },
                        placeholder = { Text("Ex : Voici le document important…", color = ink.secondary) },
                        modifier = Modifier.fillMaxWidth(), minLines = 3,
                    )
                    if (done) {
                        Text("Document partagé avec succès", style = appFont(16, minFloor = true), color = Ink.Success)
                    } else {
                        InkPrimaryButton("Partager (${selected.size} membre(s))", enabled = selected.isNotEmpty(), trailingIcon = null) {
                            env.family.shareDocument(document.id, selected.toList(), message.ifBlank { null })
                            scope.launch { env.history.log(HistoryActionType.SHARE, "Document partagé", desc = document.titre, document = document) }
                            done = true
                        }
                    }
                }
            }
        }
    }
}
