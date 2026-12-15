//
//  TodayWidget.swift
//  TrainWidgets
//
//  "What do I have to do today?" on the Home Screen: today's cardio and
//  lifts, and how much of each is done. The app writes the day's training
//  (`TodayWidgetSnapshot`) into the App Group; this widget only reads and
//  draws it, worded by `TodayWidgetSummary`. A tap opens Home.
//
//  Train never pressures: recorded work turns green, partway counts are a
//  calm dulled green, and nothing is ever red, orange or yellow.
//

import SwiftUI
import WidgetKit

/// One day on the widget.
struct TodayEntry: TimelineEntry {
    /// When the entry shows (midnight of its day, or now).
    let date: Date
    /// The day's training, or `nil` when the app hasn't written it yet.
    let day: TodayWidgetSnapshot.Day?
    /// Whether distances show in kilometres.
    let metric: Bool
}

/// Lays the snapshot's days out at each midnight.
struct TodayProvider: TimelineProvider {

    /// The gallery's stand-in while loading.
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: .now, day: TodaySamples.inProgress, metric: false)
    }

    /// The gallery shows a sample day; on the Home Screen, the real one.
    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            completion(Self.entries(from: Self.load(), now: .now).first ?? TodayEntry(date: .now, day: nil, metric: false))
        }
    }

    /// One entry per remaining day of the snapshot, then a "stale" entry
    /// after its last day. The app reloads the timeline whenever it changes.
    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        completion(Timeline(entries: Self.entries(from: Self.load(), now: .now), policy: .never))
    }

    /// The snapshot from the App Group, if any.
    static func load() -> TodayWidgetSnapshot? {
        TodayWidgetStore.defaultURL.flatMap(TodayWidgetStore.read(from:))
    }

    /// Today's entry, one at each following midnight, and a stale entry
    /// after the snapshot runs out.
    /// - Parameters:
    ///   - snapshot: The app's snapshot, if any.
    ///   - now: The current time.
    static func entries(from snapshot: TodayWidgetSnapshot?, now: Date) -> [TodayEntry] {
        guard let snapshot else { return [TodayEntry(date: now, day: nil, metric: false)] }
        let today = Calendar.current.startOfDay(for: now)
        var entries = snapshot.days
            .filter { $0.date >= today }
            .map { TodayEntry(date: max($0.date, now), day: $0, metric: snapshot.metric) }
        let afterLast = snapshot.days.last.flatMap { Calendar.current.date(byAdding: .day, value: 1, to: $0.date) } ?? now
        entries.append(TodayEntry(date: max(afterLast, now), day: nil, metric: snapshot.metric))
        return entries
    }
}

// MARK: - Views

/// The widget's face.
struct TodayWidgetView: View {
    let entry: TodayEntry

    var body: some View {
        Group {
            if let day = entry.day {
                TodayDayView(date: entry.date, summary: TodayWidgetSummary(day: day, metric: entry.metric))
            } else {
                StaleView()
            }
        }
        .widgetURL(AppLink.home)
        .containerBackground(for: .widget) { Color(uiColor: .systemBackground) }
    }
}

/// A day with a summary: header, then a row per discipline.
private struct TodayDayView: View {
    let date: Date
    let summary: TodayWidgetSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Spacer(minLength: 6)
            // Content sits on the bottom edge, like the system's widgets.
            if summary.state == .rest {
                RestView()
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    cardioRow
                    strengthRow
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary.accessibilityLabel)
    }

    /// "TODAY · TUE 15", or a green "Done for today" once everything is recorded.
    @ViewBuilder
    private var header: some View {
        if summary.state == .allDone {
            Label("Done for today", systemImage: "checkmark.seal.fill")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.green)
                .widgetAccentable()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        } else {
            HStack(spacing: 4) {
                Text("TODAY")
                    .foregroundStyle(.tint)
                    .widgetAccentable()
                Text(date, format: .dateTime.weekday(.abbreviated).day())
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
            }
            .font(.caption2.weight(.bold))
            .tracking(0.4)
            .lineLimit(1)
        }
    }

    @ViewBuilder
    private var cardioRow: some View {
        switch summary.cardio {
        case .none:
            EmptyView()
        case .single(let type, let primary, let secondary, let isDone):
            TodayRow(
                badge: isDone ? .done : .types([type]),
                primary: primary,
                secondary: secondary,
                tone: isDone ? .done : .plain
            )
        case .multiple(let types, let text, _, _):
            let line = summary.cardio
            TodayRow(
                badge: line.isDone ? .done : .types(types),
                primary: text,
                secondary: nil,
                tone: line.isDone ? .done : line.isPartway ? .partway : .plain
            )
        }
    }

    @ViewBuilder
    private var strengthRow: some View {
        if case .lifts(let text, _, _) = summary.strength {
            let line = summary.strength
            TodayRow(
                badge: line.isDone ? .done : .strength,
                primary: text,
                secondary: nil,
                tone: line.isDone ? .done : line.isPartway ? .partway : .plain
            )
        }
    }
}

/// One discipline: a badge, a main figure and an optional second line.
private struct TodayRow: View {
    enum Badge {
        case types([ExerciseType])
        case strength
        case done
    }

    enum Tone {
        case plain, partway, done

        /// The main figure's colour: green when done, dulled green partway.
        var color: Color? {
            switch self {
            case .plain: nil
            case .partway: CompletionStyle.partial.color
            case .done: CompletionStyle.complete.color
            }
        }
    }

    let badge: Badge
    let primary: String
    let secondary: String?
    let tone: Tone

    var body: some View {
        HStack(spacing: 10) {
            BadgeView(badge: badge)
            VStack(alignment: .leading, spacing: 0) {
                Text(primary)
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(tone.color.map(AnyShapeStyle.init) ?? AnyShapeStyle(.primary))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if let secondary {
                    Text(secondary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
    }
}

/// The row's icon: the type's symbol in its colour, a dumbbell, or a ✓.
private struct BadgeView: View {
    let badge: TodayRow.Badge
    @Environment(\.widgetRenderingMode) private var renderingMode

    private let size: CGFloat = 32

    var body: some View {
        switch badge {
        case .done:
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: size))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.green)
                .widgetAccentable()
                .frame(width: size, height: size)
        case .strength:
            symbol("dumbbell.fill", color: Color("AccentColor"))
        case .types(let types):
            if types.count == 1, let type = types.first {
                symbol(type.systemImage, color: type.color)
            } else {
                // Overlapping minis, one per type, inside the same square as
                // a single badge so every row's text lines up.
                let shown = Array(types.prefix(TodayWidgetSummary.maxSymbols))
                ZStack(alignment: .topLeading) {
                    ForEach(Array(shown.enumerated()), id: \.offset) { index, type in
                        mini(type, diameter: Self.miniDiameter(count: shown.count))
                            .offset(Self.miniOffset(index: index, count: shown.count))
                    }
                }
                .frame(width: size, height: size, alignment: .topLeading)
            }
        }
    }

    /// One symbol in a tinted circle (just the symbol in tinted/clear modes).
    private func symbol(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(color)
            .frame(width: size, height: size)
            .background {
                if renderingMode == .fullColor {
                    Circle().fill(color.opacity(0.16))
                }
            }
            .widgetAccentable()
    }

    /// A mini's size: two share the square diagonally, three in a triangle.
    static func miniDiameter(count: Int) -> CGFloat { count >= 3 ? 18 : 21 }

    /// Where a mini sits in the 32 pt square.
    static func miniOffset(index: Int, count: Int) -> CGSize {
        if count >= 3 {
            return [CGSize(width: 0, height: 0), CGSize(width: 14, height: 0), CGSize(width: 7, height: 14)][min(index, 2)]
        }
        return index == 0 ? .zero : CGSize(width: 11, height: 11)
    }

    /// A small type circle for the multi-session badge.
    private func mini(_ type: ExerciseType, diameter: CGFloat) -> some View {
        Image(systemName: type.systemImage)
            .font(.system(size: diameter * 0.5, weight: .semibold))
            .foregroundStyle(renderingMode == .fullColor ? Color.white : type.color)
            .frame(width: diameter, height: diameter)
            .background {
                if renderingMode == .fullColor {
                    Circle()
                        .fill(type.color)
                        .overlay(Circle().stroke(Color(uiColor: .systemBackground), lineWidth: 1.5))
                }
            }
            .widgetAccentable()
    }
}

/// Nothing planned: rest is part of training, never a gap to fill.
private struct RestView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Image(systemName: "moon.zzz.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(.tint)
                .widgetAccentable()
            Text("Rest day")
                .font(.system(.title3, design: .rounded).weight(.semibold))
            Text("Recovery is training too.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }
}

/// No snapshot for today yet: a calm nudge to open the app.
private struct StaleView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("TODAY")
                .font(.caption2.weight(.bold))
                .tracking(0.4)
                .foregroundStyle(.tint)
                .widgetAccentable()
            Spacer(minLength: 0)
            Image(systemName: "figure.run")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.tint)
                .widgetAccentable()
            Text("Open Train to see today")
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - Widget

/// The 2×2 Home Screen widget: today's cardio and lifts.
struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: TodayWidgetSnapshot.widgetKind, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
        }
        .configurationDisplayName("Today")
        .description("Your cardio and lifts for today, and what's done.")
        .supportedFamilies([.systemSmall])
    }
}

// MARK: - Previews

/// Sample days for previews and the gallery.
enum TodaySamples {
    private static let today = Calendar.current.startOfDay(for: .now)
    private typealias Cardio = TodayWidgetSnapshot.Cardio

    private static func day(_ cardio: [Cardio], lifts: Int = 0, done: Int = 0) -> TodayWidgetSnapshot.Day {
        .init(date: today, cardio: cardio, liftsPlanned: lifts, liftsDone: done)
    }

    static let inProgress = day([Cardio(type: .tempoRun, plannedMiles: 5, plannedSeconds: 2_700)], lifts: 5, done: 2)
    static let rest = day([])
    static let singleDone = day([Cardio(type: .run, plannedMiles: 6, plannedSeconds: 3_000, doneMiles: 5.2, doneSeconds: 2_820)], lifts: 4)
    static let twoRunsPartway = day([
        Cardio(type: .easyRun, plannedMiles: 4, plannedSeconds: 0),
        Cardio(type: .run, plannedMiles: 3, plannedSeconds: 0, doneMiles: 3, doneSeconds: 1_620),
    ])
    static let mixed = day([
        Cardio(type: .run, plannedMiles: 4, plannedSeconds: 0),
        Cardio(type: .bike, plannedMiles: 15, plannedSeconds: 0),
        Cardio(type: .swim, plannedMiles: 0, plannedSeconds: 1_800),
    ], lifts: 3)
    static let strengthOnly = day([], lifts: 6, done: 4)
    static let allDone = day([Cardio(type: .bike, plannedMiles: 20, plannedSeconds: 3_600, doneMiles: 21, doneSeconds: 3_700)], lifts: 3, done: 3)
}

#Preview("States", as: .systemSmall) {
    TodayWidget()
} timeline: {
    TodayEntry(date: .now, day: TodaySamples.inProgress, metric: false)
    TodayEntry(date: .now, day: TodaySamples.singleDone, metric: false)
    TodayEntry(date: .now, day: TodaySamples.twoRunsPartway, metric: false)
    TodayEntry(date: .now, day: TodaySamples.mixed, metric: true)
    TodayEntry(date: .now, day: TodaySamples.strengthOnly, metric: false)
    TodayEntry(date: .now, day: TodaySamples.allDone, metric: false)
    TodayEntry(date: .now, day: TodaySamples.rest, metric: false)
    TodayEntry(date: .now, day: nil, metric: false)
}
