//
//  SettingsView.swift
//  TrackSense
//
//  Created by Russal Arya on 15/4/2026.
//

import SwiftUI
import MusicKit
// import PhotosUI // unused while profile editing is hidden
import FirebaseAuth
import FirebaseDatabase

struct SettingsView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var songLibraryManager: SongLibraryManager

//    @State private var shareCode: String? = nil
//    @State private var isGeneratingCode = false
//    @State private var shareCodeError: String? = nil
//    @State private var shareCodeCopied = false

    @State private var authCode: String? = nil
    @State private var authCodeExpiry: Date? = nil
    @State private var isGeneratingAuthCode = false
    @State private var authCodeError: String? = nil
    @State private var authCodeCopied = false

    @State private var isEnteringAuthCode = false
    @State private var enteredAuthCode: String = ""
    @State private var isRedeemingAuthCode = false
    @State private var redeemAuthCodeError: String? = nil

//    @State private var isEditingProfile = false

    @AppStorage("lastStatsSync") var lastStatsSync: Date?
    @AppStorage("autoSync") var autoSync: Bool = true
    @AppStorage("syncOnRefresh") var syncOnRefresh: Bool = true

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
    }

    private var buildNumber: String {
        Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
    }

    private var truncatedUID: String {
        guard let uid = authManager.userID else { return "Not signed in" }
        return String(uid.prefix(8)) + "••••••••"
    }

    var body: some View {
        NavigationStack {
            List {
                // MARK: Account header
                HStack(spacing: 14) {
                    ProfilePictureView(size: 36)

                    VStack(alignment: .leading, spacing: 3) {
                        if let name = authManager.displayName {
                            Text(name)
                                .font(.montserrat(size: 16, weight: .bold))
                                .tracking(16 * -0.025)
                        } else if authManager.isAnonymous {
                            Text("Anonymous account")
                                .font(.montserrat(size: 16, weight: .bold))
                                .tracking(16 * -0.025)
                        } else {
                            Text("Account")
                                .font(.montserrat(size: 16, weight: .bold))
                                .tracking(16 * -0.025)
                        }

                        if let username = authManager.username {
                            Text("@\(username)")
                                .font(.montserrat(size: 12, weight: .medium))
                                .tracking(12 * -0.025)
                                .foregroundStyle(Color.resonatePurple.opacity(0.8))
                        } else {
                            let shownEmail = authManager.email ?? authManager.customEmail
                            if let email = shownEmail {
                                Text(email)
                                    .font(.montserrat(size: 12, weight: .medium))
                                    .tracking(12 * -0.025)
                                    .foregroundStyle(Color.secondary)
                            } else {
                                Text(truncatedUID)
                                    .font(.montserrat(size: 12, weight: .medium))
                                    .tracking(12 * -0.025)
                                    .foregroundStyle(Color.secondary)
                            }
                        }
                    }

                    Spacer()

//                    Button {
//                        isEditingProfile = true
//                    } label: {
//                        Image(systemName: "pencil")
//                            .font(.system(size: 16, weight: .bold))
//                            .foregroundStyle(Color.resonatePurple)
//                            .padding(8)
//                            .background(Color.resonatePurple.opacity(0.08))
//                            .clipShape(Circle())
//                    }
//                    .buttonStyle(.borderless)
                }
                .padding(.horizontal)
                .padding(.vertical, 12)
                .background(
                    Capsule()
                        .fill(Color.resonatePurple.opacity(0.06))
                )
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
//                .sheet(isPresented: $isEditingProfile) {
//                    EditProfileSheet()
//                        .environmentObject(authManager)
//                }

                // MARK: Sync
                Section {
                    Toggle(isOn: $autoSync) {
                        Label {
                            Text("Auto-sync on launch")
                                .font(.montserrat(size: 15, weight: .medium))
                                .tracking(15 * -0.025)
                        } icon: {
                            Image(systemName: "arrow.clockwise.icloud")
                                .foregroundStyle(Color.resonatePurple)
                        }
                    }
                    .tint(.resonatePurple)
                    
//                    Toggle(isOn: $syncOnRefresh) {
//                        Label {
//                            Text("Sync on refresh")
//                                .font(.montserrat(size: 15, weight: .medium))
//                                .tracking(15 * -0.025)
//                        } icon: {
//                            Image(systemName: "arrow.clockwise.icloud")
//                                .foregroundStyle(Color.resonatePurple)
//                        }
//                    }
//                    .tint(.resonatePurple)

                    HStack {
                        Label {
                            Text("Last synced")
                                .font(.montserrat(size: 15, weight: .medium))
                                .tracking(15 * -0.025)
                        } icon: {
                            Image(systemName: "clock")
                                .foregroundStyle(Color.resonatePurple)
                        }
                        Spacer()
                        Text(lastStatsSync?.formatted(date: .abbreviated, time: .shortened) ?? "Never")
                            .font(.montserrat(size: 15, weight: .medium))
                            .tracking(15 * -0.025)
                            .foregroundStyle(Color.secondary)
                    }
                } header: {
                    Text("Sync")
                        .font(.montserrat(size: 14, weight: .semibold))
                        .tracking(14 * -0.025)
                }

                // MARK: Library
                Section {
                    HStack {
                        Label {
                            Text("Songs")
                                .font(.montserrat(size: 15, weight: .medium))
                                .tracking(15 * -0.025)
                        } icon: {
                            Image(systemName: "music.note")
                                .foregroundStyle(Color.resonatePurple)
                        }
                        Spacer()
                        Text(songLibraryManager.songs.count.formatted())
                            .font(.montserrat(size: 15, weight: .semibold))
                            .tracking(15 * -0.025)
                            .foregroundStyle(Color.secondary)
                    }

                    HStack {
                        Label {
                            Text("Library status")
                                .font(.montserrat(size: 15, weight: .medium))
                                .tracking(15 * -0.025)
                        } icon: {
                            Image(systemName: songLibraryManager.isLoading ? "hourglass" : "checkmark.circle")
                                .foregroundStyle(Color.resonatePurple)
                        }
                        Spacer()
                        Text(songLibraryManager.isLoading ? "Loading…" : "Up to date")
                            .font(.montserrat(size: 15, weight: .medium))
                            .tracking(15 * -0.025)
                            .foregroundStyle(Color.secondary)
                    }
                } header: {
                    Text("Library")
                        .font(.montserrat(size: 14, weight: .semibold))
                        .tracking(14 * -0.025)
                }

                // MARK: Share (hidden until share code UX is decided)
//                Section {
//                    if let code = shareCode {
//                        VStack(alignment: .leading, spacing: 14) {
//                            HStack(spacing: 6) {
//                                Image(systemName: "person.2.badge.key")
//                                    .font(.system(size: 12, weight: .semibold))
//                                    .foregroundStyle(Color.resonatePurple)
//                                Text("Share Code")
//                                    .font(.montserrat(size: 12, weight: .semibold))
//                                    .tracking(12 * -0.025)
//                                    .foregroundStyle(.secondary)
//                            }
//
//                            Text(code)
//                                .font(.system(size: 32, weight: .bold, design: .monospaced))
//                                .tracking(6)
//                                .foregroundStyle(Color.primary)
//                                .frame(maxWidth: .infinity, alignment: .leading)
//
//                            HStack(spacing: 10) {
//                                Button {
//                                    UIPasteboard.general.string = code
//                                    shareCodeCopied = true
//                                    Task {
//                                        try? await Task.sleep(nanoseconds: 1_500_000_000)
//                                        await MainActor.run { shareCodeCopied = false }
//                                    }
//                                } label: {
//                                    Label(shareCodeCopied ? "Copied" : "Copy", systemImage: shareCodeCopied ? "checkmark" : "doc.on.doc")
//                                        .font(.montserrat(size: 13, weight: .semibold))
//                                        .tracking(13 * -0.025)
//                                        .foregroundStyle(shareCodeCopied ? .secondary : Color.resonatePurple)
//                                        .frame(maxWidth: .infinity)
//                                        .padding(.vertical, 9)
//                                        .background(Color.resonatePurple.opacity(0.08))
//                                        .cornerRadius(10)
//                                }
//                                .animation(.easeInOut(duration: 0.2), value: shareCodeCopied)
//
//                                Button {
//                                    shareCode = nil
//                                    generateShareCode()
//                                } label: {
//                                    if isGeneratingCode {
//                                        ProgressView()
//                                            .frame(maxWidth: .infinity)
//                                            .padding(.vertical, 9)
//                                            .background(Color.resonatePurple.opacity(0.08))
//                                            .cornerRadius(10)
//                                    } else {
//                                        Label("Refresh", systemImage: "arrow.clockwise")
//                                            .font(.montserrat(size: 13, weight: .semibold))
//                                            .tracking(13 * -0.025)
//                                            .foregroundStyle(Color.resonatePurple)
//                                            .frame(maxWidth: .infinity)
//                                            .padding(.vertical, 9)
//                                            .background(Color.resonatePurple.opacity(0.08))
//                                            .cornerRadius(10)
//                                    }
//                                }
//                                .disabled(isGeneratingCode)
//                            }
//                            .buttonStyle(.borderless)
//                        }
//                        .padding(.vertical, 6)
//                    } else {
//                        Button {
//                            generateShareCode()
//                        } label: {
//                            Label {
//                                Text("Generate share code")
//                                    .font(.montserrat(size: 15, weight: .medium))
//                                    .tracking(15 * -0.025)
//                            } icon: {
//                                if isGeneratingCode {
//                                    ProgressView()
//                                } else {
//                                    Image(systemName: "person.badge.plus")
//                                        .foregroundStyle(Color.resonatePurple)
//                                }
//                            }
//                        }
//                        .disabled(isGeneratingCode)
//                        .foregroundStyle(Color.primary)
//                    }
//
//                    if let error = shareCodeError {
//                        Text(error)
//                            .font(.montserrat(size: 13))
//                            .foregroundStyle(.red)
//                    }
//                } header: {
//                    Text("Share")
//                        .font(.montserrat(size: 14, weight: .semibold))
//                        .tracking(14 * -0.025)
//                }

                // MARK: Link Device
                Section {
                    if let code = authCode, let expiry = authCodeExpiry {
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 6) {
                                Image(systemName: "key.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(Color.resonatePurple)
                                Text("Auth Code")
                                    .font(.montserrat(size: 12, weight: .semibold))
                                    .tracking(12 * -0.025)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Text("Expires \(expiry, style: .relative)")
                                    .font(.montserrat(size: 12))
                                    .tracking(12 * -0.025)
                                    .foregroundStyle(.secondary)
                            }

                            Text(code)
                                .font(.system(size: 32, weight: .bold, design: .monospaced))
                                .tracking(6)
                                .foregroundStyle(Color.primary)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            HStack(spacing: 10) {
                                Button {
                                    UIPasteboard.general.string = code
                                    authCodeCopied = true
                                    Task {
                                        try? await Task.sleep(nanoseconds: 1_500_000_000)
                                        await MainActor.run { authCodeCopied = false }
                                    }
                                } label: {
                                    Label(authCodeCopied ? "Copied" : "Copy", systemImage: authCodeCopied ? "checkmark" : "doc.on.doc")
                                        .font(.montserrat(size: 13, weight: .semibold))
                                        .tracking(13 * -0.025)
                                        .foregroundStyle(authCodeCopied ? .secondary : Color.resonatePurple)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(Color.resonatePurple.opacity(0.08))
                                        .cornerRadius(10)
                                }
                                .animation(.easeInOut(duration: 0.2), value: authCodeCopied)

                                Button {
                                    authCode = nil
                                    authCodeExpiry = nil
                                    generateAuthCode()
                                } label: {
                                    if isGeneratingAuthCode {
                                        ProgressView()
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 9)
                                            .background(Color.resonatePurple.opacity(0.08))
                                            .cornerRadius(10)
                                    } else {
                                        Label("Refresh", systemImage: "arrow.clockwise")
                                            .font(.montserrat(size: 13, weight: .semibold))
                                            .tracking(13 * -0.025)
                                            .foregroundStyle(Color.resonatePurple)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 9)
                                            .background(Color.resonatePurple.opacity(0.08))
                                            .cornerRadius(10)
                                    }
                                }
                                .disabled(isGeneratingAuthCode)
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 6)
                    } else {
                        Button {
                            generateAuthCode()
                        } label: {
                            Label {
                                Text("Generate auth code")
                                    .font(.montserrat(size: 15, weight: .medium))
                                    .tracking(15 * -0.025)
                            } icon: {
                                if isGeneratingAuthCode {
                                    ProgressView()
                                } else {
                                    Image(systemName: "key")
                                        .foregroundStyle(Color.resonatePurple)
                                }
                            }
                        }
                        .disabled(isGeneratingAuthCode)
                        .foregroundStyle(Color.primary)
                    }

                    if let error = authCodeError {
                        Text(error)
                            .font(.montserrat(size: 13))
                            .foregroundStyle(.red)
                    }

                    if authManager.userID == nil {
                        if isEnteringAuthCode {
                            VStack(alignment: .leading, spacing: 10) {
                                TextField("Auth code", text: $enteredAuthCode)
                                    .font(.montserrat(size: 15))
                                    .tracking(15 * -0.025)
                                    .textInputAutocapitalization(.characters)
                                    .autocorrectionDisabled()
                                HStack {
                                    Button("Cancel") {
                                        isEnteringAuthCode = false
                                        enteredAuthCode = ""
                                        redeemAuthCodeError = nil
                                    }
                                    .font(.montserrat(size: 14, weight: .medium))
                                    .foregroundStyle(.secondary)

                                    Spacer()

                                    Button {
                                        redeemAuthCode()
                                    } label: {
                                        if isRedeemingAuthCode {
                                            ProgressView()
                                        } else {
                                            Text("Link device")
                                                .font(.montserrat(size: 14, weight: .semibold))
                                                .tracking(14 * -0.025)
                                        }
                                    }
                                    .disabled(enteredAuthCode.isEmpty || isRedeemingAuthCode)
                                    .foregroundStyle(Color.resonatePurple)
                                }
                                if let error = redeemAuthCodeError {
                                    Text(error)
                                        .font(.montserrat(size: 13))
                                        .foregroundStyle(.red)
                                }
                            }
                            .padding(.vertical, 4)
                        } else {
                            Button {
                                isEnteringAuthCode = true
                            } label: {
                                Label {
                                    Text("Sign in on this device")
                                        .font(.montserrat(size: 15, weight: .medium))
                                        .tracking(15 * -0.025)
                                } icon: {
                                    Image(systemName: "iphone.badge.plus")
                                        .foregroundStyle(Color.resonatePurple)
                                }
                            }
                            .foregroundStyle(Color.primary)
                        }
                    }
                } header: {
                    Text("Link a device")
                        .font(.montserrat(size: 14, weight: .semibold))
                        .tracking(14 * -0.025)
                } footer: {
                    Text("Use the auth code to sign in to other devices with the same account.")
                        .font(.montserrat(size: 12))
                        .tracking(12 * -0.025)
                }

                // MARK: About
                Section {
                    HStack {
                        Label {
                            Text("Version")
                                .font(.montserrat(size: 15, weight: .medium))
                                .tracking(15 * -0.025)
                        } icon: {
                            Image(systemName: "info.circle")
                                .foregroundStyle(Color.resonatePurple)
                        }
                        Spacer()
                        Text("\(appVersion) (\(buildNumber))")
                            .font(.montserrat(size: 15, weight: .medium))
                            .tracking(15 * -0.025)
                            .foregroundStyle(Color.secondary)
                    }
                } header: {
                    Text("About")
                        .font(.montserrat(size: 14, weight: .semibold))
                        .tracking(14 * -0.025)
                }
            }
            .listSectionSpacing(.compact)
            .padding(.top, -40)
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { /* loadShareCode() */ }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text("Settings")
                        .font(.montserrat(size: 17, weight: .bold))
                        .tracking(17 * -0.025)
                }
            }
        }
    }

    // MARK: - Share Code (hidden until share code UX is decided)

//    private func loadShareCode() {
//        guard let uid = authManager.userID else { return }
//        Database.database().reference()
//            .child("users/\(uid)/shareCode")
//            .observeSingleEvent(of: .value) { snapshot in
//                if let code = snapshot.value as? String {
//                    DispatchQueue.main.async { self.shareCode = code }
//                }
//            }
//    }
//
//    private func generateShareCode() {
//        guard authManager.userID != nil else { return }
//        guard let url = URL(string: "https://createsharecode-6jveqlm3va-uc.a.run.app") else { return }
//
//        isGeneratingCode = true
//        shareCodeError = nil
//
//        Task {
//            do {
//                let idToken = try await Auth.auth().currentUser?.getIDToken()
//                var request = URLRequest(url: url)
//                request.httpMethod = "POST"
//                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
//                if let idToken {
//                    request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
//                }
//                request.httpBody = try JSONSerialization.data(withJSONObject: ["data": [:]])
//
//                let (_, response) = try await URLSession.shared.data(for: request)
//                guard (response as? HTTPURLResponse)?.statusCode == 200 else {
//                    throw URLError(.badServerResponse)
//                }
//
//                await MainActor.run {
//                    isGeneratingCode = false
//                    loadShareCode()
//                }
//            } catch {
//                await MainActor.run {
//                    isGeneratingCode = false
//                    shareCodeError = "Failed to generate code. Please try again."
//                }
//            }
//        }
//    }

    // MARK: - Auth Code

    private func generateAuthCode() {
        guard authManager.userID != nil else { return }
        guard let url = URL(string: "https://generateauthcode-6jveqlm3va-uc.a.run.app") else { return }

        isGeneratingAuthCode = true
        authCodeError = nil

        Task {
            do {
                let idToken = try await Auth.auth().currentUser?.getIDToken()
                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                if let idToken {
                    request.setValue("Bearer \(idToken)", forHTTPHeaderField: "Authorization")
                }
                request.httpBody = try JSONSerialization.data(withJSONObject: ["data": [:]])

                let (data, response) = try await URLSession.shared.data(for: request)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                    throw URLError(.badServerResponse)
                }

                struct CallResult: Decodable {
                    struct Inner: Decodable { let code: String }
                    let result: Inner
                }
                let decoded = try JSONDecoder().decode(CallResult.self, from: data)

                await MainActor.run {
                    authCode = decoded.result.code
                    authCodeExpiry = Date().addingTimeInterval(3600)
                    isGeneratingAuthCode = false
                }
            } catch {
                await MainActor.run {
                    isGeneratingAuthCode = false
                    authCodeError = "Failed to generate auth code. Please try again."
                }
            }
        }
    }

    private func redeemAuthCode() {
        let code = enteredAuthCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard !code.isEmpty else { return }
        var components = URLComponents(string: "https://validateauthcode-6jveqlm3va-uc.a.run.app")!
        components.queryItems = [URLQueryItem(name: "code", value: code)]
        guard let url = components.url else { return }

        isRedeemingAuthCode = true
        redeemAuthCodeError = nil

        Task {
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                guard (response as? HTTPURLResponse)?.statusCode == 200 else {
                    throw URLError(.badServerResponse)
                }

                struct ValidateResult: Decodable {
                    let valid: Bool
                    let customToken: String?
                }
                let decoded = try JSONDecoder().decode(ValidateResult.self, from: data)
                guard decoded.valid, let customToken = decoded.customToken else {
                    throw URLError(.userAuthenticationRequired)
                }
                let result = try await Auth.auth().signIn(withCustomToken: customToken)
                await authManager.uploadDeviceInfo(uid: result.user.uid)

                await MainActor.run {
                    isRedeemingAuthCode = false
                    isEnteringAuthCode = false
                    enteredAuthCode = ""
                }
            } catch {
                await MainActor.run {
                    isRedeemingAuthCode = false
                    redeemAuthCodeError = "Invalid or expired code. Please try again."
                }
            }
        }
    }

}

// MARK: - Edit Profile Sheet (hidden until profile editing is reliable)

//private struct EditProfileSheet: View {
//    @EnvironmentObject var authManager: AuthManager
//    @Environment(\.dismiss) private var dismiss
//
//    @State private var displayName: String = ""
//    @State private var username: String = ""
//    @State private var email: String = ""
//    @State private var photoItem: PhotosPickerItem? = nil
//    @State private var previewImage: UIImage? = nil
//
//    @State private var isSaving = false
//    @State private var saveError: String? = nil
//
//    var body: some View {
//        NavigationStack {
//            List {
//                Section {
//                    HStack {
//                        Spacer()
//                        PhotosPicker(selection: $photoItem, matching: .images) {
//                            ZStack(alignment: .bottomTrailing) {
//                                Group {
//                                    if let img = previewImage {
//                                        Image(uiImage: img)
//                                            .resizable()
//                                            .scaledToFill()
//                                            .frame(width: 80, height: 80)
//                                            .clipShape(Circle())
//                                    } else if let url = authManager.photoURL {
//                                        AsyncImage(url: url) { phase in
//                                            switch phase {
//                                            case .success(let image):
//                                                image.resizable().scaledToFill()
//                                                    .frame(width: 80, height: 80)
//                                                    .clipShape(Circle())
//                                            default:
//                                                Image(systemName: "person.circle.fill")
//                                                    .resizable()
//                                                    .foregroundStyle(Color.resonatePurple)
//                                                    .frame(width: 80, height: 80)
//                                            }
//                                        }
//                                    } else {
//                                        Image(systemName: "person.circle.fill")
//                                            .resizable()
//                                            .foregroundStyle(Color.resonatePurple)
//                                            .frame(width: 80, height: 80)
//                                    }
//                                }
//
//                                Circle()
//                                    .fill(Color.resonatePurple)
//                                    .frame(width: 24, height: 24)
//                                    .overlay(
//                                        Image(systemName: "camera.fill")
//                                            .font(.system(size: 11, weight: .semibold))
//                                            .foregroundStyle(.white)
//                                    )
//                            }
//                        }
//                        Spacer()
//                    }
//                    .listRowBackground(Color.clear)
//                    .listRowSeparator(.hidden)
//                    .padding(.vertical, 8)
//                }
//
//                Section {
//                    HStack {
//                        Image(systemName: "person")
//                            .foregroundStyle(Color.resonatePurple)
//                            .frame(width: 24)
//                        TextField("Display name", text: $displayName)
//                            .font(.montserrat(size: 15))
//                            .tracking(15 * -0.025)
//                            .autocorrectionDisabled()
//                    }
//
//                    HStack {
//                        Image(systemName: "at")
//                            .foregroundStyle(Color.resonatePurple)
//                            .frame(width: 24)
//                        TextField("Username", text: $username)
//                            .font(.montserrat(size: 15))
//                            .tracking(15 * -0.025)
//                            .textInputAutocapitalization(.never)
//                            .autocorrectionDisabled()
//                    }
//
//                    HStack {
//                        Image(systemName: "envelope")
//                            .foregroundStyle(Color.resonatePurple)
//                            .frame(width: 24)
//                        TextField("Email", text: $email)
//                            .font(.montserrat(size: 15))
//                            .tracking(15 * -0.025)
//                            .keyboardType(.emailAddress)
//                            .textInputAutocapitalization(.never)
//                            .autocorrectionDisabled()
//                    }
//                }
//
//                if let error = saveError {
//                    Text(error)
//                        .font(.montserrat(size: 13))
//                        .foregroundStyle(.red)
//                        .listRowBackground(Color.clear)
//                }
//            }
//            .listSectionSpacing(.compact)
//            .navigationBarTitleDisplayMode(.inline)
//            .toolbar {
//                ToolbarItem(placement: .principal) {
//                    Text("Edit Profile")
//                        .font(.montserrat(size: 17, weight: .bold))
//                        .tracking(17 * -0.025)
//                }
//                ToolbarItem(placement: .cancellationAction) {
//                    Button("Cancel") { dismiss() }
//                        .font(.montserrat(size: 15, weight: .medium))
//                        .foregroundStyle(Color.secondary)
//                }
//                ToolbarItem(placement: .confirmationAction) {
//                    Button { save() } label: {
//                        if isSaving {
//                            ProgressView()
//                        } else {
//                            Text("Save")
//                                .font(.montserrat(size: 15, weight: .semibold))
//                        }
//                    }
//                    .foregroundStyle(Color.resonatePurple)
//                    .disabled(isSaving)
//                }
//            }
//            .onChange(of: photoItem) { _, newItem in
//                guard let newItem else { return }
//                Task {
//                    if let data = try? await newItem.loadTransferable(type: Data.self),
//                       let img = UIImage(data: data) {
//                        await MainActor.run { previewImage = img }
//                    }
//                }
//            }
//            .onAppear {
//                displayName = authManager.displayName ?? ""
//                username = authManager.username ?? ""
//                email = authManager.email ?? authManager.customEmail ?? ""
//            }
//        }
//    }
//
//    private func save() {
//        isSaving = true
//        saveError = nil
//        Task {
//            do {
//                let trimmedName = displayName.trimmingCharacters(in: .whitespaces)
//                let trimmedEmail = email.trimmingCharacters(in: .whitespaces)
//
//                if let img = previewImage,
//                   let jpeg = img.resized(to: CGSize(width: 256, height: 256))
//                               .jpegData(compressionQuality: 0.6) {
//                    try await authManager.uploadAndSetProfilePhoto(jpeg)
//                }
//
//                try await authManager.updateDisplayName(trimmedName)
//                try await authManager.updateUsername(username.trimmingCharacters(in: .whitespaces))
//                try await authManager.updateCustomEmail(trimmedEmail)
//
//                await MainActor.run {
//                    isSaving = false
//                    dismiss()
//                }
//            } catch {
//                await MainActor.run {
//                    isSaving = false
//                    saveError = error.localizedDescription
//                }
//            }
//        }
//    }
//}


//private extension UIImage {
//    func resized(to size: CGSize) -> UIImage {
//        let format = UIGraphicsImageRendererFormat()
//        format.scale = 1
//        let renderer = UIGraphicsImageRenderer(size: size, format: format)
//        return renderer.image { _ in
//            let scale = max(size.width / self.size.width, size.height / self.size.height)
//            let drawSize = CGSize(width: self.size.width * scale, height: self.size.height * scale)
//            let origin = CGPoint(
//                x: (size.width - drawSize.width) / 2,
//                y: (size.height - drawSize.height) / 2
//            )
//            draw(in: CGRect(origin: origin, size: drawSize))
//        }
//    }
//}

