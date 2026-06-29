//
//  RecordDetailViewModel.swift
//  MyWorkLog
//
//  근무기록 상세 로직.
//

import Foundation
import WorkLogKit

@MainActor
@Observable
final class RecordDetailViewModel {
    private(set) var session: WorkSession
    private(set) var workplaceName: String = "..."
    var errorMessage: String?

    private let workplaceUseCase: WorkplaceUseCase
    private let sessionUseCase: WorkSessionUseCase
    private let events: AppEventBus

    init(session: WorkSession, workplaceUseCase: WorkplaceUseCase, sessionUseCase: WorkSessionUseCase, events: AppEventBus) {
        self.session = session
        self.workplaceUseCase = workplaceUseCase
        self.sessionUseCase = sessionUseCase
        self.events = events
    }

    func load() async {
        do {
            let workplaces = try await workplaceUseCase.fetchWorkplaces()
            workplaceName = workplaces.first { $0.id == session.workplaceId }?.name ?? "삭제된 근무지"
            if let refreshed = try await sessionUseCase.session(id: session.id) {
                session = refreshed
            }
        } catch {
            errorMessage = "기록을 불러오지 못했습니다."
        }
    }

    /// 삭제 성공 시 true.
    func delete() async -> Bool {
        do {
            try await sessionUseCase.deleteSession(id: session.id)
            events.send(.sessionsChanged)
            return true
        } catch {
            errorMessage = "삭제에 실패했습니다."
            return false
        }
    }
}
