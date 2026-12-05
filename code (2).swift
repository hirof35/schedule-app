import SwiftUI

struct AuthResponse: Codable {
    let token: String
    let email: String
}

struct Schedule: Identifiable, Codable {
    var id: Int64?
    var title: String
    var date: String
}

struct ContentView: View {
    @AppStorage("jwt_token") private var token: String = ""
    @AppStorage("user_email") private var userEmail: String = ""

    @State private var schedules: [Schedule] = []
    @State private var newTitle = ""
    @State private var newDate = Date()
    @State private var editingSchedule: Schedule?

    let baseURL = "http://localhost:8080/api"

    var body: some View {
        if token.isEmpty {
            AuthView(baseURL: baseURL) { receivedToken, email in
                token = receivedToken
                userEmail = email
            }
        } else {
            NavigationStack {
                VStack {
                    HStack {
                        TextField("予定を入力", text: $newTitle)
                            .textFieldStyle(.roundedBorder)
                        DatePicker("", selection: $newDate, displayedComponents: [.date, .hourAndMinute])
                            .labelsHidden()
                        Button("追加") {
                            Task { await addSchedule() }
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    .padding()

                    List {
                        ForEach(schedules) { item in
                            VStack(alignment: .leading) {
                                Text(item.title).font(.headline)
                                Text(item.date).font(.subheadline).foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                            .onTapGesture {
                                editingSchedule = item
                            }
                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                Button(role: .destructive) {
                                    Task { await deleteSchedule(item) }
                                } label: {
                                    Label("削除", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
                .navigationTitle(userEmail.isEmpty ? "スケジュール" : userEmail)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("ログアウト") {
                            token = ""
                            userEmail = ""
                            schedules = []
                        }
                    }
                }
                .task { await fetchSchedules() }
                .sheet(item: $editingSchedule) { target in
                    EditScheduleView(schedule: target) { updatedTitle, updatedDateString in
                        Task {
                            await updateSchedule(id: target.id, title: updatedTitle, date: updatedDateString)
                        }
                    }
                }
            }
        }
    }

    private func formatDate(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }

    private func authorizedRequest(url: URL, method: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return request
    }

    func fetchSchedules() async {
        guard let url = URL(string: "\(baseURL)/schedules") else { return }
        let request = authorizedRequest(url: url, method: "GET")
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse else { return }

        if http.statusCode == 401 {
            token = ""
            return
        }
        if let decoded = try? JSONDecoder().decode([Schedule].self, from: data) {
            schedules = decoded
        }
    }

    func addSchedule() async {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: "\(baseURL)/schedules") else { return }

        var request = authorizedRequest(url: url, method: "POST")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(Schedule(title: trimmed, date: formatDate(newDate)))

        _ = try? await URLSession.shared.data(for: request)
        newTitle = ""
        await fetchSchedules()
    }

    func updateSchedule(id: Int64?, title: String, date: String) async {
        guard let id, let url = URL(string: "\(baseURL)/schedules/\(id)") else { return }

        var request = authorizedRequest(url: url, method: "PUT")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(Schedule(id: id, title: title, date: date))

        _ = try? await URLSession.shared.data(for: request)
        await fetchSchedules()
    }

    func deleteSchedule(_ item: Schedule) async {
        guard let id = item.id, let url = URL(string: "\(baseURL)/schedules/\(id)") else { return }

        let request = authorizedRequest(url: url, method: "DELETE")
        _ = try? await URLSession.shared.data(for: request)
        await fetchSchedules()
    }
}

struct AuthView: View {
    let baseURL: String
    let onAuthenticated: (String, String) -> Void

    @State private var email = ""
    @State private var password = ""
    @State private var errorMessage = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("アカウント") {
                    TextField("メールアドレス", text: $email)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.emailAddress)
                    SecureField("パスワード（6文字以上）", text: $password)
                }

                if !errorMessage.isEmpty {
                    Section {
                        Text(errorMessage).foregroundStyle(.red)
                    }
                }

                Section {
                    Button("ログイン") {
                        Task { await submit(endpoint: "login") }
                    }
                    Button("新規登録") {
                        Task { await submit(endpoint: "register") }
                    }
                }
            }
            .navigationTitle("ログイン")
        }
    }

    private func submit(endpoint: String) async {
        errorMessage = ""
        guard let url = URL(string: "\(baseURL)/\(endpoint)") else { return }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let payload: [String: String] = ["email": email, "password": password]
        request.httpBody = try? JSONEncoder().encode(payload)

        guard let (data, response) = try? await URLSession.shared.data(for: request),
              let http = response as? HTTPURLResponse else {
            errorMessage = "通信エラーが発生しました"
            return
        }

        if (200..<300).contains(http.statusCode),
           let auth = try? JSONDecoder().decode(AuthResponse.self, from: data) {
            password = ""
            onAuthenticated(auth.token, auth.email)
        } else {
            errorMessage = String(data: data, encoding: .utf8) ?? "認証に失敗しました"
        }
    }
}

struct EditScheduleView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var date: Date
    let onSave: (String, String) -> Void

    init(schedule: Schedule, onSave: @escaping (String, String) -> Void) {
        _title = State(initialValue: schedule.title)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        _date = State(initialValue: formatter.date(from: schedule.date) ?? Date())
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            Form {
                TextField("予定のタイトル", text: $title)
                DatePicker("日時", selection: $date, displayedComponents: [.date, .hourAndMinute])
            }
            .navigationTitle("予定を編集")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("キャンセル") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmed.isEmpty else { return }
                        let formatter = DateFormatter()
                        formatter.dateFormat = "yyyy-MM-dd HH:mm"
                        onSave(trimmed, formatter.string(from: date))
                        dismiss()
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
    }
}
