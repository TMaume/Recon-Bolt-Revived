import SwiftUI
import ValorantAPI

struct LoadoutDetailsView: View {
	var fetchedLoadout: Loadout
	@State private var loadout: UpdatableLoadout
	var inventory: Inventory
	
	@LocalData private var summary: CareerSummary?
	@LocalData private var user: User?
	@LocalData private var identity: Player.Identity?
	@Environment(\.favoritesManagerRef) private var favoritesManager
	@Environment(\.valorantLoad) private var load
	@Environment(\.assets) private var assets
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var privacyExpanded = false
	@State private var showingRandomizeDialog = false
	@State private var activeShareCard: LoadoutShareCardKind?
	@State private var activePresetSheet: PresetSheetKind?
	
	private enum PresetSheetKind: Identifiable {
		case loadout
		case favorites
		var id: Self { self }
	}
	@State private var isRandomizing = false
	@State private var actRankHiddenOverride: Bool?
	@State private var actRankToggleGeneration: UInt64 = 0
	@State private var fetchedAccountLevel: Int?
	@State private var mutationQueue = LoadoutMutationQueue()
	
	init(loadout: Loadout, inventory: Inventory) {
		self.fetchedLoadout = loadout
		self._loadout = State(initialValue: .init(loadout))
		self.inventory = inventory
		self._summary = LocalData(id: loadout.subject)
		self._user = LocalData(id: loadout.subject)
		self._identity = LocalData(id: loadout.subject)
	}
	
	private var resolvedAccountLevel: Int {
		max(identity?.accountLevel ?? 0, fetchedAccountLevel ?? 0)
	}
	
	var body: some View {
		let loadoutBinding = Binding { loadout } set: { newLoadout in
			loadout = newLoadout
			mutationQueue.enqueue(newLoadout, load: load) { serverLoadout, committedRev in
				if mutationQueue.revision == committedRev {
					loadout = serverLoadout
				}
			}
		}
		
		VStack(spacing: 14) {
			cardSection(loadoutBinding)
			
			// Block 1: Title, Level Border, Weapon Loadout & Privacy Settings
			LoadoutBlockCard {
				changeTitleRow(loadoutBinding)
				
				Divider()
					.padding(.leading, 50)
				
				levelBorderRow(loadoutBinding)
				
				Divider()
					.padding(.leading, 50)
				
				weaponLoadoutRow(loadoutBinding)
				
				Divider()
					.padding(.leading, 50)
				
				privacySettingsSection(loadoutBinding)
			}
			
			// Block 2: Presets & Randomize
			LoadoutBlockCard {
				Button {
					activePresetSheet = .loadout
				} label: {
					LoadoutActionRow(icon: "square.stack.3d.up.fill", title: "Loadout Presets")
				}
				.buttonStyle(.tactileRow)
				
				Divider()
					.padding(.leading, 50)
				
				Button {
					activePresetSheet = .favorites
				} label: {
					LoadoutActionRow(icon: "star.square.on.square.fill", title: "Favorites Presets")
				}
				.buttonStyle(.tactileRow)
				
				Divider()
					.padding(.leading, 50)
				
				Button {
					showingRandomizeDialog = true
				} label: {
					LoadoutActionRow(
						icon: "dice.fill",
						title: isRandomizing ? "Randomizing..." : "Randomize",
						showChevron: false
					) {
						if isRandomizing {
							ProgressView()
								.controlSize(.small)
						}
					}
				}
				.buttonStyle(.tactileRow)
				.disabled(isRandomizing)
			}
			
			// Block 3: Standalone Share menu
			LoadoutBlockCard {
				Menu {
					Button {
						activeShareCard = .profile
					} label: {
						Label("Profile Card", systemImage: "person.text.rectangle")
					}
					
					Button {
						activeShareCard = .loadout
					} label: {
						Label("Loadout Card", systemImage: "scope")
					}
					
					Button {
						activeShareCard = .collection
					} label: {
						Label("Collection Card", systemImage: "square.grid.2x2")
					}
				} label: {
					LoadoutActionRow(icon: "square.and.arrow.up", title: "Share", showChevron: false)
				}
				.buttonStyle(.tactileRow)
			}
			.padding(.top, 4)
			
			Divider()
				.padding(.vertical, 2)
			
			VStack(spacing: 10) {
				HStack {
					Text("Expressions")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.secondary)
					Spacer()
					Text("Tap a slot to change")
						.font(.caption)
						.foregroundStyle(.tertiary)
				}
				.padding(.horizontal, 4)
				
				SprayWheelView(expressions: loadoutBinding.expressions, inventory: inventory)
					.padding(.vertical, 4)
			}
		}
		.padding(14)
		.withLocalData($summary, id: loadout.subject)
		.withLocalData($user, id: loadout.subject)
		.withLocalData($identity, id: loadout.subject)
		.onChange(of: fetchedLoadout) { newFetched in
			if !mutationQueue.hasPendingMutation {
				loadout = .init(newFetched)
			}
		}
		.task(id: loadout.subject) {
			await load { client in
				await favoritesManager?.refreshIfNeeded(using: client)
				if resolvedAccountLevel == 0, client.userID == loadout.subject {
					fetchedAccountLevel = try? await client.getAccountLevel()
				}
			}
		}
		.confirmationDialog(
			"Randomize Loadout",
			isPresented: $showingRandomizeDialog,
			titleVisibility: .visible
		) {
			Button("All Owned Items") {
				randomize(favoritesOnly: false)
			}
			Button("Favorites Only") {
				randomize(favoritesOnly: true)
			}
			Button("Cancel", role: .cancel) {}
		} message: {
			Text("Replaces your equipped card, title, weapon skins, and expressions.")
		}
		.sheet(item: $activePresetSheet) { kind in
			NavigationStack {
				switch kind {
				case .loadout:
					LoadoutPresetsView(loadout: loadoutBinding, inventory: inventory)
				case .favorites:
					FavoritesPresetsView(
						accountID: loadout.subject,
						equippedCardID: loadout.identity.card,
						inventory: inventory
					)
				}
			}
		}
		.sheet(item: $activeShareCard) { kind in
			switch kind {
			case .profile:
				ShareProfileCardSheet(
					user: user,
					cardID: loadout.identity.card,
					titleID: loadout.identity.title,
					accountLevel: resolvedAccountLevel,
					summary: summary
				)
			case .loadout:
				ShareLoadoutCardSheet(loadout: loadout, user: user)
			case .collection:
				ShareCollectionCardSheet(inventory: inventory, user: user)
			}
		}
	}
	
	private func cardSection(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		NavigationLink {
			PlayerCardPicker(selection: loadoutBinding.identity.card, inventory: inventory)
		} label: {
			ZStack(alignment: .bottomTrailing) {
				PlayerCardImage.wide(loadout.identity.card)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
					.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
				
				Image(systemName: "pencil")
					.font(.system(size: 14, weight: .bold))
					.foregroundStyle(.white)
					.frame(width: 30, height: 30)
					.background(Color.black.opacity(0.65), in: Circle())
					.padding(8)
			}
		}
		.buttonStyle(.tactileRow)
	}
	
	private func changeTitleRow(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		NavigationLink {
			PlayerTitlePicker(selection: loadoutBinding.identity.title, inventory: inventory)
		} label: {
			LoadoutActionRow(
				icon: "pencil.line",
				title: "Change Title",
				trailing: {
					PlayerTitleLabel(titleID: loadout.identity.title)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			)
		}
		.buttonStyle(.tactileRow)
	}
	
	private func levelBorderRow(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		let borderID = loadout.identity.levelBorder
		let label: String = borderID.isPseudoNull
			? "Automatic"
			: (assets?.levelBorders[borderID]?.displayName ?? "Custom")
		
		return NavigationLink {
			LevelBorderPicker(
				selection: loadoutBinding.identity.levelBorder,
				cardID: loadout.identity.card,
				accountLevel: resolvedAccountLevel
			)
		} label: {
			LoadoutActionRow(
				icon: "seal.fill",
				title: "Level Border",
				trailing: {
					Text(label)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			)
		}
		.buttonStyle(.tactileRow)
	}
	
	private func weaponLoadoutRow(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		NavigationLink {
			WeaponLoadoutView(loadout: loadoutBinding, inventory: inventory)
		} label: {
			LoadoutActionRow(icon: "scope", title: "Weapon Loadout")
		}
		.buttonStyle(.tactileRow)
	}
	
	private func privacySettingsSection(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		VStack(spacing: 0) {
			Button {
				withAnimation(.easeInOut(duration: 0.2)) {
					privacyExpanded.toggle()
				}
			} label: {
				HStack(spacing: 12) {
					Image(systemName: "hand.raised.fill")
						.foregroundStyle(Color.accentColor)
						.frame(width: 24)
					Text("Privacy Settings")
						.font(.body.weight(.medium))
					Spacer()
					Image(systemName: privacyExpanded ? "chevron.up" : "chevron.down")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.secondary)
				}
				.padding(.horizontal, 14)
				.padding(.vertical, 13)
				.contentShape(Rectangle())
			}
			.buttonStyle(.tactileRow)
			
			if privacyExpanded {
				VStack(spacing: 12) {
					privacyToggleRow(
						title: "Incognito",
						subtitle: "Hides your name from players outside your party.",
						isOn: loadoutBinding.isIncognito
					)
					
					privacyToggleRow(
						title: "Hide Account Level",
						subtitle: "Hides your account level from other players.",
						isOn: loadoutBinding.identity.isLevelHidden
					)
					
					privacyToggleRow(
						title: "Hide Previous Act Rank",
						subtitle: "Hides your previous act rank from your player card.",
						isOn: Binding(
							get: { actRankHiddenOverride ?? summary?.isActRankBadgeHidden ?? false },
							set: { newValue in
								actRankToggleGeneration &+= 1
								let gen = actRankToggleGeneration
								actRankHiddenOverride = newValue
								Task {
									await load { client in
										try await client.setActRankBadgeHidden(newValue)
										try await client.fetchCareerSummary(for: loadout.subject, forceFetch: true)
									}
									if gen == actRankToggleGeneration {
										actRankHiddenOverride = nil
									}
								}
							}
						)
					)
				}
				.padding(12)
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				.padding(.horizontal, 12)
				.padding(.bottom, 12)
			}
		}
	}
	
	private func privacyToggleRow(title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
		Toggle(isOn: isOn) {
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.subheadline.weight(.medium))
				Text(subtitle)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
		.tint(Color.accentColor)
	}
	
	private func randomize(favoritesOnly: Bool) {
		guard let assets, !isRandomizing else { return }
		isRandomizing = true
		Task {
			defer { isRandomizing = false }
			var generated: UpdatableLoadout?
			if favoritesOnly {
				await load { client in
					let favs: Favorites?
					if let cached = favoritesManager?.favorites(for: client.userID) {
						favs = cached
					} else {
						await favoritesManager?.refreshIfNeeded(using: client)
						if let refreshed = favoritesManager?.favorites(for: client.userID) {
							favs = refreshed
						} else {
							favs = try? await client.getFavorites()
						}
					}
					generated = LoadoutPresetManager.randomizedLoadout(
						from: loadout,
						inventory: inventory,
						assets: assets,
						favorites: favs
					)
				}
			} else {
				generated = LoadoutPresetManager.randomizedLoadout(
					from: loadout,
					inventory: inventory,
					assets: assets,
					favorites: nil
				)
			}
			guard let randomized = generated else { return }
			loadout = randomized
			mutationQueue.enqueue(randomized, load: load) { serverLoadout, committedRev in
				if mutationQueue.revision == committedRev {
					loadout = serverLoadout
				}
			}
		}
	}
}

@MainActor
private final class LoadoutMutationQueue {
	private(set) var revision: UInt64 = 0
	private var pendingLoadout: UpdatableLoadout?
	private var workerTask: Task<Void, Never>?
	
	var hasPendingMutation: Bool {
		pendingLoadout != nil || workerTask != nil
	}
	
	func enqueue(
		_ updated: UpdatableLoadout,
		load: @escaping ValorantLoadFunction,
		onCommitted: @escaping @MainActor (UpdatableLoadout, UInt64) -> Void
	) {
		revision &+= 1
		pendingLoadout = updated
		guard workerTask == nil else { return }
		
		workerTask = Task { @MainActor [weak self] in
			guard let self else { return }
			defer { self.workerTask = nil }
			while let next = self.pendingLoadout, !Task.isCancelled {
				self.pendingLoadout = nil
				let targetRev = self.revision
				await load { client in
					let server = try await client.updateLoadout(to: .init(next))
					onCommitted(.init(server), targetRev)
				}
			}
		}
	}
}

private struct LoadoutBlockCard<Content: View>: View {
	@Environment(\.colorScheme) private var colorScheme
	@ViewBuilder var content: Content
	
	var body: some View {
		VStack(spacing: 0) {
			content
		}
		.background(
			Color.tertiaryGroupedBackground,
			in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous)
		)
		.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
	}
}

private struct LoadoutActionRow<Trailing: View>: View {
	var icon: String
	var title: LocalizedStringKey
	var showChevron = true
	@ViewBuilder var trailing: () -> Trailing
	
	init(
		icon: String,
		title: LocalizedStringKey,
		showChevron: Bool = true,
		@ViewBuilder trailing: @escaping () -> Trailing = { EmptyView() }
	) {
		self.icon = icon
		self.title = title
		self.showChevron = showChevron
		self.trailing = trailing
	}
	
	var body: some View {
		HStack(spacing: 12) {
			Image(systemName: icon)
				.foregroundStyle(Color.accentColor)
				.frame(width: 24)
			Text(title)
				.font(.body.weight(.medium))
				.layoutPriority(1)
			Spacer()
			trailing()
			if showChevron {
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
			}
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 13)
		.contentShape(Rectangle())
	}
}

#if DEBUG
struct LoadoutDetailsView_Previews: PreviewProvider {
	static var previews: some View {
		ScrollView {
			RefreshableBox(title: "Loadout", isExpanded: .constant(true)) {
				LoadoutDetailsView(loadout: PreviewData.loadout, inventory: PreviewData.inventory)
			} refresh: { _ in }
				.forPreviews()
		}
		.environmentObject(LoadoutPresetManager())
		.environmentObject(FavoritesManager())
		.navigationTitle("Loadout")
		.withToolbar()
	}
}
#endif
