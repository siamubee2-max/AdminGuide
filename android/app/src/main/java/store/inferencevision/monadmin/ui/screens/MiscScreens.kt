package store.inferencevision.monadmin.ui.screens

import android.webkit.WebView
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.foundation.clickable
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
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.viewinterop.AndroidView
import kotlinx.coroutines.launch
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.InkPrimaryButton
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.service.B2BService

/** Which legal page to render. */
enum class LegalPage { PRIVACY, TERMS, FAQ }

/** Privacy / Terms (bundled HTML) or FAQ. Port of iOS `LegalWebView` + `FAQView`. */
@Composable
fun LegalScreen(env: AppEnvironment, page: LegalPage) {
    when (page) {
        LegalPage.PRIVACY -> WebAsset("legal/privacy-policy.html")
        LegalPage.TERMS -> WebAsset("legal/terms-of-use.html")
        LegalPage.FAQ -> FaqList()
    }
}

@Composable
private fun WebAsset(assetPath: String) {
    AndroidView(
        modifier = Modifier.fillMaxSize(),
        factory = { ctx ->
            WebView(ctx).apply {
                settings.javaScriptEnabled = false
                loadUrl("file:///android_asset/$assetPath")
            }
        },
    )
}

@Composable
private fun FaqList() {
    val ink = LocalInk.current
    val items = listOf(
        "Comment scanner un courrier ?" to "Ouvrez l'onglet Scanner, prenez une photo ou importez une image. L'IA analyse le document et vous explique quoi faire.",
        "Mes données sont-elles sécurisées ?" to "Vos documents sont stockés sur votre appareil et synchronisés avec votre compte Supabase si configuré. Consultez la politique de confidentialité.",
        "Comment partager avec ma famille ?" to "L'offre Famille permet d'inviter des proches depuis l'écran Famille.",
    )
    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg), verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
        items.forEach { (q, a) ->
            var open by remember { mutableStateOf(false) }
            Column(Modifier.fillMaxWidth().inkCard(ink).clickable { open = !open }.padding(Ink.Spacing.md)) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Text(q, style = appFont(16, FontWeight.SemiBold), color = ink.foreground, modifier = Modifier.weight(1f))
                    Icon(SfSymbols.icon("chevron.right"), null, tint = ink.secondary, modifier = Modifier.size(18.dp))
                }
                AnimatedVisibility(open) {
                    Text(a, style = appFont(15, minFloor = true), color = ink.secondary, modifier = Modifier.padding(top = Ink.Spacing.sm))
                }
            }
        }
    }
}

/** Trust page. Port of iOS `ConfianceView` (static, French). */
@Composable
fun ConfianceScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val rows = listOf(
        "lock.shield.fill" to "Chiffrement des données en transit (HTTPS)",
        "server.rack" to "Hébergement Supabase (UE possible)",
        "hand.raised.fill" to "Pas de revente de vos courriers",
        "cpu" to "Analyse IA via serveur sécurisé",
    )
    Column(Modifier.fillMaxSize().padding(Ink.Spacing.lg), verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
        rows.forEach { (symbol, label) ->
            Row(Modifier.fillMaxWidth().inkCard(ink).padding(Ink.Spacing.md), verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md)) {
                Icon(SfSymbols.icon(symbol), null, tint = Ink.Accent, modifier = Modifier.size(24.dp))
                Text(label, style = appFont(16, minFloor = true), color = ink.foreground)
            }
        }
    }
}

/** FranceConnect placeholder. Port of iOS `FranceConnectView`. */
@Composable
fun FranceConnectScreen(env: AppEnvironment) {
    store.inferencevision.monadmin.design.EmptyState(
        "Connexion aux services publics — intégration à venir.", "flag.fill",
    )
}

/** B2B "Offre Pro" contact form. Port of iOS `ProB2BView`. */
@Composable
fun ProB2BScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val scope = rememberCoroutineScope()
    var structure by remember { mutableStateOf("") }
    var contact by remember { mutableStateOf("") }
    var email by remember { mutableStateOf("") }
    var phone by remember { mutableStateOf("") }
    var residents by remember { mutableStateOf("") }
    var message by remember { mutableStateOf("") }
    var status by remember { mutableStateOf<String?>(null) }

    Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(Ink.Spacing.lg), verticalArrangement = Arrangement.spacedBy(Ink.Spacing.md)) {
        Text("Votre structure", style = appFont(14, FontWeight.SemiBold), color = ink.secondary)
        OutlinedTextField(structure, { structure = it }, label = { Text("Nom de la structure") }, singleLine = true, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(contact, { contact = it }, label = { Text("Contact") }, singleLine = true, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(email, { email = it }, label = { Text("Email") }, singleLine = true, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(phone, { phone = it }, label = { Text("Téléphone (optionnel)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
        OutlinedTextField(residents, { residents = it }, label = { Text("Nombre de résidents (optionnel)") }, singleLine = true, modifier = Modifier.fillMaxWidth())
        Text("Message", style = appFont(14, FontWeight.SemiBold), color = ink.secondary)
        OutlinedTextField(message, { message = it }, label = { Text("Votre besoin") }, minLines = 4, modifier = Modifier.fillMaxWidth())
        status?.let { Text(it, style = appFont(15), color = ink.secondary) }
        InkPrimaryButton("Envoyer", trailingIcon = null) {
            scope.launch {
                runCatching {
                    B2BService.submitContact(
                        B2BService.ContactRequest(structure, contact, email,
                            phone.ifBlank { null }, residents.ifBlank { null }, message.ifBlank { null }),
                    )
                }.onSuccess { status = it.message ?: "Envoyé." }
                    .onFailure { status = "Envoi impossible. Vérifiez ADMIN_API_BASE_URL." }
            }
        }
    }
}

/** Community article list. Port of iOS `CommunauteView`. */
@Composable
fun CommunauteScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val articles = listOf(
        Triple("1", "Comprendre un avis d'imposition", "Les éléments essentiels à vérifier."),
        Triple("2", "Réagir à une facture d'énergie", "Dates, montants et droits."),
    )
    Column(Modifier.fillMaxSize().padding(Ink.Spacing.lg), verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
        articles.forEach { (id, title, sub) ->
            Column(
                Modifier.fillMaxWidth().inkCard(ink)
                    .clickable { env.router.present(store.inferencevision.monadmin.data.AppSheet.Article(id)) }
                    .padding(Ink.Spacing.md),
            ) {
                Text(title, style = appFont(17, FontWeight.SemiBold), color = ink.foreground)
                Text(sub, style = appFont(15), color = ink.secondary)
            }
        }
    }
}

/** Article placeholder. Port of iOS `ArticleView`. */
@Composable
fun ArticleScreen(env: AppEnvironment, articleID: String) {
    val ink = LocalInk.current
    Column(Modifier.fillMaxSize().padding(Ink.Spacing.lg)) {
        Text("Article $articleID — contenu éditorial à venir.", style = appFont(16, minFloor = true), color = ink.foreground)
    }
}
