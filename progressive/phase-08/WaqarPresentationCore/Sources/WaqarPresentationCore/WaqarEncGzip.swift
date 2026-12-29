import Foundation

/// D282: the files are gzip with a plain 10-byte header (no name, no extra field) and the 8-byte trailer. The deflated
/// part between them is given to `inflate` (NSData on the phone); the length the trailer says must be the one that comes.
public enum WaqarEncGzip {
    public static let maxBytes = 64 * 1024 * 1024

    /// The deflated part and the length it must have; nil when the file is not such a gzip.
    static func parts(_ data: Data) -> (body: Data, length: Int)? {
        guard data.count > 18 else { return nil }
        let head = [UInt8](data.prefix(4))
        // 1f 8b, deflate, and no flags: nothing between the header and the data.
        guard head == [0x1F, 0x8B, 0x08, 0x00] else { return nil }
        let length = data.suffix(4).reversed().reduce(0) { $0 << 8 | Int($1) }
        guard length > 0, length <= maxBytes else { return nil }
        return (Data(data.dropFirst(10).dropLast(8)), length)
    }

    public static func unpack(_ data: Data, inflate: (Data) throws -> Data) -> Data? {
        guard let (body, length) = parts(data), let result = try? inflate(body), result.count == length else { return nil }
        return result
    }

    #if canImport(Darwin)
    public static func unpack(_ data: Data) -> Data? {
        unpack(data) { try ($0 as NSData).decompressed(using: .zlib) as Data }
    }
    #endif
}
