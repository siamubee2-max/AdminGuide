package store.inferencevision.monadmin.design

import androidx.compose.foundation.BorderStroke
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp

/**
 * Dynamic-Type-aware text style, the Android analogue of iOS `.appFont(...)`.
 * Multiplies the base point size by the in-app font scale, keeping a 16sp floor
 * for body text (senior accessibility). Sizes map pt → sp 1:1.
 */
@Composable
fun appFont(
    size: Int,
    weight: FontWeight = FontWeight.Normal,
    minFloor: Boolean = false,
): TextStyle {
    val scale = LocalFontScale.current
    val scaled = size * scale
    val finalSize = if (minFloor) maxOf(16f, scaled) else scaled
    return TextStyle(fontSize = finalSize.sp, fontWeight = weight)
}

private val CardShape = RoundedCornerShape(Ink.Radius.card)

/** Standard ink surface card: surface bg, hairline (or 2px ink) border, rounded. */
fun Modifier.inkCard(colors: InkColors, emphasized: Boolean = false): Modifier =
    this
        .clip(CardShape)
        .background(colors.surface, CardShape)
        .border(
            BorderStroke(
                if (emphasized) 2.dp else 1.dp,
                if (emphasized) colors.foreground else colors.hairline,
            ),
            CardShape,
        )

/**
 * Primary call-to-action — filled with the foreground ink colour (inverts in
 * dark mode), text/icon in paper. Port of iOS `InkPrimaryButton`.
 */
@Composable
fun InkPrimaryButton(
    title: String,
    modifier: Modifier = Modifier,
    leadingIcon: String? = null,
    trailingIcon: String? = "arrow.right",
    enabled: Boolean = true,
    onClick: () -> Unit,
) {
    val ink = LocalInk.current
    val shape = RoundedCornerShape(Ink.Radius.button)
    Surface(
        onClick = { if (enabled) onClick() },
        enabled = enabled,
        shape = shape,
        color = ink.foreground,
        contentColor = ink.paper,
        modifier = modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 60.dp)
            .alpha(if (enabled) 1f else 0.35f),
    ) {
        Row(
            Modifier.padding(horizontal = 16.dp, vertical = 14.dp),
            horizontalArrangement = Arrangement.spacedBy(8.dp, Alignment.CenterHorizontally),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            leadingIcon?.let { Icon(SfSymbols.icon(it), null, Modifier.size(20.dp)) }
            Text(title, style = appFont(17, FontWeight.SemiBold))
            trailingIcon?.let { Icon(SfSymbols.icon(it), null, Modifier.size(20.dp)) }
        }
    }
}

/** Shared ink text field used across onboarding/settings. Port of iOS `InkField`. */
@Composable
fun InkField(
    value: String,
    onValueChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
) {
    val ink = LocalInk.current
    OutlinedTextField(
        value = value,
        onValueChange = onValueChange,
        placeholder = { Text(placeholder, style = appFont(17), color = ink.secondary) },
        textStyle = appFont(17),
        singleLine = true,
        shape = RoundedCornerShape(Ink.Radius.button),
        colors = OutlinedTextFieldDefaults.colors(
            focusedContainerColor = ink.surface,
            unfocusedContainerColor = ink.surface,
            focusedBorderColor = ink.accent,
            unfocusedBorderColor = ink.accent,
        ),
        modifier = modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = 56.dp),
    )
}

/** A leading square tinted icon tile (used in card rows / quick actions). */
@Composable
fun IconTile(
    symbol: String,
    tint: androidx.compose.ui.graphics.Color,
    modifier: Modifier = Modifier,
    tileSize: Int = 46,
    iconSize: Int = 22,
) {
    Box(
        modifier
            .size(tileSize.dp)
            .clip(RoundedCornerShape(Ink.Radius.tile))
            .background(tint.copy(alpha = 0.14f)),
        contentAlignment = Alignment.Center,
    ) {
        Icon(SfSymbols.icon(symbol), null, tint = tint, modifier = Modifier.size(iconSize.dp))
    }
}

/** Centered secondary/empty-state text. */
@Composable
fun EmptyState(text: String, symbol: String = "tray.full.fill", modifier: Modifier = Modifier) {
    val ink = LocalInk.current
    androidx.compose.foundation.layout.Column(
        modifier.fillMaxWidth().padding(Ink.Spacing.xl),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.spacedBy(Ink.Spacing.md),
    ) {
        Icon(SfSymbols.icon(symbol), null, tint = ink.secondary, modifier = Modifier.size(44.dp))
        Text(text, style = appFont(16, minFloor = true), color = ink.secondary, textAlign = TextAlign.Center)
    }
}
