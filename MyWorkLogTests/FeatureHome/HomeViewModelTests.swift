//
//  HomeViewModelTests.swift
//  MyWorkLogTests
//
//  앱 재실행 시 진행 중 세션 복원 로직 검증 (HomeViewModel.load).
//  ※ 영속 자체(SwiftData 디스크)는 검증 대상 아님 — "데이터가 있을 때 Home이 복원하는 방식"을 본다.
//

import Testing
import Foundation
@testable import MyWorkLog
@testable import WorkLogKit

@MainActor
@Suite("HomeViewModel 복원")
struct HomeViewModelTests {

    // Feature 테스트: 가짜 UseCase로 ViewModel만 검증(Domain/Data 비의존).
    // 이벤트 버스는 실제 구현(AppEvents)을 사용 — 가짜가 불필요하며 send/stream 동작을 그대로 검증한다.
    private func makeModel() throws -> (HomeViewModel, WorkplaceUseCase, WorkSessionUseCase, AppEvents) {
        let workplaceUseCase = FakeWorkplaceUseCase()
        let sessionUseCase = FakeWorkSessionUseCase()
        let events = AppEvents()
        let model = HomeViewModel(workplaceUseCase: workplaceUseCase, sessionUseCase: sessionUseCase, events: events)
        return (model, workplaceUseCase, sessionUseCase, events)
    }

    private var todayStart: Date { Calendar.current.startOfDay(for: .now) }

    /// 조건이 참이 될 때까지(또는 타임아웃까지) 폴링한다. 비동기 reload 완료를 결정적으로 기다리기 위함.
    private func waitUntil(
        timeout: Duration = .seconds(2),
        _ condition: @MainActor () -> Bool
    ) async throws {
        let deadline = ContinuousClock.now + timeout
        while !condition() {
            if ContinuousClock.now > deadline {
                throw WaitTimeout()
            }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    private struct WaitTimeout: Error {}

    @Test("같은 날 진행 중 세션은 복원되어 ACTIVE로 표시")
    func sameDayInProgressRestored() async throws {
        let (model, workplaceUseCase, sessionUseCase, _) = try makeModel()
        let wp = try await workplaceUseCase.createWorkplace(name: "강남", address: nil, latitude: nil, longitude: nil)
        // 오늘 00:00 출근, 퇴근 안 함(진행 중)
        try await sessionUseCase.addManualSession(
            WorkSession(workplaceId: wp.id, clockInAt: todayStart, clockOutAt: nil)
        )

        await model.load() // 앱 재실행 시 일어나는 일

        let card = try #require(model.cards.first { $0.workplace.id == wp.id })
        #expect(card.activeSession != nil)
        #expect(card.status == .active)
    }

    @Test("일시정지 상태로 강제종료 후에도 PAUSED로 복원")
    func sameDayPausedRestored() async throws {
        let (model, workplaceUseCase, sessionUseCase, _) = try makeModel()
        let wp = try await workplaceUseCase.createWorkplace(name: "강남", address: nil, latitude: nil, longitude: nil)
        // 진행 중 휴게(종료 안 됨) → 파생 상태 paused
        let ongoing = BreakInterval(startedAt: todayStart.addingTimeInterval(3600), endedAt: nil)
        try await sessionUseCase.addManualSession(
            WorkSession(workplaceId: wp.id, clockInAt: todayStart, clockOutAt: nil, breaks: [ongoing])
        )

        await model.load()

        let card = try #require(model.cards.first { $0.workplace.id == wp.id })
        #expect(card.status == .paused)
        #expect(card.activeSession?.ongoingBreak != nil)
    }

    @Test("자정을 넘긴(어제 출근) 진행 중 세션도 복원된다")
    func overnightSessionRestored() async throws {
        let (model, workplaceUseCase, sessionUseCase, _) = try makeModel()
        let wp = try await workplaceUseCase.createWorkplace(name: "야간", address: nil, latitude: nil, longitude: nil)
        // 어제 23:00 출근, 아직 퇴근 안 함
        let yesterdayNight = todayStart.addingTimeInterval(-3600)
        try await sessionUseCase.addManualSession(
            WorkSession(workplaceId: wp.id, clockInAt: yesterdayNight, clockOutAt: nil)
        )

        await model.load()

        // 진행 중 세션은 날짜 무관으로 조회하므로 어제 출근분도 복원된다.
        let card = try #require(model.cards.first { $0.workplace.id == wp.id })
        #expect(card.status == .active)
        #expect(card.activeSession?.clockInAt == yesterdayNight)
    }

    @Test("어제 완료한 기록은 오늘 카드의 '오늘 기록'에 포함되지 않는다")
    func yesterdayCompletedNotCountedToday() async throws {
        let (model, workplaceUseCase, sessionUseCase, _) = try makeModel()
        let wp = try await workplaceUseCase.createWorkplace(name: "강남", address: nil, latitude: nil, longitude: nil)
        // 어제 출근/퇴근 완료
        let yStart = todayStart.addingTimeInterval(-9 * 3600)
        try await sessionUseCase.addManualSession(
            WorkSession(workplaceId: wp.id, clockInAt: yStart, clockOutAt: yStart.addingTimeInterval(3600))
        )

        await model.load()

        let card = try #require(model.cards.first { $0.workplace.id == wp.id })
        #expect(card.status == .ready)            // 진행 중 세션 없음
        #expect(card.latestCompletedToday == nil) // 어제 완료분은 오늘 카운트에서 제외
        #expect(card.completedCountToday == 0)
    }

    @Test("observe: sessionsChanged 이벤트를 받으면 다시 load 한다")
    func reloadsOnSessionsChangedEvent() async throws {
        let (model, workplaceUseCase, sessionUseCase, events) = try makeModel()
        let wp = try await workplaceUseCase.createWorkplace(name: "강남", address: nil, latitude: nil, longitude: nil)

        // 구독 시작 — 초기 load 후 스트림 대기. (.task 수명을 테스트가 대신 관리)
        let task = Task { await model.observe() }
        defer { task.cancel() }

        // 초기 load 완료: 세션이 없으므로 READY.
        try await waitUntil { model.cards.contains { $0.workplace.id == wp.id && $0.status == .ready } }

        // 이후 외부에서 세션이 추가되고 이벤트가 발행되면, observe가 재로딩해 ACTIVE로 갱신돼야 한다.
        try await sessionUseCase.addManualSession(
            WorkSession(workplaceId: wp.id, clockInAt: todayStart, clockOutAt: nil)
        )
        events.send(.sessionsChanged)

        try await waitUntil { model.cards.contains { $0.workplace.id == wp.id && $0.status == .active } }
    }
}
