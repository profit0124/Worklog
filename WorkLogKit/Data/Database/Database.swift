//
//  Database.swift
//  MyWorkLog
//
//  Created by Sooik Kim on 6/22/26.
//

import Foundation
import SwiftData

public enum DatabaseError: Error {
    case initializationFailed(any Error)
    /// App Group 컨테이너를 찾지 못함(엔타이틀먼트 누락 등).
    case appGroupUnavailable(String)
}

@ModelActor
public actor Database {
    /// 스토어를 구성한다.
    ///
    /// - `groupIdentifier`: 지정 시 해당 App Group 공유 컨테이너에 스토어를 둔다
    ///   (앱·위젯이 같은 데이터를 보려면 필수). nil이면 기본 경로(단일 프로세스).
    /// - `isStoredInMemoryOnly`: 테스트용 인메모리 스토어(공유 안 함). 지정 시 `groupIdentifier` 무시.
    public init(groupIdentifier: String? = nil, isStoredInMemoryOnly: Bool = false) throws {
        let scheme = Schema([
            BreakIntervalModel.self,
            BreakPresetModel.self,
            WorkplaceModel.self,
            WorkSessionModel.self,
        ])
        do {
            let configuration: ModelConfiguration
            if isStoredInMemoryOnly {
                configuration = ModelConfiguration(
                    schema: scheme,
                    isStoredInMemoryOnly: true,
                    allowsSave: true
                )
            } else if let groupIdentifier {
                guard let containerURL = FileManager.default
                    .containerURL(forSecurityApplicationGroupIdentifier: groupIdentifier) else {
                    throw DatabaseError.appGroupUnavailable(groupIdentifier)
                }
                configuration = ModelConfiguration(
                    schema: scheme,
                    url: containerURL.appending(path: "MyWorkLog.store"),
                    allowsSave: true
                )
            } else {
                configuration = ModelConfiguration(
                    schema: scheme,
                    isStoredInMemoryOnly: false,
                    allowsSave: true
                )
            }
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
