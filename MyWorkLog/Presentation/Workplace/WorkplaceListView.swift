//
//  WorkplaceListView.swift
//  MyWorkLog
//
//  근무지 관리 탭. 목록 조회 / 추가(시트) / 삭제.
//

import SwiftUI
import WorkLogKit

struct WorkplaceListView: View {
    @State private var model: WorkplaceListViewModel
    /// 자식 화면 VM 빌더 — App 계층이 주입한다(View는 use case를 모른다).
    private let makeEditModel: (Workplace) -> WorkplaceEditViewModel
    private let makeCreateModel: () -> WorkplaceCreateViewModel
    @State private var showCreate = false

    init(
        model: WorkplaceListViewModel,
        makeEditModel: @escaping (Workplace) -> WorkplaceEditViewModel,
        makeCreateModel: @escaping () -> WorkplaceCreateViewModel
    ) {
        _model = State(initialValue: model)
        self.makeEditModel = makeEditModel
        self.makeCreateModel = makeCreateModel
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
                // 저장 후 목록 갱신은 observe(workplacesChanged)가 담당 — 콜백 불필요.
                WorkplaceEditView(model: makeEditModel(workplace))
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
                    // 추가 후 목록 갱신은 observe(workplacesChanged)가 담당.
                    WorkplaceCreateView(model: makeCreateModel(), isOnboarding: false)
                }
                .presentationBackground(AppColor.background)
            }
        }
        .task { await model.observe() }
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
                // 삭제 + 이벤트 발행은 VM이 담당, 목록 갱신은 observe가 처리.
                Task { _ = await model.delete(workplace) }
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
