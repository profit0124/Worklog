//
//  Workplace.swift
//  MyWorkLog
//
//  근무지 — Domain 엔티티 (Sendable 값 타입).
//

import Foundation

/// 근무지 정보. 모든 근무 세션은 반드시 하나의 근무지를 참조한다.
///
/// MVP에서는 이름만 필수, 위치/주소는 선택. 세션과는 애그리거트가 분리되어 있어
/// 세션은 `WorkSession.workplaceId` 로 이 근무지를 참조만 한다.
nonisolated public struct Workplace: Identifiable, Sendable, Equatable {
    public let id: UUID
    public var name: String
    public var latitude: Double?
    public var longitude: Double?
    public var address: String?
    public var createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        latitude: Double? = nil,
        longitude: Double? = nil,
        address: String? = nil,
        createdAt: Date = .now,
        updatedAt: Date = .now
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
