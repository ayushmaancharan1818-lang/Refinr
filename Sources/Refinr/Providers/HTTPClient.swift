import Foundation

typealias JSON = [String: Any]

/// Small JSON-over-HTTPS helper. Nothing is cached or logged.
enum HTTPClient {
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 90
        configuration.timeoutIntervalForResource = 120
        return URLSession(configuration: configuration)
    }()

    static func get(_ url: String, headers: [String: String]) async throws -> JSON {
        try await send(url, headers: headers, body: nil)
    }

    static func post(_ url: String, headers: [String: String], body: JSON) async throws -> JSON {
        try await send(url, headers: headers, body: body)
    }

    private static func send(_ url: String, headers: [String: String], body: JSON?) async throws -> JSON {
        guard let url = URL(string: url) else { throw ProviderError.modelUnavailable }
        var request = URLRequest(url: url)
        for (name, value) in headers { request.setValue(value, forHTTPHeaderField: name) }
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        do {
            let (data, response) = try await session.data(for: request)
            let json = (try? JSONSerialization.jsonObject(with: data)) as? JSON ?? [:]
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else { throw error(status: status, json: json) }
            return json
        } catch let error as URLError {
            switch error.code {
            case .cancelled: throw CancellationError()
            case .timedOut: throw ProviderError.timedOut
            case .notConnectedToInternet, .networkConnectionLost, .cannotFindHost,
                 .cannotConnectToHost, .dnsLookupFailed, .dataNotAllowed:
                throw ProviderError.noInternet
            default: throw ProviderError.other("Couldn't connect to the provider.")
            }
        }
    }

    /// Turns an error reply from any provider into one of our short messages.
    static func error(status: Int, json: JSON) -> ProviderError {
        let error = json["error"] as? JSON ?? [:]
        let labels = [error["code"], error["type"]].compactMap { $0 as? String }
        let reasons = (error["details"] as? [JSON] ?? []).compactMap { $0["reason"] as? String }

        // Google reports a wrong key as status 400.
        if status == 401 || reasons.contains("API_KEY_INVALID") { return .wrongKey }
        // OpenAI reports an empty balance as status 429.
        let isOutOfCredit = labels.contains {
            $0 == "insufficient_quota" || $0 == "credit_balance_exhausted"
                || $0.hasSuffix("limit_exceeded") && $0 != "rate_limit_exceeded"
        }
        if status == 402 || isOutOfCredit { return .usageLimit }

        switch status {
        case 404: return .modelUnavailable
        case 408, 504: return .timedOut
        case 413: return .textTooLong
        case 429: return .rateLimit
        case 500...: return .other("The provider is having problems. Try again soon.")
        default:
            guard let message = error["message"] as? String, !message.isEmpty else {
                return .other("The provider returned an error (\(status)).")
            }
            return .other(String(message.prefix(200)))
        }
    }
}
