//
//  Endpoint.swift
//  MaturantiAPI
//
//  Created by Patrik Svoboda on 03.11.2024.
//

import Foundation

public protocol Endpoint {}

public extension Endpoint {
    @inline(__always)
    static func fetch<Response: Decodable & Sendable>(path: String, query: String? = nil) async throws -> Response {
        try await API.shared.fetch(path: path, query: query, customize: nil)
    }

    @inline(__always)
    static func fetch<Response: Decodable & Sendable>(path: String, query: String? = nil, customize: (@Sendable (inout URLRequest) throws -> Void)? = nil) async throws -> Response {
        try await API.shared.fetch(path: path, query: query, customize: customize)
    }
}
