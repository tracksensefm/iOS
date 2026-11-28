//
//  DevicesView.swift
//  TrackSense
//
//  Created by Russal Arya on 7/6/2026.
//

import SwiftUI
import AVKit
import AVFoundation
import UIKit

struct DevicesView: View {
    let color: Color
    let bgColor: Color

    @ObservedObject private var queueSync = QueueSyncManager.shared

    private var myDeviceId: String {
        UIDevice.current.identifierForVendor?.uuidString ?? ""
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(
                    title: "Devices",
                    subtitle: "Choose where to play",
                    hasLeadingPadding: false
                )

                VStack(spacing: 8) {
                    ForEach(queueSync.devices) { device in
                        deviceRow(device)
                    }

                    if !queueSync.devices.isEmpty {
                        Rectangle()
                            .fill(color.opacity(0.08))
                            .frame(height: 1)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 6)
                    }

                    airPlayRow
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 24)
        }
        .foregroundStyle(color)
        .background(bgColor)
        .toolbar(.hidden, for: .navigationBar)
    }

    @ViewBuilder
    private func deviceRow(_ device: DeviceEntry) -> some View {
        let isActive = queueSync.activeDevice == device.id
        let isMe = device.id == myDeviceId

        HStack(spacing: 14) {
            Image(systemName: sfSymbol(for: device))
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(isActive ? color : color.opacity(0.35))
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 1) {
                Text(device.name)
                    .font(.montserrat(size: 15, weight: .bold))
                    .foregroundStyle(isActive ? color : color.opacity(0.4))
                    .lineLimit(1)

                if let model = device.model, !model.isEmpty, model != device.name {
                    Text(model)
                        .font(.montserrat(size: 13))
                        .foregroundStyle(color.opacity(0.5))
                        .lineLimit(1)
                }
            }

            Spacer()

            if !isActive && isMe {
                Button {
                    QueueSyncManager.shared.reclaimPlayback()
                } label: {
                    Text("Play on iPhone")
                        .font(.montserrat(size: 12, weight: .semibold))
                        .foregroundStyle(color)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(color.opacity(0.08))
                        .overlay(
                            Capsule()
                                .strokeBorder(color.opacity(0.15), lineWidth: 1)
                        )
                        .clipShape(Capsule())
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 14)
                .fill(isActive ? color.opacity(0.06) : Color.clear)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14)
                .strokeBorder(isActive ? color.opacity(0.12) : Color.clear, lineWidth: 1)
        )
    }

    private var airPlayRow: some View {
        ZStack {
            // Invisible native AirPlay picker — receives all taps
            AirPlayPickerRepresentable(tintColor: UIColor(color), activeTintColor: UIColor(color))
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Visual content — no hit testing, taps fall through to picker
            HStack(spacing: 14) {
                Image(systemName: "airplayvideo")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(color.opacity(0.65))
                    .frame(width: 30)

                VStack(alignment: .leading, spacing: 1) {
                    Text("AirPlay")
                        .font(.montserrat(size: 15, weight: .bold))
                        .foregroundStyle(color.opacity(0.65))

                    Text("Speakers & TVs")
                        .font(.montserrat(size: 13))
                        .foregroundStyle(color.opacity(0.5))
                }

                Spacer()

                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(color.opacity(0.20))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(color.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(color.opacity(0.08), lineWidth: 1)
            )
            .allowsHitTesting(false)
        }
        .frame(height: 66)
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private func sfSymbol(for device: DeviceEntry) -> String {
        if device.type == "web" { return "laptopcomputer" }
        guard let t = device.audioOutputType else { return "iphone" }
        if t.contains("Bluetooth") {
            let name = device.audioOutputName?.lowercased() ?? ""
            return name.contains("airpods") ? "airpodspro" : "headphones"
        }
        if t.contains("AirPlay") { return "hifi.speaker.2.fill" }
        if t.contains("Headphone") || t.contains("Headset") { return "headphones" }
        return "iphone"
    }
}
