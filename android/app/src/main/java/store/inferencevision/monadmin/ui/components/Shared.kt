package store.inferencevision.monadmin.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import store.inferencevision.monadmin.design.LocalInk
import store.inferencevision.monadmin.design.SfSymbols
import store.inferencevision.monadmin.design.appFont
import store.inferencevision.monadmin.model.AppLanguage
import store.inferencevision.monadmin.model.DocumentCategory
import store.inferencevision.monadmin.model.UrgenceLevel

/** Category → SF Symbol name (kept identical to iOS `DocumentCategory.symbolName`). */
fun DocumentCategory.symbol(): String = when (this) {
    DocumentCategory.TOUS -> "tray.full.fill"
    DocumentCategory.SANTE -> "cross.case.fill"
    DocumentCategory.ENERGIE -> "bolt.fill"
    DocumentCategory.PENSION -> "person.fill"
    DocumentCategory.BANQUE -> "building.columns.fill"
    DocumentCategory.IMPOTS -> "chart.bar.doc.horizontal.fill"
    DocumentCategory.ASSURANCE -> "house.fill"
    DocumentCategory.JURIDIQUE -> "scale.3d"
    DocumentCategory.MEDICAL -> "stethoscope"
}

/** Urgence → SF Symbol name (identical to iOS `UrgenceLevel.symbolName`). */
fun UrgenceLevel.symbol(): String = when (this) {
    UrgenceLevel.VERT -> "checkmark.circle.fill"
    UrgenceLevel.ORANGE -> "clock.fill"
    UrgenceLevel.ROUGE -> "exclamationmark.triangle.fill"
}

/** Coloured urgency pill. Port of iOS `UrgenceBadge`. */
@Composable
fun UrgenceBadge(level: UrgenceLevel, language: AppLanguage, modifier: Modifier = Modifier) {
    val color = level.color()
    Row(
        modifier
            .background(color.copy(alpha = 0.13f), RoundedCornerShape(10.dp))
            .padding(horizontal = 12.dp, vertical = 8.dp),
        verticalAlignment = Alignment.CenterVertically,
        horizontalArrangement = Arrangement.spacedBy(6.dp),
    ) {
        Icon(SfSymbols.icon(level.symbol()), null, tint = color, modifier = Modifier.size(16.dp))
        Text(
            level.localizedLabel(language),
            style = appFont(14, FontWeight.SemiBold),
            color = color,
        )
    }
}

/** A left-aligned section header label. */
@Composable
fun SectionHeader(text: String, modifier: Modifier = Modifier) {
    val ink = LocalInk.current
    Text(
        text,
        style = appFont(18, FontWeight.SemiBold),
        color = ink.foreground,
        modifier = modifier,
    )
}
