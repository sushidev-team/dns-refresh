import SwiftUI

struct LookupView: View {
    @State private var input = ""
    @State private var type: RecordType = .A
    @State private var compare = false
    @State private var query: DNSQuery?
    @State private var answers = [Resolver: DNSAnswer]()
    @State private var invalid = false
    @FocusState private var focused: Bool
    @Environment(\.openWindow) private var openWindow

    private var running: Bool {
        guard let query else { return false }
        return answers.count < query.resolvers.count
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                TextField("Domain oder URL", text: $input, prompt: Text("example.org"))
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
                    .onSubmit(check)
                Picker("Eintrag", selection: $type) {
                    ForEach(RecordType.allCases) { Text($0.rawValue).tag($0) }
                }
                .labelsHidden()
                .frame(width: 108)
                Button("Prüfen", action: check)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .controlSize(.large)
            .disabled(running)

            Toggle("Auch Cloudflare und Google über DNS over HTTPS abfragen", isOn: $compare)
                .disabled(running)

            if invalid {
                placeholder("Ungültige Domain", "Gib einen Domainnamen oder eine vollständige HTTP- oder HTTPS-Adresse ein.", icon: "exclamationmark.triangle")
            } else if let query {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(query.host + "  ·  " + query.type.rawValue)
                            .font(.headline)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(query.summary(answers)).font(.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    if running {
                        ProgressView().controlSize(.small)
                    } else {
                        Button {
                            copyReport(query)
                        } label: {
                            Label("Kopieren", systemImage: "doc.on.doc")
                        }
                        .help("Ergebnisse in die Zwischenablage kopieren")
                    }
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(query.resolvers) { resolver in
                            if resolver != query.resolvers.first { Divider() }
                            row(resolver, query.type)
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .background(.background, in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(.quaternary))
                .textSelection(.enabled)
            } else {
                placeholder("DNS-Einträge prüfen", "A zeigt IPv4-Adressen, AAAA zeigt IPv6-Adressen. Bei einer URL wird nur der Domainname abgefragt.", icon: "globe")
            }

            HStack {
                Text("TTL zeigt die Gültigkeitsdauer in Sekunden.")
                    .foregroundStyle(.secondary)
                    .font(.caption)
                Spacer()
                Button("Zum DNS-Cache") { openWindow(id: "main") }
                    .buttonStyle(.link)
            }
        }
        .padding(22)
        .frame(width: 556, height: 508)
        .onAppear { focused = true }
        .onChange(of: input) { reset() }
        .onChange(of: type) { reset() }
        .onChange(of: compare) { reset() }
    }

    private func placeholder(_ title: String, _ detail: String, icon: String) -> some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 40, weight: .light))
                .foregroundStyle(invalid ? Color.orange : .accentColor)
            Text(title).font(.title3.bold())
            Text(detail)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 330)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background, in: RoundedRectangle(cornerRadius: 14))
    }

    private func row(_ resolver: Resolver, _ type: RecordType) -> some View {
        let answer = answers[resolver]
        return VStack(alignment: .leading, spacing: 5) {
            HStack {
                Image(systemName: resolver == .mac ? "desktopcomputer" : "server.rack")
                    .foregroundStyle(.secondary)
                Text(resolver.rawValue).fontWeight(.semibold)
                if let server = answer?.server ?? resolver.address {
                    Text(server).foregroundStyle(.secondary).font(.caption).lineLimit(1)
                }
                Spacer()
                if let ttl = answer?.ttl {
                    Text("TTL \(ttl) s").monospacedDigit().foregroundStyle(.secondary).font(.caption)
                }
            }
            if let answer {
                if let error = answer.error {
                    Label(error, systemImage: "exclamationmark.triangle").foregroundStyle(.orange)
                } else if answer.values.isEmpty {
                    Text(answer.emptyMessage(for: resolver, type: type)).foregroundStyle(.secondary)
                } else {
                    Text(answer.values.joined(separator: "\n"))
                        .font(.system(.body, design: .monospaced))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if let rule = answer.rule {
                    Text(rule)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                Text("Warte auf Antwort …").foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 11)
    }

    private func reset() {
        guard !running else { return }
        invalid = false
        query = nil
        answers.removeAll()
    }

    private func check() {
        guard !running else { return }
        reset()
        guard let request = DNSQuery(input, type: type, compare: compare) else {
            invalid = true
            focused = true
            return
        }
        query = request
        Task {
            await withTaskGroup(of: (Resolver, DNSAnswer).self) { group in
                for resolver in request.resolvers {
                    group.addTask { (resolver, await request.lookup(resolver)) }
                }
                for await (resolver, answer) in group {
                    answers[resolver] = answer
                }
            }
        }
    }

    private func copyReport(_ request: DNSQuery) {
        var lines = [request.host + " · " + request.type.rawValue, request.summary(answers)]
        for resolver in request.resolvers {
            guard let answer = answers[resolver] else { continue }
            let server = (answer.server ?? resolver.address).map { " (\($0))" } ?? ""
            let ttl = answer.ttl.map { " · TTL \($0) s" } ?? ""
            let values = answer.values.isEmpty ? answer.emptyMessage(for: resolver, type: request.type) : answer.values.joined(separator: "\n")
            lines += ["", resolver.rawValue + server + ttl, answer.error ?? values]
            if let rule = answer.rule { lines.append(rule) }
        }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
    }
}
