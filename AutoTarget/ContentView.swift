import SwiftUI

struct ContentView: View {
    @State private var viewModel = AutoTargetViewModel()

    var body: some View {
        ZStack {
            AppGradientBackground()
            ContentForm(viewModel: viewModel)
        }
        .frame(minWidth: 460, idealWidth: 500, minHeight: 520)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Toggle(isOn: clickerBinding) {
                    Label(
                        viewModel.clicker.isRunning ? "On" : "Off",
                        systemImage: viewModel.clicker.isRunning ? "power.circle.fill" : "power.circle"
                    )
                }
                .toggleStyle(.button)
                .tint(viewModel.clicker.isRunning ? .green : nil)
                .disabled(!viewModel.canArm)
                .help(viewModel.toolbarHelp)
            }

            if viewModel.clicker.isRunning, viewModel.options.isClickLimitEnabled {
                ToolbarItem(placement: .status) {
                    Label(
                        "\(viewModel.clicker.clicksPerformed)/\(viewModel.options.maxClicks)",
                        systemImage: "number.circle"
                    )
                    .foregroundStyle(.secondary)
                }
            }
        }
        .onAppear { viewModel.onAppear() }
        .onDisappear { viewModel.onDisappear() }
        .onChange(of: viewModel.targetMode) { _, newMode in
            if newMode == .desktop {
                viewModel.options.requireTargetFocused = false
            }
            viewModel.targetSelectionChanged()
        }
        .onChange(of: viewModel.selectedApplication?.id) { _, _ in
            viewModel.targetSelectionChanged()
        }
        .onChange(of: viewModel.selectedWindow?.id) { _, _ in
            viewModel.targetSelectionChanged()
        }
        .onChange(of: viewModel.permissions.isAccessibilityTrusted) { _, _ in
            viewModel.restartHotkeyMonitoring()
        }
    }

    private var clickerBinding: Binding<Bool> {
        Binding(
            get: { viewModel.clicker.isRunning },
            set: { viewModel.setClickerRunning($0) }
        )
    }
}

private struct ContentForm: View {
    @Bindable var viewModel: AutoTargetViewModel

    var body: some View {
        Form {
            if !viewModel.permissions.isAccessibilityTrusted {
                Section {
                    LabeledContent {
                        HStack(spacing: 8) {
                            Button("Grant") { viewModel.requestAccessibility() }
                            Button("Settings") { viewModel.openAccessibilitySettings() }
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    } label: {
                        Label("Access", systemImage: "hand.raised.fill")
                    }
                } footer: {
                    Text("Needed to listen for your toggle and send clicks.")
                }
            }

            Section {
                LabeledContent {
                    Picker("", selection: $viewModel.targetMode) {
                        ForEach(TargetMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                } label: {
                    Label("Scope", systemImage: "scope")
                }

                switch viewModel.targetMode {
                case .application:
                    Picker(selection: $viewModel.selectedApplication) {
                        Text("Choose app…").tag(Optional<ApplicationTarget>.none)
                        ForEach(viewModel.windows.applications) { app in
                            Text(app.name).tag(Optional(app))
                        }
                    } label: {
                        Label("App", systemImage: "app.fill")
                    }
                case .window:
                    Picker(selection: $viewModel.selectedWindow) {
                        Text("Choose window…").tag(Optional<WindowTarget>.none)
                        ForEach(viewModel.windows.windows) { window in
                            Text(window.displayName).tag(Optional(window))
                        }
                    } label: {
                        Label("Window", systemImage: "macwindow")
                    }
                case .desktop:
                    Label("Entire desktop", systemImage: "desktopcomputer")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Label("Target", systemImage: "target")
            }

            Section {
                LabeledContent {
                    HStack(spacing: 8) {
                        ToggleBindingBadge(
                            binding: viewModel.toggleHotkey,
                            isRecording: viewModel.hotkeys.isRecording
                        )

                        Button {
                            if viewModel.hotkeys.isRecording {
                                viewModel.hotkeys.stopRecording()
                            } else {
                                viewModel.startRecordingHotkey()
                            }
                        } label: {
                            Label(
                                viewModel.hotkeys.isRecording ? "Cancel" : "Record",
                                systemImage: viewModel.hotkeys.isRecording ? "xmark.circle" : "record.circle"
                            )
                        }

                        Button {
                            viewModel.clearHotkey()
                        } label: {
                            Label("Clear", systemImage: "trash")
                        }
                        .disabled(viewModel.toggleHotkey == nil || viewModel.hotkeys.isRecording)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                } label: {
                    Label("Binding", systemImage: "keyboard")
                }

                if viewModel.hotkeys.isRecording {
                    Label("Press a key, middle click, or side button", systemImage: "ellipsis.circle")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                if let notice = viewModel.hotkeys.recordingNotice {
                    Label(notice, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(.orange)
                }
            } header: {
                Label("Toggle", systemImage: "bolt.circle")
            }

            Section {
                LabeledContent {
                    HStack(spacing: 4) {
                        CommittingDoubleField(
                            value: $viewModel.options.intervalSeconds,
                            format: .number.precision(.fractionLength(2)),
                            onCommit: { viewModel.applyOptions() }
                        )
                        Text("sec")
                            .foregroundStyle(.secondary)
                    }
                    .fixedSize(horizontal: true, vertical: false)
                } label: {
                    Label("Interval", systemImage: "timer")
                }

                LabeledContent {
                    HStack(spacing: 8) {
                        BindingBadge(
                            text: viewModel.options.clickActionDisplayName,
                            isRecording: viewModel.clickButtonRecorder.isRecording
                        )

                        Button {
                            if viewModel.clickButtonRecorder.isRecording {
                                viewModel.clickButtonRecorder.stopRecording()
                            } else {
                                viewModel.startRecordingClickAction()
                            }
                        } label: {
                            Label(
                                viewModel.clickButtonRecorder.isRecording ? "Cancel" : "Record",
                                systemImage: viewModel.clickButtonRecorder.isRecording ? "xmark.circle" : "record.circle"
                            )
                        }

                        Button {
                            viewModel.resetClickAction()
                        } label: {
                            Label("Reset", systemImage: "arrow.counterclockwise")
                        }
                    }
                    .fixedSize(horizontal: true, vertical: false)
                } label: {
                    Label("Action", systemImage: "hand.tap")
                }

                if viewModel.clickButtonRecorder.isRecording {
                    Label("Press a key or mouse button to repeat", systemImage: "ellipsis.circle")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }

                Toggle(isOn: $viewModel.options.isClickLimitEnabled) {
                    Label("Click limit", systemImage: "number")
                }
                .onChange(of: viewModel.options.isClickLimitEnabled) { _, _ in
                    viewModel.applyOptions()
                }

                if viewModel.options.isClickLimitEnabled {
                    LabeledContent {
                        HStack(spacing: 4) {
                            CommittingIntField(
                                value: $viewModel.options.maxClicks,
                                onCommit: { viewModel.applyOptions() }
                            )
                            Text("clicks")
                                .foregroundStyle(.secondary)
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    } label: {
                        Label("Max", systemImage: "stop.circle")
                    }
                }

                if viewModel.options.clickActionUsesMouse {
                    Toggle(isOn: $viewModel.options.clickAtCurrentPosition) {
                        Label("Follow cursor", systemImage: "cursorarrow")
                    }
                    .onChange(of: viewModel.options.clickAtCurrentPosition) { _, _ in
                        viewModel.applyOptions()
                    }
                }

                if viewModel.options.clickActionUsesMouse && !viewModel.options.clickAtCurrentPosition {
                    LabeledContent {
                        HStack(spacing: 8) {
                            Text(viewModel.fixedPointDisplay)
                                .monospacedDigit()
                                .foregroundStyle(viewModel.options.hasFixedClickPoint ? .primary : .secondary)

                            if viewModel.pointPicker.isPicking {
                                Button("Cancel") { viewModel.cancelPickingClickPoint() }
                            } else {
                                Button("Pick") { viewModel.beginPickingClickPoint() }
                            }

                            if viewModel.options.hasFixedClickPoint {
                                Button {
                                    viewModel.clearFixedClickPoint()
                                } label: {
                                    Image(systemName: "xmark.circle")
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                        .fixedSize(horizontal: true, vertical: false)
                    } label: {
                        Label("Location", systemImage: "mappin.and.ellipse")
                    }

                    if viewModel.pointPicker.isPicking {
                        Label("Click anywhere on screen to set the location", systemImage: "hand.point.up.left.fill")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }
                }

                if viewModel.targetMode != .desktop {
                    Toggle(isOn: $viewModel.options.requireTargetFocused) {
                        Label("Pause when unfocused", systemImage: "eye.slash")
                    }
                    .onChange(of: viewModel.options.requireTargetFocused) { _, _ in
                        viewModel.applyOptions()
                    }
                }
            } header: {
                Label("Clicker", systemImage: "hand.tap")
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .simultaneousGesture(TapGesture().onEnded {
            FocusHelper.resignFocus()
        })
    }
}

#Preview {
    ContentView()
}
