//
//  HomeView.swift
//  MyWorkLog
//
//  Home 탭. 근무지별 티켓 카드 + 출퇴근 상태 관리.
//

import SwiftUI

struct HomeView: View {
    let container: AppContainer
    @State private var model: HomeViewModel

    init(container: AppContainer) {
        self.container = container
        _model = State(initialValue: HomeViewModel(
            workplaceUseCase: container.workplaceUseCase,
            sessionUseCase: container.workSessionUseCase
        ))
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
                                onClockOut: { Task { await model.clockOut(card) } }
                            )
                        }
                    }
                    .padding(20)
                }
            }
            .navigationTitle("OPERATION LOG")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(for: WorkSession.self) { session in
                RecordDetailView(container: container, session: session)
            }
        }
        .task {
            await model.load()
            // 근무지/세션 변경 이벤트를 구독해 재로딩한다.
            // (온보딩·Workplace 추가·삭제, Records에서의 기록 수정·삭제 등)
            for await event in container.events.stream() {
                switch event {
                case .workplacesChanged, .sessionsChanged:
                    await model.load()
                }
            }
        }
        .refreshable { await model.load() }
    }
}

/// 항공권 스타일 티켓 카드.
private struct HomeTicketCard: View {
    let card: HomeViewModel.Card
    let onClockIn: () -> Void
    let onPause: () -> Void
    let onResume: () -> Void
    let onClockOut: () -> Void

    private var status: WorkSessionStatus { card.status }

    var body: some View {
        VStack(spacing: 0) {
            topSection
            perforation
            bottomSection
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

    /// 누적 근무시간 — 진행 중이면 1초 주기로 갱신.
    private var workedTimeView: some View {
        VStack(alignment: .leading, spacing: 4) {
            TerminalLabel(text: "WORKED")
            Group {
                if let session = card.activeSession {
                    TimelineView(.periodic(from: .now, by: 1)) { _ in
                        workedLabel(for: session)
                    }
                } else {
                    Text("00:00:00")
                        .font(.system(.largeTitle, design: .monospaced).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(AppColor.textSecondary)
                }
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
                NeonButton(title: "일시정지", accent: AppColor.pause, action: onPause)
                NeonButton(title: "퇴근", accent: AppColor.danger, action: onClockOut)
            case .paused:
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
