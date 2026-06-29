//
//  HomeViewModel.swift
//  MyWorkLog
//
//  Home 화면 로직. 근무지별 현재 상태 관리 + 출퇴근 전이.
//

import Foundation
import WorkLogKit

@MainActor
@Observable
final class HomeViewModel {
    /// 근무지 카드. 진행 중 세션이 있으면 그 상태, 없으면 READY(재출근 가능).
    struct Card: Identifiable {
        let workplace: Workplace
        /// 진행 중(출근~퇴근 전) 세션. 없으면 READY.
        var activeSession: WorkSession?
        /// 오늘 완료한 가장 최근 세션 (보조 "오늘 기록 보기"용).
        var latestCompletedToday: WorkSession?
        /// 오늘 완료한 세션 수.
        var completedCountToday: Int
        var id: UUID { workplace.id }
        var status: WorkSessionStatus { activeSession?.status ?? .ready }
    }

    private(set) var cards: [Card] = []
    var errorMessage: String?

    private let workplaceUseCase: WorkplaceUseCase
    private let sessionUseCase: WorkSessionUseCase
    private let events: AppEventBus

    init(workplaceUseCase: WorkplaceUseCase, sessionUseCase: WorkSessionUseCase, events: AppEventBus) {
        self.workplaceUseCase = workplaceUseCase
        self.sessionUseCase = sessionUseCase
        self.events = events
    }

    /// 초기 로드 후 변경 이벤트를 구독해 재로딩한다. 구독 수명은 호출측 `.task`가 관리한다
    /// (화면이 사라지면 스트림이 종료되며 루프도 끝난다).
    func observe() async {
        await load()
        for await event in events.stream() {
            switch event {
            case .workplacesChanged, .sessionsChanged:
                await load()
            }
        }
    }

    func load() async {
        do {
            // 도메인 집계(날짜 경계·진행중/완료 분류)는 UseCase가 담당하고, 여기선 카드 매핑만 한다.
            let workplaces = try await workplaceUseCase.fetchWorkplaces()
            let summaries = try await sessionUseCase.todaySummaries()
            cards = workplaces.map { workplace in
                let summary = summaries[workplace.id] ?? WorkplaceDailySummary()
                return Card(
                    workplace: workplace,
                    activeSession: summary.activeSession,
                    latestCompletedToday: summary.completedToday.first,
                    completedCountToday: summary.completedToday.count
                )
            }
        } catch {
            errorMessage = "현재 상태를 불러오지 못했습니다."
        }
    }

    func clockIn(_ card: Card) async {
        await perform { _ = try await self.sessionUseCase.clockIn(workplaceId: card.workplace.id) }
    }

    func pause(_ card: Card) async {
        guard let id = card.activeSession?.id else { return }
        await perform { _ = try await self.sessionUseCase.pause(sessionId: id) }
    }

    func resume(_ card: Card) async {
        guard let id = card.activeSession?.id else { return }
        await perform { _ = try await self.sessionUseCase.resume(sessionId: id) }
    }

    func clockOut(_ card: Card) async {
        guard let id = card.activeSession?.id else { return }
        await perform { _ = try await self.sessionUseCase.clockOut(sessionId: id) }
    }

    /// 프리셋 휴게를 원탭으로 시작한다(근무중일 때만). 즉시 PAUSED, preset.minutes 뒤 자동 재개 예약.
    func startBreak(_ card: Card, preset: BreakPreset) async {
        guard let id = card.activeSession?.id else { return }
        await perform {
            _ = try await self.sessionUseCase.startScheduledBreak(sessionId: id, minutes: preset.minutes, note: preset.name)
        }
    }

    private func perform(_ action: () async throws -> Void) async {
        do {
            try await action()
            await load()
            // 세션 전이(출근/일시정지/재개/퇴근/휴게)를 다른 화면(Records 탭)과
            // 위젯(별도 프로세스 — onAppear/task로 자동 갱신되지 않음)에 알린다.
            // `AppEvents.send`가 구독자 방송 + `WidgetCenter.reloadAllTimelines()`를 수행한다.
            events.send(.sessionsChanged)
        } catch {
            errorMessage = "처리 중 오류가 발생했습니다."
            await load()
        }
    }
}
