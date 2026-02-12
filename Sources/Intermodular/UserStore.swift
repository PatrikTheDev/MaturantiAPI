//
//  UserStore.swift
//  Maturanti
//
//  Created by Patrik Svoboda on 04.12.2021.
//

import Combine
import Foundation
@preconcurrency import KeychainAccess
import OSLog
import SwiftData
import SwiftUI

let keychain = Keychain(service: "com.patrikthedev.Maturanti.API", accessGroup: "3VTN34JZNX.com.patrikthedev.iOS.Maturanti")
    .synchronizable(true)
    .accessibility(.afterFirstUnlock)

extension Logger {
    static let userStore = Logger(subsystem: "com.patrikthedev.Maturanti", category: "UserStore")
}

public final class UserStore: ObservableObject, @unchecked Sendable {
    /// injected to the view hierarchy in MaturantiApp
    public let container: ModelContainer

    init() {
        self.container = try! ModelContainer(for: User.self)
    }

    public var currentUser: User? {
        get async {
            if let _currentUser { return _currentUser }
            return await getCurrentUser()
        }
    }

    /// Semi private, I don't want to expose it but I have no choice
    @Published public var _currentUser: User?

    @MainActor
    public func register(user: User) async throws {
        do {
            try await API.shared.login(username: user.username, password: user.getPassword(), host: user.school.schoolUrl)
            keychain[user.id.uuidString] = user.getPassword()!
        } catch {
            Logger.userStore.error("Failed to register user: \(error.localizedDescription)")
            throw UserError.invalidCredentials
        }
        let context = container.mainContext

        context.insert(user)
        try context.save()
    }

    @MainActor
    public func setCurrentUser(_ user: User) {
        UserDefaults.appSuite.set(user.id.uuidString, forKey: "currentUser")
        if user.getPassword() == nil, let pass = getPassword(for: user) {
            user.setPassword(pass)
        }
        _currentUser = user
        API.shared.token = nil
    }

    @MainActor
    public func removeUser(_ user: User) async throws {
        let context = container.mainContext
        context.delete(user)
        try context.save()
    }

//    public func editUser(id: String, user: User) throws {
//        let context = container.mainContext
//        let descriptor = FetchDescriptor<User>(predicate: #Predicate { user in
//            user
//        })
//    }

    // MARK: - Internals

    @MainActor
    private func getCurrentUser() async -> User? {
        try? await migrateOldUsers()
        let id = UserDefaults.appSuite.string(forKey: "currentUser")
        let context = container.mainContext
        guard let id, let uuid = UUID(uuidString: id) else {
            return try? await fetchFirstUser()
        }
        let descriptor = FetchDescriptor<User>(predicate: #Predicate { user in
            user.id == uuid
        })
        let users = try? context.fetch(descriptor)
        guard let users, !users.isEmpty else {
            return try? await fetchFirstUser()
        }
        if users.isEmpty {
            return try? await fetchFirstUser()
        }
        let newUser = users.first
        return newUser
    }

    @MainActor
    private func fetchFirstUser() async throws -> User? {
        let context = container.mainContext
        let allDescriptor = FetchDescriptor<User>(predicate: #Predicate { _ in true })
        let allUsers = try context.fetch(allDescriptor)
        let newUser = allUsers.first
        if let newId = newUser?.id, let pass = keychain[newId.uuidString]{
            newUser?.setPassword(pass)
            UserDefaults.appSuite.set(newId, forKey: "currentUser")
        }

        return newUser
    }

    @MainActor
    private func getUsers() async throws -> [User] {
        let descriptor = FetchDescriptor<User>(predicate: #Predicate { _ in true })
        let context = container.mainContext
        let users = try context.fetch(descriptor)

        return users
    }

    func getPassword(for user: User) -> String? {
        keychain[user.id.uuidString]
    }

    public enum UserError: Error {
        case invalidCredentials
    }

    /// Semi private, gets called here and in the API, though that may be redundant. Introduced in 1.2, will be removed in 2.2
    @MainActor
    func migrateOldUsers() async throws {
        guard let data = UserDefaults.appSuite.data(forKey: "users") else { return }
        guard let users = try? JSONDecoder().decode([OldUser].self, from: data) else {
            // Something has gone wrong, skiping migration
            log("Huh, the users are corrupted, skipping migration")
            return
        }
        let context = container.mainContext
        for oldUser in users {
            let newUser = User(oldUser: oldUser)
            context.insert(newUser)
            keychain[newUser.id.uuidString] = newUser.getPassword()!
        }
        try context.save()
        UserDefaults.appSuite.removeObject(forKey: "users")
    }

    public static let shared = UserStore()
}

@Model
public class User: Identifiable, @unchecked Sendable {
    @Attribute(.unique) public var id: UUID
    public var name: String
    public var username: String
    
    @MainActor
    public func getPassword() -> String? {
        if let _password { return _password }
        _password = UserStore.shared.getPassword(for: self)
        return _password
    }

    public func setPassword(_ newPassword: String) {
        _password = newPassword
    }

    @Transient private var _password: String?
    public var school: School

    public init(id: UUID, name: String, username: String, password: String, school: School) {
        self.id = id
        self.name = name
        self.username = username

        self.school = school
        self.setPassword(password)
    }

    public init(oldUser: OldUser) {
        self.id = oldUser.id
        self.name = oldUser.name
        self.username = oldUser.username
        
        self.school = oldUser.school
        self.setPassword(oldUser.password)
    }

    public static let `default` = User(
        id: UUID(),
        name: "Default user",
        username: "",
        password: "",
        school: .default
    )
}

//! DO NOT TOUCH, used for migrations
public struct OldUser: Codable, Sendable {
    var id: UUID
    var name: String
    var username: String
    var password: String
    var school: School
}
