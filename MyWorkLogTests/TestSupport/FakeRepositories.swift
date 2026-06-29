//
//  FakeRepositories.swift
//  MyWorkLogTests
//
//  Domain(UseCase) 단위 테스트용 인메모리 가짜 Repository.
//  SwiftData/Data 구현체에 의존하지 않으므로 Domain 테스트가 Data와 분리된다.
//

import Foundation
@testable import MyWorkLog
@testable import WorkLogKit

/// `WorkSessionRepository`의 인메모리 가짜 구현(actor로 Sendable 보장).
actor FakeWorkSessionRepository: WorkSessionRepository {
    private var store: [UUID: WorkSession]

    init(_ sessions: [WorkSession] = []) {
        store = Dictionary(uniqueKeysWithValues: sessions.map { ($0.id, $0) })
    }

    func create(_ session: WorkSession) async throws {
        store[session.id] = session
    }

    func fetch(id: UUID) async throws -> WorkSession? { store[id] }

    func fetchAll() async throws -> [WorkSession] {
        store.values.sorted { $0.clockInAt > $1.clockInAt }
    }

    func fetchActiveSession(workplaceId: UUID) async throws -> WorkSession? {
        store.values
            .filter { $0.workplaceId == workplaceId && $0.clockOutAt == nil }
            .sorted { $0.clockInAt > $1.clockInAt }
            .first
    }

    func fetchActiveSessions() async throws -> [WorkSession] {
        store.values
            .filter { $0.clockOutAt == nil }
            .sorted { $0.clockInAt > $1.clockInAt }
    }

    func fetchSessions(from start: Date, to end: Date) async throws -> [WorkSession] {
        store.values
            .filter { $0.clockInAt >= start && $0.clockInAt < end }
            .sorted { $0.clockInAt > $1.clockInAt }
    }

    func update(_ session: WorkSession) async throws {
        guard store[session.id] != nil else { throw RepositoryError.notFound }
        store[session.id] = session
    }

    func delete(id: UUID) async throws {
        guard store[id] != nil else { throw RepositoryError.notFound }
        store[id] = nil
    }
}

/// `WorkplaceRepository`의 인메모리 가짜 구현.
actor FakeWorkplaceRepository: WorkplaceRepository {
    private var store: [UUID: Workplace]

    init(_ workplaces: [Workplace] = []) {
        store = Dictionary(uniqueKeysWithValues: workplaces.map { ($0.id, $0) })
    }

    func create(_ workplace: Workplace) async throws {
        store[workplace.id] = workplace
    }

    func fetch(id: UUID) async throws -> Workplace? { store[id] }

    func fetchAll() async throws -> [Workplace] {
        store.values.sorted { $0.createdAt < $1.createdAt }
    }

    func count() async throws -> Int { store.count }

    func update(_ workplace: Workplace) async throws {
        guard store[workplace.id] != nil else { throw RepositoryError.notFound }
        store[workplace.id] = workplace
    }

    func delete(id: UUID) async throws {
        guard store[id] != nil else { throw RepositoryError.notFound }
        store[id] = nil
    }
}
