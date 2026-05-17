//
//  ContentView.swift
//  AIHackerHouse
//
//  Created by wind on 2026/5/17.
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var appState: AppState
    @State private var remark = ""

    var body: some View {
        NavigationSplitView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("AIHackerHouse")
                        .font(.largeTitle.bold())
                    Text("三指双击或双击 Option 触发视觉捕捉")
                        .foregroundStyle(.secondary)
                }

                statusCard
                captureControls
                configCard

                Spacer()
            }
            .padding(24)
            .navigationSplitViewColumnWidth(min: 320, ideal: 360)
        } detail: {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    if let screenshot = appState.pipeline.pendingScreenshot {
                        Image(nsImage: screenshot)
                            .resizable()
                            .scaledToFit()
                            .clipShape(RoundedRectangle(cornerRadius: 18))
                            .shadow(color: .black.opacity(0.12), radius: 18, y: 8)
                    }

                    if appState.pipeline.status == .waitingForRemark {
                        remarkCard
                    }

                    if let analysis = appState.pipeline.latestAnalysis {
                        CaptureResultView(analysis: analysis)
                            .padding()
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
                    }

                    historyList
                }
                .padding(28)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(minWidth: 980, minHeight: 680)
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("状态")
                .font(.headline)
            Text(appState.pipeline.status.displayText)
                .font(.title3.weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private var captureControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                appState.triggerCapture()
            } label: {
                Label("手动截图测试", systemImage: "camera.viewfinder")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)

            Button {
                appState.enableThreeFingerCapture()
            } label: {
                Label("启用三指触控板捕捉", systemImage: "hand.tap")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Button {
                appState.pipeline.cancelPendingRemark()
                remark = ""
            } label: {
                Label("取消当前捕捉", systemImage: "xmark.circle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
        }
    }

    private var configCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("本地配置")
                .font(.headline)
            Text("复制 `.aihackerhouse.example.json` 为 `.aihackerhouse.local.json`，填入 DashScope API Key。该文件已被 Git 忽略。")
                .font(.callout)
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Text(appState.configStatusText)
                .font(.caption)
                .foregroundStyle(appState.configStatusText.hasPrefix("Ready") ? .green : .orange)
                .textSelection(.enabled)
            Button("重新检查配置") {
                appState.refreshConfigStatus()
            }
            .buttonStyle(.bordered)
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private var remarkCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("补一句备注")
                .font(.title3.bold())
            TextField("例如：帮我总结这个页面的重点", text: $remark, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(2...5)
            HStack {
                Button("跳过并分析") {
                    Task {
                        await appState.pipeline.submitRemark("")
                        remark = ""
                    }
                }
                Button("提交分析") {
                    Task {
                        await appState.pipeline.submitRemark(remark)
                        remark = ""
                    }
                }
                .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private var historyList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("本地历史")
                .font(.title3.bold())
            if appState.pipeline.historyItems.isEmpty {
                Text("暂无历史记录")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(appState.pipeline.historyItems) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(item.analysis.title)
                            .font(.headline)
                        Text(item.analysis.summary)
                            .lineLimit(2)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AppState())
}
