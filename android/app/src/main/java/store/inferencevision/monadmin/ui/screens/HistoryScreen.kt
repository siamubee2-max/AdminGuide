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
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.design.Ink
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.design.inkCard
import store.inferencevision.monadmin.l10n.L10n
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** History sheet. Port of iOS `HistoryView`. */
@Composable
fun HistoryScreen(env: AppEnvironment) {
    val ink = LocalInk.current
    val lang = env.settings.language
    val actions = env.history.actions

    Column(Modifier.fillMaxSize().padding(horizontal = Ink.Spacing.lg)) {
        Row(Modifier.fillMaxWidth().padding(vertical = Ink.Spacing.sm)) {
            Text(
                L10n.t("history.clear", lang),
                style = appFont(15, FontWeight.SemiBold),
                color = Ink.Destructive,
                modifier = Modifier.clickable { env.launch { env.history.clear() } },
            )
        }
        if (actions.isEmpty()) {
            store.inferencevision.monadmin.design.EmptyState(L10n.t("history.empty", lang), "clock.fill")
        } else {
            LazyColumn(verticalArrangement = Arrangement.spacedBy(Ink.Spacing.sm)) {
                items(actions, key = { it.id }) { a ->
                    Column(Modifier.fillMaxWidth().inkCard(ink).padding(Ink.Spacing.md)) {
                        Text(a.title, style = appFont(17, FontWeight.SemiBold), color = ink.foreground)
                        a.description?.let { Text(it, style = appFont(15), color = ink.secondary) }
                        Text(relativeDate(a.timestamp), style = appFont(13), color = ink.secondary)
                    }
                }
            }
        }
    }
}

private fun relativeDate(epochMs: Long): String =
    SimpleDateFormat("d MMM yyyy, HH:mm", Locale.FRANCE).format(Date(epochMs))
