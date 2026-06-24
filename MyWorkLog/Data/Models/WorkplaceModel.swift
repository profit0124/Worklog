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

    init(
        id: UUID,
        name: String,
        latitude: Double?,
        longitude: Double?,
        address: String?,
        createdAt: Date,
        updatedAt: Date
    ) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.address = address
        self.createdAt = createdAt
        self.updatedAt = updatedAt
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
            updatedAt: updatedAt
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
            updatedAt: entity.updatedAt
        )
    }

    func apply(_ entity: Workplace) {
        name = entity.name
        latitude = entity.latitude
        longitude = entity.longitude
        address = entity.address
        updatedAt = entity.updatedAt
    }
}
