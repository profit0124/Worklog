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

                    field("BREAKS") {
                        VStack(alignment: .leading, spacing: 12) {
                            if model.breaks.isEmpty {
                                Text("등록된 휴게 구간 없음")
                                    .font(.system(.footnote, design: .monospaced))
                                    .foregroundStyle(AppColor.textSecondary)
                            }
                            ForEach($model.breaks) { $interval in
                                breakRow($interval)
                            }
                            NeonButton(title: "+ 휴게 추가", accent: AppColor.primary) {
                                model.addBreak()
                            }
                            if let breakError = model.breakValidationError {
                                Text(breakError)
                                    .font(.system(.caption, design: .monospaced))
                                    .foregroundStyle(AppColor.danger)
                            }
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

    /// 단일 휴게 구간 편집 행(시작/종료 시각 + 라벨 + 삭제).
    private func breakRow(_ interval: Binding<BreakInterval>) -> some View {
        // 종료 시각 표시: 명시 종료 > 예약 종료 > (없으면)시작 시각. 진행 중 예약 휴게가 0분처럼 보이지 않게 한다.
        let endBinding = Binding<Date>(
            get: { interval.wrappedValue.endedAt ?? interval.wrappedValue.scheduledEnd ?? interval.wrappedValue.startedAt },
            set: {
                interval.wrappedValue.endedAt = $0       // 수동으로 종료를 지정하면 구체 구간이 된다
                interval.wrappedValue.scheduledEnd = nil // 예약 해제
            }
        )
        let noteBinding = Binding<String>(
            get: { interval.wrappedValue.note ?? "" },
            set: { interval.wrappedValue.note = $0.isEmpty ? nil : $0 }
        )

        return VStack(alignment: .leading, spacing: 8) {
            // Grid: 라벨 열이 가장 긴 텍스트에 맞춰 자동 정렬 → FROM/TO DatePicker가 같은 열에 정렬된다.
            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 8) {
                GridRow {
                    TerminalLabel(text: "FROM")
                    DatePicker("", selection: interval.startedAt)
                        .labelsHidden()
                        .colorScheme(.dark)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Button {
                        model.removeBreak(interval.wrappedValue)
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(AppColor.danger)
                    }
                    .buttonStyle(.plain)
                }
                GridRow {
                    TerminalLabel(text: "TO")
                    DatePicker("", selection: endBinding)
                        .labelsHidden()
                        .colorScheme(.dark)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            TextField("", text: noteBinding, prompt: Text("라벨 (예: 점심)").foregroundColor(AppColor.textSecondary))
                .terminalField()
        }
        .padding(12)
        .panelBackground(corner: 10)
    }
}
