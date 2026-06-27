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
            Self.reconcilePresets(of: model, with: workplace.breakPresets, in: context)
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

    /// 자식 휴게 프리셋을 추가/수정/삭제로 동기화한다(배열 순서를 order로 보존).
    static func reconcilePresets(
        of model: WorkplaceModel,
        with entities: [BreakPreset],
        in context: ModelContext
    ) {
        var existing = Dictionary(uniqueKeysWithValues: model.breakPresets.map { ($0.id, $0) })
        var result: [BreakPresetModel] = []

        for (index, entity) in entities.enumerated() {
            if let current = existing[entity.id] {
                current.apply(entity, order: index)
                result.append(current)
                existing[entity.id] = nil
            } else {
                result.append(BreakPresetModel.make(from: entity, order: index))
            }
        }
        for (_, removed) in existing {
            context.delete(removed)
        }
        model.breakPresets = result
    }

    static func save(_ context: ModelContext) throws {
        do {
            try context.save()
        } catch {
            throw RepositoryError.persistenceFailed(error.localizedDescription)
        }
    }
}
