import SwiftUI

/// Main window for an opened project: destinations sidebar, console, and a toolbar with
/// Play/Stop plus scheme and configuration pickers.
struct RunView: View {
    @State private var session: RunSession

    init(project: LocatedProject) {
        _session = State(initialValue: RunSession(project: project))
    }

    var body: some View {
        NavigationSplitView {
            DestinationSidebar(session: session)
                .navigationSplitViewColumnWidth(min: 220, ideal: 260, max: 360)
        } detail: {
            ConsoleView(session: session)
        }
        .navigationTitle(session.project.displayName)
        .navigationSubtitle(session.status)
        .toolbar { toolbar }
        .task { await session.load() }
        .task {
            // Wi-Fi devices come and go; keep the list fresh while the window is open.
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                if !session.isBusy {
                    await session.refreshDestinations()
                }
            }
        }
        .onDisappear { session.tearDown() }
        .safeAreaInset(edge: .bottom) {
            if session.signingProblem, !session.isBusy {
                SigningRetryBar(session: session)
            }
        }
        .overlay(alignment: .top) {
            if let error = session.loadError {
                Label(error, systemImage: "exclamationmark.triangle")
                    .padding(10)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 8))
                    .padding()
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItemGroup(placement: .navigation) {
            if session.isBusy {
                Button("Stop", systemImage: "stop.fill") { session.stop() }
                    .keyboardShortcut(".")
                    .disabled(session.phase == .stopping)
                    .help("Stop (⌘.)")
            } else {
                Button("Run", systemImage: "play.fill") { session.run() }
                    .keyboardShortcut("r")
                    .disabled(!session.canRun)
                    .help(session.runBlocker ?? "Build and run (⌘R)")
            }
        }

        ToolbarItemGroup(placement: .principal) {
            Picker("Scheme", selection: $session.scheme) {
                ForEach(session.schemes, id: \.self) { Text($0).tag(Optional($0)) }
            }
            .help("Scheme")
            .disabled(session.isBusy || session.schemes.isEmpty)

            Picker("Destination", selection: $session.destinationID) {
                ForEach(DestinationGroup.groups(for: session.destinations)) { group in
                    Section(group.title) {
                        ForEach(group.destinations) { destination in
                            Label(group.itemTitle(destination), systemImage: destination.symbolName)
                                .tag(Optional(destination.id))
                        }
                    }
                }
            }
            .help("Run destination")
            .disabled(session.isBusy)

            Picker("Configuration", selection: $session.configuration) {
                ForEach(session.configurations, id: \.self) { Text($0).tag($0) }
            }
            .help("Build configuration")
            .disabled(session.isBusy)

            Picker(selection: $session.signing) {
                Text(SigningOverride.project.title).tag(SigningOverride.project)
                Text(SigningOverride.local.title).tag(SigningOverride.local)
                if !session.teams.isEmpty {
                    Divider()
                    ForEach(session.teams) { team in
                        Text(SigningOverride.team(team).title).tag(SigningOverride.team(team))
                    }
                }
            } label: {
                Label("Signing", systemImage: session.signing == .project ? "signature" : "checkmark.seal")
            }
            .help("Code signing for this run: \(session.signing.title)")
            .disabled(session.isBusy)
        }

        ToolbarItemGroup(placement: .primaryAction) {
            if session.phase == .building {
                ProgressView().controlSize(.small)
            }
            Button("Clean", systemImage: "paintbrush") { session.clean() }
                .keyboardShortcut("k", modifiers: [.command, .shift])
                .disabled(session.isBusy || session.scheme == nil)
                .help("Clean build folder (⇧⌘K)")
            Button("Open in Xcode", systemImage: "hammer") {
                NSWorkspace.shared.open(session.project.url)
            }
            .help("Open in Xcode")
        }
    }
}

/// Shown after a build fails on code signing: retry with an override, without editing the project.
private struct SigningRetryBar: View {
    let session: RunSession

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "signature")
                .foregroundStyle(.orange)
            Text("Signing failed with \(session.signing.title). Retry with:")
            if SigningOverride.local.isUsable(on: session.destination), session.signing != .local {
                Button(SigningOverride.local.title) { session.retry(with: .local) }
                    .buttonStyle(.borderedProminent)
            }
            if !session.teams.isEmpty {
                Menu("Team") {
                    ForEach(session.teams) { team in
                        Button(SigningOverride.team(team).title) { session.retry(with: .team(team)) }
                    }
                }
                .fixedSize()
            }
            Spacer()
        }
        .padding(10)
        .background(.bar)
    }
}
