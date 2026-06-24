//
//  RootView.swift
//  MyWorkLog
//
//  앱 루트. 근무지 유무에 따라 온보딩/탭을 분기한다.
//

import SwiftUI

struct RootView: View {
    let container: AppContainer
    @State private var model: RootViewModel

    init(container: AppContainer) {
        self.container = container
        _model = State(initialValue: RootViewModel(workplaceUseCase: container.workplaceUseCase))
    }

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            switch model.phase {
            case .loading:
                ProgressView()
                    .tint(AppColor.primary)
            case .onboarding, .ready:
                TabContainerView(container: container)
            }
        }
        .task { await model.refresh() }
        .fullScreenCover(isPresented: .constant(model.phase == .onboarding)) {
            WorkplaceCreateView(
                useCase: container.workplaceUseCase,
                isOnboarding: true,
                onComplete: {
                    container.events.send(.workplacesChanged)
                    model.didFinishOnboarding()
                }
            )
        }
    }
}
