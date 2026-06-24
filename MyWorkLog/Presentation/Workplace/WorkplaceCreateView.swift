//
//  WorkplaceCreateView.swift
//  MyWorkLog
//
//  근무지 생성 화면. 온보딩(전체화면) / 관리(시트) 양쪽에서 재사용.
//

import SwiftUI

struct WorkplaceCreateView: View {
    @State private var model: WorkplaceCreateViewModel
    let isOnboarding: Bool
    let onComplete: () -> Void

    @Environment(\.dismiss) private var dismiss

    init(
        useCase: WorkplaceUseCase,
        isOnboarding: Bool,
        onComplete: @escaping () -> Void
    ) {
        _model = State(initialValue: WorkplaceCreateViewModel(useCase: useCase))
        self.isOnboarding = isOnboarding
        self.onComplete = onComplete
    }

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 28) {
                header

                VStack(alignment: .leading, spacing: 10) {
                    TerminalLabel(text: "WORKPLACE NAME *")
                    TextField("", text: $model.name, prompt: Text("강남 오피스").foregroundColor(AppColor.textSecondary))
                        .terminalField()
                }

                VStack(alignment: .leading, spacing: 10) {
                    TerminalLabel(text: "ADDRESS (OPTIONAL)")
                    TextField("", text: $model.address, prompt: Text("서울시 강남구...").foregroundColor(AppColor.textSecondary))
                        .terminalField()
                }

                if let error = model.errorMessage {
                    Text(error)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(AppColor.danger)
                }

                Spacer()

                NeonButton(
                    title: model.isSaving ? "SAVING..." : "REGISTER",
                    accent: AppColor.active,
                    filled: true
                ) {
                    Task {
                        if await model.save() {
                            onComplete()
                            if !isOnboarding { dismiss() }
                        }
                    }
                }
                .disabled(!model.canSave)
                .opacity(model.canSave ? 1 : 0.5)
            }
            .padding(24)
        }
        .toolbar {
            if !isOnboarding {
                ToolbarItem(placement: .topBarLeading) {
                    Button("CANCEL") { dismiss() }
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(AppColor.textSecondary)
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            TerminalLabel(text: "WORKPLACE DATABASE", accent: AppColor.primary)
            Text(isOnboarding ? "NEW RECORD REQUIRED" : "NEW WORKPLACE")
                .font(.system(.title, design: .monospaced).weight(.heavy))
                .foregroundStyle(AppColor.textPrimary)
            if isOnboarding {
                Text("최소 1개의 근무지를 등록해야 합니다.")
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
    }
}
