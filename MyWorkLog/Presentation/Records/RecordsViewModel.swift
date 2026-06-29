//
//  RecordsViewModel.swift
//  MyWorkLog
//
//  월별 근무기록 조회 로직.
//

import Foundation
import WorkLogKit

@MainActor
@Observable
final class RecordsViewModel {
    private(set) var year: Int
    private(set) var month: Int
    private(set) var sessions: [WorkSession] = []
    private(set) var workplaceNames: [UUID: String] = [:]
    var errorMessage: String?

    private let workplaceUseCase: WorkplaceUseCase
    private let sessionUseCase: WorkSessionUseCase
    private let events: AppEventBus

    init(workplaceUseCase: WorkplaceUseCase, sessionUseCase: WorkSessionUseCase, events: AppEventBus) {
        self.workplaceUseCase = workplaceUseCase
        self.sessionUseCase = sessionUseCase
        self.events = events
        let now = Calendar.current.dateComponents([.year, .month], from: .now)
        self.year = now.year ?? 2026
        self.month = now.month ?? 1
    }

    var monthTitle: String { TimeFormat.yearMonth(year: year, month: month) }

    /// 초기 로드 후 세션 변경 이벤트를 구독해 목록을 재로딩한다. 구독 수명은 호출측 `.task`가 관리한다.
    func observe() async {
        await load()
        for await event in events.stream() {
            if case .sessionsChanged = event { await load() }
        }
    }

    func load() async {
        do {
            let workplaces = try await workplaceUseCase.fetchWorkplaces()
            workplaceNames = Dictionary(uniqueKeysWithValues: workplaces.map { ($0.id, $0.name) })
            sessions = try await sessionUseCase.monthlySessions(year: year, month: month)
        } catch {
            errorMessage = "기록을 불러오지 못했습니다."
        }
    }

    func workplaceName(for session: WorkSession) -> String {
        workplaceNames[session.workplaceId] ?? "삭제된 근무지"
    }

    func previousMonth() async {
        if month == 1 { month = 12; year -= 1 } else { month -= 1 }
        await load()
    }

    func nextMonth() async {
        if month == 12 { month = 1; year += 1 } else { month += 1 }
        await load()
    }
}
