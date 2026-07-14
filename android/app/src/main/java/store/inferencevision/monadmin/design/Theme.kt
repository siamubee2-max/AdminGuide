package store.inferencevision.monadmin.design

import androidx.compose.foundation.isSystemInDarkTheme
import androidx.compose.material3.MaterialTheme
import androidx.compose.material3.Typography
import androidx.compose.material3.darkColorScheme
import androidx.compose.material3.lightColorScheme
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.runtime.ProvidableCompositionLocal
import androidx.compose.runtime.staticCompositionLocalOf
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.unit.dp

/**
 * Ink design system — premium, international, accent-sparing. Near-black ink on
 * warm off-white paper, with a single accent (#2D5BFF) reserved for what matters.
 * Direct port of iOS `InkTheme` (the app's primary design system). The senior
 * accessibility posture (large targets, high contrast) from L99 is preserved.
 */
object Ink {
    // Fixed hues (same in light & dark)
    val Accent = Color(0xFF2D5BFF)
    val AccentTint = Color(0xFFE8EEFF)
    val TertiaryText = Color(0xFFA1A1AA)

    // Ad-hoc semantic colours used directly across screens (see spec §7)
    val Amber = Color(0xFFD97706)
    val Destructive = Color(0xFFDC2626)
    val Success = Color(0xFF059669)
    val Purple = Color(0xFF7C3AED)

    object Light {
        val paper = Color(0xFFFAFAF9)
        val surface = Color(0xFFFFFFFF)
        val foreground = Color(0xFF18181B) // ink
        val secondary = Color(0xFF71717A)
        val hairline = Color(0xFFEAEAE8)
        val tile = Color(0xFFF4F4F5)
    }

    object Dark {
        val paper = Color(0xFF0E0E10)
        val surface = Color(0xFF1C1C1F)
        val foreground = Color(0xFFFAFAF9)
        val secondary = Color(0xFFA1A1AA)
        val hairline = Color(0xFF2A2A2E)
        val tile = Color(0xFF26262A)
    }

    object Spacing {
        val xs = 4.dp
        val sm = 8.dp
        val md = 14.dp
        val lg = 20.dp
        val xl = 28.dp
    }

    object Radius {
        val tile = 12.dp
        val card = 16.dp
        val button = 14.dp
    }
}

/** Resolved colour tokens for the current colour scheme. */
data class InkColors(
    val paper: Color,
    val surface: Color,
    val foreground: Color,
    val secondary: Color,
    val hairline: Color,
    val tile: Color,
    val accent: Color = Ink.Accent,
    val accentTint: Color = Ink.AccentTint,
    val amber: Color = Ink.Amber,
    val destructive: Color = Ink.Destructive,
    val success: Color = Ink.Success,
    val isDark: Boolean,
)

private fun inkColors(dark: Boolean): InkColors = if (dark) InkColors(
    paper = Ink.Dark.paper, surface = Ink.Dark.surface, foreground = Ink.Dark.foreground,
    secondary = Ink.Dark.secondary, hairline = Ink.Dark.hairline, tile = Ink.Dark.tile, isDark = true,
) else InkColors(
    paper = Ink.Light.paper, surface = Ink.Light.surface, foreground = Ink.Light.foreground,
    secondary = Ink.Light.secondary, hairline = Ink.Light.hairline, tile = Ink.Light.tile, isDark = false,
)

val LocalInk: ProvidableCompositionLocal<InkColors> =
    staticCompositionLocalOf { inkColors(false) }

/** Multiplies the base font scale — from the in-app FontSizeSetting. */
val LocalFontScale: ProvidableCompositionLocal<Float> = staticCompositionLocalOf { 1.0f }

/**
 * App theme. Dark mode is driven by the in-app toggle ([darkMode]) — the app
 * forces light or dark, matching iOS `preferredColorScheme`. When [darkMode] is
 * null the system setting is used (e.g. for previews).
 */
@Composable
fun MonAdminTheme(
    darkMode: Boolean? = null,
    fontScale: Float = 1.0f,
    content: @Composable () -> Unit,
) {
    val dark = darkMode ?: isSystemInDarkTheme()
    val ink = inkColors(dark)

    val material = if (dark) darkColorScheme(
        primary = Ink.Accent, background = ink.paper, surface = ink.surface,
        onBackground = ink.foreground, onSurface = ink.foreground,
    ) else lightColorScheme(
        primary = Ink.Accent, background = ink.paper, surface = ink.surface,
        onBackground = ink.foreground, onSurface = ink.foreground,
    )

    CompositionLocalProvider(
        LocalInk provides ink,
        LocalFontScale provides fontScale,
    ) {
        MaterialTheme(colorScheme = material, typography = Typography(), content = content)
    }
}
