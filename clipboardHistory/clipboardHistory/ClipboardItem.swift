import Foundation
import AppKit

enum ItemType: String, Codable {
    case text
    case image
}

struct ClipboardItem: Identifiable, Codable {
    var id: UUID
    var date: Date
    var type: ItemType
    var textContent: String?
    var imageData: Data?
    var isPinned: Bool

    init(
        id: UUID = UUID(),
        date: Date,
        type: ItemType,
        textContent: String? = nil,
        imageData: Data? = nil,
        isPinned: Bool = false
    ) {
        self.id = id
        self.date = date
        self.type = type
        self.textContent = textContent
        self.imageData = imageData
        self.isPinned = isPinned
    }
    
    var image: NSImage? {
        guard let data = imageData else { return nil }
        return NSImage(data: data)
    }

    var previewText: String {
        if type == .text {
            return textContent ?? ""
        }
        return "Image"
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case date
        case type
        case textContent
        case imageData
        case isPinned
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        date = try container.decode(Date.self, forKey: .date)
        type = try container.decode(ItemType.self, forKey: .type)
        textContent = try container.decodeIfPresent(String.self, forKey: .textContent)
        imageData = try container.decodeIfPresent(Data.self, forKey: .imageData)
        isPinned = try container.decodeIfPresent(Bool.self, forKey: .isPinned) ?? false
    }
}
