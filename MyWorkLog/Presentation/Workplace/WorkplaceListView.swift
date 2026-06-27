//
//  WorkplaceListView.swift
//  MyWorkLog
//
//  근무지 관리 탭. 목록 조회 / 추가(시트) / 삭제.
//

import SwiftUI

struct WorkplaceListView: View {
    let container: AppContainer
    @State private var model: WorkplaceListViewModel
    @State private var showCreate = false

    init(container: AppContainer) {
        self.container = container
        _model = State(initialValue: WorkplaceListViewModel(useCase: container.workplaceUseCase))
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AppColor.background.ignoresSafeArea()

                if model.workplaces.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle("WORKPLACE")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(for: Workplace.self) { workplace in
                WorkplaceEditView(
                    workplace: workplace,
                    useCase: container.workplaceUseCase,
                    onSaved: {
                        container.events.send(.workplacesChanged)
                        Task { await model.load() }
                    }
                )
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showCreate = true
                    } label: {
                        Image(systemName: "plus")
                            .foregroundStyle(AppColor.primary)
                    }
                }
            }
            .sheet(isPresented: $showCreate) {
                NavigationStack {
                    WorkplaceCreateView(
                        useCase: container.workplaceUseCase,
                        isOnboarding: false,
                        onComplete: {
                            container.events.send(.workplacesChanged)
                            Task { await model.load() }
                        }
                    )
                }
                .presentationBackground(AppColor.background)
            }
        }
        .task { await model.load() }
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(model.workplaces) { workplace in
                    row(workplace)
                }
            }
            .padding(20)
        }
    }

    private func row(_ workplace: Workplace) -> some View {
        HStack {
            NavigationLink(value: workplace) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(workplace.name)
                            .font(.system(.headline, design: .monospaced).weight(.bold))
                            .foregroundStyle(AppColor.textPrimary)
                        if let address = workplace.address, !address.isEmpty {
                            Text(address)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(AppColor.textSecondary)
                        }
                        if !workplace.breakPresets.isEmpty {
                            Text(workplace.breakPresets.map { "\($0.name) \($0.minutes)m" }.joined(separator: " · "))
                                .font(.system(.caption2, design: .monospaced))
                                .foregroundStyle(AppColor.pause)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(AppColor.textSecondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                Task {
                    await model.delete(workplace)
                    container.events.send(.workplacesChanged)
                }
            } label: {
                Image(systemName: "trash")
                    .foregroundStyle(AppColor.danger)
            }
            .buttonStyle(.plain)
            .padding(.leading, 12)
        }
        .padding(16)
        .panelBackground()
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            TerminalLabel(text: "NO WORKPLACE", accent: AppColor.textSecondary)
            Text("우측 상단 + 로 근무지를 추가하세요.")
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(AppColor.textSecondary)
        }
    }
}
