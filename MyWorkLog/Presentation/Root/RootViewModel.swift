//
//  RootViewModel.swift
//  MyWorkLog
//
//  최초 실행 분기(근무지 유무) 관리.
//

import Foundation
import WorkLogKit

@MainActor
@Observable
final class RootViewModel {
    enum Phase: Equatable {
        case loading
        case onboarding   // 등록된 근무지 없음 → 근무지 생성 강제
        case ready        // 탭 화면 진입 가능
    }

    private(set) var phase: Phase = .loading

    private let workplaceUseCase: WorkplaceUseCase

    init(workplaceUseCase: WorkplaceUseCase) {
        self.workplaceUseCase = workplaceUseCase
    }

    func refresh() async {
        do {
            let hasAny = try await workplaceUseCase.hasAnyWorkplace()
            phase = hasAny ? .ready : .onboarding
        } catch {
            // 조회 실패 시에도 온보딩으로 유도(근무지 생성이 우선).
            phase = .onboarding
        }
    }

    /// 온보딩에서 근무지 생성 완료 시 호출.
    func didFinishOnboarding() {
        phase = .ready
    }
}
