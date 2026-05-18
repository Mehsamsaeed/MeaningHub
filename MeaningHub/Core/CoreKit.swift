import Foundation
import SwiftUI
import Combine

enum AppConstants {
    enum API {
        static let baseURL = URL(string: "https://api.dictionaryapi.dev/api/v2")!
        static let requestTimeout: TimeInterval = 20
    }

    enum Persistence {
        static let modelName = "MeaningHubModel"
    }
}

enum AppEnvironment: String {
    case debug
    case production

    static var current: AppEnvironment {
#if DEBUG
        return .debug
#else
        return .production
#endif
    }
}

enum HTTPMethod: String {
    case get = "GET"
    case post = "POST"
    case put = "PUT"
    case delete = "DELETE"
}

struct APIEndpoint {
    let path: String
    let method: HTTPMethod
    var queryItems: [URLQueryItem] = []
    var headers: [String: String] = [:]
    var body: Data? = nil

    static func dictionary(word: String) -> APIEndpoint {
        APIEndpoint(path: "/entries/en/\(word.lowercased())", method: .get)
    }
}

enum APIError: LocalizedError, Equatable {
    case invalidURL
    case invalidResponse
    case badStatusCode(Int)
    case decodingFailed
    case transportError(String)
    case emptyData
    case noOfflineData
    case unknown

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL."
        case .invalidResponse:
            return "Invalid server response."
        case let .badStatusCode(code):
            return "Request failed with status code \(code)."
        case .decodingFailed:
            return "Unable to decode response."
        case let .transportError(reason):
            return "Network error: \(reason)"
        case .emptyData:
            return "No data returned by server."
        case .noOfflineData:
            return "No offline data available."
        case .unknown:
            return "Something went wrong."
        }
    }
}

protocol NetworkManaging {
    func request<T: Decodable>(_ endpoint: APIEndpoint) async throws -> T
}

final class URLSessionNetworkManager: NetworkManaging {
    private let session: URLSession
    private let decoder: JSONDecoder
    private let logger: Logging

    init(configuration: URLSessionConfiguration, logger: Logging) {
        configuration.timeoutIntervalForRequest = AppConstants.API.requestTimeout
        self.session = URLSession(configuration: configuration)
        self.decoder = JSONDecoder()
        self.logger = logger
    }

    func request<T: Decodable>(_ endpoint: APIEndpoint) async throws -> T {
        let request = try makeURLRequest(for: endpoint)
        logger.log("Request started: \(request.httpMethod ?? "GET") \(request.url?.absoluteString ?? "-")")

        do {
            let (data, response) = try await session.data(for: request)
            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.invalidResponse
            }
            guard (200...299).contains(httpResponse.statusCode) else {
                throw APIError.badStatusCode(httpResponse.statusCode)
            }
            guard !data.isEmpty else {
                throw APIError.emptyData
            }
            do {
                return try decoder.decode(T.self, from: data)
            } catch {
                throw APIError.decodingFailed
            }
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.transportError(error.localizedDescription)
        }
    }

    private func makeURLRequest(for endpoint: APIEndpoint) throws -> URLRequest {
        let normalizedPath = endpoint.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard var components = URLComponents(
            url: AppConstants.API.baseURL.appendingPathComponent(normalizedPath),
            resolvingAgainstBaseURL: false
        ) else {
            throw APIError.invalidURL
        }
        if !endpoint.queryItems.isEmpty {
            components.queryItems = endpoint.queryItems
        }
        guard let url = components.url else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = endpoint.method.rawValue
        request.httpBody = endpoint.body
        endpoint.headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }
        return request
    }
}

protocol Logging {
    func log(_ message: String)
    func error(_ message: String)
}

final class AppLogger: Logging {
    static let shared = AppLogger()

    private init() {}

    func log(_ message: String) {
#if DEBUG
        print("[MeaningHub] \(message)")
#endif
    }

    func error(_ message: String) {
#if DEBUG
        print("[MeaningHub][ERROR] \(message)")
#endif
    }
}

@MainActor
final class ThemeManager: ObservableObject {
    enum ThemeMode: String, CaseIterable {
        case system
        case light
        case dark
    }

    @AppStorage("theme_mode") private var storedThemeMode: String = ThemeMode.system.rawValue

    @Published var themeMode: ThemeMode = .system {
        didSet {
            storedThemeMode = themeMode.rawValue
        }
    }

    init() {
        themeMode = ThemeMode(rawValue: storedThemeMode) ?? .system
    }

    var colorScheme: ColorScheme? {
        switch themeMode {
        case .system:
            return nil
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }
}

actor Debouncer {
    private var task: Task<Void, Never>?

    func schedule(delayNanoseconds: UInt64, operation: @escaping @Sendable () async -> Void) {
        task?.cancel()
        task = Task {
            try? await Task.sleep(nanoseconds: delayNanoseconds)
            guard !Task.isCancelled else { return }
            await operation()
        }
    }
}
