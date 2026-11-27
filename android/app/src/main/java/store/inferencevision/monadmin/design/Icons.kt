package store.inferencevision.monadmin.design

import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.automirrored.filled.ArrowForward
import androidx.compose.material.icons.automirrored.filled.HelpOutline
import androidx.compose.material.icons.automirrored.filled.ListAlt
import androidx.compose.material.icons.filled.AccountBalance
import androidx.compose.material.icons.filled.AccountCircle
import androidx.compose.material.icons.filled.Add
import androidx.compose.material.icons.filled.Article
import androidx.compose.material.icons.filled.BarChart
import androidx.compose.material.icons.filled.Bolt
import androidx.compose.material.icons.filled.CalendarMonth
import androidx.compose.material.icons.filled.CameraAlt
import androidx.compose.material.icons.filled.CheckCircle
import androidx.compose.material.icons.filled.ChevronRight
import androidx.compose.material.icons.filled.ContentCopy
import androidx.compose.material.icons.filled.Cancel
import androidx.compose.material.icons.filled.Delete
import androidx.compose.material.icons.filled.Description
import androidx.compose.material.icons.filled.Email
import androidx.compose.material.icons.filled.Euro
import androidx.compose.material.icons.filled.Flag
import androidx.compose.material.icons.filled.Folder
import androidx.compose.material.icons.filled.Gavel
import androidx.compose.material.icons.filled.HealthAndSafety
import androidx.compose.material.icons.filled.Home
import androidx.compose.material.icons.filled.Lightbulb
import androidx.compose.material.icons.filled.LocalHospital
import androidx.compose.material.icons.filled.Lock
import androidx.compose.material.icons.filled.MailOutline
import androidx.compose.material.icons.filled.Memory
import androidx.compose.material.icons.filled.Mic
import androidx.compose.material.icons.filled.MenuBook
import androidx.compose.material.icons.filled.Notifications
import androidx.compose.material.icons.filled.Link
import androidx.compose.material.icons.filled.People
import androidx.compose.material.icons.filled.Person
import androidx.compose.material.icons.filled.PhotoLibrary
import androidx.compose.material.icons.filled.Schedule
import androidx.compose.material.icons.filled.Settings
import androidx.compose.material.icons.filled.Share
import androidx.compose.material.icons.filled.Stop
import androidx.compose.material.icons.filled.Storage
import androidx.compose.material.icons.filled.VolumeUp
import androidx.compose.material.icons.filled.Warning
import androidx.compose.material.icons.filled.WorkspacePremium
import androidx.compose.material.icons.outlined.Circle
import androidx.compose.material.icons.outlined.Inventory2
import androidx.compose.ui.graphics.vector.ImageVector

/**
 * Maps the iOS SF Symbol names used throughout the app to their closest Material
 * icon. Keeping the string keys means the models/spec stay 1:1 with iOS while the
 * UI renders native Android glyphs.
 */
object SfSymbols {
    fun icon(name: String): ImageVector = when (name) {
        // urgence
        "checkmark.circle.fill" -> Icons.Filled.CheckCircle
        "clock.fill" -> Icons.Filled.Schedule
        "exclamationmark.triangle.fill" -> Icons.Filled.Warning
        // categories
        "tray.full.fill" -> Icons.Outlined.Inventory2
        "cross.case.fill" -> Icons.Filled.HealthAndSafety
        "bolt.fill" -> Icons.Filled.Bolt
        "building.columns.fill" -> Icons.Filled.AccountBalance
        "chart.bar.doc.horizontal.fill" -> Icons.Filled.BarChart
        "house.fill" -> Icons.Filled.Home
        "scale.3d" -> Icons.Filled.Gavel
        "stethoscope" -> Icons.Filled.LocalHospital
        // tabs / nav
        "camera.fill" -> Icons.Filled.CameraAlt
        "folder.fill" -> Icons.Filled.Folder
        "folder" -> Icons.Filled.Folder
        "gearshape.fill" -> Icons.Filled.Settings
        "chevron.right" -> Icons.Filled.ChevronRight
        "arrow.right" -> Icons.AutoMirrored.Filled.ArrowForward
        // home / quick actions
        "mic.fill", "mic.circle.fill" -> Icons.Filled.Mic
        "person.2.fill" -> Icons.Filled.People
        "chart.bar.fill" -> Icons.Filled.BarChart
        "clock" -> Icons.Filled.Schedule
        "doc.fill" -> Icons.Filled.Description
        // avatars / people
        "person.fill" -> Icons.Filled.Person
        "person.crop.circle.fill" -> Icons.Filled.AccountCircle
        // detail / actions
        "building.2" -> Icons.Filled.AccountBalance
        "eurosign.circle.fill" -> Icons.Filled.Euro
        "calendar.badge.exclamationmark" -> Icons.Filled.CalendarMonth
        "text.book.closed.fill" -> Icons.Filled.MenuBook
        "speaker.wave.2.fill" -> Icons.Filled.VolumeUp
        "stop.circle.fill" -> Icons.Filled.Stop
        "doc.on.doc.fill" -> Icons.Filled.ContentCopy
        "square.and.arrow.up.fill", "square.and.arrow.up" -> Icons.Filled.Share
        "bell.fill" -> Icons.Filled.Notifications
        "pencil.and.list.clipboard" -> Icons.AutoMirrored.Filled.ListAlt
        "trash" -> Icons.Filled.Delete
        "square.and.arrow.down.fill" -> Icons.Filled.CheckCircle
        "envelope.fill", "envelope.badge.fill" -> Icons.Filled.Email
        // onboarding / misc
        "link" -> Icons.Filled.Link
        "checkmark.shield.fill", "checkmark.seal.fill" -> Icons.Filled.CheckCircle
        "lock.shield.fill" -> Icons.Filled.Lock
        "server.rack" -> Icons.Filled.Storage
        "hand.raised.fill" -> Icons.Filled.Lock
        "cpu" -> Icons.Filled.Memory
        "flag.fill" -> Icons.Filled.Flag
        "crown.fill" -> Icons.Filled.WorkspacePremium
        "lightbulb.fill" -> Icons.Filled.Lightbulb
        "photo.on.rectangle" -> Icons.Filled.PhotoLibrary
        "questionmark.circle.fill" -> Icons.AutoMirrored.Filled.HelpOutline
        "xmark.circle.fill" -> Icons.Filled.Cancel
        "circle" -> Icons.Outlined.Circle
        "checkmark.circle" -> Icons.Filled.CheckCircle
        "plus" -> Icons.Filled.Add
        "text.badge.plus" -> Icons.Filled.Add
        else -> Icons.Filled.Description
    }
}
