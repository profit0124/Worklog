//
//  FakeUseCases.swift
//  MyWorkLogTests
//
//  Feature(ViewModel) 단위 테스트용 인메모리 가짜 UseCase.
//  Data/Domain 구현체에 의존하지 않으므로 Feature 테스트가 격리된다.
//  상태 전이는 Domain 엔티티 메서드를 재사용해 실제 동작과 어긋나지 않게 한다.
//

import Foundation
@testable import MyWorkLog
@testable import WorkLogKit

/// `WorkSessionUseCase`의 인메모리 가짜 구현.
actor FakeWorkSessionUseCase: WorkSessionUseCase {
    private var store: [UUID: WorkSession]

    init(_ sessions: [WorkSession] = []) {
        store = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) })
    }

    func clockIn(workplaceId: UUID) async throws -> WorkSession {
        if store.values.contains(where: { $0.workplaceId == workplaceId && $0.clockOutAt == nil }) {
            throw WorkSessionError.alreadyClockedIn
        }
        let session = WorkSession(workplaceId: workplaceId)
        store[session.id] = session
        return session
    }

    func pause(sessionId: UUID) async throws -> WorkSession { try mutate(sessionId) { $0.pause() } }
    func resume(sessionId: UUID) async throws -> WorkSession { try mutate(sessionId) { $0.resume() } }
    func clockOut(sessionId: UUID) async throws -> WorkSession { try mutate(sessionId) { $0.clockOut() } }

    func startScheduledBreak(sessionId: UUID, minutes: Int, note: String?) async throws -> WorkSession {
        try mutate(sessionId) { $0.startScheduledBreak(minutes: minutes, note: note) }
    }

    func session(id: UUID) async throws -> WorkSession? { store[id] }

    func activeSession(workplaceId: UUID) async throws -> WorkSession? {
        store.values
            .filter { $0.workplaceId == workplaceId && $0.clockOutAt == nil }
            .sorted { $0.clockInAt > $1.clockInAt }
            .first
    }

    func todaySummaries(now: Date) async throws -> [UUID: WorkplaceDailySummary] {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: now)
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start

        let active = store.values
            .filter { $0.clockOutAt == nil }
            .sorted { $0.clockInAt > $1.clockInAt }
        let completedToday = try await sessions(from: start, to: end)
            .filter { $0.status == .completed }

        var summaries: [UUID: WorkplaceDailySummary] = [:]
        for session in active where summaries[session.workplaceId]?.activeSession == nil {
            summaries[session.workplaceId, default: WorkplaceDailySummary()].activeSession = session
        }
        for session in completedToday {
            summaries[session.workplaceId, default: WorkplaceDailySummary()].completedToday.append(session)
        }
        return summaries
    }

    func monthlySessions(year: Int, month: Int) async throws -> [WorkSession] {
        let calendar = Calendar.current
        var components = DateComponents()
        components.year = year; components.month = month; components.day = 1
        guard let start = calendar.date(from: components),
              let end = calendar.date(byAdding: .month, value: 1, to: start) else { return [] }
        return try await sessions(from: start, to: end)
    }

    func sessions(from start: Date, to end: Date) async throws -> [WorkSession] {
        store.values
            .filter { $0.clockInAt >= start && $0.clockInAt < end }
            .sorted { $0.clockInAt > $1.clockInAt }
    }

    func addManualSession(_ session: WorkSession) async throws { store[session.id] = session }

    func updateSession(_ session: WorkSession) async throws {
        var updated = session
        updated.updatedAt = .now
        store[session.id] = updated
    }

    func deleteSession(id: UUID) async throws { store[id] = nil }

    private func mutate(_ id: UUID, _ transform: (inout WorkSession) -> Void) throws -> WorkSession {
        guard var session = store[id] else { throw WorkSessionError.sessionNotFound }
        transform(&session)
        store[session.id] = session
        return session
    }
}

/// `WorkplaceUseCase`의 인메모리 가짜 구현.
actor FakeWorkplaceUseCase: WorkplaceUseCase {
    private var store: [UUID: Workplace]

    init(_ workplaces: [Workplace] = []) {
        store = Dictionary(uniqueKeysWithValues: workplaces.map { ($0.id, $0) })
    }

    func hasAnyWorkplace() async throws -> Bool { !store.isEmpty }

    func fetchWorkplaces() async throws -> [Workplace] {
        store.values.sorted { $0.createdAt < $1.createdAt }
    }

    func createWorkplace(name: String, address: String?, latitude: Double?, longitude: Double?) async throws -> Workplace {
        let workplace = Workplace(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            latitude: latitude,
            longitude: longitude,
            address: address?.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        store[workplace.id] = workplace
        return workplace
    }

    func updateWorkplace(_ workplace: Workplace) async throws { store[workplace.id] = workplace }

    func deleteWorkplace(id: UUID) async throws { store[id] = nil }
}
