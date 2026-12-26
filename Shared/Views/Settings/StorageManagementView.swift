import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct StorageManagementView: View {
	@ObservedObject var manager: StorageManager
	@ObservedObject var accountManager: AccountManager
	
	var body: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 20) {
				SettingsHeroCard(
					icon: "internaldrive.fill",
					title: "Local Storage",
					subtitle: "Inspect cached match lists, details, and player identities stored on device."
				)
				
				SettingsCard {
					LabeledSpace("Total Space Used", bytes: try? manager.totalBytes?.get())
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
				}
				
				MatchListsSection(
					accountManager: accountManager,
					onStorageChanged: { manager.refresh() }
				)
				
				VStack(alignment: .leading, spacing: 8) {
					SettingsSectionHeader("By Kind")
					SettingsCard {
						FolderOverview(
							title: "Match Lists",
							rootFolder: LocalDataProvider.shared.matchListManager.folderURL
						)
						SettingsRowDivider(leadingInset: 16)
						FolderOverview(
							title: "Match Details",
							rootFolder: LocalDataProvider.shared.matchDetailsManager.folderURL
						)
						SettingsRowDivider(leadingInset: 16)
						FolderOverview(
							title: "Career Summaries",
							rootFolder: LocalDataProvider.shared.careerSummaryManager.folderURL,
							clear: { try await LocalDataProvider.shared.careerSummaryManager.clearOut() },
							onCleared: { manager.refresh() }
						)
						SettingsRowDivider(leadingInset: 16)
						FolderOverview(
							title: "Users",
							rootFolder: LocalDataProvider.shared.userManager.folderURL,
							clear: { try await LocalDataProvider.shared.userManager.clearOut() },
							onCleared: { manager.refresh() }
						)
						SettingsRowDivider(leadingInset: 16)
						FolderOverview(
							title: "Identities",
							rootFolder: LocalDataProvider.shared.playerIdentityManager.folderURL,
							clear: { try await LocalDataProvider.shared.playerIdentityManager.clearOut() },
							onCleared: { manager.refresh() }
						)
					}
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Manage Local Storage")
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private struct MatchListsSection: View {
		@State var totalBytes: Int64?
		@State var byAccount: [User.ID: Int64]?
		@State var unaccountedFor: (matches: Set<Match.ID>, bytes: Int64)?
		@State var isConfirmingDelete = false
		
		@ObservedObject var accountManager: AccountManager
		var onStorageChanged: () -> Void = {}
		@EnvironmentObject var bookmarkList: BookmarkList
		
		@Environment(\.loadWithErrorAlerts) private var load
		
		var body: some View {
			VStack(alignment: .leading, spacing: 8) {
				SettingsSectionHeader("Matches")
				
				SettingsCard {
					LabeledSpace("Total", bytes: totalBytes)
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
					
					ForEach(accountManager.storedAccounts, id: \.self) { (account: User.ID) in
						SettingsRowDivider(leadingInset: 16)
						LabeledSpace(bytes: byAccount?[account, default: 0]) {
							Image(systemName: "person.crop.circle")
								.foregroundStyle(.tint)
							UserLabel(userID: account)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
					}
					
					ForEach(bookmarkList.bookmarks, id: \.self) { bookmark in
						SettingsRowDivider(leadingInset: 16)
						LabeledSpace(bytes: byAccount?[bookmark.user, default: 0]) {
							Image(systemName: "bookmark")
								.foregroundStyle(.tint)
							UserLabel(userID: bookmark.user)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
					}
					
					SettingsRowDivider(leadingInset: 16)
					
					LabeledSpace(
						unaccountedFor.map {
							Text("\($0.matches.count) from other players", comment: "Storage Management")
						} ?? Text("Other Players", comment: "Storage Management"),
						bytes: unaccountedFor?.bytes
					)
					.padding(.horizontal, 16)
					.padding(.vertical, 14)
					
					if let (matches, bytes) = unaccountedFor {
						SettingsRowDivider(leadingInset: 16)
						
						Button(role: .destructive) {
							isConfirmingDelete = true
						} label: {
							HStack(spacing: 12) {
								Image(systemName: "trash")
									.font(.system(size: 16, weight: .semibold))
									.foregroundStyle(Color.valorantRed)
								Text("Free up these \(bytes, format: .byteCount(style: .file))", comment: "Storage Management: button to free up a certain amount of space")
									.foregroundStyle(Color.valorantRed)
								Spacer()
							}
							.padding(.horizontal, 16)
							.padding(.vertical, 14)
							.contentShape(Rectangle())
						}
						.buttonStyle(.reconCardPress)
						.confirmationDialog(
							Text("Confirm Delete", comment: "Storage Management: title for alert to confirm deleting some matches"),
							isPresented: $isConfirmingDelete
						) {
							Button(role: .destructive) {
								Task {
									await load(errorTitle: "Could not free up space!") {
										try await LocalDataProvider.shared.matchDetailsManager.clearOut(idFilter: matches)
										try await computeTotals()
										onStorageChanged()
									}
								}
							} label: {
								Text("Delete \(matches.count) Matches", comment: "Storage Management: button to confirm deleting some matches")
							}
						}
					}
				}
			}
			.detachedTask {
				await load(errorTitle: "Could not determine used storage!") {
					try await computeTotals()
				}
			}
		}
		
		nonisolated func computeTotals() async throws {
			let listManager = LocalDataProvider.shared.matchListManager
			let matchManager = LocalDataProvider.shared.matchDetailsManager
			let total = try recursiveSize(ofDirectory: matchManager.folderURL)
			guard !Task.isCancelled else { return }
			
			let knownAccounts = await accountManager.storedAccounts + bookmarkList.bookmarks.lazy.map(\.user)
			let matchLists = await listManager.cachedObjects(for: knownAccounts)
			let knownMatches = matchLists.lazy.flatMap(\.matches).map(\.id)
			let usageByMatch = try await matchManager.diskUsage(for: knownMatches)
			guard !Task.isCancelled else { return }
			let byAccount: [User.ID: Int64] = .init(uniqueKeysWithValues: matchLists.lazy.map {
				($0.userID, $0.matches
					.lazy
					.compactMap { usageByMatch.tally[$0.id] }
					.reduce(0 as Int64, +))
			})
			
			await MainActor.run {
				self.totalBytes = total
				self.unaccountedFor = (usageByMatch.unknownIDs, usageByMatch.unaccountedFor)
				self.byAccount = byAccount
			}
		}
	}
	
	private struct FolderOverview: View {
		var title: LocalizedStringKey
		var rootFolder: URL
		var clear: (() async throws -> Void)?
		var onCleared: () -> Void = {}
		
		@State var total: Result<Int64, Error>?
		@State private var isConfirmingClear = false
		@State private var isClearing = false
		
		@Environment(\.loadWithErrorAlerts) private var load
		
		var body: some View {
			let bytes = try? total?.get()
			HStack(spacing: 12) {
				LabeledSpace(title, bytes: bytes)
				
				if clear != nil {
					Button(role: .destructive) {
						isConfirmingClear = true
					} label: {
						Group {
							if isClearing {
								ProgressView()
									.controlSize(.mini)
							} else {
								Image(systemName: "trash")
									.font(.subheadline.weight(.semibold))
									.foregroundStyle(Color.valorantRed)
							}
						}
						.frame(width: 30, height: 30)
						.background(Color.valorantRed.opacity(Double(0.12)), in: Circle())
					}
					.buttonStyle(.reconCardPress)
					.disabled(bytes == 0 || bytes == nil || isClearing)
					.opacity((bytes == 0 || bytes == nil) ? Double(0.35) : 1)
					.accessibilityLabel(Text("Clear All", comment: "Storage Management: button to delete all entries of a certain kind"))
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 14)
			.detachedTask { total = tryRecursiveSize(ofDirectory: rootFolder) }
			.contextMenu {
				if clear != nil {
					Button(role: .destructive) {
						isConfirmingClear = true
					} label: {
						Label(String(localized: "Clear All", comment: "Storage Management: button to delete all entries of a certain kind"), systemImage: "trash")
					}
					.disabled(bytes == 0 || bytes == nil || isClearing)
				}
			}
			.confirmationDialog(
				Text("Clear All Cached Data?", comment: "Storage Management: confirmation dialog title"),
				isPresented: $isConfirmingClear,
				titleVisibility: .visible
			) {
				Button(role: .destructive) {
					performClear()
				} label: {
					Text("Clear All", comment: "Storage Management: button to delete all entries of a certain kind")
				}
			} message: {
				if let bytes, bytes > 0 {
					Text("This will remove \(bytes, format: .byteCount(style: .file)) of cached data from this device.")
				} else {
					Text("This will remove all cached data in this category from this device.")
				}
			}
		}
		
		private func performClear() {
			guard let clear, !isClearing else { return }
			Task {
				isClearing = true
				defer { isClearing = false }
				await load(errorTitle: "Could not delete files!") {
					try await clear()
					total = tryRecursiveSize(ofDirectory: rootFolder)
					onCleared()
				}
			}
		}
	}
}

extension View {
	func detachedTask(priority: TaskPriority = .userInitiated, operation: @escaping @Sendable () async -> Void) -> some View {
		task(priority: priority) { // start with the specified priority too
			let task = Task.detached(priority: priority, operation: operation) // detach to not block main queue with long-running ops
			await withTaskCancellationHandler {
				await task.value
			} onCancel: {
				task.cancel()
			}
		}
	}
}

@MainActor
private struct LabeledSpace<Label: View>: View {
	let bytes: Int64?
	@ViewBuilder var label: Label
	
	var body: some View {
		HStack {
			label
			Spacer()
			if let bytes {
				Text(bytes, format: .byteCount(style: .file))
					.foregroundStyle(bytes == 0 ? .tertiary : .secondary)
					.monospacedDigit()
			} else {
				ProgressView()
			}
		}
	}
}

extension LabeledSpace where Label == Text {
	init(_ title: LocalizedStringKey, bytes: Int64?) {
		self.init(Text(title), bytes: bytes)
	}
	
	init(_ title: Text, bytes: Int64?) {
		self.init(bytes: bytes) { title }
	}
}

extension LabeledSpace where Label == UserLabel {
	init(_ userID: User.ID, bytes: Int64?) {
		self.init(bytes: bytes) { UserLabel(userID: userID) }
	}
}

@MainActor
final class StorageManager: ObservableObject {
	@Published private(set) var totalBytes: Result<Int64, Error>?
	private var sizingTask: Task<Void, Never>?
	
	init() {
		refresh()
	}
	
	func refresh() {
		sizingTask?.cancel()
		sizingTask = Task.detached(priority: .userInitiated) { [weak self] in
			let total = tryRecursiveSize(ofDirectory: FolderLocations.localData)
			guard !Task.isCancelled else { return }
			await MainActor.run { [weak self] in
				self?.totalBytes = total
			}
		}
	}
	
	deinit {
		sizingTask?.cancel()
	}
}

private func tryRecursiveSize(ofDirectory root: URL) -> Result<Int64, Error> {
	.init { try recursiveSize(ofDirectory: root) }
}

private func recursiveSize(ofDirectory root: URL) throws -> Int64 {
	guard !isInSwiftUIPreview else { return 12345 }
	
	// rather than lots of little filesystem requests, we'll just do one directory listing and work with that.
	let contents = try FileManager.default.contentsOfDirectory(
		at: root,
		includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey]
	)
	
	return contents
		.lazy
		.map { url -> Int64 in
			guard !Task.isCancelled else { return 0 }
			guard let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey]) else {
				return 0
			}
			if values.isDirectory ?? false {
				return (try? recursiveSize(ofDirectory: url)) ?? 0
			}
			return Int64(values.fileSize ?? 0)
		}
		.reduce(0, +)
}

#if DEBUG
struct StorageManagementView_Previews: PreviewProvider {
	static var previews: some View {
		StorageManagementView(manager: .init(), accountManager: .mocked)
			.withToolbar()
			.environmentObject(BookmarkList(
				bookmarks: PreviewData.pregameInfo.team.players
					.lazy
					.map(\.id)
					.map { .init(user: $0, location: .europe) }
					.suffix(3)
			))
	}
}
#endif
