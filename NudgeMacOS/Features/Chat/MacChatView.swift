import SwiftUI

struct MacChatMessage: Identifiable {
    let id = UUID()
    let role: String
    var content: String
    var isStreaming: Bool = false
    var isUser: Bool { role == "user" }
}

struct MacChatView: View {
    @State private var messages: [MacChatMessage] = []
    @State private var inputText = ""
    @State private var isStreaming = false
    @State private var errorMessage: String?

    private let baseURL = "https://nudgereminds.com"

    private let suggestions = [
        "What's on my calendar today?",
        "Add a reminder to call my doctor",
        "What are my upcoming events this week?",
        "Show me high priority reminders",
    ]

    var body: some View {
        HSplitView {
            // Suggestions sidebar
            VStack(alignment: .leading, spacing: 0) {
                Text("Suggestions")
                    .font(NudgeFont.headline())
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)

                Divider()

                VStack(spacing: 8) {
                    ForEach(suggestions, id: \.self) { suggestion in
                        Button {
                            inputText = suggestion
                            sendMessage()
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 10))
                                    .foregroundStyle(Color.nudgePrimary)
                                Text(suggestion)
                                    .font(NudgeFont.callout())
                                    .foregroundStyle(.white)
                                    .multilineTextAlignment(.leading)
                                Spacer()
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.nudgeSurface)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                        .disabled(isStreaming)
                    }
                }
                .padding(12)

                Spacer()

                // Clear button
                if !messages.isEmpty {
                    Button {
                        messages = []
                        errorMessage = nil
                    } label: {
                        HStack {
                            Image(systemName: "trash")
                            Text("Clear Chat")
                        }
                        .font(NudgeFont.callout())
                        .foregroundStyle(.red)
                    }
                    .buttonStyle(.plain)
                    .padding(16)
                }
            }
            .frame(width: 200)
            .background(Color.nudgeBackground)

            // Chat panel
            VStack(spacing: 0) {
                // Messages
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if messages.isEmpty {
                                emptyChatState
                            } else {
                                ForEach(messages) { msg in
                                    MacMessageBubble(message: msg)
                                        .id(msg.id)
                                }
                                if let error = errorMessage {
                                    HStack(spacing: 6) {
                                        Image(systemName: "exclamationmark.circle")
                                        Text(error)
                                    }
                                    .font(NudgeFont.callout())
                                    .foregroundStyle(.red)
                                    .padding(.horizontal, 16)
                                }
                            }
                            Color.clear.frame(height: 1).id("bottom")
                        }
                        .padding(16)
                    }
                    .onChange(of: messages.count) { _, _ in
                        withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                    }
                    .onChange(of: messages.last?.content) { _, _ in
                        withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                    }
                }

                Divider()

                // Input bar
                HStack(spacing: 10) {
                    TextField("Message Nudge AI...", text: $inputText, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(NudgeFont.body())
                        .lineLimit(1...5)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.nudgeSurface)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.nudgeBorder, lineWidth: 1)
                        )
                        .onSubmit {
                            if canSend { sendMessage() }
                        }

                    Button(action: sendMessage) {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .frame(width: 32, height: 32)
                            .background(canSend ? Color.nudgePrimary : Color.nudgeSurface)
                            .clipShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend)
                    .keyboardShortcut(.return, modifiers: [.command])
                }
                .padding(12)
                .background(Color.nudgeBackground)
            }
            .background(Color.nudgeBackground)
        }
        .navigationTitle("AI Chat")
    }

    private var canSend: Bool {
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isStreaming
    }

    private var emptyChatState: some View {
        VStack(spacing: 20) {
            Spacer().frame(height: 40)
            ZStack {
                Circle()
                    .fill(Color.nudgePrimary.opacity(0.12))
                    .frame(width: 72, height: 72)
                Image(systemName: "sparkles")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(Color.nudgePrimary)
            }
            VStack(spacing: 6) {
                Text("Nudge AI")
                    .font(NudgeFont.title())
                    .foregroundStyle(.white)
                Text("Ask about your schedule, add reminders,\nor get productivity help.")
                    .font(NudgeFont.body())
                    .foregroundStyle(Color.nudgeSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func sendMessage() {
        let text = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !isStreaming else { return }

        inputText = ""
        errorMessage = nil
        messages.append(MacChatMessage(role: "user", content: text))

        let streamingMsg = MacChatMessage(role: "assistant", content: "", isStreaming: true)
        messages.append(streamingMsg)
        isStreaming = true
        let idx = messages.count - 1

        let history = messages.dropLast().map { ["role": $0.role, "content": $0.content] }

        Task {
            do {
                for try await chunk in streamChat(history: history) {
                    messages[idx].content += chunk
                }
                messages[idx].isStreaming = false
            } catch {
                messages[idx].isStreaming = false
                if messages[idx].content.isEmpty {
                    messages[idx].content = "Sorry, something went wrong. Please try again."
                }
                errorMessage = error.localizedDescription
            }
            isStreaming = false
        }
    }

    private func streamChat(history: [[String: String]]) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            Task {
                guard let userId = MacAuthService.shared.currentUserId else {
                    continuation.finish(throwing: NSError(domain: "Chat", code: 401, userInfo: [NSLocalizedDescriptionKey: "Sign in to use AI chat."]))
                    return
                }
                guard let url = URL(string: "\(baseURL)/api/chat") else {
                    continuation.finish(throwing: NSError(domain: "Chat", code: 0, userInfo: [NSLocalizedDescriptionKey: "Invalid URL."]))
                    return
                }

                var request = URLRequest(url: url)
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.setValue(userId, forHTTPHeaderField: "x-user-id")
                request.setValue(TimeZone.current.identifier, forHTTPHeaderField: "x-timezone")
                request.timeoutInterval = 60

                let uiMessages: [[String: Any]] = history.enumerated().map { i, msg in
                    [
                        "id": "mac-\(i)",
                        "role": msg["role"] ?? "user",
                        "content": msg["content"] ?? "",
                        "parts": [["type": "text", "text": msg["content"] ?? ""]],
                    ]
                }
                request.httpBody = try? JSONSerialization.data(withJSONObject: ["messages": uiMessages])

                do {
                    let (bytes, response) = try await URLSession.shared.bytes(for: request)
                    guard let http = response as? HTTPURLResponse else {
                        continuation.finish(throwing: NSError(domain: "Chat", code: 0, userInfo: [NSLocalizedDescriptionKey: "Network error."]))
                        return
                    }

                    switch http.statusCode {
                    case 200: break
                    case 401:
                        continuation.finish(throwing: NSError(domain: "Chat", code: 401, userInfo: [NSLocalizedDescriptionKey: "Not authenticated."]))
                        return
                    case 403:
                        continuation.finish(throwing: NSError(domain: "Chat", code: 403, userInfo: [NSLocalizedDescriptionKey: "Nudge Pro required."]))
                        return
                    default:
                        continuation.finish(throwing: NSError(domain: "Chat", code: http.statusCode, userInfo: [NSLocalizedDescriptionKey: "Server error (\(http.statusCode))."]))
                        return
                    }

                    for try await line in bytes.lines {
                        if line.hasPrefix("0:") {
                            let jsonStr = String(line.dropFirst(2))
                            if let data = jsonStr.data(using: .utf8),
                               let text = try? JSONDecoder().decode(String.self, from: data) {
                                continuation.yield(text)
                            }
                        } else if line.hasPrefix("d:") {
                            break
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
        }
    }
}

struct MacMessageBubble: View {
    let message: MacChatMessage

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if message.isUser {
                Spacer(minLength: 80)
                bubbleContent
            } else {
                aiAvatar
                bubbleContent
                Spacer(minLength: 80)
            }
        }
    }

    private var aiAvatar: some View {
        ZStack {
            Circle()
                .fill(Color.nudgePrimary.opacity(0.14))
                .frame(width: 26, height: 26)
            Image(systemName: "sparkles")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.nudgePrimary)
        }
    }

    @ViewBuilder
    private var bubbleContent: some View {
        if message.content.isEmpty && message.isStreaming {
            HStack(spacing: 4) {
                ForEach(0..<3, id: \.self) { _ in
                    Circle()
                        .fill(Color.nudgeSecondary)
                        .frame(width: 6, height: 6)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.nudgeSurface)
                    .stroke(Color.nudgeBorder, lineWidth: 1)
            )
        } else {
            Text(message.content)
                .font(NudgeFont.body())
                .foregroundStyle(message.isUser ? .white : .white)
                .lineSpacing(2)
                .textSelection(.enabled)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(message.isUser ? Color.nudgePrimary : Color.nudgeSurface)
                        .stroke(message.isUser ? Color.clear : Color.nudgeBorder, lineWidth: 1)
                )
        }
    }
}
