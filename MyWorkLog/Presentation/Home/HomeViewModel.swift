//
//  HomeViewModel.swift
//  MyWorkLog
//
//  Home 화면 로직. 근무지별 현재 상태 관리 + 출퇴근 전이.
//

import Foundation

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

    init(workplaceUseCase: WorkplaceUseCase, sessionUseCase: WorkSessionUseCase) {
        self.workplaceUseCase = workplaceUseCase
        self.sessionUseCase = sessionUseCase
    }

    func load() async {
        do {
            let workplaces = try await workplaceUseCase.fetchWorkplaces()
            let calendar = Calendar.current
            let start = calendar.startOfDay(for: .now)
            let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
            // "오늘 완료 기록"은 오늘 범위로 조회(보조 표시용).
            let todaySessions = try await sessionUseCase.sessions(from: start, to: end)

            var newCards: [Card] = []
            for workplace in workplaces {
                // 진행 중 세션은 날짜 무관으로 조회한다 — 어제 출근해 자정을 넘겨도 복원되도록.
                let active = try await sessionUseCase.activeSession(workplaceId: workplace.id)
                let completed = todaySessions
                    .filter { $0.workplaceId == workplace.id && $0.status == .completed }
                    .sorted { $0.clockInAt > $1.clockInAt }
                newCards.append(Card(
                    workplace: workplace,
                    activeSession: active,
                    latestCompletedToday: completed.first,
                    completedCountToday: completed.count
                ))
            }
            cards = newCards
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
        } catch {
            errorMessage = "처리 중 오류가 발생했습니다."
            await load()
        }
    }
}
