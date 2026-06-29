//
//  WorkLogKitTests.swift
//  WorkLogKitTests
//
//  Created by Sooik Kim on 6/29/26.
//

import Testing
import Foundation
@testable import WorkLogKit

/// 위젯·AppIntent가 공유하는 `WorkLogKit` 조립 진입점 검증.
///
/// `SharedStore.makeUseCases()`는 App Group 컨테이너를 요구하므로(테스트 번들에는 없음),
/// 동일한 컴포지션을 인메모리 `Database` 위에 재현해 "단일 DB 공유" 배선이 동작하는지 확인한다.
struct WorkLogKitTests {

    /// 인메모리 `Database` 하나로 `SharedStore.UseCases`와 동일하게 조립한다.
    private func makeInMemoryUseCases() throws -> SharedStore.UseCases {
        let database = try Database(isStoredInMemoryOnly: true)
        return SharedStore.UseCases(
            workplace: WorkplaceUseCaseImpl(repository: WorkplaceRepositoryImpl(database: database)),
            session: WorkSessionUseCaseImpl(repository: WorkSessionRepositoryImpl(database: database))
        )
    }

    /// 앱·위젯이 같은 데이터를 보려면 App Group 식별자가 양쪽에서 동일해야 한다.
    /// 값이 바뀌면 공유가 깨지므로 회귀 가드로 고정한다.
    @Test func appGroupIDIsStable() {
        #expect(SharedStore.appGroupID == "group.com.x.MyWorkLog")
    }

    /// 근무지/세션 UseCase가 같은 `Database`를 공유할 때
    /// 출근→일시정지→재개→퇴근 흐름과 교차 조회가 일관되게 동작한다.
    @Test func sharedDatabaseDrivesFullSessionFlow() async throws {
        let useCases = try makeInMemoryUseCases()

        let workplace = try await useCases.workplace.createWorkplace(
            name: "강남 오피스",
            address: nil,
            latitude: nil,
            longitude: nil
        )
        #expect(try await useCases.workplace.hasAnyWorkplace())

        // 같은 DB를 공유하므로 세션 UseCase가 위 근무지로 출근할 수 있어야 한다.
        let clockedIn = try await useCases.session.clockIn(workplaceId: workplace.id)
        #expect(clockedIn.status == .active)
        #expect(try await useCases.session.activeSession(workplaceId: workplace.id) != nil)

        let paused = try await useCases.session.pause(sessionId: clockedIn.id)
        #expect(paused.status == .paused)

        let resumed = try await useCases.session.resume(sessionId: clockedIn.id)
        #expect(resumed.status == .active)

        let clockedOut = try await useCases.session.clockOut(sessionId: clockedIn.id)
        #expect(clockedOut.status == .completed)

        // 퇴근 후에는 진행 중 세션이 없어야 한다.
        #expect(try await useCases.session.activeSession(workplaceId: workplace.id) == nil)
    }

    /// 진행 중 세션이 있을 때 같은 근무지로 다시 출근하면 `alreadyClockedIn`.
    @Test func clockInTwiceThrows() async throws {
        let useCases = try makeInMemoryUseCases()
        let workplace = try await useCases.workplace.createWorkplace(
            name: "물류센터 A",
            address: nil,
            latitude: nil,
            longitude: nil
        )

        _ = try await useCases.session.clockIn(workplaceId: workplace.id)
        await #expect(throws: WorkSessionError.alreadyClockedIn) {
            _ = try await useCases.session.clockIn(workplaceId: workplace.id)
        }
    }
}
