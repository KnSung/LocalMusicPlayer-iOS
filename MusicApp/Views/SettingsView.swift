import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var audioManager: AudioManager
    @State private var showSleep = false
    @State private var showImportHelp = false

    var body: some View {
        NavigationView {
            List {
                Section("播放引擎") {
                    Picker("当前引擎", selection: Binding(
                        get: { audioManager.engineKind },
                        set: { audioManager.switchEngine(to: $0) }
                    )) {
                        ForEach(EngineKind.allCases) { kind in
                            Text(kind.title).tag(kind)
                        }
                    }
                    .pickerStyle(.segmented)

                    Picker("播放速度", selection: Binding(
                        get: { audioManager.rate },
                        set: { audioManager.setRate($0) }
                    )) {
                        ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { value in
                            Text("\(String(format: "%.2g", value))x").tag(Float(value))
                        }
                    }

                    Button { showSleep = true } label: {
                        HStack {
                            Text("睡眠定时")
                            Spacer()
                            if let remaining = audioManager.sleepRemaining, remaining > 0 {
                                Text(formatTime(remaining)).foregroundStyle(.secondary)
                            } else {
                                Text("未开启").foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("文件与扫描") {
                    Button { Task { await audioManager.refreshAudioFiles() } } label: {
                        Label("立即重新扫描", systemImage: "arrow.clockwise")
                    }
                    Button { showImportHelp = true } label: {
                        Label("文件 App 导入说明", systemImage: "folder.badge.plus")
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Music 目录")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                        Text(audioManager.musicPath)
                            .font(.caption2)
                            .textSelection(.enabled)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Documents 根目录")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                        Text(audioManager.documentsPath)
                            .font(.caption2)
                            .textSelection(.enabled)
                    }
                    Button(role: .destructive) {
                        audioManager.clearPlaybackMemory()
                    } label: {
                        Label("清除播放位置记忆", systemImage: "trash")
                    }
                }

                Section("格式与隐私") {
                    Label("MP3 / M4A / AAC / WAV / FLAC / AIFF", systemImage: "music.note")
                    Label("不支持 APE / DSD / Opus；跳过并汇总提示", systemImage: "exclamationmark.triangle")
                    Label("纯本地文件扫描；无账号、无下载、无版权绕过", systemImage: "lock.shield")
                    Label("Audius 仅用于官方 API 搜索与在线流式试听，不提供下载", systemImage: "waveform")
                }
            }
            .navigationTitle("设置")
            .sheet(isPresented: $showSleep) { SleepTimerSheet() }
            .sheet(isPresented: $showImportHelp) { ImportHelpSheet() }
        }
    }
}
