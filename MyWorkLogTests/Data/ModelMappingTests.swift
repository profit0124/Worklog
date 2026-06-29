//
//  ModelMappingTests.swift
//  MyWorkLogTests
//
//  Data 영속 모델 ↔ Domain 엔티티 매핑 검증.
//

import Testing
import Foundation
@testable import MyWorkLog
@testable import WorkLogKit

@Suite("Model Mapping")
struct ModelMappingTests {

    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    @Test("Workplace round-trip")
    func workplaceRoundTrip() {
        let entity = Workplace(
            name: "강남 오피스",
            latitude: 37.5,
            longitude: 127.0,
            address: "테헤란로",
            createdAt: t0,
            updatedAt: t0.addingTimeInterval(60)
        )
        let result = WorkplaceModel.make(from: entity).toDomain()
        #expect(result == entity)
    }

    @Test("Workplace apply는 id 유지하고 필드 갱신")
    func workplaceApply() {
        let original = Workplace(name: "old", createdAt: t0, updatedAt: t0)
        let model = WorkplaceModel.make(from: original)
        var changed = original
        changed.name = "new"
        changed.address = "주소"
        changed.updatedAt = t0.addingTimeInterval(120)
        model.apply(changed)
        let result = model.toDomain()
        #expect(result.id == original.id)
        #expect(result.name == "new")
        #expect(result.address == "주소")
        #expect(result.updatedAt == t0.addingTimeInterval(120))
    }

    @Test("Workplace round-trip (휴게 프리셋 포함, order 정렬)")
    func workplaceWithPresetsRoundTrip() {
        let lunch = BreakPreset(name: "점심", minutes: 60)
        let dinner = BreakPreset(name: "저녁", minutes: 30)
        let entity = Workplace(
            name: "강남 오피스",
            createdAt: t0,
            updatedAt: t0,
            breakPresets: [lunch, dinner]
        )
        let result = WorkplaceModel.make(from: entity).toDomain()
        #expect(result == entity)
        // 배열 순서(order)가 보존된다.
        #expect(result.breakPresets.map(\.id) == [lunch.id, dinner.id])
    }

    @Test("BreakInterval round-trip")
    func breakRoundTrip() {
        let entity = BreakInterval(startedAt: t0, endedAt: t0.addingTimeInterval(1800), note: "점심")
        let result = BreakIntervalModel.make(from: entity).toDomain()
        #expect(result == entity)
    }

    @Test("BreakPreset round-trip")
    func breakPresetRoundTrip() {
        let entity = BreakPreset(name: "점심", minutes: 60)
        let result = BreakPresetModel.make(from: entity, order: 0).toDomain()
        #expect(result == entity)
    }

    @Test("BreakInterval round-trip (예약 휴게 scheduledEnd 포함)")
    func scheduledBreakRoundTrip() {
        let entity = BreakInterval(
            startedAt: t0,
            endedAt: nil,
            scheduledEnd: t0.addingTimeInterval(3600),
            note: "점심"
        )
        let result = BreakIntervalModel.make(from: entity).toDomain()
        #expect(result == entity)
        #expect(result.scheduledEnd == t0.addingTimeInterval(3600))
    }

    @Test("WorkSession round-trip (휴게 포함, 시작순 정렬)")
    func sessionRoundTrip() {
        let later = BreakInterval(startedAt: t0.addingTimeInterval(7200), endedAt: t0.addingTimeInterval(9000))
        let earlier = BreakInterval(startedAt: t0.addingTimeInterval(3600), endedAt: t0.addingTimeInterval(5400))
        let entity = WorkSession(
            workplaceId: UUID(),
            clockInAt: t0,
            clockOutAt: t0.addingTimeInterval(28_800),
            memo: "메모",
            createdAt: t0,
            updatedAt: t0,
            breaks: [later, earlier] // 입력 순서 뒤섞음
        )
        let result = WorkSessionModel.make(from: entity).toDomain()

        #expect(result.id == entity.id)
        #expect(result.workplaceId == entity.workplaceId)
        #expect(result.clockInAt == entity.clockInAt)
        #expect(result.clockOutAt == entity.clockOutAt)
        #expect(result.status == .completed) // clockOutAt 으로부터 파생
        #expect(result.memo == "메모")
        // toDomain은 startedAt 오름차순으로 정렬한다.
        #expect(result.breaks.map(\.id) == [earlier.id, later.id])
    }

    @Test("WorkSession applyScalars는 관계 제외하고 스칼라 갱신")
    func sessionApplyScalars() {
        let original = WorkSession(workplaceId: UUID(), clockInAt: t0) // active (clockOutAt nil)
        let model = WorkSessionModel.make(from: original)
        var changed = original
        changed.clockOutAt = t0.addingTimeInterval(3600) // → completed
        changed.memo = "끝"
        model.applyScalars(changed)
        let result = model.toDomain()
        #expect(result.status == .completed)
        #expect(result.clockOutAt == t0.addingTimeInterval(3600))
        #expect(result.memo == "끝")
    }
}
