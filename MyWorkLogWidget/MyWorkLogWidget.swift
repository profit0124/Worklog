//
//  MyWorkLogWidget.swift
//  MyWorkLogWidget
//
//  근무 상태 표시 + 출퇴근 버튼(인터랙티브). 공유 App Group 스토어를 읽어 구성한다.
//

import WidgetKit
import SwiftUI
import AppIntents
import WorkLogKit

// MARK: - Entry

struct WorkStatusEntry: TimelineEntry {
    let date: Date
    let workplaceID: UUID?
    let workplaceName: String
    let status: WorkSessionStatus
    let sessionID: UUID?
    let clockInAt: Date?
    let breakDuration: TimeInterval
    let workedDuration: TimeInterval
    let completedCountToday: Int

    /// 추적할 근무지가 없을 때(앱에서 근무지 미생성).
    static let empty = WorkStatusEntry(
        date: .now, workplaceID: nil, workplaceName: "", status: .ready,
        sessionID: nil, clockInAt: nil, breakDuration: 0, workedDuration: 0, completedCountToday: 0
    )

    /// 프리뷰/플레이스홀더용 샘플.
    static let sample = WorkStatusEntry(
        date: .now, workplaceID: UUID(), workplaceName: "강남 오피스", status: .active,
        sessionID: UUID(), clockInAt: Date().addingTimeInterval(-4 * 3600),
        breakDuration: 30 * 60, workedDuration: 3.5 * 3600, completedCountToday: 0
    )
}

// MARK: - Provider

struct Provider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WorkStatusEntry { .sample }

    func snapshot(for configuration: SelectWorkplaceIntent, in context: Context) async -> WorkStatusEntry {
        if context.isPreview { return .sample }
        return await Self.makeEntry(for: configuration)
    }

    func timeline(for configuration: SelectWorkplaceIntent, in context: Context) async -> Timeline<WorkStatusEntry> {
        let entry = await Self.makeEntry(for: configuration)
        // 경과시간은 뷰의 timerInterval로 자체 틱하므로 잦은 reload 불필요.
        // 예약 휴게 자동 재개 등 파생 변화를 위해 15분 후 한 번 갱신만 예약(전이는 인텐트가 즉시 reload).
        let next = Date().addingTimeInterval(15 * 60)
        return Timeline(entries: [entry], policy: .after(next))
    }

    /// 공유 스토어에서 선택된 근무지의 오늘 상태를 읽어 Entry로 만든다.
    static func makeEntry(for configuration: SelectWorkplaceIntent) async -> WorkStatusEntry {
        do {
            let useCases = try SharedStore.makeUseCases()
            let workplaces = try await useCases.workplace.fetchWorkplaces()
            let target: Workplace?
            if let selectedID = configuration.workplace?.id {
                target = workplaces.first { $0.id == selectedID } ?? workplaces.first
            } else {
                target = workplaces.first
            }
            guard let workplace = target else { return .empty }

            let summary = try await useCases.session.todaySummaries()[workplace.id]
            let active = summary?.activeSession
            return WorkStatusEntry(
                date: .now,
                workplaceID: workplace.id,
                workplaceName: workplace.name,
                status: active?.status ?? .ready,
                sessionID: active?.id,
                clockInAt: active?.clockInAt,
                breakDuration: active?.breakDuration ?? 0,
                workedDuration: active?.workedDuration ?? 0,
                completedCountToday: summary?.completedToday.count ?? 0
            )
        } catch {
            return .empty
        }
    }
}

// MARK: - View

struct WorkStatusEntryView: View {
    var entry: WorkStatusEntry

    var body: some View {
        if entry.workplaceID == nil {
            emptyState
        } else {
            content
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Text("WORKPLACE DATABASE")
                .font(.system(.caption2, design: .monospaced).weight(.bold))
                .foregroundStyle(WidgetColor.textSecondary)
            Text("근무지를 추가하세요")
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(WidgetColor.textPrimary)
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            workedTime
            Spacer(minLength: 0)
            actions
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text("WORKPLACE DATABASE")
                    .font(.system(size: 8, design: .monospaced).weight(.bold))
                    .tracking(1)
                    .foregroundStyle(WidgetColor.primary)
                Text(entry.workplaceName)
                    .font(.system(.headline, design: .monospaced).weight(.heavy))
                    .foregroundStyle(WidgetColor.textPrimary)
                    .lineLimit(1)
            }
            Spacer()
            HStack(spacing: 4) {
                Circle()
                    .fill(entry.status.widgetAccent)
                    .frame(width: 6, height: 6)
                    .shadow(color: entry.status.widgetAccent.opacity(0.8), radius: 3)
                Text(entry.status.widgetLabel)
                    .font(.system(size: 9, design: .monospaced).weight(.bold))
                    .tracking(1)
                    .foregroundStyle(entry.status.widgetAccent)
            }
        }
    }

    @ViewBuilder
    private var workedTime: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text("WORKED")
                .font(.system(size: 8, design: .monospaced).weight(.bold))
                .tracking(1)
                .foregroundStyle(WidgetColor.textSecondary)
            if entry.status == .active, let clockIn = entry.clockInAt {
                // 실근무 = 출근~지금 − 휴게. 휴게가 늘지 않는 ACTIVE에서는 anchor부터의 경과로 라이브 틱.
                let anchor = clockIn.addingTimeInterval(entry.breakDuration)
                Text(timerInterval: anchor...Date.distantFuture, countsDown: false)
                    .font(.system(.title2, design: .monospaced).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(WidgetColor.active)
            } else {
                Text(staticTimeText)
                    .font(.system(.title2, design: .monospaced).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(entry.status.widgetAccent)
            }
        }
    }

    private var staticTimeText: String {
        switch entry.status {
        case .paused: return WidgetFormat.durationHMS(entry.workedDuration)
        case .ready, .completed: return "00:00:00"
        case .active: return WidgetFormat.durationHMS(entry.workedDuration)
        }
    }

    @ViewBuilder
    private var actions: some View {
        switch entry.status {
        case .ready, .completed:
            if let id = entry.workplaceID {
                actionButton("근무 시작", intent: ClockInIntent(workplaceID: id), color: WidgetColor.active, filled: true)
            }
        case .active:
            if let id = entry.sessionID {
                HStack(spacing: 6) {
                    actionButton("일시정지", intent: PauseIntent(sessionID: id), color: WidgetColor.pause)
                    actionButton("퇴근", intent: ClockOutIntent(sessionID: id), color: WidgetColor.danger)
                }
            }
        case .paused:
            if let id = entry.sessionID {
                HStack(spacing: 6) {
                    actionButton("재개", intent: ResumeIntent(sessionID: id), color: WidgetColor.active)
                    actionButton("퇴근", intent: ClockOutIntent(sessionID: id), color: WidgetColor.danger)
                }
            }
        }
    }

    private func actionButton<I: AppIntent>(_ title: String, intent: I, color: Color, filled: Bool = false) -> some View {
        Button(intent: intent) {
            Text(title)
                .font(.system(.caption, design: .monospaced).weight(.bold))
                .foregroundStyle(filled ? Color.black : color)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 7)
                .background(filled ? color : Color.clear, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(color.opacity(0.7), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Widget

struct MyWorkLogWidget: Widget {
    let kind: String = "MyWorkLogWidget"

    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: kind, intent: SelectWorkplaceIntent.self, provider: Provider()) { entry in
            WorkStatusEntryView(entry: entry)
                .containerBackground(for: .widget) { WidgetColor.background }
        }
        .configurationDisplayName("근무 기록")
        .description("근무지 출퇴근을 위젯에서 바로 기록합니다.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

// MARK: - Preview

#Preview(as: .systemSmall) {
    MyWorkLogWidget()
} timeline: {
    WorkStatusEntry.sample
    WorkStatusEntry.empty
}
