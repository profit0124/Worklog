//
//  SessionIntents.swift
//  MyWorkLogWidget
//
//  위젯 버튼이 호출하는 AppIntent들. 위젯 프로세스에서 SharedStore로 공유 스토어에
//  직접 세션 전이를 기록하고, 위젯 타임라인을 즉시 리로드한다(앱을 열지 않음).
//

import AppIntents
import WidgetKit
import WorkLogKit

// MARK: - 근무지 선택(위젯 구성)

/// 위젯이 추적할 근무지. 구성 화면의 picker 후보로 노출된다.
struct WorkplaceEntity: AppEntity {
    let id: UUID
    let name: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation { "근무지" }
    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }

    static var defaultQuery = WorkplaceEntityQuery()
}

struct WorkplaceEntityQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [WorkplaceEntity] {
        let all = try await allWorkplaces()
        let wanted = Set(identifiers)
        return all.filter { wanted.contains($0.id) }
    }

    func suggestedEntities() async throws -> [WorkplaceEntity] {
        try await allWorkplaces()
    }

    func defaultResult() async -> WorkplaceEntity? {
        try? await allWorkplaces().first
    }

    private func allWorkplaces() async throws -> [WorkplaceEntity] {
        let useCases = try SharedStore.makeUseCases()
        return try await useCases.workplace.fetchWorkplaces()
            .map { WorkplaceEntity(id: $0.id, name: $0.name) }
    }
}

/// 위젯 구성 인텐트 — 어떤 근무지를 추적할지 선택.
struct SelectWorkplaceIntent: WidgetConfigurationIntent {
    static var title: LocalizedStringResource { "근무지 선택" }
    static var description: IntentDescription { "위젯에 표시할 근무지를 선택합니다." }

    @Parameter(title: "근무지")
    var workplace: WorkplaceEntity?

    init() {}
    init(workplace: WorkplaceEntity?) { self.workplace = workplace }
}

// MARK: - 세션 전이 인텐트(버튼 액션)

/// 위젯 세션 인텐트의 공통 실행: ID 파싱 → 세션 UseCase 조립 → 액션 → 타임라인 리로드.
///
/// 오류 정책을 한곳에 모은다 — 동작이 실패(잘못된 ID·전이 불가·스토어 오류)해도
/// 사용자에게 던지지 않고 삼킨다. 위젯은 어차피 리로드로 현재 상태를 다시 그리므로,
/// 버튼 한 번이 실패해도 다음 타임라인이 실제 상태를 반영한다.
private func performSessionAction(
    id idString: String,
    _ action: (WorkSessionUseCase, UUID) async throws -> Void
) async {
    if let id = UUID(uuidString: idString) {
        do {
            let useCase = try SharedStore.makeSessionUseCase()
            try await action(useCase, id)
        } catch {
            // 무시: 아래 타임라인 리로드가 현재 상태를 다시 반영한다.
        }
    }
    WidgetCenter.shared.reloadAllTimelines()
}

/// 출근. 근무지 ID 기준.
struct ClockInIntent: AppIntent {
    static var title: LocalizedStringResource { "출근" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "workplaceID")
    var workplaceID: String

    init() {}
    init(workplaceID: UUID) { self.workplaceID = workplaceID.uuidString }

    func perform() async throws -> some IntentResult {
        await performSessionAction(id: workplaceID) { useCase, id in
            _ = try await useCase.clockIn(workplaceId: id)
        }
        return .result()
    }
}

/// 일시정지. 진행 중 세션 ID 기준.
struct PauseIntent: AppIntent {
    static var title: LocalizedStringResource { "일시정지" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "sessionID")
    var sessionID: String

    init() {}
    init(sessionID: UUID) { self.sessionID = sessionID.uuidString }

    func perform() async throws -> some IntentResult {
        await performSessionAction(id: sessionID) { useCase, id in
            _ = try await useCase.pause(sessionId: id)
        }
        return .result()
    }
}

/// 재개. 진행 중 세션 ID 기준.
struct ResumeIntent: AppIntent {
    static var title: LocalizedStringResource { "재개" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "sessionID")
    var sessionID: String

    init() {}
    init(sessionID: UUID) { self.sessionID = sessionID.uuidString }

    func perform() async throws -> some IntentResult {
        await performSessionAction(id: sessionID) { useCase, id in
            _ = try await useCase.resume(sessionId: id)
        }
        return .result()
    }
}

/// 퇴근. 진행 중 세션 ID 기준.
struct ClockOutIntent: AppIntent {
    static var title: LocalizedStringResource { "퇴근" }
    static var isDiscoverable: Bool { false }

    @Parameter(title: "sessionID")
    var sessionID: String

    init() {}
    init(sessionID: UUID) { self.sessionID = sessionID.uuidString }

    func perform() async throws -> some IntentResult {
        await performSessionAction(id: sessionID) { useCase, id in
            _ = try await useCase.clockOut(sessionId: id)
        }
        return .result()
    }
}
