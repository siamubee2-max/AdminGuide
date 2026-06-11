import Foundation

enum HistoryActionType: String, Codable, Sendable {
    case scan, view, archive, share, reminderSet = "reminder_set"
    case voiceQuery = "voice_query"
    case responseGenerated = "response_generated"
    case premiumUpgrade = "premium_upgrade"
    case other
}

struct HistoryAction: Identifiable, Codable, Sendable, Hashable {
    var id: String
    var type: HistoryActionType
    var timestamp: Int64
    var title: String
    var description: String?
    var documentID: String?
    var documentTitle: String?

    init(
        id: String = UUID().uuidString,
        type: HistoryActionType,
        timestamp: Int64 = Int64(Date().timeIntervalSince1970 * 1000),
        title: String,
        description: String? = nil,
        documentID: String? = nil,
        documentTitle: String? = nil
    ) {
        self.id = id
        self.type = type
        self.timestamp = timestamp
        self.title = title
        self.description = description
        self.documentID = documentID
        self.documentTitle = documentTitle
    }
}
