import SwiftUI

@MainActor @Observable
final class Lookup {
    var input = ""
    var type = RecordType.A
    var compare = false
    var query: DNSQuery?
    var replies: [Source: Reply] = [:]
    var invalid = false
    var running: Bool { query.map { $0.sources.count > replies.count } ?? false }
    var needsPublic: Bool { !type.isAddress && !compare }

    func reset() {
        guard !running else { return }
        invalid = false
        query = nil
        replies = [:]
    }

    func run() {
        guard !running, !needsPublic else { return }
        reset()
        guard let q = DNSQuery(input, type: type, compare: compare) else { invalid = true; return }
        query = q
        Task {
            await withTaskGroup(of: (Source, Reply).self) { group in
                for source in q.sources {
                    group.addTask { (source, await q.resolve(source)) }
                }
                for await (source, reply) in group { replies[source] = reply }
            }
        }
    }
}

struct Dashboard: View {
    @State var model = Lookup()
    var translations: [String: String] = [:]
    @State private var copied = false
    @State private var showPrivacy = false
    @Environment(\.colorScheme) var theme

    func t(_ key: String) -> String {
        translations[key] ?? Bundle.main.localizedString(forKey: key, value: nil, table: nil)
    }

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 18) {
            HStack {
                Image(systemName: "globe").font(.title2).foregroundStyle(.blue)
                Text("DNS Refresh").font(.system(size: 21, weight: .bold, design: .rounded))
                Spacer()
                Button { showPrivacy.toggle() } label: {
                    Label(t("privacy"), systemImage: "hand.raised")
                }
                .buttonStyle(.link)
                .popover(isPresented: $showPrivacy) {
                    VStack(alignment: .leading, spacing: 12) {
                        Text(t("privacy")).font(.headline)
                        Text(t("policy")).fixedSize(horizontal: false, vertical: true)
                        Link("Cloudflare", destination: URL(string: "https://developers.cloudflare.com/1.1.1.1/privacy/public-dns-resolver/")!)
                        Link("Google", destination: URL(string: "https://developers.google.com/speed/public-dns/privacy")!)
                        if let raw = Bundle.main.object(forInfoDictionaryKey: "PrivacyURL") as? String,
                           let url = URL(string: raw), url.scheme == "https" {
                            Link(t("privacy"), destination: url)
                        }
                    }.frame(width: 350).padding(20)
                }
            }

            HStack(spacing: 10) {
                TextField(t("domain"), text: $model.input)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(model.run)
                Picker("DNS", selection: $model.type) {
                    ForEach(RecordType.allCases) { Text($0.rawValue).tag($0) }
                }.labelsHidden().frame(width: 112)
                Button(t("check"), action: model.run)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(model.needsPublic)
            }.controlSize(.large).disabled(model.running)

            Toggle(t("compare"), isOn: $model.compare).disabled(model.running)
                .toggleStyle(.switch).controlSize(.small)
            if let query = model.query {
                let status = query.status(model.replies)
                HStack(spacing: 10) {
                    if model.running { ProgressView().controlSize(.small) }
                    else if ["found", "match"].contains(status) {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                    } else {
                        Image(systemName: "info.circle.fill").foregroundStyle(.orange)
                    }
                    Text(t(status)).font(.headline).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button { copy(query) } label: {
                        Label(t("copy"), systemImage: copied ? "checkmark" : "doc.on.doc")
                    }.disabled(model.running)
                }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(query.sources) { source in
                            if source != query.sources.first { Divider() }
                            row(source)
                        }
                    }.padding(.horizontal, 18)
                }.textSelection(.enabled).panel()
            } else {
                VStack(spacing: 14) {
                    Image(systemName: model.invalid ? "exclamationmark.triangle" : "network")
                        .font(.system(size: 42, weight: .light)).foregroundStyle(.blue)
                    Text(t(model.invalid ? "invalid" : model.needsPublic ? "required" : "domain"))
                        .font(.title3.bold()).multilineTextAlignment(.center)
                    if !model.invalid {
                        Text("macOS   ·   A   AAAA")
                        Text("Cloudflare + Google   ·   A   AAAA   CNAME   MX   TXT   NS   SRV   CAA   SOA")
                            .font(.caption)
                    }
                }.padding().frame(maxWidth: .infinity, maxHeight: .infinity).panel()
            }
        }
        .padding(24)
        .frame(width: 600, height: 494)
        .background(Color(nsColor: .windowBackgroundColor))
        .onChange(of: model.input) { model.reset(); copied = false }
        .onChange(of: model.type) { model.reset(); copied = false }
        .onChange(of: model.compare) { model.reset(); copied = false }
        .onChange(of: model.running) { copied = false }
    }

    func row(_ source: Source) -> some View {
        let reply = model.replies[source]
        return HStack(alignment: .top, spacing: 14) {
            Image(systemName: source == .mac ? "desktopcomputer" : "network")
                .font(.title3).foregroundStyle(.blue).frame(width: 24)
            VStack(alignment: .leading, spacing: 6) {
                Text(source.rawValue).font(.headline)
                Text(value(reply)).font(.system(size: 14, design: .monospaced))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer()
            if let ttl = reply?.ttl {
                Text("TTL \(ttl) s").monospacedDigit().foregroundStyle(.secondary)
            }
        }.padding(.vertical, 16)
    }

    func value(_ reply: Reply?) -> String {
        guard let reply else { return t("loading") }
        if let code = reply.failure { return t("partial") + " (\(code))" }
        return reply.valid ? reply.records.joined(separator: "\n") : t("empty")
    }

    func copy(_ query: DNSQuery) {
        var lines = [query.host + " · " + query.type.rawValue, t(query.status(model.replies))]
        for source in query.sources {
            let reply = model.replies[source]
            let ttl = reply?.ttl.map { " · TTL \($0) s" } ?? ""
            lines += ["", source.rawValue + ttl, value(reply)]
        }
        NSPasteboard.general.clearContents()
        copied = NSPasteboard.general.setString(lines.joined(separator: "\n"), forType: .string)
    }
}

private extension View {
    func panel() -> some View {
        background(.background, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(.quaternary))
    }
}
