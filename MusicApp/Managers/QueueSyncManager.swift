//
//  QueueSyncManager.swift
//  TrackSense
//

import Foundation
import FirebaseDatabase
import MusicKit
internal import Combine
import UIKit
import AVFoundation

struct DeviceEntry: Identifiable, Equatable {
    let id: String
    let type: String          // "ios" | "web"
    let name: String
    let model: String?
    let audioOutputName: String?
    let audioOutputType: String?
    let lastSeen: Double?
}

// Syncs the active queue to Firebase RTDB.
// iPhone is the source of truth — it writes on every queue change.
// All other devices observe and apply the remote queue.
@MainActor
final class QueueSyncManager: ObservableObject {
    static let shared = QueueSyncManager()

    @Published private(set) var isLoadingFromCloud = false
    @Published private(set) var restoredPlaybackTime: TimeInterval = 0
    @Published private(set) var devices: [DeviceEntry] = []
    @Published private(set) var activeDevice: String? = nil

    private var syncCancellables = Set<AnyCancellable>()
    private var queueRef: DatabaseReference?
    private var dbHandle: DatabaseHandle?
    private var devicesRef: DatabaseReference?
    private var devicesListRef: DatabaseReference?
    private var devicesListHandle: DatabaseHandle?
    private var activeDeviceRef: DatabaseReference?
    private var activeDeviceHandle: DatabaseHandle?
    private var connectedRef: DatabaseReference?
    private var connectedHandle: DatabaseHandle?
    private var presenceRef: DatabaseReference?
    private var sessionRef: DatabaseReference?
    private var sessionHandle: DatabaseHandle?
    private var playbackRef: DatabaseReference?
    private var playbackHandle: DatabaseHandle?
    private var newCommandRef: DatabaseReference?
    private var newCommandHandle: DatabaseHandle?
    private var playbackTimeSyncTask: Task<Void, Never>?
    private var lastSyncedShuffleMode: MusicKit.MusicPlayer.ShuffleMode = .off
    private var lastSyncedRepeatMode: MusicKit.MusicPlayer.RepeatMode = .none
    @Published private(set) var isYielded = false
    private var routeChangeObserver: Any?
    private var lastAppliedSongIDWhileYielded: String?
    private var cloudPlaybackTime: TimeInterval = 0
    private var cloudPlaybackTimestamp: Double = 0  // ms since epoch

    private let isPhone = UIDevice.current.userInterfaceIdiom == .phone

    private init() {
        routeChangeObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.writeDeviceInfo()
            }
        }
    }

    func configure(userID: String?) {
        syncCancellables.removeAll()
        playbackTimeSyncTask?.cancel()
        playbackTimeSyncTask = nil
        if let ref = queueRef, let handle = dbHandle {
            ref.removeObserver(withHandle: handle)
            dbHandle = nil
        }
        queueRef = nil
        if let ref = devicesListRef, let handle = devicesListHandle {
            ref.removeObserver(withHandle: handle)
            devicesListHandle = nil
        }
        devicesListRef = nil
        if let ref = activeDeviceRef, let handle = activeDeviceHandle {
            ref.removeObserver(withHandle: handle)
            activeDeviceHandle = nil
        }
        activeDeviceRef = nil
        if let ref = connectedRef, let handle = connectedHandle {
            ref.removeObserver(withHandle: handle)
            connectedHandle = nil
        }
        connectedRef = nil
        presenceRef?.removeValue()
        presenceRef = nil
        if let ref = sessionRef, let handle = sessionHandle {
            ref.removeObserver(withHandle: handle)
            sessionHandle = nil
        }
        sessionRef = nil
        if let ref = playbackRef, let handle = playbackHandle {
            ref.removeObserver(withHandle: handle)
            playbackHandle = nil
        }
        playbackRef = nil
        if let ref = newCommandRef, let handle = newCommandHandle {
            ref.removeObserver(withHandle: handle)
            newCommandHandle = nil
        }
        newCommandRef = nil
        isYielded = false
        lastAppliedSongIDWhileYielded = nil
        cloudPlaybackTime = 0
        cloudPlaybackTimestamp = 0
        devices = []
        activeDevice = nil

        guard let uid = userID else { return }
        let ref = Database.database().reference().child("users/\(uid)/queue")
        queueRef = ref
        let deviceID = UIDevice.current.identifierForVendor?.uuidString ?? "unknown"
        devicesRef = Database.database().reference().child("users/\(uid)/devices/\(deviceID)")
        writeDeviceInfo()

        // Listen to the full devices list
        let devListRef = Database.database().reference().child("users/\(uid)/devices")
        devicesListRef = devListRef
        devicesListHandle = devListRef.observe(.value) { [weak self] snapshot in
            Task { @MainActor [weak self] in
                guard let self else { return }
                guard let dict = snapshot.value as? [String: Any] else {
                    self.devices = []
                    return
                }
                var list = dict.compactMap { (key, value) -> DeviceEntry? in
                    guard let d = value as? [String: Any] else { return nil }
                    return DeviceEntry(
                        id: key,
                        type: d["type"] as? String ?? "ios",
                        name: d["name"] as? String ?? "Unknown",
                        model: d["model"] as? String,
                        audioOutputName: d["audioOutputName"] as? String,
                        audioOutputType: d["audioOutputType"] as? String,
                        lastSeen: d["lastSeen"] as? Double
                    )
                }
                list.sort { a, b in
                    if a.type != b.type { return a.type == "ios" }
                    return (a.lastSeen ?? 0) > (b.lastSeen ?? 0)
                }
                self.devices = list
            }
        }

        // Track activeDevice from playback/ and yield when another device claims the role
        let activeDevRef = Database.database().reference().child("users/\(uid)/playback/activeDevice")
        activeDeviceRef = activeDevRef
        activeDeviceHandle = activeDevRef.observe(.value) { [weak self] snapshot in
            let value = snapshot.value as? String
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.activeDevice = value
                guard let value, !value.isEmpty, value != deviceID else { return }
                if !self.isYielded {
                    self.isYielded = true
                    self.playbackTimeSyncTask?.cancel()
                    self.playbackTimeSyncTask = nil
                    ApplicationMusicPlayer.shared.pause()
                }
            }
        }

        let sRef = Database.database().reference().child("users/\(uid)/session")
        sessionRef = sRef
        // Rebuild iOS queue on song change while yielded, keeping it prepared for reclaim
        sessionHandle = sRef.observe(.value) { [weak self] snapshot in
            guard let dict = snapshot.value as? [String: Any],
                  let snapshotSongID = dict["currentSongID"] as? String else { return }
            Task { @MainActor [weak self] in
                guard let self, self.isYielded else { return }
                if snapshotSongID != self.lastAppliedSongIDWhileYielded {
                    self.lastAppliedSongIDWhileYielded = snapshotSongID
                    await self.applyDict(dict, autoPlay: false)
                }
            }
        }

        let pRef = Database.database().reference().child("users/\(uid)/playback")
        playbackRef = pRef
        // Claim the active player role unconditionally for now (Phase 3 adds arbitration).
        pRef.updateChildValues(["activeDevice": deviceID])
        // Track playback position so reclaimPlayback() can seek to the correct time
        playbackHandle = pRef.observe(.value) { [weak self] snapshot in
            guard let dict = snapshot.value as? [String: Any] else { return }
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let pt = dict["playbackTime"] as? Double { self.cloudPlaybackTime = pt }
                if let ts = dict["playbackTimestamp"] as? Double { self.cloudPlaybackTimestamp = ts }
            }
        }

        let newCmdRef = Database.database().reference().child("users/\(uid)/command")
        newCommandRef = newCmdRef
        startNewCommandListener(ref: newCmdRef)

        setupPresence(userID: uid)

        if isPhone {
            startWriting()
            startReading(ref: ref, filterOwnWrites: true)
        } else {
            startReading(ref: ref)
        }
    }

    private func setupPresence(userID: String) {
        let deviceID = UIDevice.current.identifierForVendor?.uuidString ?? "unknown"
        let pRef = Database.database().reference().child("users/\(userID)/presence/\(deviceID)")
        presenceRef = pRef

        let infoRef = Database.database().reference(withPath: ".info/connected")
        connectedRef = infoRef
        connectedHandle = infoRef.observe(.value) { snapshot in
            guard let connected = snapshot.value as? Bool, connected else { return }
            pRef.onDisconnectRemoveValue()
            pRef.setValue(["connectedAt": ServerValue.timestamp()])
        }
    }

    // MARK: - Universal command channel (users/{uid}/command)

    private func startNewCommandListener(ref: DatabaseReference) {
        newCommandHandle = ref.observe(.value) { [weak self] snapshot in
            guard let dict = snapshot.value as? [String: Any],
                  let action = dict["action"] as? String else { return }
            // Discard stale commands — delete the node but don't act.
            if let issuedAt = dict["issuedAt"] as? Double,
               Date().timeIntervalSince1970 * 1000 - issuedAt > 10_000 {
                Task { try? await snapshot.ref.removeValue() }
                return
            }
            Task { @MainActor [weak self] in
                guard let self else { return }
                await self.dispatch(action: action, payload: dict)
                // Only delete the command when iOS is the active player and executed it.
                // When yielded, leave it so the web active player can consume it.
                if !self.isYielded {
                    try? await snapshot.ref.removeValue()
                }
            }
        }
    }

    private func dispatch(action: String, payload: [String: Any]) async {
        guard !isYielded else { return }
        let player = ApplicationMusicPlayer.shared
        switch action {
        case "play":
            try? await player.play()
        case "pause":
            player.pause()
        case "skipNext":
            try? await player.skipToNextEntry()
        case "skipPrevious":
            if player.playbackTime >= 10 {
                player.restartCurrentEntry()
            } else {
                try? await player.skipToPreviousEntry()
            }
        case "skipTo":
            guard let index = payload["index"] as? Int else { return }
            await skipTo(index: index)
        case "requeue":
            guard let index = payload["index"] as? Int else { return }
            await requeue(index: index)
        case "toggleShuffle":
            let current = player.state.shuffleMode ?? .off
            player.state.shuffleMode = current == .songs ? .off : .songs
        case "cycleRepeat":
            switch player.state.repeatMode ?? .none {
            case .none: player.state.repeatMode = .all
            case .all:  player.state.repeatMode = .one
            default:    player.state.repeatMode = MusicPlayer.RepeatMode.none
            }
        default:
            break
        }
    }

    private func skipTo(index: Int) async {
        let shadow = QueueShadow.shared
        let allSongs = shadow.previousSongs.map(\.song)
            + (shadow.currentSong.map { [$0] } ?? [])
            + shadow.upcomingSongs.map(\.song)
        guard index >= 0 && index < allSongs.count else { return }

        let target = allSongs[index]
        let player = ApplicationMusicPlayer.shared

        if let current = shadow.currentSong, current.id == target.id {
            player.playbackTime = 0
            return
        }

        // Rebuild the queue starting at the target — same pattern as apply(), avoids
        // MusicKit crashes from insert+skip when the queue is in certain states.
        // Always play: skipTo is an explicit intent to play the chosen song.
        player.queue = ApplicationMusicPlayer.Queue(for: allSongs, startingAt: target)
        try? await player.play()
    }

    private func requeue(index: Int) async {
        let shadow = QueueShadow.shared
        let allSongs = shadow.previousSongs.map(\.song)
            + (shadow.currentSong.map { [$0] } ?? [])
            + shadow.upcomingSongs.map(\.song)
        guard index >= 0 && index < allSongs.count else { return }
        let target = allSongs[index]
        try? await ApplicationMusicPlayer.shared.queue.insert([target], position: .afterCurrentEntry)
    }

    // MARK: - iPhone: write path

    private func startWriting() {
        Task {
            isLoadingFromCloud = true
            defer { isLoadingFromCloud = false }
            // Prefer the new schema (session/ + playback/) for restore.
            // Falls back to queue/ on first launch after this update (session/ will be absent).
            var restored = false
            if let sRef = sessionRef, let pRef = playbackRef {
                async let sessionFetch = fetchWithRetry(ref: sRef)
                async let playbackFetch = fetchWithRetry(ref: pRef)
                let (sessionSnap, playbackSnap) = await (sessionFetch, playbackFetch)
                if let sessionSnap, var merged = sessionSnap.value as? [String: Any] {
                    if let playbackSnap, let playbackDict = playbackSnap.value as? [String: Any] {
                        merged.merge(playbackDict) { _, new in new }
                    }
                    await applyDict(merged, autoPlay: false)
                    restored = true
                }
            }
            if !restored, let ref = queueRef, let snapshot = await fetchWithRetry(ref: ref) {
                await apply(snapshot: snapshot, autoPlay: false)
            }
            setupWriteObserver()
            startPlaybackTimeSync()
        }
    }

    private func fetchWithRetry(ref: DatabaseReference, attempts: Int = 3) async -> DataSnapshot? {
        var delay: UInt64 = 500_000_000 // 0.5s
        for attempt in 1...attempts {
            if let snapshot = try? await ref.getData() {
                return snapshot
            }
            if attempt < attempts {
                try? await Task.sleep(nanoseconds: delay)
                delay *= 2
            }
        }
        return nil
    }

    private func startPlaybackTimeSync() {
        playbackTimeSyncTask?.cancel()
        playbackTimeSyncTask = Task {
            while !Task.isCancelled {
                let player = ApplicationMusicPlayer.shared
                let isPlaying = player.state.playbackStatus == .playing
                let deviceID = UIDevice.current.identifierForVendor?.uuidString ?? "unknown"
                let audioOutput = Self.audioOutputInfo()

                // Old schema update.
                var queueUpdate: [String: Any] = [
                    "isPlaying": isPlaying,
                    "audioOutput": audioOutput,
                    "deviceID": deviceID,
                    "activeDevice": deviceID
                ]
                if isPlaying {
                    queueUpdate["playbackTime"] = player.playbackTime
                    queueUpdate["playbackTimestamp"] = ServerValue.timestamp()
                }

                // New schema: playback/ heartbeat.
                var playbackUpdate: [String: Any] = [
                    "isPlaying": isPlaying,
                    "audioOutput": audioOutput,
                    "activeDevice": deviceID
                ]
                if isPlaying {
                    playbackUpdate["playbackTime"] = player.playbackTime
                    playbackUpdate["playbackTimestamp"] = ServerValue.timestamp()
                }

                // Shuffle/repeat changes go to queue/ (old) and session/ (new).
                var sessionUpdate: [String: Any] = [:]
                let currentShuffle = player.state.shuffleMode ?? .off
                if currentShuffle != lastSyncedShuffleMode {
                    let shuffleStr = currentShuffle == .songs ? "songs" : "off"
                    queueUpdate["shuffleMode"] = shuffleStr
                    sessionUpdate["shuffleMode"] = shuffleStr
                    lastSyncedShuffleMode = currentShuffle
                }

                let currentRepeat = player.state.repeatMode ?? .none
                if currentRepeat != lastSyncedRepeatMode {
                    let repeatStr: String
                    switch currentRepeat {
                    case .one: repeatStr = "one"
                    case .all: repeatStr = "all"
                    default:   repeatStr = "none"
                    }
                    queueUpdate["repeatMode"] = repeatStr
                    sessionUpdate["repeatMode"] = repeatStr
                    lastSyncedRepeatMode = currentRepeat
                }

                // Fire all writes concurrently — don't await each one in sequence.
                if let ref = queueRef { Task { try? await ref.updateChildValues(queueUpdate) } }
                if let pRef = playbackRef { Task { try? await pRef.updateChildValues(playbackUpdate) } }
                if !sessionUpdate.isEmpty, let sRef = sessionRef { Task { try? await sRef.updateChildValues(sessionUpdate) } }

                try? await Task.sleep(nanoseconds: 500_000_000)
            }
        }
    }

    private func setupWriteObserver() {
        let shadow = QueueShadow.shared
        Publishers.CombineLatest3(shadow.$previousSongs, shadow.$currentSong, shadow.$upcomingSongs)
            .dropFirst()
            .debounce(for: .milliseconds(300), scheduler: RunLoop.main)
            .sink { [weak self] previousSongs, currentSong, upcomingSongs in
                self?.write(previousSongs: previousSongs, currentSong: currentSong, upcomingSongs: upcomingSongs)
            }
            .store(in: &syncCancellables)
    }

    private func write(previousSongs: [QueuedSong], currentSong: Song?, upcomingSongs: [QueuedSong]) {
        if isYielded {
            isYielded = false
            let ownID = UIDevice.current.identifierForVendor?.uuidString ?? "unknown"
            activeDevice = ownID
            Task { try? await playbackRef?.updateChildValues(["activeDevice": ownID]) }
            startPlaybackTimeSync()
        }
        writeDeviceInfo()
        guard let ref = queueRef else { return }
        guard let current = currentSong else {
            ref.removeValue()
            sessionRef?.removeValue()
            playbackRef?.removeValue()
            return
        }
        let allSongs = previousSongs.map(\.song) + [current] + upcomingSongs.map(\.song)
        let player = ApplicationMusicPlayer.shared
        let device = UIDevice.current
        let deviceID = device.identifierForVendor?.uuidString ?? "unknown"
        let shadow = QueueShadow.shared
        let originalIDs = shadow.originalSongs.isEmpty
            ? allSongs.map { $0.id.rawValue }
            : shadow.originalSongs.map { $0.id.rawValue }
        let shuffleStr = player.state.shuffleMode == .songs ? "songs" : "off"
        let repeatStr: String = {
            switch player.state.repeatMode {
            case .one: return "one"
            case .all: return "all"
            default: return "none"
            }
        }()

        // Old schema — kept for web app compatibility during rollout.
        ref.setValue([
            "currentSongID": current.id.rawValue,
            "currentSongMeta": Self.meta(for: current),
            "queueIDs": allSongs.map { $0.id.rawValue },
            "queueMeta": allSongs.map { Self.meta(for: $0) },
            "originalQueueIDs": originalIDs,
            "playbackTime": player.playbackTime,
            "playbackTimestamp": ServerValue.timestamp(),
            "isPlaying": player.state.playbackStatus == .playing,
            "shuffleMode": shuffleStr,
            "repeatMode": repeatStr,
            "deviceID": deviceID,
            "deviceModel": device.model,
            "audioOutput": Self.audioOutputInfo(),
            "activeDevice": deviceID
        ] as [String: Any])

        // New schema.
        sessionRef?.setValue([
            "currentSongID": current.id.rawValue,
            "queueIDs": allSongs.map { $0.id.rawValue },
            "queueMeta": Dictionary(allSongs.map { ($0.id.rawValue, Self.meta(for: $0)) }, uniquingKeysWith: { first, _ in first }),
            "originalQueueIDs": originalIDs,
            "shuffleMode": shuffleStr,
            "repeatMode": repeatStr
        ] as [String: Any])
        playbackRef?.updateChildValues([
            "activeDevice": deviceID,
            "isPlaying": player.state.playbackStatus == .playing,
            "playbackTime": player.playbackTime,
            "playbackTimestamp": ServerValue.timestamp(),
            "audioOutput": Self.audioOutputInfo()
        ])
    }

    func reclaimPlayback() {
        isYielded = false
        lastAppliedSongIDWhileYielded = nil
        let deviceID = UIDevice.current.identifierForVendor?.uuidString ?? "unknown"
        activeDevice = deviceID

        // Compensate for time elapsed since the web's last write to land at the correct position.
        let seekTime: TimeInterval
        if cloudPlaybackTimestamp > 0 {
            let elapsed = (Date().timeIntervalSince1970 * 1000 - cloudPlaybackTimestamp) / 1000
            seekTime = max(0, cloudPlaybackTime + elapsed)
        } else {
            seekTime = cloudPlaybackTime
        }
        cloudPlaybackTime = 0
        cloudPlaybackTimestamp = 0

        Task {
            if let pRef = playbackRef {
                try? await pRef.updateChildValues(["activeDevice": deviceID])
            }
            try? await ApplicationMusicPlayer.shared.play()
            ApplicationMusicPlayer.shared.playbackTime = seekTime
            startPlaybackTimeSync()
        }
    }

    // MARK: - Remote control (when iOS is yielded to browser)

    private func sendCommand(action: String) {
        let deviceID = UIDevice.current.identifierForVendor?.uuidString ?? "unknown"
        newCommandRef?.setValue([
            "action": action,
            "issuedAt": ServerValue.timestamp(),
            "issuerID": deviceID
        ])
    }

    func controlPlayOrPause(isCurrentlyPlaying: Bool) {
        if isYielded {
            sendCommand(action: isCurrentlyPlaying ? "pause" : "play")
        } else {
            Task {
                let player = ApplicationMusicPlayer.shared
                if isCurrentlyPlaying { player.pause() } else { try? await player.play() }
            }
        }
    }

    func controlSkipNext() {
        if isYielded {
            sendCommand(action: "skipNext")
        } else {
            Task { try? await ApplicationMusicPlayer.shared.skipToNextEntry() }
        }
    }

    func controlSkipPrevious(currentPlaybackTime: TimeInterval) {
        if isYielded {
            sendCommand(action: "skipPrevious")
        } else {
            Task {
                let player = ApplicationMusicPlayer.shared
                if currentPlaybackTime < 10 {
                    try? await player.skipToPreviousEntry()
                } else {
                    player.restartCurrentEntry()
                }
            }
        }
    }

    func controlToggleShuffle() {
        if isYielded {
            sendCommand(action: "toggleShuffle")
        } else {
            let player = ApplicationMusicPlayer.shared
            let current = player.state.shuffleMode ?? .off
            player.state.shuffleMode = current == .songs ? .off : .songs
        }
    }

    func controlCycleRepeat() {
        if isYielded {
            sendCommand(action: "cycleRepeat")
        } else {
            let player = ApplicationMusicPlayer.shared
            switch player.state.repeatMode ?? .none {
            case .none: player.state.repeatMode = .all
            case .all:  player.state.repeatMode = .one
            default:    player.state.repeatMode = MusicPlayer.RepeatMode.none
            }
        }
    }

    private func writeDeviceInfo() {
        guard let devicesRef else { return }
        let device = UIDevice.current
        let audioOutput = Self.audioOutputInfo()
        let info: [String: Any] = [
            "type": "ios",
            "model": device.model,
            "name": audioOutput["name"] ?? device.model,
            "audioOutputName": audioOutput["name"] ?? "unknown",
            "audioOutputType": audioOutput["type"] ?? "unknown",
            "lastSeen": ServerValue.timestamp()
        ]
        devicesRef.updateChildValues(info)
    }

    private static func audioOutputInfo() -> [String: String] {
        let output = AVAudioSession.sharedInstance().currentRoute.outputs.first
        return [
            "name": output?.portName ?? "unknown",
            "type": output?.portType.rawValue ?? "unknown"
        ]
    }

    private static func meta(for song: Song) -> [String: Any] {
        var dict: [String: Any] = [
            "title": song.title,
            "artistName": song.artistName ?? "",
            "albumTitle": song.albumTitle ?? ""
        ]
        if let duration = song.duration {
            dict["durationSeconds"] = duration
        }
        return dict
    }

    // MARK: - Non-iPhone: read path

    private func startReading(ref: DatabaseReference, filterOwnWrites: Bool = false) {
        dbHandle = ref.observe(.value) { [weak self] snapshot in
            Task { @MainActor [weak self] in
                guard let self else { return }

                // Active player is the source of truth — it never applies remote
                // snapshots back to itself. The yielded path is the only exception.
                if filterOwnWrites && !isYielded { return }

                if isYielded {
                    guard let dict = snapshot.value as? [String: Any] else { return }
                    // Track web's playback position on every tick so reclaimPlayback() can seek correctly.
                    if let pt = dict["playbackTime"] as? Double { cloudPlaybackTime = pt }
                    if let ts = dict["playbackTimestamp"] as? Double { cloudPlaybackTimestamp = ts }
                    // Only rebuild the iOS queue when the song changes — avoids re-applying on every 500ms web write.
                    guard let snapshotSongID = dict["currentSongID"] as? String else { return }
                    if snapshotSongID != lastAppliedSongIDWhileYielded {
                        lastAppliedSongIDWhileYielded = snapshotSongID
                        await self.apply(snapshot: snapshot, autoPlay: false)
                    }
                    return
                }

                // Skip snapshots that this device itself wrote (iPhone write path).
                if filterOwnWrites,
                   let dict = snapshot.value as? [String: Any],
                   let snapshotDeviceID = dict["deviceID"] as? String,
                   snapshotDeviceID == UIDevice.current.identifierForVendor?.uuidString {
                    return
                }

                // Lightweight path: if the current song hasn't changed, only toggle
                // play/pause without rebuilding the queue (avoids playback interruption).
                if let dict = snapshot.value as? [String: Any],
                   let snapshotSongID = dict["currentSongID"] as? String,
                   let currentEntryID = ApplicationMusicPlayer.shared.queue.currentEntry?.item?.id.rawValue,
                   currentEntryID == snapshotSongID {
                    let isPlaying = dict["isPlaying"] as? Bool ?? true
                    if isPlaying {
                        try? await ApplicationMusicPlayer.shared.play()
                    } else {
                        ApplicationMusicPlayer.shared.pause()
                    }
                    return
                }
                await self.apply(snapshot: snapshot)
            }
        }
    }

    private func apply(snapshot: DataSnapshot, autoPlay: Bool = true) async {
        guard let dict = snapshot.value as? [String: Any] else { return }
        await applyDict(dict, autoPlay: autoPlay)
    }

    private func applyDict(_ dict: [String: Any], autoPlay: Bool = true) async {
        guard let currentIDStr = dict["currentSongID"] as? String else { return }
        // Support both old schema (upcomingIDs) and new schema (queueIDs).
        let queueIDStrs: [String]
        if let ids = dict["queueIDs"] as? [String] {
            queueIDStrs = ids
        } else {
            let upcomingIDStrs = dict["upcomingIDs"] as? [String] ?? []
            queueIDStrs = [currentIDStr] + upcomingIDStrs
        }
        let savedTime: TimeInterval = dict["playbackTime"] as? Double ?? 0
        restoredPlaybackTime = savedTime

        let allIDs = queueIDStrs.map { MusicItemID($0) }

        var libraryRequest = MusicLibraryRequest<Song>()
        libraryRequest.filter(matching: \.id, memberOf: allIDs)
        var byID: [MusicItemID: Song] = [:]
        for attempt in 1...3 {
            if let libraryResponse = try? await libraryRequest.response() {
                for song in libraryResponse.items { byID[song.id] = song }
                break
            }
            if attempt < 3 { try? await Task.sleep(nanoseconds: 500_000_000 << (attempt - 1)) }
        }

        let missingIDs = allIDs.filter { byID[$0] == nil }
        if !missingIDs.isEmpty {
            var catalogRequest = MusicCatalogResourceRequest<Song>(matching: \.id, memberOf: missingIDs)
            for attempt in 1...3 {
                if let catalogResponse = try? await catalogRequest.response() {
                    for song in catalogResponse.items { byID[song.id] = song }
                    break
                }
                if attempt < 3 { try? await Task.sleep(nanoseconds: 500_000_000 << (attempt - 1)) }
            }
        }

        guard !byID.isEmpty else { return }
        guard let currentSong = byID[MusicItemID(currentIDStr)] else { return }

        let currentIndex = queueIDStrs.firstIndex(of: currentIDStr) ?? 0
        let allSongs = queueIDStrs.compactMap { byID[MusicItemID($0)] }
        let previous = currentIndex > 0 ? Array(allSongs[0..<currentIndex]) : []
        let upcoming = currentIndex + 1 < allSongs.count ? Array(allSongs[(currentIndex + 1)...]) : []

        let originalIDStrs = dict["originalQueueIDs"] as? [String] ?? queueIDStrs
        let originalSongs = originalIDStrs.compactMap { byID[MusicItemID($0)] }

        let player = ApplicationMusicPlayer.shared
        player.queue = ApplicationMusicPlayer.Queue(for: allSongs, startingAt: currentSong)
        let shuffleModeStr = dict["shuffleMode"] as? String
        player.state.shuffleMode = shuffleModeStr == "songs" ? .songs : .off
        let repeatModeStr = dict["repeatMode"] as? String
        switch repeatModeStr {
        case "one": player.state.repeatMode = .one
        case "all": player.state.repeatMode = .all
        default:    player.state.repeatMode = MusicPlayer.RepeatMode.none
        }
        let shouldPlay = dict["isPlaying"] as? Bool ?? true
        if autoPlay {
            if shouldPlay {
                try? await player.play()
            } else {
                player.pause()
            }
        }
        player.playbackTime = savedTime
        // Only update QueueShadow when iOS is the active device. Updating it while
        // yielded triggers the write observer and causes an unintended reclaim.
        if !isYielded {
            QueueShadow.shared.currentSong = currentSong
            QueueShadow.shared.previousSongs = previous.map { QueuedSong(song: $0) }
            QueueShadow.shared.upcomingSongs = upcoming.map { QueuedSong(song: $0) }
            QueueShadow.shared.originalSongs = originalSongs
        }
    }
}

