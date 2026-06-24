//
//  AppContainer.swift
//  MyWorkLog
//
//  Composition Root. Database/Repository/UseCase 의존성을 조립한다.
//

import Foundation

/// 앱 전역 의존성 컨테이너.
///
/// SwiftUI 환경(`@Environment`)으로 주입되어 화면에서 UseCase를 꺼내 쓴다.
@MainActor
@Observable
final class AppContainer {
    let workplaceUseCase: WorkplaceUseCase
    let workSessionUseCase: WorkSessionUseCase
    let events = AppEvents()

    init() {
        let database: Database
        do {
            let isStoredInMemoryOnly: Bool
            #if DEBUG
            isStoredInMemoryOnly = true
            #else
            isStoredInMemoryOnly = false
            #endif
            database = try Database(isStoredInMemoryOnly: isStoredInMemoryOnly)
        } catch {
            // 영속 저장소 초기화 실패는 앱이 동작할 수 없는 치명적 상황.
            fatalError("Database 초기화 실패: \(error)")
        }

        let workplaceRepository = WorkplaceRepositoryImpl(database: database)
        let workSessionRepository = WorkSessionRepositoryImpl(database: database)

        self.workplaceUseCase = WorkplaceUseCaseImpl(repository: workplaceRepository)
        self.workSessionUseCase = WorkSessionUseCaseImpl(repository: workSessionRepository)
    }
}
