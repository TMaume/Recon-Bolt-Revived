import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Profile Studio Gallery Home

struct ProfileStudioView: View {
	let userID: User.ID
	
	@LocalData var user: User?
	@LocalData var identity: Player.Identity?
	@LocalData var summary: CareerSummary?
	
	@StateObject private var store = ProfileStudioStore()
	@StateObject private var crosshairStore = SavedCrosshairStore()
	@EnvironmentObject private var favoritesManager: FavoritesManager
	@Environment(\.assets) private var assets
	@Environment(\.seasons) private var seasons
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var activeDesignID: UUID?
	@State private var renamingDesign: ProfileStudioDesign?
	@State private var renameDraft = ""
	@AppStorage("AppSettings.customAccentColor") private var customAccentColorComponents = ""
	
	private let columns = [
		GridItem(.flexible(), spacing: 12),
		GridItem(.flexible(), spacing: 12),
	]
	
	init(userID: User.ID) {
		self.userID = userID
		self._user = .init(id: userID)
		self._identity = .init(id: userID)
		self._summary = .init(id: userID)
	}
	
	var body: some View {
		Group {
			if store.designs.isEmpty {
				emptyGalleryView
			} else {
				populatedGalleryView
			}
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.background {
			TransparentNavigationLink(isActive: Binding(
				get: { activeDesignID != nil },
				set: { if !$0 { activeDesignID = nil } }
			)) {
				if let id = activeDesignID,
				   let index = store.designs.firstIndex(where: { $0.id == id }) {
					ProfileStudioEditorView(
						userID: userID,
						design: $store.designs[index],
						onCommit: { store.update($0) },
						onDisappearFlush: { store.flushPendingSave() },
						crosshairStore: crosshairStore
					)
				}
			} label: {
				EmptyView()
			}
			.hidden()
		}
		.navigationTitle("Profile Studio")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .topBarTrailing) {
				HStack(spacing: 10) {
					Text("\(store.designs.count)/\(ProfileStudioStore.maxDesigns)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.secondary)
					
					newCardMenu {
						Image(systemName: "plus")
							.font(.subheadline.weight(.bold))
					}
					.disabled(!store.canAddMore)
				}
			}
		}
		.withLocalData($user, id: userID, shouldAutoUpdate: true)
		.withLocalData($identity, id: userID, shouldAutoUpdate: true)
		.withLocalData($summary, id: userID, shouldAutoUpdate: true)
		.alert("Rename Card", isPresented: Binding(
			get: { renamingDesign != nil },
			set: { if !$0 { renamingDesign = nil } }
		)) {
			TextField("Card Name", text: $renameDraft)
			Button("Cancel", role: .cancel) {}
			Button("Save") {
				if let target = renamingDesign {
					store.rename(target.id, to: renameDraft)
				}
			}
		}
	}
	
	// MARK: - Empty State
	
	private var emptyGalleryView: some View {
		ScrollView {
			VStack(spacing: 24) {
				VStack(spacing: 14) {
					ZStack {
						RoundedRectangle(cornerRadius: 22, style: .continuous)
							.fill(Color.accentColor.opacity(Double(0.12)))
							.frame(width: 78, height: 78)
						Image(systemName: "rectangle.stack.badge.plus")
							.font(.system(size: 32, weight: .semibold))
							.foregroundStyle(.tint)
					}
					
					Text("No Custom Cards Yet")
						.font(.title3.weight(.bold))
						.foregroundStyle(.primary)
					
					Text("Create up to 16 unique presentation cards with your favorite skins, full agent artwork, custom badges, crosshair, and stats.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
						.padding(.horizontal, 12)
					
					Button {
						if let created = store.create(from: .blank) {
							activeDesignID = created.id
						}
					} label: {
						Label("Create First Card", systemImage: "plus")
							.font(.headline)
							.foregroundStyle(.white)
							.frame(maxWidth: .infinity)
							.padding(.vertical, 14)
							.background(TintShapeStyle.tint, in: Capsule())
					}
					.padding(.top, 4)
				}
				.padding(24)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				
				VStack(alignment: .leading, spacing: 10) {
					ReconSectionHeader("Quick Starters", systemImage: "sparkles")
					
					LazyVGrid(columns: columns, spacing: 10) {
						ForEach(ProfileStudioQuickStarter.allCases) { starter in
							Button {
								if let created = store.create(from: starter) {
									activeDesignID = created.id
								}
							} label: {
								VStack(alignment: .leading, spacing: 6) {
									Image(systemName: starter.icon)
										.font(.title3.weight(.semibold))
										.foregroundStyle(.tint)
									Text(starter.localizedTitle)
										.font(.subheadline.weight(.bold))
										.foregroundStyle(.primary)
										.lineLimit(1)
									Text(starter.subtitle)
										.font(.caption)
										.foregroundStyle(.secondary)
										.lineLimit(2)
										.multilineTextAlignment(.leading)
								}
								.padding(14)
								.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
								.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
							}
							.buttonStyle(.reconCardPress)
						}
					}
				}
			}
			.padding(16)
		}
	}
	
	// MARK: - Populated Gallery
	
	private var populatedGalleryView: some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 16) {
				HStack {
					ReconSectionHeader("Saved Cards", systemImage: "rectangle.stack.fill")
					Spacer()
					newCardMenu {
						Label("New Card", systemImage: "plus")
							.font(.caption.weight(.bold))
							.padding(.horizontal, 12)
							.padding(.vertical, 6)
							.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
							.foregroundStyle(.tint)
					}
					.disabled(!store.canAddMore)
				}
				
				LazyVGrid(columns: columns, spacing: 12) {
					ForEach(store.designs) { item in
						galleryCardTile(for: item)
					}
					
					if store.canAddMore {
						newCardMenu {
							VStack(spacing: 8) {
								Image(systemName: "plus.circle.fill")
									.font(.title2)
									.foregroundStyle(.tint)
								Text("Create New")
									.font(.subheadline.weight(.bold))
									.foregroundStyle(.primary)
								Text("\(store.designs.count) / \(ProfileStudioStore.maxDesigns)")
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							.frame(maxWidth: .infinity)
							.frame(minHeight: 164)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
						}
					}
				}
			}
			.padding(16)
		}
	}
	
	private func galleryCardTile(for item: ProfileStudioDesign) -> some View {
		let accent = thumbnailAccent(for: item)
		return VStack(alignment: .leading, spacing: 8) {
			if let index = store.designs.firstIndex(where: { $0.id == item.id }) {
				NavigationLink {
					ProfileStudioEditorView(
						userID: userID,
						design: $store.designs[index],
						onCommit: { store.update($0) },
						onDisappearFlush: { store.flushPendingSave() },
						crosshairStore: crosshairStore
					)
				} label: {
					StudioMiniCardThumbnail(design: item, accent: accent)
				}
				.buttonStyle(.reconCardPress)
			}
			
			HStack(spacing: 4) {
				VStack(alignment: .leading, spacing: 2) {
					Text(item.name)
						.font(.subheadline.weight(.bold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Text("\(item.layoutMode.localizedName) • \(item.cardTheme.localizedName)")
						.font(.caption2)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				
				Spacer(minLength: 0)
				
				Menu {
					Button {
						activeDesignID = item.id
					} label: {
						Label("Edit", systemImage: "slider.horizontal.3")
					}
					
					Button {
						renameDraft = item.name
						renamingDesign = item
					} label: {
						Label("Rename", systemImage: "pencil")
					}
					
					Button {
						store.duplicate(item)
					} label: {
						Label("Duplicate", systemImage: "doc.on.doc")
					}
					.disabled(!store.canAddMore)
					
					Button(role: .destructive) {
						store.delete(item.id)
					} label: {
						Label("Delete", systemImage: "trash")
					}
				} label: {
					Image(systemName: "ellipsis.circle")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.padding(4)
				}
			}
		}
		.padding(10)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private func newCardMenu<LabelContent: View>(@ViewBuilder label: () -> LabelContent) -> some View {
		Menu {
			ForEach(ProfileStudioQuickStarter.allCases) { starter in
				Button {
					if let created = store.create(from: starter) {
						activeDesignID = created.id
					}
				} label: {
					Label(starter.localizedTitle, systemImage: starter.icon)
				}
			}
		} label: {
			label()
		}
	}
	
	private func thumbnailAccent(for item: ProfileStudioDesign) -> Color {
		switch item.glowMode {
		case .app: return AppSettings.color(fromComponents: customAccentColorComponents)
		case .custom: return Color(rgbaHex: item.customColorHex) ?? AppSettings.defaultAccentColor
		case .rank: return Color(red: 0.78, green: 0.54, blue: 0.96)
		case .agent: return Color(red: 0.28, green: 0.76, blue: 0.84)
		case .none: return .gray
		}
	}
}

private struct StudioMiniCardThumbnail: View {
	let design: ProfileStudioDesign
	let accent: Color
	
	@ObservedObject private var cache = ProfileStudioThumbnailCache.shared
	@State private var thumbnail: UIImage?
	
	var body: some View {
		ZStack {
			RoundedRectangle(cornerRadius: 12, style: .continuous)
				.fill(Color(red: 0.07, green: 0.08, blue: 0.11))
			
			if let thumbnail {
				Color.clear
					.frame(height: 112)
					.overlay {
						Image(uiImage: thumbnail)
							.resizable()
							.scaledToFill()
					}
					.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
					.overlay {
						RoundedRectangle(cornerRadius: 12, style: .continuous)
							.strokeBorder(Color.white.opacity(Double(0.10)), lineWidth: 1)
					}
			} else {
				vectorFallback
			}
		}
		.frame(height: 112)
		.task(id: "\(design.id.uuidString)-\(cache.revision[design.id, default: 0])") {
			if let mem = cache.cachedMemoryImage(for: design.id) {
				thumbnail = mem
			} else {
				thumbnail = await cache.loadThumbnail(for: design.id)
			}
		}
	}
	
	private var vectorFallback: some View {
		ZStack {
			if design.glowMode != .none {
				RadialGradient(
					colors: [accent.opacity(Double(0.35)), .clear],
					center: .topTrailing,
					startRadius: 4,
					endRadius: 90
				)
				.clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
			}
			
			VStack(alignment: .leading, spacing: 6) {
				HStack(spacing: 6) {
					RoundedRectangle(cornerRadius: 4, style: .continuous)
						.fill(accent.opacity(Double(0.32)))
						.frame(width: design.layoutMode == .banner ? 46 : 22, height: 18)
					VStack(alignment: .leading, spacing: 3) {
						Capsule().fill(Color.white.opacity(Double(0.65))).frame(width: 44, height: 4)
						Capsule().fill(Color.white.opacity(Double(0.28))).frame(width: 28, height: 3)
					}
					Spacer()
				}
				
				HStack(spacing: 5) {
					RoundedRectangle(cornerRadius: 5, style: .continuous)
						.fill(Color.white.opacity(Double(0.08)))
						.frame(height: 24)
					RoundedRectangle(cornerRadius: 5, style: .continuous)
						.fill(Color.white.opacity(Double(0.08)))
						.frame(height: 24)
				}
				
				HStack(spacing: 4) {
					ForEach(0..<min(3, max(1, design.badges.count)), id: \.self) { _ in
						Capsule()
							.fill(accent.opacity(Double(0.35)))
							.frame(width: 22, height: 6)
					}
					Spacer()
					Text(design.ratio == .story ? LocalizedStringKey("9:16") : LocalizedStringKey("FEED"))
						.font(.system(size: 7, weight: .bold, design: .monospaced))
						.foregroundStyle(.white.opacity(Double(0.45)))
				}
			}
			.padding(10)
			
			if design.borderStyle == .neonGlow || design.borderStyle == .doubleTactical {
				RoundedRectangle(cornerRadius: 12, style: .continuous)
					.strokeBorder(accent.opacity(Double(0.65)), lineWidth: 1.2)
			} else {
				RoundedRectangle(cornerRadius: 12, style: .continuous)
					.strokeBorder(Color.white.opacity(Double(0.10)), lineWidth: 1)
			}
		}
	}
}
