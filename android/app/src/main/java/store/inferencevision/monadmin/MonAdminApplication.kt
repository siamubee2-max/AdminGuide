package store.inferencevision.monadmin

import android.app.Application
import store.inferencevision.monadmin.data.Persistence
import store.inferencevision.monadmin.service.NotificationService

/** Application entry — initialises local persistence and the notification channel. */
class MonAdminApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        Persistence.init(this)
        NotificationService.ensureChannel(this)
    }
}
