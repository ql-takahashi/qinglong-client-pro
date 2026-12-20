import SwiftUI

struct EnvEditorView: View {
    @EnvironmentObject var session: PanelSession
    @Environment(\.dismiss) var dismiss
    var editing: EnvVar?

    @State private var name = ""
    @State private var value = ""
    @State private var remarks = ""
    @State private var saving = false
    @State private var showError: String?

    var body: some View {
        NavigationStack {
            Form {
                Section("变量") {
                    TextField("名称 (如 JD_COOKIE)", text: $name)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    TextField("备注", text: $remarks)
                }
                Section("值") {
                    TextField("变量值", text: $value, axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(4...12)
                }
            }
            .navigationTitle(editing == nil ? "新增变量" : "编辑变量")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { save() } label: {
                        if saving { ProgressView() } else { Text("保存") }
                    }
                    .disabled(saving)
                }
            }
            .alert("保存失败", isPresented: Binding(get: { showError != nil }, set: { if !$0 { showError = nil } })) {
                Button("确定") { showError = nil }
            } message: { Text(showError ?? "") }
        }
        .onAppear(perform: loadIfEditing)
    }

    private func loadIfEditing() {
        guard let e = editing else { return }
        name = e.name
        value = e.value
        remarks = e.remarks ?? ""
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { showError = "请填写变量名称"; return }
        // 面板要求变量名以字母或下划线开头、只含字母/数字/下划线，
        // 像「1」这种纯数字名称会被拒绝，提前给出明确提示。
        guard trimmedName.range(of: "^[A-Za-z_][A-Za-z0-9_]*$", options: .regularExpression) != nil else {
            showError = "变量名称不合法：必须以字母或下划线开头，只能包含字母、数字和下划线（如 JD_COOKIE）"
            return
        }
        let env = EnvVar(
            _id: editing?._id,
            idField: editing?.idField,
            name: trimmedName,
            value: value,
            remarks: remarks.isEmpty ? nil : remarks,
            status: editing?.status,
            position: editing?.position
        )
        saving = true
        Task {
            let ok = await session.saveEnv(env, isNew: editing == nil)
            saving = false
            if ok { dismiss() }
            else { showError = session.lastError ?? "保存失败" }
        }
    }
}
