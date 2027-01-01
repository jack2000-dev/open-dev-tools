import AppKit

enum PasteboardService {
    private static let concealedType = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
    private static let transientType = NSPasteboard.PasteboardType("org.nspasteboard.TransientType")

    static func copy(_ text: String, concealed: Bool) {
        let pb = NSPasteboard.general
        // .currentHostOnly prevents concealed secrets from syncing over Universal Clipboard (Handoff)
        pb.prepareForNewContents(with: concealed ? .currentHostOnly : [])
        let item = NSPasteboardItem()
        item.setString(text, forType: .string)
        if concealed {
            item.setData(Data(), forType: concealedType)
            item.setData(Data(), forType: transientType)
        }
        pb.writeObjects([item])
    }

    static func readString() -> String? {
        NSPasteboard.general.string(forType: .string)
    }
}
