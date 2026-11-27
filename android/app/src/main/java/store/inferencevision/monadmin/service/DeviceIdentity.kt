package store.inferencevision.monadmin.service

import store.inferencevision.monadmin.data.Persistence
import java.util.UUID

/** Stable per-install device id. Port of iOS `DeviceIdentity` ("l99.device_id"). */
object DeviceIdentity {
    fun id(): String {
        Persistence.getString(Persistence.KEY_DEVICE_ID)?.let { return it }
        val fresh = UUID.randomUUID().toString().lowercase()
        Persistence.putString(Persistence.KEY_DEVICE_ID, fresh)
        return fresh
    }
}
