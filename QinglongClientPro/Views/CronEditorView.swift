import SwiftUI
import UniformTypeIdentifiers

/// 新增 / 编辑任务与新增脚本共用的表单强调色（青色，贴合参考界面）。
let qlFormAccent = Color(red: 0x0E / 255, green: 0xB5 / 255, blue: 0xC6 / 255)

// MARK: - 表单组件

/// 表单字段标题（必填项带红色星号）。
struct QLFormLabel: View {
    let title: String
    var required: Bool = false

    var body: some View {
        HStack(spacing: 3) {
            if required {
                Text("*").foregroundStyle(.red)
            }
            Text(title)
        }
        .font(.system(size: 16))
    }
}

/// 圆角描边输入框。
struct QLTextFieldBox: View {
    let placeholder: String
    @Binding var text: String
    var monospaced: Bool = false
    var lineLimit: ClosedRange<Int> = 1...1

    var body: some View {
        TextField(placeholder, text: $text, axis: .vertical)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .font(monospaced ? .system(size: 15, design: .monospaced) : .system(size: 16))
            .lineLimit(lineLimit)
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(Color.secondary.opacity(0.35), lineWidth: 1)
            )
    }
}

/// 从本机「文件」选中的待上传脚本。
struct UploadedScriptFile {
    let name: String
    let content: String
    let size: Int

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: Int64(size), countStyle: .file)
    }
}

/// 「上传脚本」字段：点「+ 上传」从本机选脚本文件，选中后显示文件名可移除。
struct ScriptUploadField: View {
    @Binding var uploaded: UploadedScriptFile?
    var onPick: (UploadedScriptFile) -> Void = { _ in }

    @State private var showPicker = false
    @State private var errorText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            QLFormLabel(title: "上传脚本")
            if let uploaded {
                HStack(spacing: 10) {
                    Image(systemName: "doc.text")
                        .foregroundStyle(qlFormAccent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(uploaded.name)
                            .font(.system(size: 15))
                            .lineLimit(1)
                        Text(uploaded.sizeText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        self.uploaded = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(qlFormAccent.opacity(0.5), lineWidth: 1)
                )
            } else {
                Button {
                    showPicker = true
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "plus")
                        Text("上传")
                    }
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(qlFormAccent)
                    .padding(.horizontal, 28)
                    .frame(height: 48)
                    .background(qlFormAccent.opacity(0.14), in: Capsule())
                    .overlay(Capsule().stroke(qlFormAccent.opacity(0.45), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
        .fileImporter(isPresented: $showPicker, allowedContentTypes: [.data, .plainText, .sourceCode]) { result in
            switch result {
            case .success(let url):
                do {
                    let file = try Self.readScript(url: url)
                    uploaded = file
                    onPick(file)
                } catch {
                    errorText = error.localizedDescription
                }
            case .failure(let error):
                errorText = error.localizedDescription
            }
        }
        .alert("读取脚本失败", isPresented: Binding(get: { errorText != nil }, set: { if !$0 { errorText = nil } })) {
            Button("确定") { errorText = nil }
        } message: { Text(errorText ?? "") }
    }

    private static func readScript(url: URL) throws -> UploadedScriptFile {
        let secured = url.startAccessingSecurityScopedResource()
        defer { if secured { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        guard data.count <= 5 * 1024 * 1024 else {
            throw NSError(domain: "ScriptUpload", code: 1,
                          userInfo: [NSLocalizedDescriptionKey: "脚本文件超过 5 MB，请选择更小的文件"])
        }
        guard !data.contains(0),
              let content = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .utf16) else {
            throw NSError(domain: "ScriptUpload", code: 2,
                          userInfo: [NSLocalizedDescriptionKey: "无法按文本读取该文件，请选择 .js / .py / .sh 等脚本文件"])
        }
        return UploadedScriptFile(name: url.lastPathComponent, content: content, size: data.count)
    }
}

/// 「脚本目录」字段：显示当前目录，点击进入目录选择器。
struct ScriptDirectoryField: View {
    @Binding var directory: String
    @State private var showPicker = false

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            QLFormLabel(title: "脚本目录")
            Button {
                showPicker = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "folder")
                        .foregroundStyle(qlFormAccent)
                    Text(directory.isEmpty ? "根目录" : directory)
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .font(.system(size: 16))
                .padding(.horizontal, 16)
                .padding(.vertical, 16)
                .overlay(
                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color.secondary.opacity(0.35), lineWidth: 1)
                )
            }
            .buttonStyle(.plain)
        }
        .sheet(isPresented: $showPicker) {
            ScriptDirectoryPickerSheet(selected: $directory)
        }
    }
}

/// 脚本目录选择器：逐级进入子目录，选定当前目录。
struct ScriptDirectoryPickerSheet: View {
    @EnvironmentObject var session: PanelSession
    @Environment(\.dismiss) var dismiss
    @Binding var selected: String

    @State private var currentPath: String
    @State private var directories: [FileNode] = []
    @State private var loading = false

    init(selected: Binding<String>) {
        _selected = selected
        _currentPath = State(initialValue: selected.wrappedValue)
    }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 8) {
                        Image(systemName: "folder.fill")
                            .foregroundStyle(qlFormAccent)
                        Text(currentPath.isEmpty ? "根目录" : currentPath)
                            .font(.system(size: 15, design: .monospaced))
                    }
                    if !currentPath.isEmpty {
                        Button {
                            goUp()
                        } label: {
                            Label("返回上级目录", systemImage: "arrow.turn.up.left")
                        }
                    }
                }
                Section("子目录") {
                    if loading {
                        HStack { Spacer(); ProgressView(); Spacer() }
                    } else if directories.isEmpty {
                        Text("没有子目录")
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(directories) { node in
                            Button {
                                currentPath = node.key
                            } label: {
                                HStack {
                                    Image(systemName: "folder")
                                        .foregroundStyle(qlFormAccent)
                                    Text(node.title)
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("选择脚本目录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("选择此目录") {
                        selected = currentPath
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(qlFormAccent)
                }
            }
            .task(id: currentPath) { await load() }
        }
    }

    private func goUp() {
        if let idx = currentPath.lastIndex(of: "/") {
            currentPath = String(currentPath[..<idx])
        } else {
            currentPath = ""
        }
    }

    private func load() async {
        loading = true
        let nodes = await session.fileList(path: currentPath)
        directories = nodes.filter { $0.isDirectory }
        loading = false
    }
}

// MARK: - 定时规则预览（在线测试）

/// 本地解析 cron 表达式并计算接下来几次执行时间，支持 5 / 6 段、
/// `*`、`?`、列表、区间、步长、月份/星期英文缩写与 @daily 等别名。
enum CronPreview {
    static func nextRuns(expression: String, count: Int = 5, from: Date = Date()) -> [Date]? {
        var expr = expression.trimmingCharacters(in: .whitespaces)
        let aliases = [
            "@yearly": "0 0 1 1 *", "@annually": "0 0 1 1 *",
            "@monthly": "0 0 1 * *", "@weekly": "0 0 * * 0",
            "@daily": "0 0 * * *", "@midnight": "0 0 * * *",
            "@hourly": "0 * * * *", "@minutely": "* * * * *",
        ]
        if let alias = aliases[expr.lowercased()] { expr = alias }
        let fields = expr.split(separator: " ").map(String.init)
        guard fields.count == 5 || fields.count == 6 else { return nil }

        let hasSeconds = fields.count == 6
        let f = hasSeconds ? fields : ["0"] + fields
        let monthNames = ["JAN": 1, "FEB": 2, "MAR": 3, "APR": 4, "MAY": 5, "JUN": 6,
                          "JUL": 7, "AUG": 8, "SEP": 9, "OCT": 10, "NOV": 11, "DEC": 12]
        let weekdayNames = ["SUN": 0, "MON": 1, "TUE": 2, "WED": 3, "THU": 4, "FRI": 5, "SAT": 6]

        guard let seconds = parseField(f[0], min: 0, max: 59),
              let minutes = parseField(f[1], min: 0, max: 59),
              let hours = parseField(f[2], min: 0, max: 23),
              let daysOfMonth = parseField(f[3], min: 1, max: 31),
              let months = parseField(f[4], min: 1, max: 12, names: monthNames),
              let daysOfWeekRaw = parseField(f[5], min: 0, max: 7, names: weekdayNames) else {
            return nil
        }
        let daysOfWeek = Set(daysOfWeekRaw.map { $0 == 7 ? 0 : $0 })
        let domRestricted = f[3] != "*" && f[3] != "?"
        let dowRestricted = f[5] != "*" && f[5] != "?"

        let calendar = Calendar.current
        var results: [Date] = []
        // 从下一分钟开始逐分钟扫描（最长一年），命中分钟内再按秒展开。
        var candidate = calendar.date(bySetting: .second, value: 0, of: from) ?? from
        if candidate <= from {
            candidate = calendar.date(byAdding: .minute, value: 1, to: candidate) ?? candidate
        }
        let sortedSeconds = seconds.sorted()
        var scanned = 0
        while results.count < count && scanned < 366 * 24 * 60 {
            scanned += 1
            let c = calendar.dateComponents([.minute, .hour, .day, .month, .weekday], from: candidate)
            if let minute = c.minute, let hour = c.hour, let day = c.day,
               let month = c.month, let weekday = c.weekday,
               minutes.contains(minute), hours.contains(hour), months.contains(month) {
                let domMatch = daysOfMonth.contains(day)
                let dowMatch = daysOfWeek.contains(weekday - 1)
                let dayMatch = (domRestricted && dowRestricted) ? (domMatch || dowMatch) : (domMatch && dowMatch)
                if dayMatch {
                    for second in sortedSeconds {
                        if let run = calendar.date(bySetting: .second, value: second, of: candidate),
                           run > from {
                            results.append(run)
                            if results.count >= count { break }
                        }
                    }
                }
            }
            candidate = calendar.date(byAdding: .minute, value: 1, to: candidate) ?? candidate
        }
        return results.isEmpty ? nil : results
    }

    private static func parseField(_ spec: String, min: Int, max: Int,
                                   names: [String: Int] = [:]) -> Set<Int>? {
        var values = Set<Int>()
        for part in spec.split(separator: ",") {
            let pieces = part.split(separator: "/", omittingEmptySubsequences: false)
            guard pieces.count == 1 || pieces.count == 2 else { return nil }
            let step = pieces.count == 2 ? Int(pieces[1]) : 1
            guard let step, step > 0 else { return nil }
            let rangePart = String(pieces[0]).uppercased()
            let lo: Int
            let hi: Int
            if rangePart == "*" || rangePart == "?" {
                lo = min; hi = max
            } else if let dash = rangePart.firstIndex(of: "-") {
                let a = String(rangePart[..<dash])
                let b = String(rangePart[rangePart.index(after: dash)...])
                guard let av = names[a] ?? Int(a), let bv = names[b] ?? Int(b) else { return nil }
                lo = av; hi = bv
            } else {
                guard let v = names[rangePart] ?? Int(rangePart) else { return nil }
                lo = v
                hi = pieces.count == 2 ? max : v
            }
            guard lo >= min, hi <= max, lo <= hi else { return nil }
            var v = lo
            while v <= hi {
                values.insert(v)
                v += step
            }
        }
        return values.isEmpty ? nil : values
    }
}

// MARK: - 新增 / 编辑任务

struct CronEditorView: View {
    @EnvironmentObject var session: PanelSession
    @Environment(\.dismiss) var dismiss
    var editing: CronTask?

    @State private var name = ""
    @State private var command = ""
    @State private var schedule = ""
    @State private var extraSchedules: [String] = []
    @State private var labelsText = ""
    @State private var scriptDirectory = ""
    @State private var uploaded: UploadedScriptFile?
    @State private var testRuns: [Date]?
    @State private var testFailed = false
    @State private var saving = false
    @State private var showError: String?
    @State private var didLoad = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    field(title: "名称", required: true) {
                        QLTextFieldBox(placeholder: "请输入名称", text: $name)
                    }
                    field(title: "命令", required: true) {
                        QLTextFieldBox(placeholder: "请输入命令", text: $command,
                                       monospaced: true, lineLimit: 1...4)
                    }
                    field(title: "定时规则", required: true) {
                        QLTextFieldBox(placeholder: "如 0 9 * * *", text: $schedule, monospaced: true)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Button("在线测试") { runScheduleTest() }
                            .font(.system(size: 15))
                            .foregroundStyle(qlFormAccent)
                        if let testRuns {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("接下来 \(testRuns.count) 次执行：")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                ForEach(testRuns, id: \.self) { date in
                                    Text(date.formatted(date: .abbreviated, time: .standard))
                                        .font(.system(size: 14, design: .monospaced))
                                }
                            }
                        } else if testFailed {
                            Text("无法解析该定时规则，请检查格式（如 0 9 * * *）。")
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        QLFormLabel(title: "附加定时规则")
                        ForEach(extraSchedules.indices, id: \.self) { index in
                            HStack(spacing: 10) {
                                QLTextFieldBox(placeholder: "如 0 18 * * *",
                                               text: $extraSchedules[index], monospaced: true)
                                Button {
                                    extraSchedules.remove(at: index)
                                } label: {
                                    Image(systemName: "minus.circle.fill")
                                        .foregroundStyle(.red)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        Button {
                            extraSchedules.append("")
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "plus")
                                Text("新增定时规则")
                            }
                            .font(.system(size: 15))
                            .foregroundStyle(qlFormAccent)
                        }
                        .buttonStyle(.plain)
                    }

                    ScriptDirectoryField(directory: $scriptDirectory)

                    ScriptUploadField(uploaded: $uploaded) { file in
                        if name.trimmingCharacters(in: .whitespaces).isEmpty {
                            name = (file.name as NSString).deletingPathExtension
                        }
                        command = uploadCommand(for: file)
                    }

                    field(title: "标签") {
                        QLTextFieldBox(placeholder: "可选，用逗号分隔", text: $labelsText)
                    }

                    if editing != nil {
                        Text("保存后将更新该任务。禁用/启用与运行请在任务列表操作。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(20)
            }
            .navigationTitle(editing == nil ? "新增任务" : "编辑任务")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { dismiss() } label: {
                        Image(systemName: "chevron.left")
                            .fontWeight(.semibold)
                            .foregroundStyle(qlFormAccent)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { save() } label: {
                        if saving {
                            ProgressView()
                        } else {
                            Text("提交")
                                .fontWeight(.semibold)
                                .foregroundStyle(qlFormAccent)
                        }
                    }
                    .disabled(saving)
                }
            }
            .alert("保存失败", isPresented: Binding(get: { showError != nil }, set: { if !$0 { showError = nil } })) {
                Button("确定") { showError = nil }
            } message: { Text(showError ?? "") }
        }
        .onAppear(perform: loadIfNeeded)
        .onChange(of: scriptDirectory) { _ in
            // 已选上传脚本时，目录变化同步更新命令中的脚本路径。
            if let uploaded {
                command = uploadCommand(for: uploaded)
            }
        }
    }

    @ViewBuilder
    private func field<Content: View>(title: String, required: Bool = false,
                                      @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            QLFormLabel(title: title, required: required)
            content()
        }
    }

    private func uploadCommand(for file: UploadedScriptFile) -> String {
        let dir = scriptDirectory.isEmpty ? "" : scriptDirectory + "/"
        return "task \(dir)\(file.name)"
    }

    private func runScheduleTest() {
        let expr = schedule.trimmingCharacters(in: .whitespaces)
        testRuns = CronPreview.nextRuns(expression: expr)
        testFailed = testRuns == nil
    }

    private func loadIfNeeded() {
        guard !didLoad else { return }
        didLoad = true
        guard let c = editing else { return }
        name = c.name
        command = c.command
        schedule = c.schedule
        extraSchedules = c.extraSchedules.map(\.schedule)
        labelsText = c.labels.joined(separator: ", ")
        scriptDirectory = c.scriptNode?.parent ?? ""
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedCommand = command.trimmingCharacters(in: .whitespaces)
        let trimmedSchedule = schedule.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty else { showError = "请填写任务名称"; return }
        guard !trimmedCommand.isEmpty else { showError = "请填写命令"; return }
        guard !trimmedSchedule.isEmpty else { showError = "请填写定时规则"; return }
        let labels = labelsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let extras = extraSchedules
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .map { ExtraSchedule(schedule: $0) }

        let cron = CronTask(
            _id: editing?._id,
            idField: editing?.idField,
            name: trimmedName,
            command: trimmedCommand,
            schedule: trimmedSchedule,
            labels: labels,
            extraSchedules: extras,
            taskBefore: editing?.taskBefore,
            taskAfter: editing?.taskAfter,
            isDisabled: editing?.isDisabled,
            enabled: editing?.enabled,
            status: editing?.status,
            pid: editing?.pid,
            isSystem: editing?.isSystem,
            isPinned: editing?.isPinned,
            lastRunningTime: editing?.lastRunningTime,
            lastExecutionTime: editing?.lastExecutionTime,
            logPath: editing?.logPath,
            createdAt: editing?.createdAt
        )
        saving = true
        Task {
            // 先把上传的脚本写入所选目录，再保存任务。
            if let uploaded {
                let uploadedOK = await session.createFile(path: scriptDirectory,
                                                          filename: uploaded.name,
                                                          content: uploaded.content)
                guard uploadedOK else {
                    saving = false
                    showError = "脚本上传失败：\(session.lastError ?? "请检查脚本目录与文件名")"
                    return
                }
            }
            let ok = await session.saveCron(cron, isNew: editing == nil)
            saving = false
            if ok { dismiss() }
            else { showError = session.lastError ?? "保存失败" }
        }
    }
}
