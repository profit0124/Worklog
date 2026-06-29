//
//  HomeView.swift
//  MyWorkLog
//
//  Home 탭. 근무지별 티켓 카드 + 출퇴근 상태 관리.
//

import SwiftUI
import WorkLogKit

struct HomeView: View {
    /// 기록 상세 목적지 빌더 — App 계층이 주입한다(Home은 Records 타입을 모른다).
    private let recordDetail: (WorkSession) -> AnyView
    @State private var model: HomeViewModel
    @Environment(\.scenePhase) private var scenePhase

    init(
        model: HomeViewModel,
        recordDetail: @escaping (WorkSession) -> AnyView
    ) {
        _model = State(initialValue: model)
        self.recordDetail = recordDetail
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background.ignoresSafeArea()

                ScrollView {
                    VStack(spacing: 16) {
                        ForEach(model.cards) { card in
                            HomeTicketCard(
                                card: card,
                                onClockIn: { Task { await model.clockIn(card) } },
                                onPause: { Task { await model.pause(card) } },
                                onResume: { Task { await model.resume(card) } },
                                onClockOut: { Task { await model.clockOut(card) } },
                                onStartBreak: { preset in Task { await model.startBreak(card, preset: preset) } }
                            )
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("OPERATION LOG")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(for: WorkSession.self) { session in
                recordDetail(session)
            }
        }
        // 초기 로드 + 변경 이벤트 구독. .task가 observe를 직접 await하므로
        // 화면이 사라지면 구독도 함께 취소된다.
        .task { await model.observe() }
        .refreshable { await model.load() }
        // 위젯(별도 프로세스)에서 출퇴근한 변경을 앱 복귀 시 반영한다.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                Task { await model.load() }
            }
        }
    }
}

/// 항공권 스타일 티켓 카드.
private struct HomeTicketCard: View {
    let card: HomeViewModel.Card
    let onClockIn: () -> Void
    let onPause: () -> Void
    let onResume: () -> Void
    let onClockOut: () -> Void
    let onStartBreak: (BreakPreset) -> Void

    /// 현재 상태 — `card.status`는 휴게 예약 시각 등 현재 시각에 따라 파생되므로,
    /// 아래에서 1초 주기 TimelineView로 감싸 자동 재개 시 라이브로 갱신되게 한다.
    private var status: WorkSessionStatus { card.status }

    var body: some View {
        // topSection(상태 배지/누적시간)과 bottomSection(액션 버튼)은 시간에 따라 파생되는
        // 상태에 의존하므로 1초 주기로 갱신 → 예약 시각이 지나면 PAUSED→ACTIVE 자동 전환.
        VStack(spacing: 0) {
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                topSection
            }
            perforation
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                bottomSection
            }
        }
        .panelBackground()
    }

    // MARK: Top

    private var topSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                TerminalLabel(text: "WORKPLACE DATABASE", accent: AppColor.primary)
                Spacer()
                statusBadge
            }

            Text(card.workplace.name)
                .font(.system(.title2, design: .monospaced).weight(.heavy))
                .foregroundStyle(AppColor.textPrimary)

            HStack(spacing: 24) {
                metric(title: "CLOCK IN", value: clockInText)
                metric(title: "BREAK", value: breakText)
            }

            workedTimeView
        }
        .padding(20)
    }

    private var statusBadge: some View {
        HStack(spacing: 6) {
            BlinkingDot(color: status.accentColor, active: status == .active)
            Text(status.displayLabel)
                .font(.system(.caption, design: .monospaced).weight(.bold))
                .tracking(2)
                .foregroundStyle(status.accentColor)
        }
    }

    private func metric(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            TerminalLabel(text: title)
            Text(value)
                .font(.system(.body, design: .monospaced).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(AppColor.textPrimary)
        }
    }

    /// 누적 근무시간 — 상위 TimelineView(1초)로 자동 갱신된다.
    private var workedTimeView: some View {
        VStack(alignment: .leading, spacing: 4) {
            TerminalLabel(text: "WORKED")
            if let session = card.activeSession {
                workedLabel(for: session)
            } else {
                Text("00:00:00")
                    .font(.system(.largeTitle, design: .monospaced).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
    }

    private func workedLabel(for session: WorkSession) -> some View {
        Text(TimeFormat.durationHMS(session.workedDuration))
            .font(.system(.largeTitle, design: .monospaced).weight(.bold))
            .monospacedDigit()
            .foregroundStyle(status.accentColor)
    }

    private var clockInText: String {
        guard let session = card.activeSession else { return "--:--" }
        return TimeFormat.clock(session.clockInAt)
    }

    private var breakText: String {
        guard let session = card.activeSession else { return "00:00" }
        return TimeFormat.durationHM(session.breakDuration)
    }

    // MARK: Perforation (티켓 절취선)

    private var perforation: some View {
        HStack(spacing: 6) {
            ForEach(0..<40, id: \.self) { _ in
                Circle()
                    .fill(AppColor.hairline)
                    .frame(width: 3, height: 3)
            }
        }
        .frame(maxWidth: .infinity)
        .clipped()
    }

    // MARK: Bottom (액션)

    private var bottomSection: some View {
        VStack(spacing: 10) {
            switch status {
            case .active:
                if !card.workplace.breakPresets.isEmpty {
                    presetButtons
                }
                NeonButton(title: "일시정지", accent: AppColor.pause, action: onPause)
                NeonButton(title: "퇴근", accent: AppColor.danger, action: onClockOut)
            case .paused:
                if let scheduledEnd = card.activeSession?.ongoingBreak?.scheduledEnd {
                    scheduledResumeBanner(scheduledEnd)
                }
                NeonButton(title: "재개", accent: AppColor.active, action: onResume)
                NeonButton(title: "퇴근", accent: AppColor.danger, action: onClockOut)
            case .ready, .completed:
                // 진행 중 세션 없음 → 언제든 재출근 가능.
                NeonButton(title: "근무 시작", accent: AppColor.active, filled: true, action: onClockIn)
                if let completed = card.latestCompletedToday {
                    todayRecordsLink(completed)
                }
            }
        }
        .padding(20)
    }

    /// 근무중 원탭 휴게 프리셋 버튼들. 누르면 즉시 PAUSED + 예약 재개.
    private var presetButtons: some View {
        VStack(spacing: 8) {
            HStack {
                TerminalLabel(text: "QUICK BREAK", accent: AppColor.pause)
                Spacer()
            }
            ForEach(card.workplace.breakPresets) { preset in
                NeonButton(title: "\(preset.name) \(preset.minutes)m", accent: AppColor.pause) {
                    onStartBreak(preset)
                }
            }
        }
    }

    /// 예약 재개 배너 — 재개 예정 시각 + 남은 시간 카운트다운(상위 1초 TimelineView로 갱신).
    private func scheduledResumeBanner(_ scheduledEnd: Date) -> some View {
        let remaining = max(0, scheduledEnd.timeIntervalSinceNow)
        return VStack(spacing: 4) {
            HStack(spacing: 6) {
                TerminalLabel(text: "재개 예정", accent: AppColor.active)
                Text(TimeFormat.clock(scheduledEnd))
                    .font(.system(.footnote, design: .monospaced).weight(.bold))
                    .monospacedDigit()
                    .foregroundStyle(AppColor.active)
            }
            Text("⏳ \(TimeFormat.durationHMS(remaining))")
                .font(.system(.title3, design: .monospaced).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(AppColor.pause)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(AppColor.pause.opacity(0.5), lineWidth: 1)
        )
    }

    /// 오늘 완료한 기록이 있을 때만 노출되는 보조 링크.
    private func todayRecordsLink(_ session: WorkSession) -> some View {
        NavigationLink(value: session) {
            Text("오늘 기록 보기 (\(card.completedCountToday))")
                .font(.system(.footnote, design: .monospaced).weight(.semibold))
                .tracking(1)
                .foregroundStyle(AppColor.primary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(AppColor.primary.opacity(0.6), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

/// 1초 주기 점멸 LED.
private struct BlinkingDot: View {
    let color: Color
    let active: Bool
    @State private var on = true

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: 8, height: 8)
            .opacity(active ? (on ? 1 : 0.2) : 1)
            .shadow(color: color.opacity(0.8), radius: 4)
            .onAppear {
                guard active else { return }
                withAnimation(.easeInOut(duration: 0.6).repeatForever(autoreverses: true)) {
                    on.toggle()
                }
            }
    }
}
