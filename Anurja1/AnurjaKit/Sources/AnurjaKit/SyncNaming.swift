import Foundation

/// CloudKit record names for local store items: `<kind>.<key in URL-safe
/// base64>`, so any key (a favourite meal's name, say) becomes a valid
/// record name and decodes back exactly.
public enum SyncRecordName {
    /// CloudKit's limit on a record name.
    public static let maximumLength = 255

    /// Nil when the name would be longer than CloudKit allows; that item
    /// stays on this device only.
    public static func name(kind: StoreKind, key: String) -> String? {
        let encoded = Data(key.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(
                of: "=", with: "")
        let name = "\(kind.rawValue).\(encoded)"
        return name.utf8.count <= maximumLength ? name : nil
    }

    public static func parse(_ name: String) -> (kind: StoreKind, key: String)? {
        guard let dot = name.firstIndex(of: "."), let kind = StoreKind(rawValue: String(name[..<dot])) else {
            return nil
        }
        var encoded = String(name[name.index(after: dot)...]).replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while encoded.count % 4 != 0 { encoded += "=" }
        guard let data = Data(base64Encoded: encoded), let key = String(data: data, encoding: .utf8) else { return nil }
        return (kind, key)
    }
}
