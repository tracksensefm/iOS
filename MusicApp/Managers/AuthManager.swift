//
//  AuthManager.swift
//  TrackSense
//
//  Created by Russal Arya on 10/11/2025.
//


import FirebaseAuth
import FirebaseDatabase
import FirebaseStorage
import SwiftUI
import AuthenticationServices
import CryptoKit
internal import Combine
#if canImport(UIKit)
import UIKit
#endif

@MainActor
final class AuthManager: ObservableObject {
    @AppStorage("firebaseUID") private var firebaseUID: String = ""
    @Published var userID: String?
    @Published var isAnonymous: Bool = true
    @Published var displayName: String?
    @Published var email: String?
    @Published var linkedProviderIDs: [String] = []
    @Published var photoURL: URL?
    @Published var customEmail: String?
    @Published var username: String?

    init() {
        let current = Auth.auth().currentUser
        userID = current?.uid ?? firebaseUID
        isAnonymous = current?.isAnonymous ?? true
        if let current { applyProviderDetails(current) }
        Task {
            await signInIfNeeded()
        }
    }

    func signInIfNeeded() async {
        if let currentUser = Auth.auth().currentUser {
            applyUserState(currentUser)
            return
        }

        do {
            let result = try await Auth.auth().signInAnonymously()
            applyUserState(result.user)
            print("Signed in anonymously with UID:", result.user.uid)
        } catch {
            print("Auth error:", error.localizedDescription)
        }
    }

    /// Firebase ID token for the HTTP Cloud Functions that require a signed-in
    /// caller. Signs in anonymously first if `AuthManager` hasn't finished yet;
    /// that returns the existing anonymous user rather than creating a new one.
    nonisolated static func idToken() async throws -> String {
        let user: User
        if let current = Auth.auth().currentUser {
            user = current
        } else {
            user = try await Auth.auth().signInAnonymously().user
        }
        return try await user.getIDToken()
    }

    private func applyUserState(_ user: User) {
        userID = user.uid
        firebaseUID = user.uid
        isAnonymous = user.isAnonymous || user.providerData.isEmpty
        applyProviderDetails(user)
        loadCustomEmail(uid: user.uid)
        Task { await uploadDeviceInfo(uid: user.uid) }
    }

    func uploadDeviceInfo(uid: String) async {
        let device = UIDevice.current
        let vendorID = device.identifierForVendor?.uuidString ?? "unknown"
        let info: [String: Any] = [
            "model": device.model,
            "systemVersion": device.systemVersion,
            "name": device.name,
            "appVersion": Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "unknown",
            "lastSeen": ServerValue.timestamp()
        ]
        try? await Database.database().reference()
            .child("users/\(uid)/devices/\(vendorID)")
            .setValue(info)
    }

    private func applyProviderDetails(_ user: User) {
        linkedProviderIDs = user.providerData.map(\.providerID)
        if let provider = user.providerData.first {
            displayName = provider.displayName ?? user.displayName
            email = provider.email ?? user.email
            photoURL = user.providerData.compactMap(\.photoURL).first ?? user.photoURL
        } else {
            displayName = user.displayName
            email = user.email
            photoURL = user.photoURL
        }
    }

    private func loadCustomEmail(uid: String) {
        Database.database().reference()
            .child("users/\(uid)/profile")
            .observeSingleEvent(of: .value) { [weak self] snapshot in
                guard let self, let dict = snapshot.value as? [String: Any] else { return }
                DispatchQueue.main.async {
                    self.customEmail = dict["email"] as? String
                    self.username = dict["username"] as? String
                    if let name = dict["displayName"] as? String, !name.isEmpty {
                        self.displayName = name
                    }
                }
            }
    }

    // MARK: - Account Linking

    func linkWithApple(idTokenString: String, nonce: String, fullName: PersonNameComponents?) async throws {
        let credential = OAuthProvider.appleCredential(
            withIDToken: idTokenString,
            rawNonce: nonce,
            fullName: fullName
        )
        try await linkWithCredential(credential)

        if let fullName, let user = Auth.auth().currentUser {
            let name = PersonNameComponentsFormatter.localizedString(from: fullName, style: .default)
            if !name.isEmpty {
                let changeRequest = user.createProfileChangeRequest()
                changeRequest.displayName = name
                try await changeRequest.commitChanges()
                applyUserState(user)
            }
        }
    }

    func linkWithCredential(_ credential: AuthCredential) async throws {
        guard let user = Auth.auth().currentUser else {
            throw LinkError.noCurrentUser
        }
        let result = try await user.link(with: credential)
        applyUserState(result.user)
    }

    func unlink(providerID: String) async throws {
        guard let user = Auth.auth().currentUser else {
            throw LinkError.noCurrentUser
        }
        let updated = try await user.unlink(fromProvider: providerID)
        applyUserState(updated)
    }

    // MARK: - Profile Editing

    func updateDisplayName(_ name: String) async throws {
        guard let uid = userID, let user = Auth.auth().currentUser else { return }
        let request = user.createProfileChangeRequest()
        request.displayName = name.isEmpty ? nil : name
        try await request.commitChanges()
        let value: Any = name.isEmpty ? NSNull() : name
        try await Database.database().reference()
            .child("users/\(uid)/profile/displayName")
            .setValue(value)
        applyUserState(user)
    }

    func updateCustomEmail(_ newEmail: String) async throws {
        guard let uid = userID else { return }
        let value: Any = newEmail.isEmpty ? NSNull() : newEmail
        try await Database.database().reference()
            .child("users/\(uid)/profile/email")
            .setValue(value)
        await MainActor.run { customEmail = newEmail.isEmpty ? nil : newEmail }
    }

    func updateUsername(_ newUsername: String) async throws {
        guard let url = URL(string: "https://claimusername-6jveqlm3va-uc.a.run.app") else { return }
        let idToken = try await Auth.auth().currentUser?.getIDToken()

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let idToken { req.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization") }
        req.httpBody = try JSONSerialization.data(withJSONObject: ["data": ["username": newUsername.trimmingCharacters(in: .whitespaces)]])

        let (data, response) = try await URLSession.shared.data(for: req)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            struct CallError: Decodable { struct Detail: Decodable { let message: String }; let error: Detail }
            if let body = try? JSONDecoder().decode(CallError.self, from: data) {
                throw UsernameError.custom(body.error.message)
            }
            throw UsernameError.taken
        }

        struct CallResult: Decodable { struct Inner: Decodable { let username: String? }; let result: Inner }
        let decoded = try JSONDecoder().decode(CallResult.self, from: data)
        await MainActor.run { username = decoded.result.username }
    }

    static let profileAvatarCacheURL: URL = {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        return caches.appendingPathComponent("profile_avatar.jpg")
    }()

    func uploadAndSetProfilePhoto(_ data: Data) async throws {
        guard let uid = userID, let user = Auth.auth().currentUser else { return }
        let ref = Storage.storage().reference().child("users/\(uid)/profile/avatar.jpg")
        let metadata = StorageMetadata()
        metadata.contentType = "image/jpeg"
        _ = try await ref.putDataAsync(data, metadata: metadata)
        let url = try await ref.downloadURL()
        let request = user.createProfileChangeRequest()
        request.photoURL = url
        try await request.commitChanges()
        try? data.write(to: Self.profileAvatarCacheURL, options: .atomic)
        applyUserState(user)
    }

    enum LinkError: LocalizedError {
        case noCurrentUser
        var errorDescription: String? { "No signed-in user found." }
    }

    enum UsernameError: LocalizedError {
        case taken
        case custom(String)
        var errorDescription: String? {
            switch self {
            case .taken: return "That username is already taken."
            case .custom(let msg): return msg
            }
        }
    }
}
