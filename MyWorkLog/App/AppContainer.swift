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

    // MARK: - ViewModel 조립 (Composition Root)
    // View는 use case/events를 모른다 — 완성된 ViewModel(과 파라미터 자식용 팩토리)만 주입받는다.

    func makeRootViewModel() -> RootViewModel {
        RootViewModel(workplaceUseCase: workplaceUseCase)
    }

    func makeHomeViewModel() -> HomeViewModel {
        HomeViewModel(workplaceUseCase: workplaceUseCase, sessionUseCase: workSessionUseCase, events: events)
    }

    func makeRecordsViewModel() -> RecordsViewModel {
        RecordsViewModel(workplaceUseCase: workplaceUseCase, sessionUseCase: workSessionUseCase, events: events)
    }

    func makeRecordDetailViewModel(session: WorkSession) -> RecordDetailViewModel {
        RecordDetailViewModel(session: session, workplaceUseCase: workplaceUseCase, sessionUseCase: workSessionUseCase, events: events)
    }

    func makeEditRecordViewModel(mode: EditRecordMode) -> EditRecordViewModel {
        EditRecordViewModel(mode: mode, workplaceUseCase: workplaceUseCase, sessionUseCase: workSessionUseCase, events: events)
    }

    func makeWorkplaceListViewModel() -> WorkplaceListViewModel {
        WorkplaceListViewModel(useCase: workplaceUseCase, events: events)
    }

    func makeWorkplaceEditViewModel(workplace: Workplace) -> WorkplaceEditViewModel {
        WorkplaceEditViewModel(workplace: workplace, useCase: workplaceUseCase, events: events)
    }

    func makeWorkplaceCreateViewModel() -> WorkplaceCreateViewModel {
        WorkplaceCreateViewModel(useCase: workplaceUseCase, events: events)
    }
}
