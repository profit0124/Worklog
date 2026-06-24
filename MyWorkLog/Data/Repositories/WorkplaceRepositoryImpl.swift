//
//  WorkplaceRepositoryImpl.swift
//  MyWorkLog
//
//  WorkplaceRepository 의 SwiftData 구현. Database actor에서 컨텍스트 작업을 수행한다.
//

import Foundation
import SwiftData

nonisolated public final class WorkplaceRepositoryImpl: WorkplaceRepository {
    private let database: Database

    public init(database: Database) {
        self.database = database
    }

    public func create(_ workplace: Workplace) async throws {
        try await database.withModelContext { context in
            context.insert(WorkplaceModel.make(from: workplace))
            try Self.save(context)
        }
    }

    public func fetch(id: UUID) async throws -> Workplace? {
        try await database.withModelContext { context in
            try Self.fetchModel(id: id, in: context)?.toDomain()
        }
    }

    public func fetchAll() async throws -> [Workplace] {
        try await database.withModelContext { context in
            let descriptor = FetchDescriptor<WorkplaceModel>(
                sortBy: [SortDescriptor(\.createdAt, order: .forward)]
            )
            return try context.fetch(descriptor).map { $0.toDomain() }
        }
    }

    public func count() async throws -> Int {
        try await database.withModelContext { context in
            try context.fetchCount(FetchDescriptor<WorkplaceModel>())
        }
    }

    public func update(_ workplace: Workplace) async throws {
        try await database.withModelContext { context in
            guard let model = try Self.fetchModel(id: workplace.id, in: context) else {
                throw RepositoryError.notFound
            }
            model.apply(workplace)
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

private extension WorkplaceRepositoryImpl {
    static func fetchModel(id: UUID, in context: ModelContext) throws -> WorkplaceModel? {
        var descriptor = FetchDescriptor<WorkplaceModel>(
            predicate: #Predicate { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    static func save(_ context: ModelContext) throws {
        do {
            try context.save()
        } catch {
            throw RepositoryError.persistenceFailed(error.localizedDescription)
        }
    }
}
