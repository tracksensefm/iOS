//
//  ProfilePictureView.swift
//  TrackSense
//

import SwiftUI

struct ProfilePictureView: View {
    @EnvironmentObject var authManager: AuthManager
    let size: CGFloat

    @State private var image: UIImage? = nil

    init(size: CGFloat = 28) {
        self.size = size
    }

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                fallbackIcon
            }
        }
        .task(id: authManager.photoURL) {
            // Show local cache immediately
            if let data = try? Data(contentsOf: AuthManager.profileAvatarCacheURL),
               let cached = UIImage(data: data) {
                image = cached
            }
            // Always fetch fresh from network to catch updates from other devices
            guard let url = authManager.photoURL else { return }
            if let fetched = await ImageDiskCache.shared.fetch(from: url) {
                image = fetched
                if let jpeg = fetched.jpegData(compressionQuality: 0.9) {
                    try? jpeg.write(to: AuthManager.profileAvatarCacheURL, options: .atomic)
                }
            }
        }
    }

    private var fallbackIcon: some View {
        Image(systemName: "person.circle")
            .font(.system(size: size, weight: .medium))
            .foregroundStyle(Color.resonatePurple)
    }
}
