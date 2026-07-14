package store.inferencevision.monadmin

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.activity.viewModels
import store.inferencevision.monadmin.data.AppEnvironment
import store.inferencevision.monadmin.data.MainTab
import store.inferencevision.monadmin.design.MonAdminTheme
import store.inferencevision.monadmin.ui.RootView

/**
 * Single-activity host. Owns the [AppEnvironment] and hands it to the Compose
 * tree. Port of iOS `MonAdminApp` + `RootView` bootstrap.
 */
class MainActivity : ComponentActivity() {
    private val environment: AppEnvironment by viewModels()

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge()
        environment.bootstrap()
        handleDeepLink(intent?.data?.toString())

        setContent {
            MonAdminTheme(
                darkMode = environment.forceDark,
                fontScale = environment.settings.fontSize.multiplier,
            ) {
                RootView(environment)
            }
        }
    }

    /** monadmin://scan and monadmin://last-document (Shortcuts/App Actions equiv). */
    private fun handleDeepLink(uri: String?) {
        when {
            uri == null -> return
            uri.contains("scan") -> {
                environment.router.dismissSheet()
                environment.router.selectedTab = MainTab.SCANNER
            }
            uri.contains("last-document") -> {
                environment.documents.documents.firstOrNull()?.let {
                    environment.router.present(store.inferencevision.monadmin.data.AppSheet.Result(it))
                }
            }
        }
    }
}
