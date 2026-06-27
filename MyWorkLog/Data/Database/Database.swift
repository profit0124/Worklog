//
//  Database.swift
//  MyWorkLog
//
//  Created by Sooik Kim on 6/22/26.
//

import Foundation
import SwiftData

enum DatabaseError: Error {
    case initializationFailed(any Error)
}

@ModelActor
public actor Database {
    public init(isStoredInMemoryOnly: Bool = false) throws {
        let scheme = Schema([
            BreakIntervalModel.self,
            BreakPresetModel.self,
            WorkplaceModel.self,
            WorkSessionModel.self,
        ])
        do {
            let configuration = ModelConfiguration(
                schema: scheme,
                isStoredInMemoryOnly: isStoredInMemoryOnly,
                allowsSave: true
            )
            let container = try ModelContainer(
                for: scheme,
                configurations: configuration
            )
            let context = ModelContext(container)
            self.modelExecutor = DefaultSerialModelExecutor(
                modelContext: context
            )
            self.modelContainer = container
        } catch {
            throw DatabaseError.initializationFailed(error)
        }
    }
}

extension ModelActor {
    /// actor의 격리된 `ModelContext`에서 작업을 수행한다.
    ///
    /// 클로저는 actor executor에서 직렬 실행되지만 `@Sendable`(nonisolated)이므로,
    /// 내부에서 호출하는 매핑/헬퍼/엔티티 코드는 모두 `nonisolated` 여야 한다.
    public func withModelContext<T: Sendable>(
        _ closure: @Sendable (ModelContext) throws -> T
    ) async rethrows -> T {
        try closure(self.modelContext)
    }
}
