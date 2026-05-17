//
//  ContentView.swift
//  AIHackerHouse
//
//  Created by wind on 2026/5/17.
//

import AppKit
import SwiftUI
import WebKit

struct ContentView: View {
    private enum AppTab: String, CaseIterable, Identifiable {
        case home = "HOME"
        case agent = "AGENT"
        case pet = "PET"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .home:
                return "viewfinder"
            case .agent:
                return "bubble.left.and.bubble.right"
            case .pet:
                return "pawprint.fill"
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
                case .pet:
                    petPage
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
            return "和 Agent 聊天、发布任务，并让 OpenClaw 操作截图上下文。"
        case .pet:
            return "查看桌宠形象、成长等级和好友宠物排行榜。"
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
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center) {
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
                .padding(.bottom, 6)

                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        ForEach(appState.agent.messages) { message in
                            agentBubble(message.content, isUser: message.role == .user)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(14)
                }
                .frame(minHeight: 320, maxHeight: 420)
                .background(Color.white)
                .overlay(Rectangle().stroke(boardInk, lineWidth: 2))

                HStack(spacing: 10) {
                    TextField("TYPE TASK FOR AGENT", text: $agentPrompt)
                        .textFieldStyle(.plain)
                        .disabled(appState.agent.isSending)
                        .onSubmit {
                            sendAgentPrompt()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 11)
                        .background(Color.white)
                        .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
                    Button(appState.agent.isSending ? "RUNNING" : "RUN") {
                        sendAgentPrompt()
                    }
                    .buttonStyle(RawButtonStyle(isPrimary: true))
                    .disabled(appState.agent.isSending || agentPrompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(Color.white)
            .overlay(Rectangle().stroke(boardInk, lineWidth: 3))

            VStack(alignment: .leading, spacing: 14) {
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
                Spacer(minLength: 0)
            }
            .padding(18)
            .frame(width: 270, alignment: .topLeading)
            .background(Color.white)
            .overlay(Rectangle().stroke(boardInk, lineWidth: 3))
        }
    }

    private func sendAgentPrompt() {
        let prompt = agentPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !prompt.isEmpty else { return }
        agentPrompt = ""
        Task {
            await appState.agent.send(prompt)
            if let response = appState.agent.messages.last(where: { $0.role == .assistant })?.content {
                PetWindowController.shared.dragTextWindowFromEdge(text: response)
            }
            appState.pipeline.reloadHistory()
        }
    }

    private var petPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 20) {
                rawCard(spacing: 14) {
                    Text("PET AVATAR")
                        .font(.caption.weight(.black))
                    PetSpritePreview(spriteName: PetSpriteMapping.svgName(for: .active, mood: .idle))
                        .frame(width: 220, height: 220)
                    Text("活跃状态形象")
                        .foregroundStyle(boardInk.opacity(0.65))
                }
                rawCard(spacing: 16) {
                    Text("PET LEVEL")
                        .font(.caption.weight(.black))
                    Text("LV \(appState.petState.level)")
                        .font(.system(size: 54, weight: .black, design: .monospaced))
                    petExperienceBar
                    Text("\(appState.petState.experience) / \(appState.petState.experienceToNextLevel) EXP")
                        .font(.headline.weight(.black))
                    Text("每完成一次截屏分析，宠物获得 25 EXP；经验条拉满后自动升级。")
                        .font(.caption)
                        .foregroundStyle(boardInk.opacity(0.64))
                }
                .frame(maxWidth: .infinity)
            }

            rawCard(spacing: 14) {
                Text("FRIEND RANKING")
                    .font(.title3.weight(.black))
                ForEach(Array(appState.petState.friendRanks.enumerated()), id: \.element.id) { index, friend in
                    petRankRow(index: index, friend: friend)
                }
            }
        }
    }

    private var petExperienceBar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.white)
                Rectangle()
                    .fill(boardAccent)
                    .frame(width: proxy.size.width * appState.petState.experienceProgress)
                Rectangle()
                    .stroke(boardInk, lineWidth: 3)
            }
        }
        .frame(height: 26)
    }

    private func petRankRow(index: Int, friend: PetFriendRank) -> some View {
        HStack(spacing: 14) {
            Text("#\(index + 1)")
                .font(.title3.weight(.black))
                .frame(width: 52, alignment: .leading)
            PetSpritePreview(spriteName: friend.spriteName)
                .frame(width: 58, height: 58)
                .background(boardPaper)
                .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            VStack(alignment: .leading, spacing: 3) {
                Text(friend.name)
                    .font(.headline.weight(.black))
                Text(friend.id == "you" ? "YOUR PET" : "FRIEND PET")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(boardInk.opacity(0.55))
            }
            Spacer()
            Text("LV \(friend.level)")
                .font(.title2.weight(.black))
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(friend.id == "you" ? boardAccent : Color.white)
                .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
        }
        .padding(10)
        .background(Color.white)
        .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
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
            .frame(maxWidth: 520, alignment: .leading)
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

private struct PetSpritePreview: NSViewRepresentable {
    let spriteName: String

    func makeNSView(context: Context) -> WKWebView {
        let view = WKWebView(frame: .zero)
        view.setValue(false, forKey: "drawsBackground")
        view.wantsLayer = true
        view.layer?.backgroundColor = NSColor.clear.cgColor
        view.layer?.isOpaque = false
        return view
    }

    func updateNSView(_ nsView: WKWebView, context: Context) {
        guard let svg = PetSVGLoader.contents(for: spriteName) else {
            nsView.loadHTMLString("<html><body style=\"margin:0;background:transparent;\"></body></html>", baseURL: nil)
            return
        }
        nsView.loadHTMLString(html(svg: svg), baseURL: nil)
    }

    private func html(svg: String) -> String {
        """
        <!DOCTYPE html>
        <html>
        <head>
            <meta charset=\"UTF-8\">
            <style>
                * { margin: 0; padding: 0; box-sizing: border-box; -webkit-user-select: none; user-select: none; }
                html, body { width: 100%; height: 100%; overflow: hidden; background: transparent; }
                body { display: flex; align-items: center; justify-content: center; }
                svg { width: 100%; height: 100%; }
            </style>
        </head>
        <body>\(svg)</body>
        </html>
        """
    }
}

private struct RawButtonStyle: ButtonStyle {
    var isPrimary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.caption.weight(.black))
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .foregroundStyle(isPrimary ? Color(red: 0.91, green: 1.0, blue: 0.24) : Color(red: 0.08, green: 0.08, blue: 0.08))
            .background(isPrimary ? Color(red: 0.08, green: 0.08, blue: 0.08) : Color.white)
            .overlay(Rectangle().stroke(Color(red: 0.08, green: 0.08, blue: 0.08), lineWidth: 2))
            .background(alignment: .topLeading) {
                Rectangle()
                    .fill(Color(red: 0.08, green: 0.08, blue: 0.08))
                    .offset(x: configuration.isPressed ? 1 : 3, y: configuration.isPressed ? 1 : 3)
            }
            .fixedSize()
        .offset(x: configuration.isPressed ? 2 : 0, y: configuration.isPressed ? 2 : 0)
    }
}

#Preview {
    ContentView()
        .environmentObject(AppState())
}
