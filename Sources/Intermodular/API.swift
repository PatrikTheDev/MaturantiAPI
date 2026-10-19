//
//  API.swift
//  MaturantiAPI
//
//  Created by Patrik Svoboda
//

import Foundation
import SwiftUI

private let dataCache: URLCache = {
    let cachesURL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
    let diskCacheURL = cachesURL.appendingPathComponent("DataCache")
    let cache = URLCache(memoryCapacity: 10_000_000, diskCapacity: 1_000_000_000, directory: diskCacheURL)
    return cache
}()

private let urlSession: URLSession = {
    let config = URLSessionConfiguration.default
    config.urlCache = dataCache
    return URLSession(configuration: config)
}()

@MainActor
@Observable
public final class API {
    public static let shared = API()
    
    public var token: String!
    
    private let userStore = UserStore.shared
    
    private init() {}
    
    // MARK: - Networking

    /// Makes an authenticated `URLRequest` for interacting with the Bakaláři API
    public func makeAuthenticatedRequest(path: String, query: String? = nil, cachePolicy: URLRequest.CachePolicy = .useProtocolCachePolicy) async throws -> URLRequest {
        let url = try await makeSchoolURL(path: path, query: query)
        if token == nil {
            try await login()
        }
        var request = URLRequest(url: url, cachePolicy: cachePolicy)
        request.setValue("Bearer \(token!)", forHTTPHeaderField: "Authorization")
        return request
    }
    
    public func makeSchoolURL(path: String, query: String? = nil, host: URL? = nil, retry: Bool = true) async throws -> URL {
        let currentSchoolUrl = await userStore.currentUser?.school.schoolUrl
        var host = host ?? currentSchoolUrl
        if UserDefaults.appSuite.bool(forKey: "demoMode") || UserDefaults.standard.bool(forKey: "unit-test") || isPreview {
            host = School.default.schoolUrl // this URL will never be hit
        }
        guard var host else {
            try? await userStore.migrateOldUsers()
            if retry {
                /// Should work this time
                return try await makeSchoolURL(path: path, query: query, retry: false)
            } else {
                print("Error: no host was found")
                throw APIError.noSchoolSelected
            }
        }
        if host.absoluteString.last == "/" {
            host = URL(string: String(host.absoluteString.dropLast()))!
        }
        guard var components = URLComponents(url: host, resolvingAgainstBaseURL: true) else {
            throw APIError.noSchoolSelected
        }
        components.path.append(path)
        components.query = query
        guard let url = components.url else {
            throw APIError.invalidURL(components.string)
        }
        return url
    }

    public func fetch<Response: Decodable & Sendable>(path: String, query: String? = nil, customize: (@Sendable (inout URLRequest) throws -> Void)? = nil, retry: Int = 0) async throws -> Response {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
#if !BUILDING_FOR_APP_EXTENSION
        if UserDefaults.appSuite.bool(forKey: "demoMode") || UserDefaults.standard.bool(forKey: "unit-test") || isPreview {
            print("returning preview data")
            let data = try await MockProvider.dataFor(endpoint: path)
            return try decoder.decode(Response.self, from: data)
        }
#endif
        
        var request = try await makeAuthenticatedRequest(path: path, query: query)
        try customize?(&request) // shouldn't usually throw
        let (data, _) = try await URLSession.shared.data(for: request)
        do {
            let response = try decoder.decode(Response.self, from: data)
            return response
        } catch {
            log(error)
            if let string = String(data: data, encoding: .ascii) {
                log(string)
            }
            guard retry < 2 else { throw error }
            /// Something went wrong apparently, let's try invalidating our token
            invalidateToken()
            return try await fetch(path: path, query: query, customize: customize, retry: retry + 1)
        }
    }

    // MARK: Preloading

    public func prefetch(path: String, query: String? = nil, customize: (@Sendable (inout URLRequest) -> Void)? = nil) async throws {
        var request = try await makeAuthenticatedRequest(path: path, query: query)
        customize?(&request)
        try await prefetch(request: request)
    }

    public func prefetch(url: URL, customize: (@Sendable (inout URLRequest) -> Void)? = nil) async throws {
        var request = URLRequest(url: url, cachePolicy: .reloadRevalidatingCacheData)
        customize?(&request)
        try await prefetch(request: request)
    }

    public func prefetch(request: URLRequest) async throws {
        let (data, response) = try await urlSession.data(for: request)
        dataCache.storeCachedResponse(CachedURLResponse(response: response, data: data), for: request)
    }
    
    // MARK: - Auth

    @discardableResult
    @MainActor
    public func login(username: String? = nil, password: String? = nil, host: URL? = nil) async throws -> String {
        let url = try await makeSchoolURL(path: "/api/login", host: host)
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let user = await userStore.currentUser
        guard let username = username ?? user?.username, let password = password ?? user?.getPassword() else { throw APIError.noAccount }
        request.httpBody = "client_id=ANDR&grant_type=password&username=\(username)&password=\(password)".data(using: .utf8)
        let (data, _) = try await URLSession.shared.data(for: request)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let loginResponse = try decoder.decode(LoginResponse.self, from: data)
        token = loginResponse.accessToken
        
        return token
    }

    @inline(__always)
    private func invalidateToken() {
        token = nil
    }
    
    public func loadCities() async throws -> [City] {
        let url = URL(string: "https://sluzby.bakalari.cz/api/v1/municipality")!
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
            
        let (data, _) = try await URLSession.shared.data(for: request)
        let cities = try JSONDecoder().decode([City].self, from: data)
        return cities.filter { !$0.name.isEmpty } // API is broken, returns a city without a name
    }

    public func loadSchools(for city: City) async throws -> [School] {
        var cityName = city.name
        if cityName.contains(".") {
            /// API requires you to use the first part of the city name if it has a `.` in it.
            cityName = String(cityName.split(separator: ".").first!)
        }
        cityName = cityName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
            
        let url = URL(string: "https://sluzby.bakalari.cz/api/v1/municipality/\(cityName)")!
        var request = URLRequest(url: url)
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, _) = try await URLSession.shared.data(for: request)
        let response = try JSONDecoder().decode(SchoolListResponse.self, from: data)
        /// API is broken, could return a school without a name, don't wanna risk it
        return response.schools.filter { !$0.name.isEmpty }
    }
    
    // MARK: - Debugging

#if !os(watchOS)
    public func debugFetchString(_ path: String, method: String = "GET") async throws -> String? {
        var request = try await makeAuthenticatedRequest(path: path)
        request.httpMethod = method
        let (data, _) = try await URLSession.shared.data(for: request)
        guard let response = String(data: data, encoding: .utf8) else { return nil }
#if canImport(UIKit)
        UIPasteboard.general.string = response
#elseif canImport(AppKit)
        let pasteboard = NSPasteboard.general
        pasteboard.declareTypes([NSPasteboard.PasteboardType.string], owner: nil)
        pasteboard.setString(response, forType: NSPasteboard.PasteboardType.string)
#endif
        return response
    }
#endif // !os(watchOS)
    
    public enum APIError: Error, Equatable {
        case noSchoolSelected, invalidURL(String?), noAccount
        
        var localizedDescription: String {
            switch self {
            case .noSchoolSelected:
                "Není vybrána žádná škola, pokud problém přetrvá, prosím přihlašte se znovu"
            case .invalidURL(let string):
                "Neplatné URL: \(string ?? "problém se zobrazením URL")"
            case .noAccount:
                "Problém s přihlášením: žádný účet"
            }
        }
    }
    
    @inlinable
    var isPreview: Bool {
        ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
    }
}

// MARK: - Endpoints

public extension API {
    enum Grades: Endpoint {
        public static func load() async throws -> [GradedSubject] {
            let data = try await fetch(path: "/api/3/marks") as GradeResponse
            return data.subjects
        }

        public static func predict(for marks: [Mark], subjectId: String) async throws -> GradedSubject {
            let taggedMarks = marks.map { oldMark in
                configure(oldMark) { mark in
                    mark.subjectId = subjectId
                }
            }
            return try await fetch(path: "/api/3/marks/what-if") { request in
                request.httpMethod = "POST"
                request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
                let encoder = JSONEncoder()
                encoder.dateEncodingStrategy = .iso8601
                guard let body = try? encoder.encode(taggedMarks) else { throw PredictorError.failedToEncode }
                request.httpBody = body
            }
        }

        public enum PredictorError: String, Error {
            case failedToEncode
        }
    }

    enum TimetableEndpoint: Endpoint {
        public static func load(kind: Timetable.Kind) async throws -> Timetable {
            try await fetch(
                path: "/api/3/timetable/\(kind.endpointString)",
                query: kind.queryString
            )
        }
    }

    enum Messages: Endpoint {
        public static func load(collection: String = "received") async throws -> [KomensMessage] {
            let data = try await fetch(path: "/api/3/komens/messages/\(collection)") { req in
                req.httpMethod = "POST"
            } as KomensResponse
            return data.messages
        }

        public static func loadReceived() async throws -> [KomensMessage] {
            try await load(collection: "received")
        }

        public static func loadSent() async throws -> [KomensMessage] {
            try await load(collection: "sent")
        }

        public static func loadNoticeboard() async throws -> [KomensMessage] {
            try await load(collection: "noticeboard")
        }

        public static func loadRating() async throws -> [KomensMessage] {
            try await load(collection: "rating")
        }

        public static func loadApology() async throws -> [KomensMessage] {
            try await load(collection: "apology")
        }

        public static func loadMessage(id: String, collection: String = "received") async throws -> KomensMessage {
            let encodedId = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
            return try await fetch(path: "/api/3/komens/messages/\(collection)/\(encodedId)")
        }

        public static func unreadReceivedCount() async throws -> Int {
            try await fetch(path: "/api/3/komens/messages/received/unread")
        }

        public static func unreadNoticeboardCount() async throws -> Int {
            try await fetch(path: "/api/3/komens/messages/noticeboard/unread")
        }

        public static func markAsRead(id: String) async throws {
            let encodedId = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
            var request = try await API.shared.makeAuthenticatedRequest(path: "/api/3/komens/message/\(encodedId)/mark-as-read")
            request.httpMethod = "PUT"
            let _ = try await URLSession.shared.data(for: request)
        }

        public static func loadMessageTypes() async throws -> MessageTypesResponse {
            try await fetch(path: "/api/3/komens/message-types")
        }

        public static func send(_ message: KomensSendRequest) async throws {
            var request = try await API.shared.makeAuthenticatedRequest(path: "/api/3/komens/message")
            request.httpMethod = "POST"
            request.setValue("application/json; charset=utf-8", forHTTPHeaderField: "Content-Type")
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            request.httpBody = try encoder.encode(message)
            let _ = try await URLSession.shared.data(for: request)
        }
    }

    enum Homework: Endpoint {
        public static func load(previousDays: Int? = nil) async throws -> [HomeworkItem] {
            let query = buildDateQuery(previousDays: previousDays)
            let data = try await fetch(path: "/api/3/homeworks", query: query) as HomeworkResponse
            return data.homeworks
        }

        private static func buildDateQuery(previousDays: Int?) -> String? {
            guard let previousDays,
                  let startDate = Calendar.current.date(byAdding: .day, value: -previousDays, to: Date())
            else { return nil }
            let formatter = DateFormatter()
            formatter.dateFormat = "YYYY-MM-dd"
            let startDateString = formatter.string(from: startDate)
            return startDateString
        }

        public static func mark(_ homework: HomeworkItem, as state: Bool) async throws {
            var request = try await API.shared.makeAuthenticatedRequest(path: "/api/3/homeworks/\(homework.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!)/student-done/\(state)")
            request.httpMethod = "PUT"
            let _ = try await URLSession.shared.data(for: request)
        }
    }

    enum Absence: Endpoint {
        public static func load() async throws -> AbsenceSummary {
            try await fetch(path: "/api/3/absence/student")
        }
    }

    enum CertificateSummary: Endpoint {
        public static func load() async throws -> CertificateTermSummary {
            try await fetch(path: "/api/3/marks/final")
        }
    }

    enum Events: Endpoint {
        public static func load(type: EventType) async throws -> EventsSummary {
            try await fetch(path: "/api/3/events\(type.endpoint)")
        }
    }

    enum Substitutions: Endpoint {
        public static func load(from date: Date? = nil) async throws -> SubstitutionsResponse {
            var query: String?
            if let date {
                let formatter = DateFormatter()
                formatter.dateFormat = "YYYY-MM-dd"
                query = "from=\(formatter.string(from: date))"
            }
            return try await fetch(path: "/api/3/substitutions", query: query)
        }
    }

    enum Subjects: Endpoint {
        public static func load() async throws -> [SubjectDetail] {
            let data = try await fetch(path: "/api/3/subjects") as SubjectsResponse
            return data.subjects
        }
    }

    enum Themes: Endpoint {
        public static func load(subjectId: String) async throws -> ThemesResponse {
            let encodedId = subjectId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed)!
            return try await fetch(path: "/api/3/subjects/themes/\(encodedId)")
        }
    }

    enum Measures: Endpoint {
        public static func load() async throws -> [PedagogicalMeasure] {
            let data = try await fetch(path: "/api/3/marks/measures") as MeasuresResponse
            return data.measures
        }
    }

    enum Payments: Endpoint {
        public static func loadList(sort: String? = nil, search: String? = nil) async throws -> PaymentsResponse {
            var queryParts: [String] = []
            if let sort {
                queryParts.append("sort=\(sort)")
            }
            if let search, let encoded = search.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
                queryParts.append("search=\(encoded)")
            }
            let query = queryParts.isEmpty ? nil : queryParts.joined(separator: "&")
            return try await fetch(path: "/api/3/payments/classfund", query: query)
        }

        public static func loadSummary() async throws -> PaymentSummary {
            try await fetch(path: "/api/3/payments/classfund/summary")
        }

        public static func loadPaymentInfo() async throws -> PaymentInfo {
            try await fetch(path: "/api/3/payments/classfund/paymentsinfo")
        }
    }
}

public struct LoginResponse: Codable {
    public var accessToken: String
}


public enum LoadingState<Value> {
    case loading, result(Value), error(Error)
}

extension LoadingState: Equatable where Value: Equatable {
    public static func == (lhs: LoadingState<Value>, rhs: LoadingState<Value>) -> Bool {
        switch (lhs, rhs) {
        case (.loading, .loading): return true
        case (.result(let value1), .result(let value2)):
            return value1 == value2
        case (.error(_), .error(_)):
            return true // TODO: Actually check, Error does not conform to Equatable
        default: return false
        }
    }
}

// MARK: - Mock

public enum MockProvider {
    public static func dataFor(endpoint path: String) async throws -> Data {
#if os(iOS)
        
        let path = createPath(for: path)
        let request = NSBundleResourceRequest(tags: [path])
        request.loadingPriority = NSBundleResourceRequestLoadingPriorityUrgent
        defer {
            request.endAccessingResources()
        }
        do {
            try await request.beginAccessingResources()
            guard let url = Bundle.main.url(forResource: path, withExtension: "json"), let data = try? Data(contentsOf: url) else {
                log("Mock endpoint not found")
                throw MockError.endpointNotPresent
            }
            return data
        } catch {
            log("Error processing bundle resource request")
            throw error
        }
        
#else
        throw MockError.mockDataNotPresent
#endif
    }
    
    @inlinable
    public static func createPath(for path: String) -> String {
        var updatedPath = path.replacingOccurrences(of: "/", with: "_")
        if updatedPath.hasPrefix("_") {
            updatedPath.removeFirst()
        }
        return updatedPath
    }
    
    public enum MockError: Error, LocalizedError {
        case endpointNotPresent
        case mockDataNotPresent
        /// Use this when a feature is explicitly not available in demo mode
        case featureNotAvailableInDemo(featureName: String)
        
        public var errorDescription: String? {
            switch self {
            case .endpointNotPresent:
                NSLocalizedString("Tato funkce není podporovaná v demo režimu.", comment: "Unsupported in demo")
            case .mockDataNotPresent:
                NSLocalizedString("Tato verze aplikace neobsahuje potřebné soubory pro demo režim.", comment: "No mock files")
            case .featureNotAvailableInDemo(let featureName):
                String(format: NSLocalizedString("%@ není k dispozici v demo režimu.", comment: "Feature not available in demo"), featureName)
            }
        }
        
        /// Returns the feature name if this is a `featureNotAvailableInDemo` error
        public var featureName: String? {
            if case .featureNotAvailableInDemo(let name) = self {
                return name
            }
            return nil
        }
        
        /// Returns true if this error represents a demo mode limitation
        public var isDemoLimitation: Bool {
            switch self {
            case .endpointNotPresent, .featureNotAvailableInDemo:
                return true
            case .mockDataNotPresent:
                return false
            }
        }
    }
}
