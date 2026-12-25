import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct LoadoutDetailsView: View {
	var fetchedLoadout: Loadout
	@State private var loadout: UpdatableLoadout
	var inventory: Inventory?
	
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
	
	init(loadout: Loadout, inventory: Inventory?) {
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
		
		VStack(spacing: 16) {
			cardSection(loadoutBinding)
			
			arsenalQuickStrip(loadoutBinding)
			
			// Identity & Privacy Settings
			LoadoutBlockCard {
				changeTitleRow(loadoutBinding)
				
				Divider()
					.padding(.leading, 50)
				
				levelBorderRow(loadoutBinding)
				
				Divider()
					.padding(.leading, 50)
				
				privacySettingsSection(loadoutBinding)
			}
			
			// 2x2 Action Bento Grid: Presets, Favorites, Randomize, Share
			actionBentoGrid
			
			VStack(spacing: 10) {
				ReconSectionHeader("Expressions") {
					Text("Tap a slot to change")
						.font(.caption)
						.foregroundStyle(.tertiary)
				}
				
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
					if let inventory {
						LoadoutPresetsView(loadout: loadoutBinding, inventory: inventory)
					}
				case .favorites:
					if let inventory {
						FavoritesPresetsView(
							accountID: loadout.subject,
							equippedCardID: loadout.identity.card,
							inventory: inventory
						)
					}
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
				if let inventory {
					ShareCollectionCardSheet(inventory: inventory, user: user)
				}
			}
		}
	}
	
	private static let showcaseWeaponIDs: [Weapon.ID] = [.vandal, .phantom, .operator, .melee]
	
	private func arsenalQuickStrip(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		let gridCols = [
			GridItem(.flexible(), spacing: 8),
			GridItem(.flexible(), spacing: 8),
		]
		let availableShowcase = Self.showcaseWeaponIDs.filter { loadout.guns[$0] != nil }
		
		return NavigationLink {
			if let inventory {
				WeaponLoadoutView(loadout: loadoutBinding, inventory: inventory)
			}
		} label: {
			VStack(alignment: .leading, spacing: 12) {
				HStack(spacing: 10) {
					Image(systemName: "scope")
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.tint)
						.frame(width: 28, height: 28)
						.background { RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous).fill(.tint).opacity(Double(0.14)) }
					
					VStack(alignment: .leading, spacing: 1) {
						Text("Weapon Loadout")
							.font(.headline)
							.foregroundStyle(.primary)
						Text("\(loadout.guns.count) equipped weapons")
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					Spacer()
					
					Text("Customize")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tint)
					
					Image(systemName: "chevron.right")
						.font(.caption.weight(.semibold))
						.foregroundStyle(.tertiary)
				}
				
				if !availableShowcase.isEmpty {
					LazyVGrid(columns: gridCols, spacing: 8) {
						ForEach(availableShowcase, id: \.self) { weaponID in
							if let gun = loadout.guns[weaponID] {
								arsenalPreviewTile(gun: gun)
							}
						}
					}
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: .accentColor)
		}
		.buttonStyle(.reconCardPress)
		.disabled(inventory == nil)
	}
	
	@ViewBuilder
	private func arsenalPreviewTile(gun: Loadout.Gun) -> some View {
		let resolved = assets?.resolveSkin(gun.skin.level)
		let weaponName = assets?.weapons[gun.id]?.displayName ?? ""
		let chroma = resolved?.chroma(gun.skin.chroma)
		let icon = chroma?.fullRender ?? chroma?.displayIcon ?? resolved?.displayIcon
		let tierColor = resolved?.skin.contentTierID.flatMap { assets?.contentTiers[$0]?.color?.opaque() }
		
		VStack(alignment: .leading, spacing: 6) {
			HStack {
				Text(weaponName)
					.font(.system(size: 10, weight: .bold))
					.tracking(0.8)
					.textCase(.uppercase)
					.foregroundStyle(.secondary)
					.lineLimit(1)
				Spacer()
			}
			
			if let icon {
				icon.view(bucket: .banner)
					.frame(height: 36)
					.frame(maxWidth: .infinity)
			} else {
				Color.clear.frame(height: 36)
			}
		}
		.padding(10)
		.reconSurface(radius: AppRadius.nested, colorScheme: colorScheme, accentTint: tierColor, isElevated: true)
	}
	
	private var actionBentoGrid: some View {
		let cols = [
			GridItem(.flexible(), spacing: 10),
			GridItem(.flexible(), spacing: 10),
		]
		return LazyVGrid(columns: cols, spacing: 10) {
			Button {
				activePresetSheet = .loadout
			} label: {
				loadoutBentoTile(
					icon: "square.stack.3d.up.fill",
					tint: .accentColor,
					title: "Loadout Presets",
					subtitle: "Full gun sets"
				)
			}
			.buttonStyle(.reconCardPress)
			.disabled(inventory == nil)
			
			Button {
				activePresetSheet = .favorites
			} label: {
				loadoutBentoTile(
					icon: "star.square.on.square.fill",
					tint: .valorantGold,
					title: "Favorites Presets",
					subtitle: "In-game favorites"
				)
			}
			.buttonStyle(.reconCardPress)
			.disabled(inventory == nil)
			
			Button {
				showingRandomizeDialog = true
			} label: {
				loadoutBentoTile(
					icon: "dice.fill",
					tint: .valorantBlue,
					title: isRandomizing ? LocalizedStringKey("Randomizing...") : LocalizedStringKey("Randomize"),
					subtitle: "Shuffle skin pool",
					isLoading: isRandomizing
				)
			}
			.buttonStyle(.reconCardPress)
			.disabled(isRandomizing || inventory == nil)
			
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
				.disabled(inventory == nil)
			} label: {
				loadoutBentoTile(
					icon: "square.and.arrow.up",
					tint: .valorantPositive,
					title: "Share",
					subtitle: "Profile & cards"
				)
			}
			.buttonStyle(.reconCardPress)
		}
	}
	
	private func loadoutBentoTile(
		icon: String,
		tint: Color,
		title: LocalizedStringKey,
		subtitle: LocalizedStringKey,
		isLoading: Bool = false
	) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			HStack {
				Group {
					if isLoading {
						ProgressView()
							.controlSize(.small)
					} else {
						Image(systemName: icon)
							.font(.system(size: 14, weight: .semibold))
							.foregroundStyle(tint)
					}
				}
				.frame(width: 30, height: 30)
				.background(tint.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
				
				Spacer()
				
				Image(systemName: "chevron.right")
					.font(.caption2.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
			
			VStack(alignment: .leading, spacing: 2) {
				Text(title)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				Text(subtitle)
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
		}
		.padding(12)
		.frame(maxWidth: .infinity, alignment: .leading)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private func cardSection(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		NavigationLink {
			if let inventory {
				PlayerCardPicker(selection: loadoutBinding.identity.card, inventory: inventory)
			}
		} label: {
			ZStack(alignment: .bottomTrailing) {
				PlayerCardImage.wide(loadout.identity.card)
					.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
					.cardStroke(AppRadius.compactCard, colorScheme: colorScheme)
				
				Image(systemName: "pencil")
					.font(.system(size: 14, weight: .bold))
					.foregroundStyle(.white)
					.frame(width: 30, height: 30)
					.background(Color.black.opacity(Double(0.65)), in: Circle())
					.padding(8)
					.opacity(inventory == nil ? Double(0.45) : Double(1))
			}
		}
		.buttonStyle(.tactileRow)
		.disabled(inventory == nil)
	}
	
	private func changeTitleRow(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		NavigationLink {
			if let inventory {
				PlayerTitlePicker(selection: loadoutBinding.identity.title, inventory: inventory)
			}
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
		.disabled(inventory == nil)
	}
	
	private func levelBorderRow(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		let borderID = loadout.identity.levelBorder
		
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
					Group {
						if borderID.isPseudoNull {
							Text("Automatic")
						} else if let name = assets?.levelBorders[borderID]?.displayName {
							Text(name)
						} else {
							Text("Custom")
						}
					}
					.foregroundStyle(.secondary)
					.lineLimit(1)
				}
			)
		}
		.buttonStyle(.tactileRow)
	}
	
	private func privacySettingsSection(_ loadoutBinding: Binding<UpdatableLoadout>) -> some View {
		let isIncognito = loadout.isIncognito
		let isLevelHidden = loadout.identity.isLevelHidden
		let isActRankHidden = actRankHiddenOverride ?? summary?.isActRankBadgeHidden ?? false
		
		return VStack(spacing: 0) {
			Button {
				withAnimation(.easeInOut(duration: Double(0.2))) {
					privacyExpanded.toggle()
				}
			} label: {
				HStack(spacing: 12) {
					Image(systemName: "hand.raised.fill")
						.foregroundStyle(.tint)
						.frame(width: 24)
					Text("Privacy Settings")
						.font(.body.weight(.medium))
					Spacer()
					
					if !privacyExpanded && (isIncognito || isLevelHidden || isActRankHidden) {
						HStack(alignment: .center, spacing: 6) {
							if isIncognito {
								SlashedPrivacyIcon {
									Image(systemName: "eye")
										.font(.system(size: 13.5, weight: .medium))
								}
								.foregroundStyle(.secondary)
								.accessibilityLabel("Incognito enabled")
							}
							if isLevelHidden {
								SlashedPrivacyIcon {
									Text("123")
										.font(.system(size: 11.5, weight: .semibold, design: .rounded))
										.monospacedDigit()
								}
								.foregroundStyle(.secondary)
								.accessibilityLabel("Account level hidden")
							}
							if isActRankHidden {
								SlashedPrivacyIcon {
									Image(systemName: "medal")
										.font(.system(size: 13.5, weight: .medium))
								}
								.foregroundStyle(.secondary)
								.accessibilityLabel("Previous Act Rank hidden")
							}
						}
						.transition(.opacity)
					}
					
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
				}
				.padding(12)
				.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				.padding(.horizontal, 12)
				.padding(.bottom, 12)
			}
		}
	}
	
	private func privacyToggleRow(title: LocalizedStringKey, subtitle: LocalizedStringKey, isOn: Binding<Bool>) -> some View {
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
		guard let assets, let inventory, !isRandomizing else { return }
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
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
}

private struct DiagonalSlashShape: Shape {
	var span: CGFloat = 12.5
	
	func path(in rect: CGRect) -> Path {
		let half = span / 2
		var path = Path()
		path.move(to: CGPoint(x: rect.midX - half, y: rect.midY - half))
		path.addLine(to: CGPoint(x: rect.midX + half, y: rect.midY + half))
		return path
	}
}

private struct SlashedPrivacyIcon<Content: View>: View {
	var slashSpan: CGFloat = 12.5
	@ViewBuilder var content: () -> Content
	
	var body: some View {
		content()
			.frame(minWidth: slashSpan + 4, minHeight: 18)
			.overlay {
				DiagonalSlashShape(span: slashSpan)
					.stroke(style: StrokeStyle(lineWidth: 3.1, lineCap: .round))
					.blendMode(.destinationOut)
			}
			.compositingGroup()
			.overlay {
				DiagonalSlashShape(span: slashSpan)
					.stroke(style: StrokeStyle(lineWidth: 1.35, lineCap: .round))
			}
			.fixedSize()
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
				.foregroundStyle(.tint)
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
