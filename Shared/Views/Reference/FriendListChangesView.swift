import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct FriendListChangesEntryCard: View {
	@ObservedObject var feed: FriendChangesFeedModel
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		HStack(spacing: 12) {
			ZStack {
				Circle()
					.fill(.tint).opacity(Double(0.16))
					.frame(width: 34, height: 34)
				Image(systemName: "person.badge.clock")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.tint)
			}
			
			VStack(alignment: .leading, spacing: 2) {
				Text("Friend List Changes")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				
				Text(subtitleText)
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			
			Spacer(minLength: 8)
			
			if feed.total30d > 0 {
				Text("\(feed.total30d)")
					.font(.caption2.weight(.bold).monospacedDigit())
					.foregroundStyle(.tint)
					.padding(.horizontal, 7)
					.padding(.vertical, 3)
					.background { Capsule().fill(.tint).opacity(Double(0.16)) }
			}
			
			Image(systemName: "chevron.right")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 12)
		.background(
			Color.secondaryGroupedBackground,
			in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
		)
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
		.contentShape(RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous))
	}
	
	private var subtitleText: String {
		if feed.total30d > 0 {
			var parts: [String] = []
			if feed.left30d > 0 { parts.append(String(localized: "\(feed.left30d) left")) }
			if feed.accepted30d > 0 { parts.append(String(localized: "\(feed.accepted30d) accepted")) }
			if feed.noLongerPending30d > 0 { parts.append(String(localized: "\(feed.noLongerPending30d) no longer pending")) }
			return String(localized: "\(parts.joined(separator: " · ")) (30d)")
		}
		if feed.outgoingRequestCount > 0 {
			return feed.confirmedFriendCount == 1
				? String(localized: "Watching 1 friend · \(feed.outgoingRequestCount) sent")
				: String(localized: "Watching \(feed.confirmedFriendCount) friends · \(feed.outgoingRequestCount) sent")
		}
		return feed.confirmedFriendCount == 1
			? String(localized: "Watching 1 friend")
			: String(localized: "Watching \(feed.confirmedFriendCount) friends")
	}
}

struct FriendListChangesView: View {
	@ObservedObject var feed: FriendChangesFeedModel
	let onRefresh: (() async -> Void)?
	let onClear: (() -> Void)?
	
	@Environment(\.colorScheme) private var colorScheme
	
	private enum EventFilter: String, CaseIterable, Identifiable {
		case all
		case removedFriend
		case acceptedRequest
		case requestNoLongerPending
		case addedFriend
		
		var id: String { rawValue }
		
		var title: String {
			switch self {
			case .all: return String(localized: "All Changes")
			case .removedFriend: return String(localized: "Left")
			case .acceptedRequest: return String(localized: "Accepted")
			case .requestNoLongerPending: return String(localized: "No Longer Pending")
			case .addedFriend: return String(localized: "Added")
			}
		}
		
		func matches(_ kind: FriendChangeKind) -> Bool {
			switch self {
			case .all: return true
			case .removedFriend: return kind == .removedFriend
			case .acceptedRequest: return kind == .acceptedRequest
			case .requestNoLongerPending: return kind == .requestNoLongerPending
			case .addedFriend: return kind == .addedFriend
			}
		}
	}
	
	private struct GroupingKey: Equatable {
		var revision: Int
		var filter: EventFilter
	}
	
	private struct EventSection: Identifiable {
		var id: String { title }
		var title: String
		var events: [FriendListChangeEvent]
	}
	
	@State private var selectedFilter: EventFilter = .all
	@State private var cachedSections: [EventSection] = []
	@State private var showingClearAlert = false
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 18) {
				headerSection
				
				summaryCard
				
				if feed.events.isEmpty {
					emptyStateCard(
						title: "No Friend List Changes Yet",
						message: "When someone leaves your friend list or responds to your friend request, it will appear here automatically.",
						showResetFilter: false
					)
				} else if cachedSections.isEmpty {
					emptyStateCard(
						title: "No Matching Changes",
						message: "No recorded friend list changes match the selected filter.",
						showResetFilter: true
					)
				} else {
					ForEach(cachedSections) { section in
						VStack(alignment: .leading, spacing: 8) {
							Text(section.title)
								.font(.headline.weight(.bold))
								.padding(.horizontal, 4)
							
							LazyVStack(spacing: 0) {
								let lastID = section.events.last?.id
								ForEach(section.events) { event in
									FriendChangeEventRow(event: event, showDivider: event.id != lastID)
								}
							}
							.background(
								Color.secondaryGroupedBackground,
								in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
							)
							.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
						}
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Friend List Changes")
		.navigationBarTitleDisplayMode(.inline)
		.refreshable {
			await onRefresh?()
		}
		.toolbar {
			ToolbarItemGroup(placement: .navigationBarTrailing) {
				if feed.isRefreshing {
					ProgressView()
						.controlSize(.small)
				} else if let onRefresh {
					AsyncButton {
						await onRefresh()
					} label: {
						Image(systemName: "arrow.clockwise")
					}
				}
				
				Menu {
					Picker("Filter", selection: $selectedFilter) {
						ForEach(EventFilter.allCases) { option in
							Text(option.title).tag(option)
						}
					}
					
					if !feed.events.isEmpty, onClear != nil {
						Divider()
						Button("Clear History", role: .destructive) {
							showingClearAlert = true
						}
					}
				} label: {
					Image(systemName: "ellipsis.circle")
				}
			}
		}
		.alert("Clear Friend List Changes?", isPresented: $showingClearAlert) {
			Button("Clear", role: .destructive) {
				onClear?()
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("Your recorded friend list history on this device will be cleared.")
		}
		.onAppear {
			if cachedSections.isEmpty && !feed.events.isEmpty {
				recomputeSections()
			}
		}
		.task(id: GroupingKey(revision: feed.revision, filter: selectedFilter)) {
			recomputeSections()
		}
	}
	
	private var headerSection: some View {
		VStack(alignment: .leading, spacing: 6) {
			Text("Friend List Changes")
				.font(.title2.bold())
			Text("Get a quiet heads-up when someone leaves your friend list or answers your friend request — Recon Bolt keeps track automatically while you use the app.")
				.font(.subheadline)
				.foregroundStyle(.secondary)
		}
		.padding(.horizontal, 2)
	}
	
	private var summaryCard: some View {
		return VStack(alignment: .leading, spacing: 14) {
			VStack(alignment: .leading, spacing: 6) {
				(feed.confirmedFriendCount == 1
					? Text("Watching 1 friend")
					: Text("Watching \(feed.confirmedFriendCount) friends"))
					.font(.title2.weight(.bold).monospacedDigit())
				
				RelativeCheckedSubtitle(
					outgoingRequestCount: feed.outgoingRequestCount,
					lastSyncedAt: feed.lastSyncedAt
				)
			}
			
			Divider().opacity(Double(0.25))
			
			HStack {
				Text("Last 30 Days")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.secondary)
				Spacer()
				if selectedFilter != .all {
					Button("Show All") {
						withAnimation(.easeInOut(duration: Double(0.18))) {
							selectedFilter = .all
						}
					}
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tint)
					.buttonStyle(.plain)
				}
			}
			
			HStack(alignment: .top, spacing: 12) {
				summaryStatButton(value: feed.left30d, label: "Left", filter: .removedFriend)
				summaryStatButton(value: feed.accepted30d, label: "Accepted", filter: .acceptedRequest)
				summaryStatButton(value: feed.noLongerPending30d, label: "No longer\npending", filter: .requestNoLongerPending)
			}
		}
		.padding(18)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(
			Color.secondaryGroupedBackground,
			in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
		)
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func summaryStatButton(value: Int, label: LocalizedStringKey, filter: EventFilter) -> some View {
		let isSelected = (selectedFilter == filter)
		return Button {
			withAnimation(.easeInOut(duration: Double(0.18))) {
				selectedFilter = isSelected ? .all : filter
			}
		} label: {
			VStack(alignment: .leading, spacing: 4) {
				Text("\(value)")
					.font(.title3.weight(.bold).monospacedDigit())
					.foregroundStyle(isSelected ? Color.accentColor : .primary)
				Text(label)
					.font(.caption)
					.foregroundStyle(isSelected ? Color.accentColor : .secondary)
					.fixedSize(horizontal: false, vertical: true)
			}
			.frame(maxWidth: .infinity, alignment: .leading)
			.padding(.vertical, isSelected ? 6 : 0)
			.padding(.horizontal, isSelected ? 8 : 0)
			.background(
				isSelected ? Color.accentColor.opacity(Double(0.12)) : Color.clear,
				in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
			)
			.overlay {
				if isSelected {
					RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
						.strokeBorder(.tint, lineWidth: 1).opacity(Double(0.4))
				}
			}
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
	}
	
	private func emptyStateCard(title: LocalizedStringKey, message: LocalizedStringKey, showResetFilter: Bool) -> some View {
		VStack(spacing: 10) {
			Image(systemName: "person.badge.clock")
				.font(.system(size: 34, weight: .light))
				.foregroundStyle(.secondary)
			Text(title)
				.font(.headline.weight(.bold))
			Text(message)
				.font(.subheadline)
				.foregroundStyle(.secondary)
				.multilineTextAlignment(.center)
			if showResetFilter {
				Button("Show All") {
					withAnimation(.easeInOut(duration: Double(0.18))) {
						selectedFilter = .all
					}
				}
				.font(.subheadline.weight(.semibold))
				.foregroundStyle(.tint)
				.padding(.top, 2)
			}
		}
		.frame(maxWidth: .infinity)
		.padding(24)
		.background(
			Color.secondaryGroupedBackground,
			in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
		)
		.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func recomputeSections() {
		let cal = Calendar.current
		let now = Date()
		var thisWeek: [FriendListChangeEvent] = []
		var thisMonth: [FriendListChangeEvent] = []
		var earlier: [FriendListChangeEvent] = []
		
		for event in feed.events where selectedFilter.matches(event.kind) {
			if cal.isDate(event.timestamp, equalTo: now, toGranularity: .weekOfYear) {
				thisWeek.append(event)
			} else if cal.isDate(event.timestamp, equalTo: now, toGranularity: .month) {
				thisMonth.append(event)
			} else {
				earlier.append(event)
			}
		}
		
		var sections: [EventSection] = []
		if !thisWeek.isEmpty { sections.append(EventSection(title: String(localized: "This Week"), events: thisWeek)) }
		if !thisMonth.isEmpty { sections.append(EventSection(title: String(localized: "This Month"), events: thisMonth)) }
		if !earlier.isEmpty { sections.append(EventSection(title: String(localized: "Earlier"), events: earlier)) }
		cachedSections = sections
	}
}

private struct RelativeCheckedSubtitle: View {
	let outgoingRequestCount: Int
	let lastSyncedAt: Date?
	
	@MainActor
	private static let relativeFormatter: RelativeDateTimeFormatter = {
		let formatter = RelativeDateTimeFormatter()
		formatter.unitsStyle = .full
		return formatter
	}()
	
	var body: some View {
		TimelineView(.periodic(from: .now, by: Double(60))) { context in
			let checkedText: String = {
				guard let lastSyncedAt else { return String(localized: "just now") }
				return Self.relativeFormatter.localizedString(for: lastSyncedAt, relativeTo: context.date)
			}()
			(outgoingRequestCount == 1
				? Text("and 1 friend request you sent · Checked \(checkedText)")
				: Text("and \(outgoingRequestCount) friend requests you sent · Checked \(checkedText)"))
				.font(.subheadline)
				.foregroundStyle(.secondary)
		}
	}
}

private struct FriendChangeEventRow: View {
	let event: FriendListChangeEvent
	let showDivider: Bool
	
	@MainActor
	private static let relativeFormatter: RelativeDateTimeFormatter = {
		let formatter = RelativeDateTimeFormatter()
		formatter.unitsStyle = .full
		return formatter
	}()
	
	var body: some View {
		VStack(spacing: 0) {
			if let userID = event.resolvedUserID {
				NavigationLink {
					MatchListView(userID: userID)
				} label: {
					rowContent(hasLink: true)
				}
				.buttonStyle(.plain)
			} else {
				rowContent(hasLink: false)
			}
			
			if showDivider {
				Divider()
					.opacity(Double(0.22))
					.padding(.leading, 62)
			}
		}
	}
	
	private func rowContent(hasLink: Bool) -> some View {
		HStack(spacing: 12) {
			ZStack {
				Circle()
					.fill(iconColor.opacity(Double(iconBackgroundOpacity)))
					.frame(width: 36, height: 36)
				Image(systemName: iconName)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(iconColor)
			}
			
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 0) {
					if AppSettings.isStreamerModeEnabled {
						Text(verbatim: "•••••")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						Text(verbatim: "#••••")
							.font(.subheadline)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					} else {
						Text(event.gameName.isEmpty ? event.jid : event.gameName)
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.primary)
							.lineLimit(1)
						if !event.tagLine.isEmpty {
							Text("#\(event.tagLine)")
								.font(.subheadline)
								.foregroundStyle(.secondary)
								.lineLimit(1)
						}
					}
				}
				
				Text(subtitleText)
					.font(.caption)
					.foregroundStyle(.secondary)
				
				Text(Self.relativeFormatter.localizedString(for: event.timestamp, relativeTo: .now))
					.font(.caption2.monospacedDigit())
					.foregroundStyle(.secondary.opacity(Double(0.85)))
			}
			
			Spacer()
			
			if hasLink {
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
			}
		}
		.padding(14)
		.contentShape(Rectangle())
	}
	
	private var iconName: String {
		switch event.kind {
		case .acceptedRequest: return "person.badge.checkmark"
		case .removedFriend: return "person.fill.badge.minus"
		case .requestNoLongerPending: return "person.fill.xmark"
		case .addedFriend: return "person.fill.badge.plus"
		}
	}
	
	private var iconColor: Color {
		switch event.kind {
		case .acceptedRequest: return .valorantPositive
		case .removedFriend: return .valorantRed
		case .requestNoLongerPending: return .secondary
		case .addedFriend: return Color.accentColor
		}
	}
	
	private var iconBackgroundOpacity: Double {
		switch event.kind {
		case .acceptedRequest: return Double(0.20)
		case .removedFriend: return Double(0.16)
		case .requestNoLongerPending: return Double(0.18)
		case .addedFriend: return Double(0.18)
		}
	}
	
	private var subtitleText: String {
		switch event.kind {
		case .acceptedRequest: return String(localized: "Accepted your friend request")
		case .removedFriend: return String(localized: "No longer on your friend list")
		case .requestNoLongerPending: return String(localized: "Friend request no longer pending")
		case .addedFriend: return String(localized: "Added to your friend list")
		}
	}
}
