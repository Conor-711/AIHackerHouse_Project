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
        case friend = "FRIEND"

        var id: String { rawValue }

        var icon: String {
            switch self {
            case .home:
                return "viewfinder"
            case .agent:
                return "bubble.left.and.bubble.right"
            case .pet:
                return "pawprint.fill"
            case .friend:
                return "person.2.fill"
            }
        }
    }

    @EnvironmentObject private var appState: AppState
    @State private var remark = ""
    @State private var selectedHistoryItemID: CaptureHistoryItem.ID?
    @State private var selectedTab: AppTab = .home
    @State private var agentPrompt = ""
    @State private var friendUUID = ""
    @State private var addedFriendIDs: [String] = []
    @State private var partyClock = Date()
    @State private var friendGifts: [FriendPartyGift] = []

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
                case .friend:
                    friendPage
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
        case .friend:
            return "通过 UUID 添加好友，让宠物在派对里带回有用的知识礼物。"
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
        VStack(alignment: .leading, spacing: 22) {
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

            exportModule
        }
    }

    private var exportModule: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text("EXPORT MODULE")
                    .font(.title3.weight(.black))
                Text("输入主题后，Agent 会用 AI 语义筛选历史截屏分析；确认后选择本地目录导出。")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(boardInk.opacity(0.62))
            }

            HStack(alignment: .top, spacing: 18) {
                exportCard(format: .notebookLM)
                exportCard(format: .obsidian)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(Color.white)
        .overlay(Rectangle().stroke(boardInk, lineWidth: 3))
    }

    private func exportCard(format: AgentExportFormat) -> some View {
        let preview = exportPreview(for: format)
        let isPreviewing = exportIsPreviewing(format)
        let isExporting = exportIsExporting(format)
        return VStack(alignment: .leading, spacing: 12) {
            Text("EXPORT TO \(format.title.uppercased())")
                .font(.headline.weight(.black))
            Text(exportDescription(for: format))
                .font(.caption)
                .foregroundStyle(boardInk.opacity(0.65))
                .fixedSize(horizontal: false, vertical: true)

            TextField("输入导出主题", text: exportTopicBinding(for: format))
                .textFieldStyle(.plain)
                .padding(10)
                .background(Color.white)
                .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
                .disabled(isPreviewing || isExporting)

            HStack {
                Button(isPreviewing ? "PREVIEWING" : "PREVIEW") {
                    Task {
                        await appState.exporter.buildPreview(format: format)
                    }
                }
                .buttonStyle(RawButtonStyle())
                .disabled(isPreviewing || isExporting)

                Button(isExporting ? "EXPORTING" : "EXPORT") {
                    appState.exporter.export(format: format)
                }
                .buttonStyle(RawButtonStyle(isPrimary: true))
                .disabled(preview?.candidates.isEmpty ?? true || isPreviewing || isExporting)
            }

            Text(exportStatus(for: format))
                .font(.caption2.weight(.bold))
                .foregroundStyle(boardInk.opacity(0.62))
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            exportPreviewList(preview)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .background(boardPaper)
        .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
    }

    @ViewBuilder
    private func exportPreviewList(_ preview: AgentExportPreview?) -> some View {
        if let preview {
            VStack(alignment: .leading, spacing: 8) {
                Text("PREVIEW · \(preview.candidates.count) MATCHES")
                    .font(.caption.weight(.black))
                if preview.candidates.isEmpty {
                    Text("没有找到符合主题的历史分析。")
                        .font(.caption)
                        .foregroundStyle(boardInk.opacity(0.62))
                } else {
                    ForEach(preview.candidates.prefix(5)) { candidate in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(candidate.item.analysis.title)
                                    .font(.caption.weight(.black))
                                    .lineLimit(1)
                                Spacer()
                                Text(String(format: "%.0f%%", candidate.relevance * 100))
                                    .font(.caption2.weight(.black))
                            }
                            Text(candidate.reason)
                                .font(.caption2)
                                .foregroundStyle(boardInk.opacity(0.65))
                                .lineLimit(2)
                        }
                        .padding(8)
                        .background(Color.white)
                        .overlay(Rectangle().stroke(boardInk, lineWidth: 1))
                    }
                }
            }
        }
    }

    private func exportTopicBinding(for format: AgentExportFormat) -> Binding<String> {
        switch format {
        case .notebookLM:
            return $appState.exporter.notebookTopic
        case .obsidian:
            return $appState.exporter.obsidianTopic
        }
    }

    private func exportPreview(for format: AgentExportFormat) -> AgentExportPreview? {
        switch format {
        case .notebookLM:
            return appState.exporter.notebookPreview
        case .obsidian:
            return appState.exporter.obsidianPreview
        }
    }

    private func exportStatus(for format: AgentExportFormat) -> String {
        switch format {
        case .notebookLM:
            return appState.exporter.notebookStatusText
        case .obsidian:
            return appState.exporter.obsidianStatusText
        }
    }

    private func exportIsPreviewing(_ format: AgentExportFormat) -> Bool {
        switch format {
        case .notebookLM:
            return appState.exporter.isPreviewingNotebook
        case .obsidian:
            return appState.exporter.isPreviewingObsidian
        }
    }

    private func exportIsExporting(_ format: AgentExportFormat) -> Bool {
        switch format {
        case .notebookLM:
            return appState.exporter.isExportingNotebook
        case .obsidian:
            return appState.exporter.isExportingObsidian
        }
    }

    private func exportDescription(for format: AgentExportFormat) -> String {
        switch format {
        case .notebookLM:
            return "生成单个 Markdown source pack，适合直接上传给 NotebookLM。"
        case .obsidian:
            return "生成 Obsidian Vault 文件夹，包含索引页与双向链接截图笔记。"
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

    private var friendPage: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .top, spacing: 20) {
                friendAddModule
                    .frame(width: 330)
                partyModule
            }
            giftModule
        }
    }

    private var friendAddModule: some View {
        rawCard(spacing: 14) {
            Text("ADD FRIEND")
                .font(.title3.weight(.black))
            Text("输入好友 UUID，当前仅模拟添加，不会同步到云端。")
                .font(.caption)
                .foregroundStyle(boardInk.opacity(0.65))
            TextField("FRIEND UUID", text: $friendUUID)
                .textFieldStyle(.plain)
                .padding(12)
                .background(Color.white)
                .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
                .onSubmit {
                    addFriendByUUID()
                }
            Button("ADD BY UUID") {
                addFriendByUUID()
            }
            .buttonStyle(RawButtonStyle(isPrimary: true))
            .disabled(!canAddFriend)
            Rectangle()
                .frame(height: 2)
            if addedFriendIDs.isEmpty {
                Text("暂无通过 UUID 添加的好友。")
                    .font(.caption)
                    .foregroundStyle(boardInk.opacity(0.62))
            } else {
                ForEach(addedFriendIDs, id: \.self) { id in
                    HStack(spacing: 8) {
                        Image(systemName: "person.crop.circle.fill.badge.checkmark")
                        Text(id)
                            .font(.caption2.weight(.bold))
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(8)
                    .background(boardPaper)
                    .overlay(Rectangle().stroke(boardInk, lineWidth: 1))
                }
            }
        }
    }

    private var partyModule: some View {
        rawCard(spacing: 14) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PARTY LAWN")
                        .font(.title3.weight(.black))
                    Text("每日 08:00，Agent 会从你和好友的截屏分析原子池中挑选可能感兴趣的内容。")
                        .font(.caption)
                        .foregroundStyle(boardInk.opacity(0.65))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 8) {
                    Text(partyClock.formatted(date: .omitted, time: .shortened))
                        .font(.system(size: 30, weight: .black, design: .monospaced))
                    Button("SIMULATE 8 AM") {
                        simulatePartyMorning()
                    }
                    .buttonStyle(RawButtonStyle(isPrimary: true))
                }
            }

            ZStack {
                Rectangle()
                    .fill(Color(red: 0.70, green: 0.88, blue: 0.45))
                VStack(spacing: 22) {
                    ForEach(0..<6, id: \.self) { _ in
                        Rectangle()
                            .fill(boardInk.opacity(0.10))
                            .frame(height: 2)
                    }
                }
                HStack(alignment: .bottom, spacing: 24) {
                    partyPet(spriteName: PetSpriteMapping.svgName(for: .active, mood: .happy), name: "YOU", badge: "OWNER")
                    ForEach(appState.petState.friendRanks.filter { $0.id != "you" }.prefix(3)) { friend in
                        partyPet(spriteName: friend.spriteName, name: friend.name, badge: "FRIEND")
                    }
                }
                .padding(.horizontal, 24)
            }
            .frame(height: 320)
            .overlay(Rectangle().stroke(boardInk, lineWidth: 3))

            HStack(spacing: 10) {
                poolChip("YOUR RECENT ATOMS", value: "\(max(appState.pipeline.historyItems.count, 3))")
                poolChip("FRIEND ATOMS", value: "12")
                poolChip("AGENT RUN", value: friendGifts.isEmpty ? "WAITING" : "DONE")
            }
        }
    }

    private var giftModule: some View {
        rawCard(spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PET GIFTS")
                        .font(.title3.weight(.black))
                    Text("模拟早八分析后，宠物会把好友截屏分析内容作为礼物带回来。")
                        .font(.caption)
                        .foregroundStyle(boardInk.opacity(0.65))
                }
                Spacer()
                Text("\(friendGifts.count) GIFTS")
                    .font(.caption.weight(.black))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 8)
                    .background(boardAccent)
                    .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            }

            if friendGifts.isEmpty {
                Text("点击 PARTY LAWN 中的 SIMULATE 8 AM 后，这里会出现 mock 礼物。")
                    .font(.headline)
                    .foregroundStyle(boardInk.opacity(0.58))
                    .frame(maxWidth: .infinity, minHeight: 96, alignment: .center)
                    .background(boardPaper)
                    .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(friendGifts) { gift in
                        giftCard(gift)
                    }
                }
            }
        }
    }

    private func partyPet(spriteName: String, name: String, badge: String) -> some View {
        VStack(spacing: 6) {
            PetSpritePreview(spriteName: spriteName)
                .frame(width: 118, height: 118)
                .background(boardPaper.opacity(0.9))
                .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
            Text(name)
                .font(.headline.weight(.black))
            Text(badge)
                .font(.caption2.weight(.black))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .foregroundStyle(boardAccent)
                .background(boardInk)
        }
    }

    private func poolChip(_ title: String, value: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .font(.caption2.weight(.black))
                .foregroundStyle(boardInk.opacity(0.62))
            Text(value)
                .font(.caption.weight(.black))
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(boardPaper)
        .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
    }

    private func giftCard(_ gift: FriendPartyGift) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(gift.title)
                        .font(.headline.weight(.black))
                    Text(gift.reason)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(boardInk.opacity(0.65))
                }
                Spacer()
                Button(gift.isSaved ? "SAVED" : "SAVE") {
                    saveFriendGift(gift)
                }
                .buttonStyle(RawButtonStyle(isPrimary: !gift.isSaved))
                .disabled(gift.isSaved)
            }

            Text(gift.summary)
                .font(.caption)
                .foregroundStyle(boardInk.opacity(0.72))
                .fixedSize(horizontal: false, vertical: true)

            HStack(alignment: .top, spacing: 10) {
                if let originalURL = gift.originalURL,
                   let url = URL(string: originalURL) {
                    Link(destination: url) {
                        Text("ORIGINAL URL")
                            .font(.caption2.weight(.black))
                            .foregroundStyle(boardAccent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(boardInk)
                    }
                    .buttonStyle(.plain)
                }
                if let friendRemark = gift.friendRemark {
                    Text("好友备注：\(friendRemark)")
                        .font(.caption2.weight(.bold))
                        .padding(7)
                        .background(boardPaper)
                        .overlay(Rectangle().stroke(boardInk, lineWidth: 1))
                }
            }
        }
        .padding(14)
        .background(Color.white)
        .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
    }

    private var normalizedFriendUUID: String {
        friendUUID.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    private var canAddFriend: Bool {
        UUID(uuidString: normalizedFriendUUID) != nil && !addedFriendIDs.contains(normalizedFriendUUID)
    }

    private func addFriendByUUID() {
        guard canAddFriend else { return }
        addedFriendIDs.append(normalizedFriendUUID)
        friendUUID = ""
    }

    private func simulatePartyMorning() {
        partyClock = Calendar.current.date(bySettingHour: 8, minute: 0, second: 0, of: Date()) ?? Date()
        friendGifts = mockFriendGifts()
    }

    private func saveFriendGift(_ gift: FriendPartyGift) {
        guard let index = friendGifts.firstIndex(where: { $0.id == gift.id }) else { return }
        friendGifts[index].isSaved = true
    }

    private func mockFriendGifts() -> [FriendPartyGift] {
        [
            FriendPartyGift(
                title: "SwiftUI Layout Debug Checklist",
                reason: "NOVA 最近分析了一个和你当前 macOS UI 原型相似的布局问题。",
                originalURL: "https://developer.apple.com/documentation/swiftui",
                friendRemark: "这个层级拆法很适合做设置页。",
                summary: "这份截图分析整理了 VStack、HStack、overlay 与 GeometryReader 在复杂桌面界面中的组合方式，重点是如何保持卡片边框、阴影和自适应宽度稳定。"
            ),
            FriendPartyGift(
                title: "Local-first Knowledge Capture Pattern",
                reason: "MIKA 的分析原子和你的本地截屏知识库方向高度相关。",
                originalURL: nil,
                friendRemark: "不要太早做云同步。",
                summary: "内容强调先把采集、结构化、检索和导出路径跑通，再考虑多人协作。对于隐私敏感的截图产品，local-only 状态和清晰的保存边界更重要。"
            ),
            FriendPartyGift(
                title: "Agent Morning Digest Idea",
                reason: "BYTE 的截图里出现了每日自动摘要机制，适合作为 Party 礼物流的灵感。",
                originalURL: "https://www.anthropic.com/news",
                friendRemark: nil,
                summary: "该分析建议把用户近期输入和好友公开知识片段放入临时池，由 Agent 在固定时间生成少量高相关建议，避免信息流变成噪音。"
            )
        ]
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
            HStack(alignment: .center) {
                Text(item.createdAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(boardInk.opacity(0.55))
                Spacer()
                Button("DELETE") {
                    deleteHistoryItem(item)
                }
                .buttonStyle(RawButtonStyle())
            }

            if selectedHistoryItemID == item.id {
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.analysis.summary)
                        .font(.caption)
                        .foregroundStyle(boardInk.opacity(0.72))
                        .lineLimit(6)
                    if let webURL = item.analysis.webURL,
                       let url = URL(string: webURL) {
                        Link(destination: url) {
                            HStack(spacing: 6) {
                                Text("WEB URL")
                                    .font(.caption2.weight(.black))
                                    .foregroundStyle(boardAccent)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 4)
                                    .background(boardInk)
                                Text(webURL)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(boardInk)
                                    .lineLimit(1)
                            }
                            .padding(6)
                            .background(Color.white)
                            .overlay(Rectangle().stroke(boardInk, lineWidth: 2))
                        }
                        .buttonStyle(.plain)
                    }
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

    private func deleteHistoryItem(_ item: CaptureHistoryItem) {
        let alert = NSAlert()
        alert.messageText = "删除这条截屏分析？"
        alert.informativeText = "此操作会删除本地历史记录和对应截图文件。"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "DELETE")
        alert.addButton(withTitle: "CANCEL")
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        do {
            _ = try CaptureHistoryService.shared.deleteItem(id: item.id)
            if selectedHistoryItemID == item.id {
                selectedHistoryItemID = nil
            }
            appState.pipeline.reloadHistory()
        } catch {
            let errorAlert = NSAlert()
            errorAlert.messageText = "删除失败"
            errorAlert.informativeText = error.localizedDescription
            errorAlert.alertStyle = .critical
            errorAlert.runModal()
        }
    }

    private func rawCard<Content: View>(spacing: CGFloat = 12, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: spacing) {
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .background(Color.white)
        .overlay(Rectangle().stroke(boardInk, lineWidth: 3))
        .background(alignment: .bottomTrailing) {
            Rectangle()
                .fill(boardInk)
                .offset(x: 7, y: 7)
        }
    }

    private func historyImage(for item: CaptureHistoryItem) -> NSImage? {
        guard let url = try? CaptureHistoryService.shared.screenshotURL(for: item) else { return nil }
        return NSImage(contentsOf: url)
    }
}

private struct FriendPartyGift: Identifiable, Equatable {
    let id = UUID()
    var title: String
    var reason: String
    var originalURL: String?
    var friendRemark: String?
    var summary: String
    var isSaved = false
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
