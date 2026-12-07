import Foundation

/// Decodes an array, silently dropping elements that fail to decode.
public struct LossyArray<Element: Decodable & Sendable>: Decodable, Sendable {
    public var elements: [Element]

    public init(from decoder: any Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var result: [Element] = []
        while !container.isAtEnd {
            let index = container.currentIndex
            if let value = try? container.decode(Element.self) {
                result.append(value)
            } else {
                // Skip accepts any JSON value (null, scalar, array, object), so the cursor always moves on.
                _ = try? container.decode(Skip.self)
            }
            // Never spin: if neither decode consumed the element, stop with an error instead of hanging.
            guard container.currentIndex > index else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Undecodable array element")
            }
        }
        elements = result
    }

    private struct Skip: Decodable {
        init(from decoder: any Decoder) throws {}
    }
}

extension KeyedDecodingContainer {
    func lossy<T: Decodable & Sendable>(_ type: [T].Type, forKey key: Key) -> [T] {
        (try? decodeIfPresent(LossyArray<T>.self, forKey: key))??.elements ?? []
    }
    func value<T: Decodable>(_ type: T.Type, _ key: Key) -> T? {
        (try? decodeIfPresent(T.self, forKey: key)) ?? nil
    }
}

extension JSONDecoder {
    /// Decoder configured for HuggingNews: ISO-8601 dates with or without fractional seconds.
    public static var huggingNews: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let string = try decoder.singleValueContainer().decode(String.self)
            if let date = try? Date(string, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
            if let date = try? Date(string, strategy: .iso8601) { return date }
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Bad date \(string)"))
        }
        return decoder
    }
}

extension JSONEncoder {
    /// Encoder whose output `JSONDecoder.huggingNews` reads back (ISO-8601 dates).
    public static var huggingNews: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }
}
