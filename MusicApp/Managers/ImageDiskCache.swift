//
//  ImageDiskCache.swift
//  TrackSense
//

import UIKit
import CryptoKit

actor ImageDiskCache {
    static let shared = ImageDiskCache()

    private let cacheDir: URL

    private init() {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        cacheDir = base.appendingPathComponent("ArtworkCache")
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }

    func image(for url: URL) async -> UIImage? {
        let fileURL = cacheDir.appendingPathComponent(filename(for: url))

        if let data = try? Data(contentsOf: fileURL),
           let image = UIImage(data: data) {
            return image
        }

        return await fetch(from: url)
    }

    func fetch(from url: URL) async -> UIImage? {
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: data) else { return nil }
        let fileURL = cacheDir.appendingPathComponent(filename(for: url))
        try? data.write(to: fileURL, options: .atomic)
        return image
    }

    private func filename(for url: URL) -> String {
        let hash = SHA256.hash(data: Data(url.absoluteString.utf8))
        return hash.compactMap { String(format: "%02x", $0) }.joined() + ".jpg"
    }
}
