//
//  GenreMapCard.swift
//  TrackSense
//
//  Created by Russal Arya on 23/4/2026.
//

import SwiftUI
import Charts

struct GenreStat: Identifiable {
    let id = UUID()
    let name: String
    var playCount: Int
    var minutesPlayed: Int
}

private enum GenreChartType: String, CaseIterable {
    case pie = "Pie"
    case radar = "Radar"
}

// MARK: - Card

struct GenreMapCard: View {
    let genreStats: [GenreStat]
    let isShowingPlays: Bool

    @State private var chartType: GenreChartType = .pie

    private var displayedGenres: [GenreStat] {
        Array(genreStats.prefix(7))
    }

    private var radarData: [(label: String, value: Double)] {
        let max = displayedGenres.map { Double(isShowingPlays ? $0.playCount : $0.minutesPlayed) }.max() ?? 1
        return displayedGenres.map { genre in
            let raw = Double(isShowingPlays ? genre.playCount : genre.minutesPlayed)
            return (label: genre.name, value: raw / max)
        }
    }

    private let palette: [Color] = [
        .lockedPurple,
        Color(red: 0.55, green: 0.35, blue: 0.95),
        Color(red: 0.75, green: 0.45, blue: 1.0),
        Color(red: 0.40, green: 0.25, blue: 0.80),
        Color(red: 0.85, green: 0.60, blue: 1.0),
        Color(red: 0.30, green: 0.15, blue: 0.65),
        Color.gray.opacity(0.6),
    ]

    private func color(for index: Int) -> Color {
        palette[min(index, palette.count - 1)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                SectionHeader(
                    title: "Genre breakdown",
                    subtitle: "Your listening split by genre",
                    hasLeadingPadding: false
                )

                Spacer()

                Picker("", selection: $chartType.animation(.easeInOut(duration: 0.25))) {
                    ForEach(GenreChartType.allCases, id: \.self) { type in
                        Text(type.rawValue).tag(type)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 120)
            }

            ZStack {
                if chartType == .pie {
                    Chart(Array(displayedGenres.enumerated()), id: \.element.id) { index, genre in
                        SectorMark(
                            angle: .value("Value", isShowingPlays ? genre.playCount : genre.minutesPlayed),
                            innerRadius: .ratio(0.55),
                            angularInset: 1.5
                        )
                        .foregroundStyle(color(for: index))
                        .cornerRadius(4)
                        .annotation(position: .overlay) {
                            let total = displayedGenres.reduce(0) {
                                $0 + (isShowingPlays ? $1.playCount : $1.minutesPlayed)
                            }
                            let value = isShowingPlays ? genre.playCount : genre.minutesPlayed
                            let pct = total > 0 ? Double(value) / Double(total) : 0
                            if pct >= 0.07 {
                                Text("\(Int(pct * 100))%")
                                    .font(.montserrat(size: 12, weight: .semibold))
                                    .tracking(12 * -0.025)
                                    .foregroundStyle(.white)
                            }
                        }
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    .id("pie")
                } else {
                    RadarChart(data: radarData, color: .resonatePurple)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                        .id("radar")
                }
            }
            .frame(height: 260)

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(displayedGenres.enumerated()), id: \.element.id) { index, genre in
                    HStack(spacing: 8) {
                        if chartType == .pie {
                            RoundedRectangle(cornerRadius: 3)
                                .fill(color(for: index))
                                .frame(width: 12, height: 12)
                        }

                        Text(genre.name)
                            .font(.montserrat(size: 13, weight: .medium))
                            .tracking(13 * -0.025)
                            .lineLimit(1)

                        Spacer()

                        Text(isShowingPlays
                            ? "\(genre.playCount) plays"
                            : "\(genre.minutesPlayed) min")
                            .font(.montserrat(size: 12, weight: .regular))
                            .tracking(12 * -0.025)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(.top, 8)
//        .padding()
//        .background(
//            RoundedRectangle(cornerRadius: 16)
//                .stroke(.primary.opacity(0.3), lineWidth: 1)
//        )

    }
}

// MARK: - Radar chart

struct RadarChart: View {
    let data: [(label: String, value: Double)]
    var color: Color = .resonatePurple
    var gridLevels: Int = 4

    private var count: Int { data.count }

    private func angle(for index: Int) -> CGFloat {
        return (2 * .pi / CGFloat(count) * CGFloat(index)) - (.pi / 2)
    }

    private func point(at index: Int, fraction: Double, center: CGPoint, radius: CGFloat) -> CGPoint {
        let a = angle(for: index)
        return CGPoint(
            x: center.x + radius * CGFloat(fraction) * CGFloat(cos(a)),
            y: center.y + radius * CGFloat(fraction) * CGFloat(sin(a))
        )
    }

    var body: some View {
        GeometryReader { geo in
            let rect = geo.frame(in: .local)
            let center = CGPoint(x: rect.midX, y: rect.midY)
            // Reserve space for labels around the edge
            let radius = min(rect.width, rect.height) / 2 * 0.58

            ZStack {
                // Grid rings
                ForEach(1...gridLevels, id: \.self) { level in
                    RadarPolygon(count: count, fraction: Double(level) / Double(gridLevels), center: center, radius: radius)
                        .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
                }

                // Axis spokes
                ForEach(0..<count, id: \.self) { i in
                    let outer = point(at: i, fraction: 1.0, center: center, radius: radius)
                    Path { path in
                        path.move(to: center)
                        path.addLine(to: outer)
                    }
                    .stroke(Color.secondary.opacity(0.15), lineWidth: 1)
                }

                // Data fill
                RadarData(data: data, center: center, radius: radius)
                    .fill(color.opacity(0.20))

                // Data stroke
                RadarData(data: data, center: center, radius: radius)
                    .stroke(color, lineWidth: 2)

                // Data dots
                ForEach(0..<count, id: \.self) { i in
                    let pt = point(at: i, fraction: data[i].value, center: center, radius: radius)
                    Circle()
                        .fill(color)
                        .frame(width: 7, height: 7)
                        .position(pt)
                }

                // Labels
                ForEach(0..<count, id: \.self) { i in
                    let pt = point(at: i, fraction: 1.0, center: center, radius: radius)
                    let a = angle(for: i)
                    // Offset label outward past the axis tip
                    let labelOffset: CGFloat = 22
                    let labelPt = CGPoint(
                        x: pt.x + labelOffset * CGFloat(cos(a)),
                        y: pt.y + labelOffset * CGFloat(sin(a))
                    )
                    Text(data[i].label)
                        .font(.montserrat(size: 10, weight: .semibold))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: 72)
                        .lineLimit(2)
                        .position(labelPt)
                }
            }
        }
    }
}

// MARK: - Shapes

private struct RadarPolygon: Shape {
    let count: Int
    let fraction: Double
    let center: CGPoint
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        for i in 0..<count {
            let a: CGFloat = (2 * .pi / CGFloat(count) * CGFloat(i)) - (.pi / 2)
            let pt = CGPoint(
                x: center.x + radius * CGFloat(fraction) * CGFloat(cos(a)),
                y: center.y + radius * CGFloat(fraction) * CGFloat(sin(a))
            )
            i == 0 ? path.move(to: pt) : path.addLine(to: pt)
        }
        path.closeSubpath()
        return path
    }
}

private struct RadarData: Shape {
    let data: [(label: String, value: Double)]
    let center: CGPoint
    let radius: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let count = data.count
        for i in 0..<count {
            let a: CGFloat = (2 * .pi / CGFloat(count) * CGFloat(i)) - (.pi / 2)
            let pt = CGPoint(
                x: center.x + radius * CGFloat(data[i].value) * CGFloat(cos(a)),
                y: center.y + radius * CGFloat(data[i].value) * CGFloat(sin(a))
            )
            i == 0 ? path.move(to: pt) : path.addLine(to: pt)
        }
        path.closeSubpath()
        return path
    }
}
