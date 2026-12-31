import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ChatView: View {
	let friend: XMPPFriend
	@EnvironmentObject private var chatModel: SocialChatModel
	@Environment(\.socialManagerRef) private var socialManager
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	
	@State private var sendError: String?
	@State private var showingProfile = false
	@State private var showingNoteEditor = false
	
	private var liveFriend: XMPPFriend {
		socialManager?.friendsByJID[friend.jid] ?? friend
	}
	
	private var messages: [XMPPChatMessage] {
		chatModel.messages(for: friend.jid)
	}
	
	var body: some View {
		ZStack {
			Color.groupedBackground.ignoresSafeArea()
			
			if messages.isEmpty {
				VStack(spacing: 10) {
					if chatModel.isLoadingHistory(for: friend.jid) {
						ProgressView()
							.padding(.bottom, 4)
						Text("Loading Messages...")
							.font(.headline.weight(.bold))
					} else {
						Image(systemName: "bubble.left.and.bubble.right")
							.font(.system(size: 42, weight: .light))
							.foregroundStyle(.secondary)
						Text("No Messages")
							.font(.headline.weight(.bold))
						Text("Send a message to start the conversation.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.multilineTextAlignment(.center)
					}
				}
				.padding(32)
			} else {
				ScrollViewReader { proxy in
					ScrollView {
						LazyVStack(spacing: 10) {
							ForEach(messages) { message in
								messageBubble(message)
									.id(message.id)
							}
						}
						.padding(16)
					}
					.onChange(of: messages.count) { _ in
						if let last = messages.last {
							withAnimation {
								proxy.scrollTo(last.id, anchor: .bottom)
							}
						}
					}
					.onAppear {
						if let last = messages.last {
							proxy.scrollTo(last.id, anchor: .bottom)
						}
					}
				}
			}
		}
		.navigationDestination(isPresented: $showingProfile) {
			if let profileID = liveFriend.resolvedUserID {
				MatchListView(userID: profileID)
			}
		}
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .principal) {
				chatPrincipalHeader
			}
			
			ToolbarItem(placement: .navigationBarTrailing) {
				Menu {
					if liveFriend.resolvedUserID != nil {
						Button {
							showingProfile = true
						} label: {
							Label("Open Profile", systemImage: "person.crop.circle")
						}
					}
					
					Button {
						showingNoteEditor = true
					} label: {
						let hasNote = (liveFriend.note?.isEmpty == false)
						Label(
							hasNote ? String(localized: "Edit Note") : String(localized: "Add Note"),
							systemImage: hasNote ? "note.text" : "note.text.badge.plus"
						)
					}
					
					let pinned = socialManager?.isPinned(liveFriend) == true
					Button {
						withAnimation {
							socialManager?.togglePinned(jid: liveFriend.jid)
						}
					} label: {
						Label(
							pinned ? String(localized: "Unpin Friend") : String(localized: "Pin Friend"),
							systemImage: pinned ? "pin.slash" : "pin"
						)
					}
					
					Button {
						Task { await socialManager?.loadHistory(for: friend.jid) }
					} label: {
						Label("Refresh Messages", systemImage: "arrow.clockwise")
					}
					
					Button(role: .destructive) {
						Task {
							try? await socialManager?.removeFriend(liveFriend)
							dismiss()
						}
					} label: {
						Label("Remove Friend", systemImage: "person.badge.minus")
					}
				} label: {
					Image(systemName: "ellipsis")
				}
			}
		}
		.safeAreaInset(edge: .top) {
			if let note = liveFriend.note, !note.isEmpty {
				Button {
					showingNoteEditor = true
				} label: {
					HStack(spacing: 8) {
						Image(systemName: "text.quote")
							.font(.caption)
							.foregroundStyle(.tint)
						Text(note)
							.font(.caption)
							.foregroundStyle(.primary)
							.lineLimit(2)
							.multilineTextAlignment(.leading)
						Spacer(minLength: 4)
						Image(systemName: "pencil")
							.font(.caption2.weight(.semibold))
							.foregroundStyle(.secondary)
					}
					.padding(.horizontal, 12)
					.padding(.vertical, 8)
					.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
					.overlay(
						RoundedRectangle(cornerRadius: 12, style: .continuous)
							.stroke(Color.primary.opacity(Double(0.08)), lineWidth: 1)
					)
					.padding(.horizontal, 14)
					.padding(.top, 6)
				}
				.buttonStyle(.plain)
			}
		}
		.safeAreaInset(edge: .bottom) {
			ChatComposerView(friendJID: friend.jid) { errorMessage in
				sendError = errorMessage
			}
		}
		.sheet(isPresented: $showingNoteEditor) {
			FriendNoteEditorSheet(friend: liveFriend)
		}
		.onAppear {
			socialManager?.activeChatJID = friend.jid
			socialManager?.markRead(jid: friend.jid)
		}
		.onDisappear {
			if socialManager?.activeChatJID == friend.jid {
				socialManager?.activeChatJID = nil
			}
		}
		.task {
			await socialManager?.loadHistory(for: friend.jid)
		}
		.alert("Message Error", isPresented: Binding(
			get: { sendError != nil },
			set: { if !$0 { sendError = nil } }
		)) {
			Button("OK", role: .cancel) {}
		} message: {
			if let sendError {
				Text(sendError)
			}
		}
	}
	
	private var chatPrincipalHeader: some View {
		Button {
			guard liveFriend.resolvedUserID != nil else { return }
			showingProfile = true
		} label: {
			HStack(spacing: 9) {
				PlayerCardImage.small(liveFriend.playerCardID)
					.frame(width: 30, height: 30)
					.background(Color.tertiaryGroupedBackground)
					.clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
				
				VStack(alignment: .leading, spacing: 1) {
					HStack(spacing: 2) {
						Text(AppSettings.isStreamerModeEnabled ? "•••••" : (liveFriend.gameName.isEmpty ? liveFriend.jid : liveFriend.gameName))
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						if AppSettings.isStreamerModeEnabled {
							Text(verbatim: "#••••")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						} else if !liveFriend.tagLine.isEmpty {
							Text("#\(liveFriend.tagLine)")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
						if socialManager?.isPinned(liveFriend) == true {
							Image(systemName: "pin.fill")
								.font(.caption2)
								.foregroundStyle(Color.valorantGold)
								.padding(.leading, 2)
						}
						if liveFriend.resolvedUserID != nil {
							Image(systemName: "chevron.right")
								.font(.caption2.weight(.semibold))
								.foregroundStyle(.secondary)
								.padding(.leading, 2)
						}
					}
					
					if let subtitle = chatStatusSubtitle {
						Text(subtitle)
							.font(.system(size: 11))
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
			}
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.disabled(liveFriend.resolvedUserID == nil)
	}
	
	private var chatStatusSubtitle: String? {
		if let game = liveFriend.gameTitle, game != "VALORANT" {
			return liveFriend.statusText ?? game
		}
		switch liveFriend.status {
		case .inGame:
			var text = String(localized: "In Game")
			if let a = liveFriend.allyScore, let e = liveFriend.enemyScore {
				text += "  |  \(a) – \(e)"
			}
			if let map = chatMatchDetail {
				text += "  ·  \(map)"
			}
			return text
		case .pregame:
			return chatMatchDetail.map { String(localized: "Agent Select  ·  \($0)") } ?? String(localized: "Agent Select")
		case .online:
			return String(localized: "Online")
		case .away:
			return String(localized: "Away")
		case .offline:
			return String(localized: "Offline")
		}
	}
	
	private var chatMatchDetail: String? {
		var parts: [String] = []
		if liveFriend.provisioningFlow == "CustomGame" {
			parts.append(String(localized: "Custom"))
		} else if let q = liveFriend.queueID, !q.isEmpty {
			parts.append(assets?.queues[QueueID(q)]?.name ?? q.replacingOccurrences(of: "_", with: " ").capitalized)
		}
		if let path = liveFriend.mapPath, !path.isEmpty {
			let name = assets?.mapInfo(for: path)?.displayName
				?? path.split(separator: "/").last.map(String.init)?.capitalized
				?? path
			parts.append(name)
		}
		return parts.isEmpty ? nil : parts.joined(separator: " · ")
	}
	
	private func messageBubble(_ message: XMPPChatMessage) -> some View {
		HStack {
			if message.isOutgoing { Spacer(minLength: 44) }
			
			VStack(alignment: message.isOutgoing ? .trailing : .leading, spacing: 3) {
				Text(message.body)
					.padding(.horizontal, 12)
					.padding(.vertical, 8)
					.background(
						message.isOutgoing ? Color.accentColor : Color.secondaryGroupedBackground,
						in: RoundedRectangle(cornerRadius: 14, style: .continuous)
					)
					.foregroundStyle(message.isOutgoing ? Color.white : Color.primary)
				
				Text(message.timestamp, style: .time)
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			if !message.isOutgoing { Spacer(minLength: 44) }
		}
	}
}

// MARK: - Isolated Chat Composer

private struct ChatComposerView: View {
	let friendJID: String
	var onSendError: (String) -> Void
	
	@Environment(\.socialManagerRef) private var socialManager
	@State private var draft = ""
	
	private var canSend: Bool {
		!draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
	}
	
	var body: some View {
		HStack(spacing: 8) {
			TextField("Message", text: $draft, axis: .vertical)
				.lineLimit(1...4)
				.padding(.leading, 14)
				.padding(.vertical, 9)
			
			Button {
				let text = draft
				draft = ""
				Task {
					do {
						try await socialManager?.sendMessage(to: friendJID, body: text)
					} catch {
						draft = text
						onSendError(error.localizedDescription)
					}
				}
			} label: {
				Image(systemName: "arrow.up")
					.font(.subheadline.weight(.bold))
					.foregroundStyle(.white)
					.frame(width: 30, height: 30)
					.background(canSend ? Color.accentColor : Color.secondary.opacity(Double(0.28)), in: Circle())
			}
			.disabled(!canSend)
			.padding(.trailing, 5)
		}
		.background(.ultraThinMaterial, in: Capsule())
		.overlay(
			Capsule()
				.stroke(Color.primary.opacity(Double(0.08)), lineWidth: 1)
		)
		.padding(.horizontal, 14)
		.padding(.vertical, 8)
	}
}

// MARK: - Friend Note Editor & Manager

struct FriendNoteEditorSheet: View {
	let friend: XMPPFriend
	
	@EnvironmentObject private var socialManager: SocialManager
	@Environment(\.dismiss) private var dismiss
	
	@State private var draft: String
	@State private var isSaving = false
	@State private var errorMessage: String?
	@FocusState private var isFocused: Bool
	
	init(friend: XMPPFriend) {
		self.friend = friend
		self._draft = State(initialValue: friend.note ?? "")
	}
	
	private var liveFriend: XMPPFriend {
		socialManager.friendsByJID[friend.jid] ?? friend
	}
	
	private var isOverLimit: Bool {
		draft.count > SocialManager.maxFriendNoteLength
	}
	
	private var canSave: Bool {
		!isSaving && !isOverLimit && socialManager.connectionState == .connected
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 16) {
					headerCard
					
					VStack(alignment: .leading, spacing: 10) {
						TextField(
							"Write a private note (syncs with VALORANT)...",
							text: $draft,
							axis: .vertical
						)
						.lineLimit(3...6)
						.focused($isFocused)
						
						Divider().opacity(Double(0.22))
						
						HStack {
							Text("Saved privately on your Riot account")
								.font(.caption2)
								.foregroundStyle(.secondary)
							
							Spacer()
							
							Text("\(draft.count) / \(SocialManager.maxFriendNoteLength)")
								.font(.caption.monospacedDigit())
								.foregroundStyle(isOverLimit ? Color.valorantRed : Color.secondary)
						}
					}
					.padding(14)
					.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
					
					if socialManager.connectionState != .connected {
						HStack(spacing: 8) {
							Image(systemName: "wifi.exclamationmark")
								.foregroundStyle(.orange)
							Text("Connect to Riot Chat to save friend notes.")
								.font(.caption)
								.foregroundStyle(.secondary)
						}
						.padding(12)
						.frame(maxWidth: .infinity, alignment: .leading)
						.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
					}
					
					if let errorMessage {
						Text(errorMessage)
							.font(.caption)
							.foregroundStyle(Color.valorantRed)
							.padding(.horizontal, 4)
					}
					
					if let existing = liveFriend.note, !existing.isEmpty {
						Button(role: .destructive) {
							save(note: nil)
						} label: {
							Label("Clear Note", systemImage: "trash")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(Color.valorantRed)
								.frame(maxWidth: .infinity)
								.padding(.vertical, 12)
								.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
						}
						.buttonStyle(.plain)
						.disabled(isSaving || socialManager.connectionState != .connected)
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground)
			.navigationTitle("Friend Note")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Cancel") { dismiss() }
				}
				
				ToolbarItem(placement: .confirmationAction) {
					if isSaving {
						ProgressView()
					} else {
						Button("Save") {
							save(note: draft)
						}
						.fontWeight(.semibold)
						.disabled(!canSave)
					}
				}
			}
			.onAppear {
				isFocused = true
			}
		}
		.presentationDetents([.medium])
	}
	
	private var headerCard: some View {
		HStack(spacing: 12) {
			if let cardID = liveFriend.playerCardID {
				PlayerCardImage.small(cardID)
					.frame(width: 44, height: 44)
					.background(Color.tertiaryGroupedBackground)
					.clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
			} else {
				ZStack {
					RoundedRectangle(cornerRadius: 10, style: .continuous)
						.fill(Color.tertiaryGroupedBackground)
						.frame(width: 44, height: 44)
					Image(systemName: "person.crop.circle")
						.font(.title3)
						.foregroundStyle(.secondary)
				}
			}
			
			VStack(alignment: .leading, spacing: 2) {
				HStack(spacing: 0) {
					Text(AppSettings.isStreamerModeEnabled ? "•••••" : (liveFriend.gameName.isEmpty ? liveFriend.jid : liveFriend.gameName))
						.font(.headline.weight(.semibold))
						.lineLimit(1)
					if AppSettings.isStreamerModeEnabled {
						Text(verbatim: "#••••")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					} else if !liveFriend.tagLine.isEmpty {
						Text("#\(liveFriend.tagLine)")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
				Text("Private note · visible only to you")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			
			Spacer()
		}
		.padding(14)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
	}
	
	private func save(note: String?) {
		guard !isSaving else { return }
		errorMessage = nil
		isSaving = true
		Task {
			defer { isSaving = false }
			do {
				try await socialManager.updateFriendNote(liveFriend, note: note)
				dismiss()
			} catch {
				errorMessage = error.localizedDescription
			}
		}
	}
}

struct AddFriendSheet: View {
	private enum Field {
		case gameName
		case tagLine
	}
	
	@EnvironmentObject private var connectionModel: SocialConnectionModel
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.socialManagerRef) private var socialManager
	@Environment(\.dismiss) private var dismiss
	
	@State private var gameName = ""
	@State private var tagLine = ""
	@State private var isSending = false
	@State private var errorMessage: String?
	@FocusState private var focusedField: Field?
	
	private var resolvedRiotID: (name: String, tag: String) {
		let trimmedName = gameName.trimmingCharacters(in: .whitespacesAndNewlines)
		let cleanedTag = tagLine
			.trimmingCharacters(in: .whitespacesAndNewlines)
			.replacingOccurrences(of: "#", with: "")
		
		if cleanedTag.isEmpty, let hashIndex = trimmedName.lastIndex(of: "#") {
			let splitName = trimmedName[..<hashIndex].trimmingCharacters(in: .whitespacesAndNewlines)
			let splitTag = trimmedName[trimmedName.index(after: hashIndex)...]
				.trimmingCharacters(in: .whitespacesAndNewlines)
				.replacingOccurrences(of: "#", with: "")
			return (splitName, splitTag)
		}
		return (trimmedName, cleanedTag)
	}
	
	private var canSend: Bool {
		let parsed = resolvedRiotID
		return !parsed.name.isEmpty
			&& !parsed.tag.isEmpty
			&& !isSending
			&& connectionModel.connectionState == .connected
			&& socialManager != nil
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 16) {
					VStack(alignment: .leading, spacing: 10) {
						TextField("Game Name", text: $gameName)
							.textInputAutocapitalization(.never)
							.autocorrectionDisabled()
							.submitLabel(.next)
							.focused($focusedField, equals: .gameName)
							.onSubmit { focusedField = .tagLine }
						
						Divider().opacity(Double(0.22))
						
						TextField("Tag Line (without #)", text: $tagLine)
							.textInputAutocapitalization(.never)
							.autocorrectionDisabled()
							.submitLabel(.send)
							.focused($focusedField, equals: .tagLine)
							.onSubmit {
								if canSend { sendRequest() }
							}
					}
					.padding(14)
					.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
					
					if connectionModel.connectionState != .connected {
						connectionNotice
					}
					
					if let errorMessage {
						Text(errorMessage)
							.font(.caption)
							.foregroundStyle(Color.valorantRed)
							.padding(.horizontal, 4)
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground)
			.navigationTitle("Add Friend")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button("Cancel") { dismiss() }
				}
				
				ToolbarItem(placement: .confirmationAction) {
					if isSending {
						ProgressView()
					} else {
						Button("Send Request") {
							sendRequest()
						}
						.fontWeight(.semibold)
						.disabled(!canSend)
					}
				}
			}
			.onAppear {
				focusedField = .gameName
			}
		}
		.presentationDetents([.medium])
	}
	
	@ViewBuilder
	private var connectionNotice: some View {
		HStack(spacing: 10) {
			if connectionModel.connectionState == .connecting {
				ProgressView()
					.controlSize(.small)
				Text("Connecting to Riot Chat...")
					.font(.caption)
					.foregroundStyle(.secondary)
			} else {
				Image(systemName: "wifi.exclamationmark")
					.foregroundStyle(.orange)
				if case .failed(let message) = connectionModel.connectionState {
					Text(message)
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(2)
				} else {
					Text("Connecting to Riot Chat...")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				Spacer()
				if let client = accountManager.activeAccount?.client {
					Button("Retry") {
						Task { await socialManager?.reconnect(using: client, clearExisting: false) }
					}
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tint)
				}
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
	}
	
	private func sendRequest() {
		let parsed = resolvedRiotID
		guard !parsed.name.isEmpty, !parsed.tag.isEmpty, !isSending, let socialManager else { return }
		errorMessage = nil
		isSending = true
		Task {
			defer { isSending = false }
			do {
				try await socialManager.addFriend(gameName: parsed.name, tagLine: parsed.tag)
				dismiss()
			} catch {
				errorMessage = error.localizedDescription
			}
		}
	}
}

struct FriendNotesManagerSheet: View {
	@EnvironmentObject private var socialManager: SocialManager
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var selectedFriend: XMPPFriend?
	@State private var withNotes: [XMPPFriend] = []
	@State private var withoutNotes: [XMPPFriend] = []
	
	private struct NotesKey: Equatable {
		let revision: Int
		let search: String
	}
	
	private var notesKey: NotesKey {
		NotesKey(revision: socialManager.friendsRevision, search: search)
	}
	
	var body: some View {
		NavigationStack {
			ScrollView {
				LazyVStack(alignment: .leading, spacing: 16) {
					HStack(spacing: 8) {
						Image(systemName: "magnifyingglass")
							.font(.subheadline)
							.foregroundStyle(.secondary)
						TextField("Search friends or notes", text: $search)
							.textInputAutocapitalization(.never)
							.autocorrectionDisabled()
						if !search.isEmpty {
							Button {
								search = ""
							} label: {
								Image(systemName: "xmark.circle.fill")
									.foregroundStyle(.secondary)
							}
							.buttonStyle(.plain)
						}
					}
					.padding(.horizontal, 12)
					.padding(.vertical, 10)
					.background(Color.secondaryGroupedBackground, in: Capsule())
					.overlay {
						Capsule()
							.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
					}
					
					if !withNotes.isEmpty {
						notesSection(title: String(localized: "With Notes — \(withNotes.count)"), friends: withNotes)
					}
					
					if !withoutNotes.isEmpty {
						notesSection(title: String(localized: "Other Friends — \(withoutNotes.count)"), friends: withoutNotes)
					}
					
					if withNotes.isEmpty && withoutNotes.isEmpty {
						Text("No matching friends.")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.frame(maxWidth: .infinity)
							.padding(24)
							.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
							.cardStroke(AppRadius.card, colorScheme: colorScheme)
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Friend Notes")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .confirmationAction) {
					Button("Done") { dismiss() }
				}
			}
			.task(id: notesKey) {
				recomputeNotes()
			}
			.sheet(item: $selectedFriend) { friend in
				FriendNoteEditorSheet(friend: friend)
			}
		}
	}
	
	private func recomputeNotes() {
		let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
		let confirmed = socialManager.friends
			.filter { friend in
				guard !friend.isIncomingRequest, !friend.isOutgoingRequest else { return false }
				guard !query.isEmpty else { return true }
				return friend.displayName.localizedCaseInsensitiveContains(query)
					|| (friend.note?.localizedCaseInsensitiveContains(query) ?? false)
			}
			.sorted {
				$0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
			}
		withNotes = confirmed.filter { $0.note?.isEmpty == false }
		withoutNotes = confirmed.filter { $0.note?.isEmpty != false }
	}
	
	private func notesSection(title: String, friends: [XMPPFriend]) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			Text(title)
				.font(.subheadline.weight(.medium).monospacedDigit())
				.foregroundStyle(.secondary)
				.padding(.horizontal, 4)
			
			LazyVStack(spacing: 0) {
				ForEach(Array(friends.enumerated()), id: \.element.id) { index, friend in
					Button {
						selectedFriend = friend
					} label: {
						HStack(spacing: 12) {
							if let cardID = friend.playerCardID {
								PlayerCardImage.small(cardID)
									.frame(width: 40, height: 40)
									.background(Color.tertiaryGroupedBackground)
									.clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
							} else {
								ZStack {
									RoundedRectangle(cornerRadius: 9, style: .continuous)
										.fill(Color.tertiaryGroupedBackground)
										.frame(width: 40, height: 40)
									Image(systemName: "person.fill")
										.font(.subheadline)
										.foregroundStyle(.secondary)
								}
							}
							
							VStack(alignment: .leading, spacing: 3) {
								HStack(spacing: 0) {
									Text(AppSettings.isStreamerModeEnabled ? "•••••" : (friend.gameName.isEmpty ? friend.jid : friend.gameName))
										.font(.subheadline.weight(.semibold))
										.foregroundStyle(.primary)
										.lineLimit(1)
									if AppSettings.isStreamerModeEnabled {
										Text(verbatim: "#••••")
											.font(.caption)
											.foregroundStyle(.secondary)
											.lineLimit(1)
									} else if !friend.tagLine.isEmpty {
										Text("#\(friend.tagLine)")
											.font(.caption)
											.foregroundStyle(.secondary)
											.lineLimit(1)
									}
								}
								
								if let note = friend.note, !note.isEmpty {
									HStack(spacing: 4) {
										Image(systemName: "text.quote")
											.font(.caption2)
											.foregroundStyle(.tint)
										Text(note)
											.font(.caption)
											.foregroundStyle(.secondary)
											.lineLimit(2)
									}
								} else {
									Text("Tap to add note")
										.font(.caption)
										.foregroundStyle(.tertiary)
								}
							}
							
							Spacer()
							
							Image(systemName: friend.note?.isEmpty == false ? "pencil" : "plus.circle")
								.font(.subheadline)
								.foregroundStyle(.tint)
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 11)
						.contentShape(Rectangle())
					}
					.buttonStyle(.tactileRow)
					
					if index < friends.count - 1 {
						Divider().opacity(Double(0.22)).padding(.leading, 66)
					}
				}
			}
			.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
			.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
}
