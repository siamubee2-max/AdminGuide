package store.inferencevision.monadmin.ui.screens

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.material3.AlertDialog
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.material3.TextButton
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.IconTile
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n
import store.inferencevision.monadmin.model.FamilyMember

/** Family sheet. Port of iOS `FamilyView`. */
@Composable
fun FamilyScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    var showAdd by remember { mutableStateOf(false) }
    var newName by remember { mutableStateOf("") }

    Column(Modifier.fillMaxSize().padding(Ink.Spacing.lg), verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
        Text(L10n.t("family.members_section", lang), style = appFont(14, FontWeight.SemiBold), color = ink.secondary)
        if (env.family.members.isEmpty()) {
            store.inferencevision.monadmin.design.EmptyState(L10n.t("family.no_members", lang), "person.2.fill")
        } else {
            LazyColumn(verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm), modifier = Modifier.weight(1f, fill = false)) {
                items(env.family.members, key = { it.id }) { m ->
                    Row(
                        Modifier.fillMaxWidth().inkCard(ink).padding(Ink.Spacing.md),
                        verticalAlignment = Alignment.CenterVertically,
                        horizontalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
                    ) {
                        IconTile(m.avatarSymbol, Ink.Accent, tileSize = 44)
                        Column(Modifier.weight(1f)) {
                            Text(m.prenom, style = appFont(17, FontWeight.SemiBold), color = ink.foreground)
                            Text(m.role.localizedLabel(lang), style = appFont(13), color = ink.secondary)
                        }
                        Text("×", style = appFont(22), color = ink.secondary,
                            modifier = Modifier.clickable { env.launch { env.family.remove(m.id) } })
                    }
                }
            }
        }
        Text(
            L10n.t("family.add_member", lang),
            style = appFont(16, FontWeight.SemiBold),
            color = Ink.Accent,
            modifier = Modifier.fillMaxWidth().inkCard(ink).clickable { showAdd = true }.padding(Ink.Spacing.md),
        )
    }

    if (showAdd) {
        AlertDialog(
            onDismissRequest = { showAdd = false },
            title = { Text(L10n.t("family.new_member", lang)) },
            text = {
                OutlinedTextField(newName, { newName = it }, label = { Text(L10n.t("common.firstname", lang)) }, singleLine = true)
            },
            confirmButton = {
                TextButton(onClick = {
                    if (newName.isNotBlank()) env.launch { env.family.add(FamilyMember(prenom = newName)) }
                    newName = ""; showAdd = false
                }) { Text(L10n.t("common.add", lang)) }
            },
            dismissButton = { TextButton(onClick = { showAdd = false }) { Text(L10n.t("common.cancel", lang)) } },
        )
    }
}
