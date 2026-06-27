//
//  WorkplaceEditView.swift
//  MyWorkLog
//
//  근무지 수정 화면. 이름/주소 + 휴게 프리셋 관리.
//

import SwiftUI

struct WorkplaceEditView: View {
    @State private var model: WorkplaceEditViewModel
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss

    init(workplace: Workplace, useCase: WorkplaceUseCase, onSaved: @escaping () -> Void) {
        _model = State(initialValue: WorkplaceEditViewModel(workplace: workplace, useCase: useCase))
        self.onSaved = onSaved
    }

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    field("WORKPLACE NAME *") {
                        TextField("", text: $model.name, prompt: Text("강남 오피스").foregroundColor(AppColor.textSecondary))
                            .terminalField()
                    }

                    field("ADDRESS (OPTIONAL)") {
                        TextField("", text: $model.address, prompt: Text("서울시 강남구...").foregroundColor(AppColor.textSecondary))
                            .terminalField()
                    }

                    field("BREAK PRESETS") {
                        VStack(alignment: .leading, spacing: 12) {
                            if model.presets.isEmpty {
                                Text("등록된 프리셋 없음 — 근무중 원탭 휴게에 사용됩니다.")
                                    .font(.system(.footnote, design: .monospaced))
                                    .foregroundStyle(AppColor.textSecondary)
                            }
                            ForEach($model.presets) { $preset in
                                presetRow($preset)
                            }
                            NeonButton(title: "+ 프리셋 추가", accent: AppColor.primary) {
                                model.addPreset()
                            }
                        }
                    }

                    if let error = model.errorMessage {
                        Text(error)
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(AppColor.danger)
                    }

                    NeonButton(
                        title: model.isSaving ? "SAVING..." : "SAVE",
                        accent: AppColor.active,
                        filled: true
                    ) {
                        Task {
                            if await model.save() {
                                onSaved()
                                dismiss()
                            }
                        }
                    }
                    .disabled(!model.canSave)
                    .opacity(model.canSave ? 1 : 0.5)
                }
                .padding(20)
            }
        }
        .navigationTitle("EDIT WORKPLACE")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("CANCEL") { dismiss() }
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
    }

    /// 단일 프리셋 편집 행(이름 + 분 + 삭제).
    private func presetRow(_ preset: Binding<BreakPreset>) -> some View {
        HStack(spacing: 12) {
            TextField("", text: preset.name, prompt: Text("점심").foregroundColor(AppColor.textSecondary))
                .terminalField()

            Stepper(value: preset.minutes, in: 5...600, step: 5) {
                Text("\(preset.wrappedValue.minutes)분")
                    .font(.system(.body, design: .monospaced))
                    .monospacedDigit()
                    .foregroundStyle(AppColor.textPrimary)
            }
            .fixedSize()

            Button {
                model.removePreset(preset.wrappedValue)
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(AppColor.danger)
            }
            .buttonStyle(.plain)
        }
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TerminalLabel(text: title)
            content()
        }
    }
}
