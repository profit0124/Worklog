//
//  BreakPresetModel.swift
//  MyWorkLog
//
//  휴게 프리셋 영속 모델 (SwiftData). 순수 저장소 역할만 한다.
//

import Foundation
import SwiftData

@Model
nonisolated final class BreakPresetModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var minutes: Int
    /// 표시 순서 (SwiftData 관계는 순서를 보장하지 않으므로 명시적 정렬 키).
    var order: Int

    /// 소속 근무지. 근무지 삭제 시 함께 삭제(cascade)된다.
    var workplace: WorkplaceModel?

    init(
        id: UUID,
        name: String,
        minutes: Int,
        order: Int,
        workplace: WorkplaceModel? = nil
    ) {
        self.id = id
        self.name = name
        self.minutes = minutes
        self.order = order
        self.workplace = workplace
    }
}

// MARK: - Domain 매핑

extension BreakPresetModel {
    func toDomain() -> BreakPreset {
        BreakPreset(
            id: id,
            name: name,
            minutes: minutes
        )
    }

    static func make(from entity: BreakPreset, order: Int) -> BreakPresetModel {
        BreakPresetModel(
            id: entity.id,
            name: entity.name,
            minutes: entity.minutes,
            order: order
        )
    }

    func apply(_ entity: BreakPreset, order: Int) {
        name = entity.name
        minutes = entity.minutes
        self.order = order
    }
}
