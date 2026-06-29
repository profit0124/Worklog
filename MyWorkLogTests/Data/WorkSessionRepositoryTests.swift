//
//  WorkSessionRepositoryTests.swift
//  MyWorkLogTests
//
//  WorkSessionRepositoryImpl CRUD/조회/휴게 reconcile 검증 (인메모리 Database).
//

import Testing
import Foundation
@testable import MyWorkLog
@testable import WorkLogKit

@Suite("WorkSessionRepository")
struct WorkSessionRepositoryTests {

    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    private func makeRepository() throws -> WorkSessionRepositoryImpl {
        let database = try Database(isStoredInMemoryOnly: true)
        return WorkSessionRepositoryImpl(database: database)
    }

    @Test("create 후 fetch (휴게 포함)")
    func createAndFetch() async throws {
        let repo = try makeRepository()
        let session = WorkSession(
            workplaceId: UUID(),
            clockInAt: t0,
            breaks: [BreakInterval(startedAt: t0.addingTimeInterval(3600), endedAt: nil)]
        )
        try await repo.create(session)

        let fetched = try #require(try await repo.fetch(id: session.id))
        #expect(fetched.id == session.id)
        #expect(fetched.status == .paused) // 진행 중 휴게 → 파생 paused
        #expect(fetched.breaks.count == 1)
        #expect(fetched.breaks[0].isOngoing)
    }

    @Test("fetchActiveSession: 진행 중만, 완료는 제외")
    func fetchActiveSession() async throws {
        let repo = try makeRepository()
        let workplaceId = UUID()
        let active = WorkSession(workplaceId: workplaceId, clockInAt: t0)
        let completed = WorkSession(
            workplaceId: workplaceId,
            clockInAt: t0.addingTimeInterval(-7200),
            clockOutAt: t0.addingTimeInterval(-3600)
        )
        try await repo.create(completed)
        try await repo.create(active)

        let result = try #require(try await repo.fetchActiveSession(workplaceId: workplaceId))
        #expect(result.id == active.id)
    }

    @Test("fetchActiveSession: 다른 근무지는 안 잡힘")
    func fetchActiveSessionOtherWorkplace() async throws {
        let repo = try makeRepository()
        let session = WorkSession(workplaceId: UUID(), clockInAt: t0)
        try await repo.create(session)
        #expect(try await repo.fetchActiveSession(workplaceId: UUID()) == nil)
    }

    @Test("fetchSessions: 범위 [start, end) 필터")
    func fetchSessionsRange() async throws {
        let repo = try makeRepository()
        let wp = UUID()
        let before = WorkSession(workplaceId: wp, clockInAt: t0.addingTimeInterval(-1))
        let inRange = WorkSession(workplaceId: wp, clockInAt: t0.addingTimeInterval(3600))
        let atEnd = WorkSession(workplaceId: wp, clockInAt: t0.addingTimeInterval(7200)) // == end → 제외
        try await repo.create(before)
        try await repo.create(inRange)
        try await repo.create(atEnd)

        let result = try await repo.fetchSessions(from: t0, to: t0.addingTimeInterval(7200))
        #expect(result.map(\.id) == [inRange.id])
    }

    @Test("update: 휴게 추가/수정/삭제 reconcile")
    func updateReconcilesBreaks() async throws {
        let repo = try makeRepository()
        let keep = BreakInterval(startedAt: t0.addingTimeInterval(3600), endedAt: nil)
        let remove = BreakInterval(startedAt: t0.addingTimeInterval(1800), endedAt: t0.addingTimeInterval(2000))
        var session = WorkSession(workplaceId: UUID(), clockInAt: t0, breaks: [keep, remove])
        try await repo.create(session)

        // keep 종료(수정), remove 삭제, newBreak 추가
        var updatedKeep = keep
        updatedKeep.endedAt = t0.addingTimeInterval(5400)
        let newBreak = BreakInterval(startedAt: t0.addingTimeInterval(6000), endedAt: nil)
        session.breaks = [updatedKeep, newBreak]
        try await repo.update(session)

        let fetched = try #require(try await repo.fetch(id: session.id))
        #expect(fetched.status == .paused) // newBreak 진행 중 → 파생 paused
        #expect(Set(fetched.breaks.map(\.id)) == [keep.id, newBreak.id])
        let keepResult = try #require(fetched.breaks.first { $0.id == keep.id })
        #expect(keepResult.endedAt == t0.addingTimeInterval(5400))
    }

    @Test("update: 없는 대상은 notFound")
    func updateNotFound() async throws {
        let repo = try makeRepository()
        await #expect(throws: RepositoryError.notFound) {
            try await repo.update(WorkSession(workplaceId: UUID()))
        }
    }

    @Test("delete: 세션 및 fetchAll 반영")
    func delete() async throws {
        let repo = try makeRepository()
        let session = WorkSession(workplaceId: UUID(), clockInAt: t0)
        try await repo.create(session)
        try await repo.delete(id: session.id)
        #expect(try await repo.fetch(id: session.id) == nil)
        #expect(try await repo.fetchAll().isEmpty)
    }

    @Test("delete: 없는 대상은 notFound")
    func deleteNotFound() async throws {
        let repo = try makeRepository()
        await #expect(throws: RepositoryError.notFound) {
            try await repo.delete(id: UUID())
        }
    }
}
