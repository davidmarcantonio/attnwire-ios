import Foundation

public enum APIError: Error, Equatable, Sendable {
    case offline
    case timeout
    case invalidKey
    case notFound
    case notYetAvailable
    case server(Int)
    case decoding
}
