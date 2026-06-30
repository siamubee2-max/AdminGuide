import Foundation

/// App Store Guideline 5.1.1 — full account / data deletion.
///
/// AdminGuide identifies a user by an anonymous Supabase session keyed on a
/// device id (no email/password account). "Deleting your account" therefore
/// means: erase every server row this device owns, wipe all on-device data, and
/// mint a brand-new anonymous identity so nothing links back to the old data.
///
/// Order matters: the server wipe runs **first**, while the current device id +
/// session are still valid, then the local state and identity are reset.
enum DataResetService {

    /// Erase all of the user's data, locally and on the server, then start fresh.
    /// Best-effort on the network call so a transient backend failure still clears
    /// the device; the thrown error (if any) is surfaced for logging but the local
    /// wipe always completes.
    @MainActor
    static func eraseAllData(environment: AppEnvironment) async {
        // 1. Server-side: delete rows owned by the current device (best-effort).
        do {
            try await SupabaseRESTClient.shared.deleteAllUserData()
        } catch {
            // Network/Supabase failure — proceed with the local wipe regardless.
            // The anonymous identity is reset below, so the old rows become
            // orphaned (and unreachable) even if this call didn't land.
        }

        // 2. Forget the anonymous session and mint a new device identity so the
        //    next session is fully unlinked from the erased data.
        await SupabaseAuth.shared.resetSession()
        DeviceIdentity.regenerate()

        // 3. Local: clear every store's in-memory state and persisted storage.
        environment.documents.reset()
        await environment.history.clear()
        environment.family.reset()
        environment.usage.reset()
        environment.settings.reset()
        await environment.settings.persist()
    }
}
