//
//  EditRecordView.swift
//  MyWorkLog
//
//  근무기록 추가/수정 화면.
//

import SwiftUI

struct EditRecordView: View {
    let container: AppContainer
    @State private var model: EditRecordViewModel
    let onSaved: () -> Void
    @Environment(\.dismiss) private var dismiss

    init(container: AppContainer, mode: EditRecordMode, onSaved: @escaping () -> Void) {
        self.container = container
        self.onSaved = onSaved
        _model = State(initialValue: EditRecordViewModel(
            mode: mode,
            workplaceUseCase: container.workplaceUseCase,
            sessionUseCase: container.workSessionUseCase
        ))
    }

    var body: some View {
        ZStack {
            AppColor.background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    if !model.isEditing {
                        field("WORKPLACE") {
                            Picker("", selection: $model.selectedWorkplaceId) {
                                ForEach(model.workplaces) { workplace in
                                    Text(workplace.name).tag(Optional(workplace.id))
                                }
                            }
                            .pickerStyle(.menu)
                            .tint(AppColor.primary)
                        }
                    }

                    field("CLOCK IN") {
                        DatePicker("", selection: $model.clockInAt)
                            .labelsHidden()
                            .colorScheme(.dark)
                    }

                    field("CLOCK OUT") {
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle("퇴근 기록 포함", isOn: $model.hasClockOut)
                                .font(.system(.footnote, design: .monospaced))
                                .foregroundStyle(AppColor.textSecondary)
                                .tint(AppColor.active)
                            if model.hasClockOut {
                                DatePicker("", selection: $model.clockOutAt)
                                    .labelsHidden()
                                    .colorScheme(.dark)
                            }
                        }
                    }

                    field("BREAK (MIN)") {
                        Stepper(value: $model.breakMinutes, in: 0...600, step: 5) {
                            Text("\(model.breakMinutes) 분")
                                .font(.system(.body, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(AppColor.textPrimary)
                        }
                    }

                    field("MEMO") {
                        TextField("", text: $model.memo, prompt: Text("메모...").foregroundColor(AppColor.textSecondary))
                            .terminalField()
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
                                container.events.send(.sessionsChanged)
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
        .navigationTitle(model.isEditing ? "EDIT RECORD" : "NEW RECORD")
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button("CANCEL") { dismiss() }
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
        .task { await model.load() }
    }

    private func field<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            TerminalLabel(text: title)
            content()
        }
    }
}
