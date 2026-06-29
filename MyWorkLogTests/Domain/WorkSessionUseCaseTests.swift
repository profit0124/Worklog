//
//  WorkSessionUseCaseTests.swift
//  MyWorkLogTests
//
//  WorkSessionUseCase 흐름/조회 검증 (인메모리 Database + 실제 Repository).
//

import Testing
import Foundation
@testable import MyWorkLog
@testable import WorkLogKit

@Suite("WorkSessionUseCase")
struct WorkSessionUseCaseTests {

    // Domain 테스트: 가짜 Repository로 UseCase 로직만 검증(SwiftData/Data 비의존).
    private func makeUseCase() throws -> WorkSessionUseCaseImpl {
        WorkSessionUseCaseImpl(repository: FakeWorkSessionRepository())
    }

    @Test("clockIn: active 세션 생성")
    func clockIn() async throws {
        let useCase = try makeUseCase()
        let workplaceId = UUID()
        let session = try await useCase.clockIn(workplaceId: workplaceId)
        #expect(session.status == .active)
        #expect(session.workplaceId == workplaceId)

        let active = try await useCase.activeSession(workplaceId: workplaceId)
        #expect(active?.id == session.id)
    }

    @Test("clockIn: 진행 중이면 alreadyClockedIn")
    func clockInTwiceThrows() async throws {
        let useCase = try makeUseCase()
        let workplaceId = UUID()
        _ = try await useCase.clockIn(workplaceId: workplaceId)
        await #expect(throws: WorkSessionError.alreadyClockedIn) {
            _ = try await useCase.clockIn(workplaceId: workplaceId)
        }
    }

    @Test("pause → resume → clockOut 흐름 영속")
    func fullFlow() async throws {
        let useCase = try makeUseCase()
        let workplaceId = UUID()
        let session = try await useCase.clockIn(workplaceId: workplaceId)

        let paused = try await useCase.pause(sessionId: session.id)
        #expect(paused.status == .paused)
        #expect(paused.ongoingBreak != nil)

        let resumed = try await useCase.resume(sessionId: session.id)
        #expect(resumed.status == .active)
        #expect(resumed.ongoingBreak == nil)

        let done = try await useCase.clockOut(sessionId: session.id)
        #expect(done.status == .completed)
        #expect(done.clockOutAt != nil)

        // 완료 후 진행 중 세션 없음
        #expect(try await useCase.activeSession(workplaceId: workplaceId) == nil)
    }

    @Test("퇴근 후 같은 근무지 재출근 가능")
    func reClockInAfterClockOut() async throws {
        let useCase = try makeUseCase()
        let workplaceId = UUID()
        let first = try await useCase.clockIn(workplaceId: workplaceId)
        _ = try await useCase.clockOut(sessionId: first.id)

        let second = try await useCase.clockIn(workplaceId: workplaceId)
        #expect(second.id != first.id)
        #expect(second.status == .active)
    }

    @Test("startScheduledBreak: 즉시 PAUSED + 예약 종료시각 영속")
    func startScheduledBreak() async throws {
        let useCase = try makeUseCase()
        let workplaceId = UUID()
        let session = try await useCase.clockIn(workplaceId: workplaceId)

        let result = try await useCase.startScheduledBreak(sessionId: session.id, minutes: 60, note: "점심")
        #expect(result.status == .paused)               // 예약 시각(60분 뒤) 전이라 진행 중
        #expect(result.breaks.count == 1)
        #expect(result.breaks[0].note == "점심")
        #expect(result.breaks[0].isScheduled)
        #expect(result.breaks[0].scheduledEnd != nil)

        // 영속 확인
        let fetched = try #require(try await useCase.session(id: session.id))
        #expect(fetched.breaks.count == 1)
        #expect(fetched.breaks[0].scheduledEnd != nil)
        #expect(fetched.status == .paused)
    }

    @Test("pause: 없는 세션은 sessionNotFound")
    func pauseNotFound() async throws {
        let useCase = try makeUseCase()
        await #expect(throws: WorkSessionError.sessionNotFound) {
            _ = try await useCase.pause(sessionId: UUID())
        }
    }

    @Test("monthlySessions: 해당 월만 반환")
    func monthlySessions() async throws {
        let useCase = try makeUseCase()
        let workplaceId = UUID()
        let june = try #require(date(2026, 6, 15))
        let july = try #require(date(2026, 7, 2))
        try await useCase.addManualSession(WorkSession(workplaceId: workplaceId, clockInAt: june, clockOutAt: june.addingTimeInterval(3600)))
        try await useCase.addManualSession(WorkSession(workplaceId: workplaceId, clockInAt: july, clockOutAt: july.addingTimeInterval(3600)))

        let result = try await useCase.monthlySessions(year: 2026, month: 6)
        #expect(result.count == 1)
        #expect(result.first?.clockInAt == june)
    }

    @Test("todaySummaries: 진행중 세션 + 오늘 완료만 근무지별로 집계")
    func todaySummaries() async throws {
        let useCase = try makeUseCase()
        let wpA = UUID()
        let wpB = UUID()
        let todayStart = Calendar.current.startOfDay(for: .now)

        // A: 어제 23:00 출근, 진행 중(자정 넘김) + 오늘 완료 1건
        try await useCase.addManualSession(
            WorkSession(workplaceId: wpA, clockInAt: todayStart.addingTimeInterval(-3600), clockOutAt: nil)
        )
        try await useCase.addManualSession(
            WorkSession(workplaceId: wpA, clockInAt: todayStart.addingTimeInterval(3600),
                        clockOutAt: todayStart.addingTimeInterval(7200))
        )
        // B: 어제 완료(오늘 집계 제외)
        try await useCase.addManualSession(
            WorkSession(workplaceId: wpB, clockInAt: todayStart.addingTimeInterval(-9 * 3600),
                        clockOutAt: todayStart.addingTimeInterval(-8 * 3600))
        )

        let summaries = try await useCase.todaySummaries()

        let a = try #require(summaries[wpA])
        #expect(a.activeSession?.status == .active)          // 자정 넘긴 진행 중 세션 포함
        #expect(a.completedToday.count == 1)                 // 오늘 완료 1건
        // 어제만 있는 B는 오늘 집계에서 빠지거나, 있어도 완료/진행 모두 비어야 한다.
        #expect(summaries[wpB]?.activeSession == nil)
        #expect((summaries[wpB]?.completedToday ?? []).isEmpty)
    }

    @Test("updateSession / deleteSession")
    func updateAndDelete() async throws {
        let useCase = try makeUseCase()
        var session = WorkSession(workplaceId: UUID(), clockInAt: Date(timeIntervalSince1970: 1000))
        session.clockOutAt = Date(timeIntervalSince1970: 4600) // → completed
        try await useCase.addManualSession(session)

        session.memo = "수정됨"
        try await useCase.updateSession(session)
        let fetched = try #require(try await useCase.session(id: session.id))
        #expect(fetched.memo == "수정됨")

        try await useCase.deleteSession(id: session.id)
        #expect(try await useCase.session(id: session.id) == nil)
    }

    private func date(_ y: Int, _ m: Int, _ d: Int) -> Date? {
        var c = DateComponents()
        c.year = y; c.month = m; c.day = d; c.hour = 9
        return Calendar.current.date(from: c)
    }
}

@Suite("WorkplaceUseCase")
struct WorkplaceUseCaseTests {

    private func makeUseCase() throws -> WorkplaceUseCaseImpl {
        WorkplaceUseCaseImpl(repository: FakeWorkplaceRepository())
    }

    @Test("hasAnyWorkplace: 생성 전 false, 후 true")
    func hasAnyWorkplace() async throws {
        let useCase = try makeUseCase()
        #expect(try await useCase.hasAnyWorkplace() == false)
        _ = try await useCase.createWorkplace(name: "강남", address: nil, latitude: nil, longitude: nil)
        #expect(try await useCase.hasAnyWorkplace() == true)
    }

    @Test("createWorkplace: 이름 공백 trim")
    func createTrimsName() async throws {
        let useCase = try makeUseCase()
        let created = try await useCase.createWorkplace(name: "  강남 오피스  ", address: "  테헤란로  ", latitude: nil, longitude: nil)
        #expect(created.name == "강남 오피스")
        #expect(created.address == "테헤란로")
    }

    @Test("updateWorkplace: 이름 trim + 휴게 프리셋 반영")
    func updateWorkplace() async throws {
        let useCase = try makeUseCase()
        let created = try await useCase.createWorkplace(name: "강남", address: nil, latitude: nil, longitude: nil)

        var edited = created
        edited.name = "  강남 오피스  "
        edited.breakPresets = [BreakPreset(name: "점심", minutes: 60)]
        try await useCase.updateWorkplace(edited)

        let fetched = try #require(try await useCase.fetchWorkplaces().first)
        #expect(fetched.name == "강남 오피스")
        #expect(fetched.breakPresets.map(\.name) == ["점심"])
    }

    @Test("deleteWorkplace 반영")
    func delete() async throws {
        let useCase = try makeUseCase()
        let created = try await useCase.createWorkplace(name: "강남", address: nil, latitude: nil, longitude: nil)
        try await useCase.deleteWorkplace(id: created.id)
        #expect(try await useCase.fetchWorkplaces().isEmpty)
    }
}
