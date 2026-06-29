//
//  SharedStore.swift
//  WorkLogKit
//
//  앱·위젯이 공유하는 컴포지션 진입점.
//  App Group 스토어 위에 Database/Repository/UseCase를 조립한다.
//  `@MainActor` 없이(AppIntent·위젯 Provider의 nonisolated 컨텍스트) 사용 가능.
//

import Foundation

/// 앱과 위젯 익스텐션이 공유하는 영속 스토어 + UseCase 조립 진입점.
///
/// 앱의 `AppContainer`는 `makeDatabase()`를 재사용하고, 위젯/AppIntent는
/// `makeUseCases()`/`makeSessionUseCase()`로 필요한 UseCase만 꺼내 쓴다.
public enum SharedStore {
    /// 앱·위젯 entitlements에 등록된 App Group 식별자. (양쪽이 반드시 동일해야 함)
    public static let appGroupID = "group.com.x.MyWorkLog"

    /// 근무지/세션 UseCase 묶음. 하나의 `Database`를 공유한다.
    public struct UseCases: Sendable {
        public let workplace: WorkplaceUseCase
        public let session: WorkSessionUseCase
    }

    /// App Group 공유 컨테이너에 연결된 `Database`를 생성한다.
    public static func makeDatabase() throws -> Database {
        try Database(groupIdentifier: appGroupID)
    }

    /// 단일 `Database`를 공유하는 UseCase 묶음을 조립한다(위젯 Provider용).
    public static func makeUseCases() throws -> UseCases {
        let database = try makeDatabase()
        return UseCases(
            workplace: WorkplaceUseCaseImpl(repository: WorkplaceRepositoryImpl(database: database)),
            session: WorkSessionUseCaseImpl(repository: WorkSessionRepositoryImpl(database: database))
        )
    }

    /// 세션 UseCase만 조립한다(AppIntent 전이용).
    public static func makeSessionUseCase() throws -> WorkSessionUseCase {
        let database = try makeDatabase()
        return WorkSessionUseCaseImpl(repository: WorkSessionRepositoryImpl(database: database))
    }
}
