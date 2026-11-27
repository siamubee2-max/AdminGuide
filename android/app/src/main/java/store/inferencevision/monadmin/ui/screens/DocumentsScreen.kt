package store.inferencevision.monadmin.ui.screens

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.horizontalScroll
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.data.AppSheet
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.IconTile
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.model.AdminDocument
import store.inferencevision.monadmin.model.DocumentCategory
import store.inferencevision.monadmin.ui.components.UrgenceBadge
import store.inferencevision.monadmin.ui.components.symbol

/** Documents tab. Port of iOS `DocumentsView`. */
@Composable
fun DocumentsScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    var search by remember { mutableStateOf("") }
    var category by remember { mutableStateOf(DocumentCategory.TOUS) }

    val filtered = env.documents.documents.filter { doc ->
        (category == DocumentCategory.TOUS || doc.categorie == category) &&
            (search.isBlank() ||
                doc.titre.contains(search, true) || doc.organisme.contains(search, true))
    }

    Column(Modifier.fillMaxSize().padding(horizontal = Ink.Spacing.lg)) {
        OutlinedTextField(
            value = search,
            onValueChange = { search = it },
            placeholder = { Text(L10n.t("search.placeholder", lang), color = ink.secondary) },
            singleLine = true,
            textStyle = appFont(16, minFloor = true),
            modifier = Modifier.fillMaxWidth().padding(top = Ink.Spacing.md),
            keyboardOptions = KeyboardOptions.Default,
        )

        // Category chips
        Row(
            Modifier
                .fillMaxWidth()
                .horizontalScroll(rememberScrollState())
                .padding(vertical = Ink.Spacing.md),
            horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.sm),
        ) {
            DocumentCategory.entries.forEach { cat ->
                val selected = cat == category
                Text(
                    cat.localizedLabel(lang),
                    style = appFont(15, FontWeight.Medium),
                    color = if (selected) ink.paper else ink.secondary,
                    modifier = Modifier
                        .clip(RoundedCornerShape(999.dp))
                        .background(if (selected) ink.foreground else ink.tile)
                        .clickable { category = cat }
                        .padding(horizontal = 14.dp, vertical = 10.dp),
                )
            }
        }

        if (filtered.isEmpty()) {
            store.inferencevision.monadmin.design.EmptyState(L10n.t("docs.empty", lang), "folder.fill")
        } else {
            LazyColumn(verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
                items(filtered, key = { it.id }) { doc ->
                    DocumentRow(doc, lang) { env.router.present(AppSheet.Result(doc)) }
                }
            }
        }
    }
}

@Composable
private fun DocumentRow(doc: AdminDocument, lang: store.inferencevision.monadmin.model.AppLanguage, onClick: () -> Unit) {
    val ink = LocalInk.current
    Row(
        Modifier
            .fillMaxWidth()
            .inkCard(ink)
            .clickable(onClick = onClick)
            .padding(Ink.Spacing.md),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        IconTile(doc.categorie.symbol(), Ink.Accent, tileSize = 46, iconSize = 22)
        Column(Modifier.weight(1f)) {
            Text(doc.titre, style = appFont(17, FontWeight.Medium), color = ink.foreground, maxLines = 2)
            Text(doc.organisme, style = appFont(14), color = ink.secondary)
        }
        UrgenceBadge(doc.urgence, lang)
    }
}
