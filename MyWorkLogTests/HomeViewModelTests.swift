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

@MainActor
@Suite("HomeViewModel 복원")
struct HomeViewModelTests {

    /// 인메모리 DB를 공유하는 UseCase 세트로 HomeViewModel을 구성한다.
    private func makeModel() throws -> (HomeViewModel, WorkplaceUseCase, WorkSessionUseCase) {
        let db = try Database(isStoredInMemoryOnly: true)
        let workplaceUseCase = WorkplaceUseCaseImpl(repository: WorkplaceRepositoryImpl(database: db))
        let sessionUseCase = WorkSessionUseCaseImpl(repository: WorkSessionRepositoryImpl(database: db))
        let model = HomeViewModel(workplaceUseCase: workplaceUseCase, sessionUseCase: sessionUseCase)
        return (model, workplaceUseCase, sessionUseCase)
    }

    private var todayStart: Date { Calendar.current.startOfDay(for: .now) }

    @Test("같은 날 진행 중 세션은 복원되어 ACTIVE로 표시")
    func sameDayInProgressRestored() async throws {
        let (model, workplaceUseCase, sessionUseCase) = try makeModel()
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
        let (model, workplaceUseCase, sessionUseCase) = try makeModel()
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
        let (model, workplaceUseCase, sessionUseCase) = try makeModel()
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
        let (model, workplaceUseCase, sessionUseCase) = try makeModel()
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
}
