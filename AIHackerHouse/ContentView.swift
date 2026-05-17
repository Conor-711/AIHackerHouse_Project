//
//  ContentView.swift
//  AIHackerHouse
//
//  Created by wind on 2026/5/17.
//

import AppKit
import SwiftUI

struct ContentView: View {
    private enum AppTab: String, CaseIterable, Identifiable {
        case home = "HOME"
        case agent = "AGENT"
        case profile = "PROFILE"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .home:
                return "viewfinder"
            case .agent:
                return "bubble.left.and.bubble.right"
            case .profile:
                return "person.crop.square"
            }
        }
    }

    @EnvironmentObject private var appState: AppState
    @State private var remark = ""
    @State private var selectedHistoryItemID: CaptureHistoryItem.ID?
    @State private var selectedTab: AppTab = .home
    @State private var agentPrompt = ""

    private let historyColumns = Array(repeating: GridItem(.flexible(), spacing: 18), count: 3)
    private let boardInk = Color(red: 0.08, green: 0.08, blue: 0.08)
    private let boardPaper = Color(red: 0.97, green: 0.95, blue: 0.90)
    private let boardAccent = Color(red: 0.91, green: 1.0, blue: 0.24)

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
                .frame(width: 3)
                .background(boardInk)
            mainPanel
        }
        .background(boardPaper)
        .foregroundStyle(boardInk)
        .font(.system(.body, design: .monospaced))
        .frame(minWidth: 1080, minHeight: 720)
    }

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack(spacing: 12) {
                Text("S")
                    .font(.title2.bold())
                    .foregroundStyle(boardAccent)
                    .frame(width: 42, height: 42)
                    .background(boardInk)
                VStack(alignment: .leading, spacing: 2) {
                    Text("SNAP LAB")
                        .font(.headline.bold())
                    Text("LOCAL AI CAPTURE")
                        .font(.caption2.weight(.bold))
                }
            }

            VStack(spacing: 14) {
                ForEach(AppTab.allCases) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        sidebarTab(tab)
                    }
                    .buttonStyle(.plain)
                }
            }

            rawCard(spacing: 10) {
                Text("STATUS")
                    .font(.caption.weight(.black))
                Text(appState.pipeline.status.displayText)
                    .font(.caption.weight(.bold))
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
            }

            rawCard(spacing: 10) {
                Text("TRIGGERS")
                    .font(.caption.weight(.black))
                Label("三指双击触控板", systemImage: "hand.tap")
                    .font(.caption)
                Label("双击 Option", systemImage: "option")
                    .font(.caption)
                if appState.pipeline.status == .waitingForRemark {
                    Button("CANCEL CAPTURE") {
                        appState.pipeline.cancelPendingRemark()
                        remark = ""
                    }
                    .buttonStyle(RawButtonStyle())
                }
            }

            rawCard(spacing: 10) {
                Text("CONFIG")
                    .font(.caption.weight(.black))
                Text(appState.configStatusText)
                    .font(.caption)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
                Button("RECHECK CONFIG") {
                    appState.refreshConfigStatus()
                }
                .buttonStyle(RawButtonStyle())
            }

            Spacer()
        }
        .padding(26)
        .frame(width: 280)
        .background(boardAccent)
    }

    private func sidebarTab(_ tab: AppTab) -> some View {
        let isSelected = selectedTab == tab
        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(boardInk)
                .frame(height: 44)
                .offset(x: 4, y: 4)
            HStack {
                Image(systemName: tab.icon)
                    .frame(width: 18)
                Text(tab.rawValue)
                Spacer()
            }
            .font(.headline.weight(.black))
            .foregroundStyle(isSelected ? boardAccent : boardInk)
            .padding(.horizontal, 14)
            .frame(height: 44)
            .background(isSelected ? boardInk : boardAccent)
            .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
        }
        .frame(height: 48)
    }

    @ViewBuilder
    private var mainPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                header
                switch selectedTab {
                case .home:
                    homePage
                case .agent:
                    agentPage
                case .profile:
                    profilePage
                }
            }
            .padding(30)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 8) {
                Text(selectedTab.rawValue)
                    .font(.system(size: 52, weight: .black, design: .monospaced))
                    .tracking(-4)
                Text(headerSubtitle)
                    .font(.headline)
                    .foregroundStyle(boardInk.opacity(0.65))
            }
            Spacer()
            Text("LOCAL ONLY")
                .font(.caption.weight(.black))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .foregroundStyle(boardAccent)
                .background(boardInk)
        }
    }

    private var headerSubtitle: String {
        switch selectedTab {
        case .home:
            return "三指双击或双击 Option，把屏幕证据变成结构化笔记。"
        case .agent:
            return "和 Agent 聊天、发布任务，后续会连接截图上下文与执行器。"
        case .profile:
            return "本地数据、偏好和捕捉习惯的个人控制面板。"
        }
    }

    private var homePage: some View {
        VStack(alignment: .leading, spacing: 8) {
            if appState.pipeline.pendingScreenshot != nil {
                pendingCapturePreview
            }
            if appState.pipeline.status == .waitingForRemark {
                remarkCard
            }
            historyGrid
        }
    }

    private var agentPage: some View {
        HStack(alignment: .top, spacing: 22) {
            rawCard(spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("AGENT DISPATCH")
                            .font(.title3.weight(.black))
                        Text("\(appState.agent.backend.rawValue) · \(appState.agent.statusText)")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(boardInk.opacity(0.6))
                    }
                    Spacer()
                    if appState.agent.isSending {
                        ProgressView()
                            .scaleEffect(0.8)
                    }
                    Button("CLEAR") {
                        appState.agent.clear()
                    }
                    .buttonStyle(RawButtonStyle())
                }

                VStack(alignment: .leading, spacing: 12) {
                    ForEach(appState.agent.messages) { message in
                        agentBubble(message.content, isUser: message.role == .user)
                    }
                }

                Spacer(minLength: 20)

                HStack {
                    TextField("TYPE TASK FOR AGENT", text: $agentPrompt)
                        .textFieldStyle(.plain)
                        .disabled(appState.agent.isSending)
                        .onSubmit {
                            sendAgentPrompt()
                        }
                    Button(appState.agent.isSending ? "RUNNING" : "RUN") {
                        sendAgentPrompt()
                    }
                    .buttonStyle(RawButtonStyle(isPrimary: true))
                    .disabled(appState.agent.isSending || agentPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(14)
                .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            }
            .frame(maxWidth: .infinity, minHeight: 420, alignment: .topLeading)

            rawCard(spacing: 12) {
                Text("PRESET PROMPTS")
                    .font(.title3.weight(.black))
                ForEach(["总结最近截图", "生成任务清单", "解释当前错误", "提炼产品需求", "输出开发计划"], id: \.self) { prompt in
                    Button(prompt) {
                        agentPrompt = prompt
                        sendAgentPrompt()
                    }
                    .buttonStyle(RawButtonStyle())
                    .disabled(appState.agent.isSending)
                }
            }
            .frame(width: 270)
        }
    }

    private func sendAgentPrompt() {
        let prompt = agentPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        agentPrompt = ""
        Task {
            await appState.agent.send(prompt)
            appState.pipeline.reloadHistory()
        }
    }

    private var profilePage: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 20) {
                rawCard(spacing: 10) {
                    Text("USER")
                        .font(.caption.weight(.black))
                    Text("LOCAL BUILDER")
                        .font(.system(size: 34, weight: .black, design: .monospaced))
                    Text("所有配置和截图历史都保存在本机。")
                        .foregroundStyle(boardInk.opacity(0.65))
                }
                rawCard(spacing: 10) {
                    Text("CONFIG STATUS")
                        .font(.caption.weight(.black))
                    Text(appState.configStatusText)
                        .font(.headline.weight(.bold))
                    Button("RECHECK") {
                        appState.refreshConfigStatus()
                    }
                    .buttonStyle(RawButtonStyle())
                }
                .frame(width: 310)
            }

            HStack(spacing: 14) {
                profileStat(title: "CAPTURES", value: "\(appState.pipeline.historyItems.count)")
                profileStat(title: "MODEL", value: "QWEN")
                profileStat(title: "MODE", value: "LOCAL")
            }
        }
    }

    private var pendingCapturePreview: some View {
        HStack(spacing: 12) {
            if let screenshot = appState.pipeline.pendingScreenshot {
                Image(nsImage: screenshot)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 120, height: 70)
                    .clipped()
                    .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            }
            VStack(alignment: .leading, spacing: 4) {
                Text("CAPTURE CARD")
                    .font(.headline.weight(.black))
                Text("完成备注后会保存到本地历史。")
                    .font(.caption)
                    .foregroundStyle(boardInk.opacity(0.62))
            }
            Spacer()
        }
        .padding(12)
        .background(Color.white)
        .overlay(Rectangle().stroke(boardInk, lineWidth: 3))
        .background(alignment: .bottomTrailing) {
            Rectangle()
                .fill(boardInk)
                .offset(x: 6, y: 6)
        }
    }

    private var remarkCard: some View {
        rawCard(spacing: 12) {
            Text("NOTE INPUT")
                .font(.title3.weight(.black))
            TextField("例如：帮我总结这个页面的重点", text: $remark, axis: .vertical)
                .textFieldStyle(.plain)
                .lineLimit(2...5)
                .padding(12)
                .background(Color.white)
                .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            HStack {
                Button("SKIP + ANALYZE") {
                    Task {
                        await appState.pipeline.submitRemark("")
                        remark = ""
                    }
                }
                .buttonStyle(RawButtonStyle())
                Button("SUBMIT") {
                    Task {
                        await appState.pipeline.submitRemark(remark)
                        remark = ""
                    }
                }
                .buttonStyle(RawButtonStyle(isPrimary: true))
            }
        }
    }

    private var historyGrid: some View {
        VStack(alignment: .leading, spacing: 16) {
            if appState.pipeline.historyItems.isEmpty {
                rawCard(spacing: 10) {
                    Text("NO CAPTURES")
                        .font(.title3.weight(.black))
                    Text("三指双击触控板或双击 Option 后，截图会以独立卡片出现在这里。")
                        .foregroundStyle(boardInk.opacity(0.64))
                }
            } else {
                LazyVGrid(columns: historyColumns, alignment: .leading, spacing: 18) {
                    ForEach(appState.pipeline.historyItems) { item in
                        screenshotCard(item)
                    }
                }
            }
        }
    }

    private func screenshotCard(_ item: CaptureHistoryItem) -> some View {
        rawCard(spacing: 10) {
            if let image = historyImage(for: item) {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 132)
                    .frame(maxWidth: .infinity)
                    .clipped()
                    .overlay(alignment: .bottomLeading) {
                        Text(item.analysis.title)
                            .font(.caption2.weight(.semibold))
                            .lineLimit(1)
                            .padding(5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(.black.opacity(0.45))
                            .foregroundStyle(.white)
                    }
                    .overlay {
                        Rectangle()
                            .stroke(selectedHistoryItemID == item.id ? boardAccent : boardInk, lineWidth: selectedHistoryItemID == item.id ? 4 : 2)
                    }
            } else {
                Rectangle()
                    .fill(Color.white)
                    .frame(height: 132)
                    .overlay {
                        Image(systemName: "photo")
                            .foregroundStyle(boardInk.opacity(0.5))
                    }
                    .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            }

            Text(item.analysis.title)
                .font(.headline.weight(.black))
                .lineLimit(2)
            Text(item.createdAt.formatted(date: .abbreviated, time: .shortened))
                .font(.caption2.weight(.bold))
                .foregroundStyle(boardInk.opacity(0.55))

            if selectedHistoryItemID == item.id {
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.analysis.summary)
                        .font(.caption)
                        .foregroundStyle(boardInk.opacity(0.72))
                        .lineLimit(6)
                    if !item.analysis.tags.isEmpty {
                        Text(item.analysis.tags.map { "#\($0)" }.joined(separator: " "))
                            .font(.caption2)
                            .foregroundStyle(boardInk)
                            .lineLimit(2)
                    }
                    if !item.analysis.actions.isEmpty {
                        Rectangle()
                            .frame(height: 2)
                        ForEach(item.analysis.actions, id: \.self) { action in
                            Text("• \(action)")
                                .font(.caption2)
                                .foregroundStyle(boardInk.opacity(0.72))
                                .lineLimit(3)
                        }
                    }
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white)
                .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.18)) {
                selectedHistoryItemID = selectedHistoryItemID == item.id ? nil : item.id
            }
        }
    }

    private func agentBubble(_ text: String, isUser: Bool) -> some View {
        Text(text)
            .font(.callout)
            .padding(12)
            .frame(maxWidth: 420, alignment: .leading)
            .background(isUser ? boardAccent : Color.white)
            .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            .frame(maxWidth: .infinity, alignment: isUser ? .trailing : .leading)
    }

    private func profileStat(title: String, value: String) -> some View {
        rawCard(spacing: 8) {
            Text(title)
                .font(.caption.weight(.black))
            Text(value)
                .font(.system(size: 36, weight: .black, design: .monospaced))
        }
    }

    private func rawCard<Content: View>(spacing: CGFloat = 12, @ViewBuilder content: () -> Content) -> some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(boardInk)
                .offset(x: 7, y: 7)
            VStack(alignment: .leading, spacing: spacing) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .background(Color.white)
            .overlay(Rectangle().stroke(boardInk, lineWidth: 3))
        }
    }

    private func historyImage(for item: CaptureHistoryItem) -> NSImage? {
        guard let url = try? CaptureHistoryService.shared.screenshotURL(for: item) else { return nil }
        return NSImage(contentsOf: url)
    }
}

private struct RawButtonStyle: ButtonStyle {
    var isPrimary = false

    func makeBody(configuration: Configuration) -> some View {
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(Color(red: 0.08, green: 0.08, blue: 0.08))
                .offset(x: configuration.isPressed ? 1 : 3, y: configuration.isPressed ? 1 : 3)
            configuration.label
                .font(.caption.weight(.black))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .foregroundStyle(isPrimary ? Color(red: 0.91, green: 1.0, blue: 0.24) : Color(red: 0.08, green: 0.08, blue: 0.08))
                .background(isPrimary ? Color(red: 0.08, green: 0.08, blue: 0.08) : Color.white)
                .overlay(Rectangle().stroke(Color(red: 0.08, green: 0.08, blue: 0.08), lineWidth: 2))
        }
        .offset(x: configuration.isPressed ? 2 : 0, y: configuration.isPressed ? 2 : 0)
    }
}

#Preview {
    ContentView()
        .environmentObject(AppState())
}
