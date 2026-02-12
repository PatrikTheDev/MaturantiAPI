//
//  Helpers.swift
//  MaturantiAPI
//
//  Created by Patrik Svoboda
//

@preconcurrency import BetterCodable
import Foundation
import OSLog

// MARK: - BetterCodable

extension String: @retroactive DefaultCodableStrategy {
    public static var defaultValue: String { "" }
}

// MARK: - Logging

@inline(__always)
public func log(_ items: Any..., forceConsole: Bool = false) {
    debugPrint(items)
}

// MARK: - Utilities

@inlinable
public func configure<V>(_ item: V, _ closure: (inout V) -> Void) -> V {
    var newItem = item
    closure(&newItem)
    return newItem
}

// MARK: - UserDefaults

public extension UserDefaults {
    nonisolated(unsafe) static let appSuite = UserDefaults(suiteName: "group.3VTN34JZNX.com.patrikthedev.Maturanti")!
}

// MARK: - URL

public extension URL {
    @inlinable
    init(_ string: StaticString) {
        guard let url = URL(string: "\(string)") else {
            preconditionFailure("Invalid static URL string: \(string)")
        }
        self = url
    }
}

// MARK: - Filterable

public protocol Filterable {
    var stringForMatching: String { get }
}

public extension Array where Element: Filterable {
    @inlinable
    func filtered(for string: String) -> Self {
        if string.isEmpty { return self }
        return filter { $0.stringForMatching.lowercased().contains(string.lowercased()) }
    }
}

// MARK: - NilledEmptyString

@propertyWrapper
public struct NilledEmptyString: Codable, Equatable, Hashable, ExpressibleByStringLiteral, Sendable {
    private var underlyingValue: String?

    public var wrappedValue: String? {
        get {
            if let underlyingValue, !underlyingValue.isEmpty, !underlyingValue.replacingOccurrences(of: " ", with: "").isEmpty {
                return underlyingValue
            } else {
                return nil
            }
        }
        set {
            if let newValue, !newValue.isEmpty, !newValue.replacingOccurrences(of: " ", with: "").isEmpty {
                underlyingValue = newValue
            } else {
                underlyingValue = nil
            }
        }
    }

    public init(wrappedValue: String?) {
        underlyingValue = wrappedValue
    }

    public init(_ string: String? = nil) {
        underlyingValue = string
    }

    public init(from decoder: Decoder) throws {
        underlyingValue = try? decoder.singleValueContainer().decode(String.self)
    }

    public init(stringLiteral value: StringLiteralType) {
        underlyingValue = value
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(underlyingValue)
    }
}

// MARK: - Optional String

extension Optional where Wrapped == String {
    public var isEmpty: Bool {
        if case .some(let value) = self {
            return value.isEmpty
        }
        return true
    }
}
