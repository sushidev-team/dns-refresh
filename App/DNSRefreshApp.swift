import SwiftUI

@main
struct DNSRefreshApp: App {
    var body: some Scene {
        Window("DNS Refresh", id: "main") {
            RefreshView()
                .environment(\.locale, Locale(identifier: "de_AT"))
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        Window("DNS-Check", id: "lookup") {
            LookupView()
        }
        .windowResizability(.contentSize)
        .defaultPosition(.center)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
    }
}

struct RefreshView: View {
    @Environment(\.openWindow) private var openWindow
    @State private var model = RefreshModel()
    @Environment(\.colorScheme) private var scheme

    private var accent: Color {
        scheme == .dark ? Color(red: 0.23, green: 0.63, blue: 1) : Color(red: 0.04, green: 0.34, blue: 0.85)
    }

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable()
                .frame(width: 108, height: 108)
                .accessibilityHidden(true)
                .padding(.bottom, 8)
            Text("DNS Refresh")
                .font(.system(size: 27, weight: .bold, design: .rounded))
            Text("Leert den lokalen DNS-Cache, damit dein Mac IP-Adressen neu abfragt.")
                .multilineTextAlignment(.center)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)

            Button {
                Task { await model.refresh() }
            } label: {
                HStack(spacing: 8) {
                    if model.isRunning {
                        ProgressView().controlSize(.small)
                        Text("Warte auf macOS …")
                    } else {
                        Label("DNS-Cache leeren", systemImage: "arrow.clockwise")
                    }
                }
                .font(.system(size: 15, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 34)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .tint(accent)
            .keyboardShortcut("r", modifiers: .command)
            .help("DNS-Cache leeren (⌘R)")
            .disabled(model.isRunning)
            .padding(.top, 24)

            status
                .font(.system(size: 12, weight: .medium))
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
                .frame(minHeight: 36)
                .padding(.top, 4)
            Divider().padding(.vertical, 12)
            if let date = model.lastCleared {
                HStack {
                    Label("Zuletzt geleert", systemImage: "clock")
                    Spacer()
                    Text(date, format: .dateTime.day().month().year().hour().minute().second())
                        .monospacedDigit()
                }
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .padding(.bottom, 14)
            }
            Button {
                openWindow(id: "lookup")
            } label: {
                Label("DNS-Check öffnen", systemImage: "magnifyingglass")
                    .frame(maxWidth: .infinity, minHeight: 24)
            }
            .controlSize(.large)
            .keyboardShortcut("d", modifiers: .command)
            .help("DNS-Check öffnen (⌘D)")
        }
        .padding(.horizontal, 34)
        .padding(.top, 16)
        .padding(.bottom, 24)
        .frame(width: 380)
        .background {
            ZStack {
                Color(nsColor: .windowBackgroundColor)
                RadialGradient(colors: [accent.opacity(0.16), .clear],
                               center: UnitPoint(x: 0.5, y: 0.21), startRadius: 0, endRadius: 185)
                Canvas { context, size in
                    for y in stride(from: 0.0, to: size.height, by: 13) {
                        for x in stride(from: 0.0, to: size.width, by: 13) {
                            let dot = CGRect(x: x, y: y, width: 1.6, height: 1.6)
                            context.fill(Path(ellipseIn: dot), with: .color(accent.opacity(0.34)))
                        }
                    }
                }
                .mask(LinearGradient(colors: [.white, .clear], startPoint: .top, endPoint: .init(x: 0.5, y: 0.5)))
            }
            .ignoresSafeArea()
        }
    }

    @ViewBuilder private var status: some View {
        if model.isRunning {
            Text("Bestätige die Freigabe in macOS.")
        } else {
            switch model.result {
            case .none:
                Label("Adminrechte erforderlich", systemImage: "lock")
            case .cleared:
                Label("DNS-Cache geleert", systemImage: "checkmark.circle.fill")
                    .foregroundStyle(scheme == .dark ? .mint : Color(red: 0, green: 0.42, blue: 0.29))
            case .cancelled:
                Label("Abgebrochen. Der Cache blieb unverändert.", systemImage: "xmark.circle")
            case .failed:
                Label("Leeren fehlgeschlagen. Prüfe die Adminrechte und versuche es erneut.", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
