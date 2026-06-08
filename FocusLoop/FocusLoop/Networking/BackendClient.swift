import Foundation

/// Allow-list of analytics event names (mirrors the backend). Names only — never content.
enum AnalyticsEvent: String {
    case appOpened = "app_opened"
    case taskStarted = "task_started"
    case focusSessionStarted = "focus_session_started"
    case routineAttempted = "routine_attempted"
    case planOrganized = "plan_organized"
    case coachMessageSent = "coach_message_sent"
}

enum BackendError: LocalizedError {
    case http(Int)
    case rateLimited
    case transport(Error)
    case decoding(Error)

    var errorDescription: String? {
        switch self {
        case .http(let code): "The server responded with status \(code)."
        case .rateLimited: "You've used today's free AI."
        case .transport: "Couldn't reach the coach service. Check your connection."
        case .decoding: "Got an unexpected response from the server."
        }
    }
}

/// Everything the app needs from the backend. A protocol so previews/tests can inject a mock.
protocol BackendServicing: Sendable {
    func health() async throws -> HealthDTO
    func breakdown(brainDump: String, context: TaskContext?, energy: EnergyLevel?,
                   userId: String, isPremium: Bool,
                   entitlementJWS: String?) async throws -> BreakdownResponseDTO
    func organize(brainDump: String, userId: String, isPremium: Bool,
                  entitlementJWS: String?) async throws -> OrganizeResponseDTO
    func coach(messages: [CoachMessageDTO], userId: String) async throws -> CoachResponseDTO
    func reflection(_ request: ReflectionRequestDTO) async throws -> ReflectionResponseDTO
    func recordConsent(granted: Bool, userId: String) async throws
    func deleteUserData(userId: String) async throws
    func logEvent(_ event: AnalyticsEvent, userId: String) async
}

/// Live client talking to the FastAPI backend over HTTP.
actor BackendClient: BackendServicing {
    private let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    private var encoder: JSONEncoder {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .convertToSnakeCase
        return e
    }
    private var decoder: JSONDecoder {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        return d
    }

    private func request(_ path: String, method: String = "GET", body: Data? = nil) -> URLRequest {
        var req = URLRequest(url: AppConfig.baseURL.appendingPathComponent(path))
        req.httpMethod = method
        req.timeoutInterval = 30
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return req
    }

    private func send<T: Decodable>(_ req: URLRequest, as _: T.Type) async throws -> T {
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw BackendError.transport(error)
        }
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            if http.statusCode == 429 { throw BackendError.rateLimited }
            throw BackendError.http(http.statusCode)
        }
        do {
            return try decoder.decode(T.self, from: data)
        } catch {
            throw BackendError.decoding(error)
        }
    }

    func health() async throws -> HealthDTO {
        try await send(request("/v1/health"), as: HealthDTO.self)
    }

    func breakdown(brainDump: String, context: TaskContext?, energy: EnergyLevel?,
                   userId: String, isPremium: Bool,
                   entitlementJWS: String?) async throws -> BreakdownResponseDTO {
        let dto = BreakdownRequestDTO(userId: userId, brainDump: brainDump,
                                      contextHint: context, energyHint: energy,
                                      isPremium: isPremium, entitlementJws: entitlementJWS)
        let req = request("/v1/ai/breakdown", method: "POST", body: try encoder.encode(dto))
        return try await send(req, as: BreakdownResponseDTO.self)
    }

    func organize(brainDump: String, userId: String, isPremium: Bool,
                  entitlementJWS: String?) async throws -> OrganizeResponseDTO {
        let dto = OrganizeRequestDTO(userId: userId, brainDump: brainDump, isPremium: isPremium,
                                     entitlementJws: entitlementJWS)
        let req = request("/v1/ai/organize", method: "POST", body: try encoder.encode(dto))
        return try await send(req, as: OrganizeResponseDTO.self)
    }

    func coach(messages: [CoachMessageDTO], userId: String) async throws -> CoachResponseDTO {
        let dto = CoachRequestDTO(userId: userId, messages: messages)
        let req = request("/v1/ai/coach", method: "POST", body: try encoder.encode(dto))
        return try await send(req, as: CoachResponseDTO.self)
    }

    func reflection(_ request: ReflectionRequestDTO) async throws -> ReflectionResponseDTO {
        let req = self.request("/v1/ai/reflection", method: "POST", body: try encoder.encode(request))
        return try await send(req, as: ReflectionResponseDTO.self)
    }

    func recordConsent(granted: Bool, userId: String) async throws {
        let dto = ConsentRequestDTO(userId: userId, consentType: "ai_processing",
                                    granted: granted, version: AppConfig.consentVersion)
        let req = request("/v1/consent", method: "POST", body: try encoder.encode(dto))
        _ = try await send(req, as: ConsentResponseDTO.self)
    }

    func deleteUserData(userId: String) async throws {
        let req = request("/v1/users/\(userId)", method: "DELETE")
        // best-effort: tolerate any 2xx body shape
        _ = try await session.data(for: req)
    }

    func logEvent(_ event: AnalyticsEvent, userId: String) async {
        let dto = AnalyticsEventDTO(userId: userId, name: event.rawValue)
        guard let body = try? encoder.encode(dto) else { return }
        let req = request("/v1/analytics/event", method: "POST", body: body)
        _ = try? await session.data(for: req)  // analytics never blocks or surfaces errors
    }
}
