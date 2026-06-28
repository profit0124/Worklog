//
//  WorkSessionRepositoryImpl.swift
//  MyWorkLog
//
//  WorkSessionRepository 의 SwiftData 구현. Database actor에서 컨텍스트 작업을 수행한다.
//

import Foundation
import SwiftData

nonisolated public final class WorkSessionRepositoryImpl: WorkSessionRepository {
    private let database: Database

    public init(database: Database) {
        self.database = database
    }

    public func create(_ session: WorkSession) async throws {
        try await database.withModelContext { context in
            context.insert(WorkSessionModel.make(from: session))
            try Self.save(context)
        }
    }

    public func fetch(id: UUID) async throws -> WorkSession? {
        try await database.withModelContext { context in
            try Self.fetchModel(id: id, in: context)?.toDomain()
        }
    }

    public func fetchAll() async throws -> [WorkSession] {
        try await database.withModelContext { context in
            let descriptor = FetchDescriptor<WorkSessionModel>(
                sortBy: [SortDescriptor(\.clockInAt, order: .reverse)]
            )
            return try context.fetch(descriptor).map { $0.toDomain() }
        }
    }

    public func fetchActiveSession(workplaceId: UUID) async throws -> WorkSession? {
        try await database.withModelContext { context in
            var descriptor = FetchDescriptor<WorkSessionModel>(
                predicate: #Predicate { $0.workplaceId == workplaceId && $0.clockOutAt == nil },
                sortBy: [SortDescriptor(\.clockInAt, order: .reverse)]
            )
            descriptor.fetchLimit = 1
            return try context.fetch(descriptor).first?.toDomain()
        }
    }

    public func fetchActiveSessions() async throws -> [WorkSession] {
        try await database.withModelContext { context in
            let descriptor = FetchDescriptor<WorkSessionModel>(
                predicate: #Predicate { $0.clockOutAt == nil },
                sortBy: [SortDescriptor(\.clockInAt, order: .reverse)]
            )
            return try context.fetch(descriptor).map { $0.toDomain() }
        }
    }

    public func fetchSessions(from start: Date, to end: Date) async throws -> [WorkSession] {
        try await database.withModelContext { context in
            let descriptor = FetchDescriptor<WorkSessionModel>(
                predicate: #Predicate { $0.clockInAt >= start && $0.clockInAt < end },
                sortBy: [SortDescriptor(\.clockInAt, order: .reverse)]
            )
            return try context.fetch(descriptor).map { $0.toDomain() }
        }
    }

    public func update(_ session: WorkSession) async throws {
        try await database.withModelContext { context in
            guard let model = try Self.fetchModel(id: session.id, in: context) else {
                throw RepositoryError.notFound
            }
            model.applyScalars(session)
            Self.reconcileBreaks(of: model, with: session.breaks, in: context)
            try Self.save(context)
        }
    }

    public func delete(id: UUID) async throws {
        try await database.withModelContext { context in
            guard let model = try Self.fetchModel(id: id, in: context) else {
                throw RepositoryError.notFound
            }
            context.delete(model)
            try Self.save(context)
        }
    }
}

// MARK: - 내부 헬퍼

private extension WorkSessionRepositoryImpl {
    static func fetchModel(id: UUID, in context: ModelContext) throws -> WorkSessionModel? {
        var descriptor = FetchDescriptor<WorkSessionModel>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    /// 자식 휴게 구간을 추가/수정/삭제로 동기화한다.
    static func reconcileBreaks(
        of model: WorkSessionModel,
        with entities: [BreakInterval],
        in context: ModelContext
    ) {
        var existing = Dictionary(uniqueKeysWithValues: model.breaks.map { ($0.id, $0) })
        var result: [BreakIntervalModel] = []

        for entity in entities {
            if let current = existing[entity.id] {
                current.apply(entity)
                result.append(current)
                existing[entity.id] = nil
            } else {
                result.append(BreakIntervalModel.make(from: entity))
            }
        }
        for (_, removed) in existing {
            context.delete(removed)
        }
        model.breaks = result
    }

    static func save(_ context: ModelContext) throws {
        do {
            try context.save()
        } catch {
            throw RepositoryError.persistenceFailed(error.localizedDescription)
        }
    }
}
