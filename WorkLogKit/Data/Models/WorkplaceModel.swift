//
//  WorkplaceModel.swift
//  MyWorkLog
//
//  근무지 영속 모델 (SwiftData). 순수 저장소 역할만 한다.
//

import Foundation
import SwiftData

@Model
nonisolated final class WorkplaceModel {
    @Attribute(.unique) var id: UUID
    var name: String
    var latitude: Double?
    var longitude: Double?
    var address: String?
    var createdAt: Date
    var updatedAt: Date

    /// 휴게 프리셋 목록. 근무지 삭제 시 함께 삭제(cascade)된다.
    @Relationship(deleteRule: .cascade, inverse: \BreakPresetModel.workplace)
    var breakPresets: [BreakPresetModel]

    init(
        id: UUID,
        name: String,
        latitude: Double?,
        longitude: Double?,
        address: String?,
        createdAt: Date,
        updatedAt: Date,
        breakPresets: [BreakPresetModel] = []
    ) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.address = address
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.breakPresets = breakPresets
    }
}

// MARK: - Domain 매핑

extension WorkplaceModel {
    func toDomain() -> Workplace {
        Workplace(
            id: id,
            name: name,
            latitude: latitude,
            longitude: longitude,
            address: address,
            createdAt: createdAt,
            updatedAt: updatedAt,
            breakPresets: breakPresets
                .sorted { $0.order < $1.order }
                .map { $0.toDomain() }
        )
    }

    static func make(from entity: Workplace) -> WorkplaceModel {
        WorkplaceModel(
            id: entity.id,
            name: entity.name,
            latitude: entity.latitude,
            longitude: entity.longitude,
            address: entity.address,
            createdAt: entity.createdAt,
            updatedAt: entity.updatedAt,
            breakPresets: entity.breakPresets.enumerated().map { index, preset in
                BreakPresetModel.make(from: preset, order: index)
            }
        )
    }

    /// 스칼라 필드만 갱신한다. 자식 프리셋 동기화는 Repository에서 ModelContext로 처리한다.
    func apply(_ entity: Workplace) {
        name = entity.name
        latitude = entity.latitude
        longitude = entity.longitude
        address = entity.address
        updatedAt = entity.updatedAt
    }
}
