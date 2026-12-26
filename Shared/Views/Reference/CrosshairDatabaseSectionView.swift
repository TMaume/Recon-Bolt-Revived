import ReconBoltWidgetCore
import SwiftUI

struct CrosshairTileView: View, Equatable {
	let profile: CrosshairProfile
	let badge: String
	let isActive: Bool
	let isSelected: Bool
	let isCopied: Bool
	let colorScheme: ColorScheme
	let appAccent: Color
	let onSelect: () -> Void
	let onCopy: () -> Void
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.profile.id == rhs.profile.id
			&& lhs.profile.name == rhs.profile.name
			&& lhs.badge == rhs.badge
			&& lhs.isActive == rhs.isActive
			&& lhs.isSelected == rhs.isSelected
			&& lhs.isCopied == rhs.isCopied
			&& lhs.colorScheme == rhs.colorScheme
			&& lhs.appAccent == rhs.appAccent
	}
	
	var body: some View {
		Button(action: onSelect) {
			VStack(alignment: .leading, spacing: 6) {
				ZStack {
					RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
						.fill(Color(white: Double(0.14)))
					CrosshairCanvasView(layer: profile.primary, scale: 1.15)
				}
				.frame(height: 66)
				.clipShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				
				VStack(alignment: .leading, spacing: 1) {
					Text(profile.name)
						.font(.caption.weight(.semibold))
						.foregroundStyle(.primary)
						.lineLimit(1)
					Text(badge)
						.font(.caption2.weight(isActive ? .semibold : .regular))
						.foregroundStyle(isActive ? appAccent : .secondary)
						.lineLimit(1)
				}
			}
			.padding(8)
			.reconSurface(
				radius: AppRadius.largeCard,
				colorScheme: colorScheme,
				accentTint: isSelected ? appAccent : nil
			)
			.overlay(
				RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
					.strokeBorder(isSelected ? appAccent : Color.clear, lineWidth: 1.5)
			)
		}
		.buttonStyle(.reconCardPress)
		.overlay(alignment: .topTrailing) {
			Button(action: onCopy) {
				Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
					.font(.system(size: 10, weight: .bold))
					.foregroundStyle(isCopied ? Color.valorantPositive : Color.white.opacity(Double(0.85)))
					.frame(width: 24, height: 24)
					.background(.black.opacity(Double(0.45)), in: Circle())
			}
			.buttonStyle(.plain)
			.padding(12)
			.accessibilityLabel("Copy \(profile.name) Code")
		}
	}
}

struct CrosshairCloudSectionView: View {
	let parsedCloud: ParsedPlayerSettings?
	let isLoading: Bool
	let cloudError: String?
	let isValorantRunning: Bool
	let hasAccount: Bool
	let isUploadingToCloud: Bool
	let selectedTileID: String?
	let copiedTileID: String?
	let onSelect: (CrosshairProfile, String) -> Void
	let onCopy: (String, String) -> Void
	let onEdit: (CrosshairProfile) -> Void
	let onCompare: (CrosshairProfile) -> Void
	let onDelete: (Int, CrosshairProfile) -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			if isValorantRunning && hasAccount {
				ValorantRunningSettingsWarning(
					message: "VALORANT is running. Close the game before modifying in-game crosshairs."
				)
			}
			if isLoading && parsedCloud == nil {
				HStack(spacing: 10) {
					ProgressView()
					Text("Loading in-game crosshairs…")
						.font(.subheadline)
						.foregroundStyle(.secondary)
					Spacer()
				}
				.padding(16)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			} else if let profiles = parsedCloud?.crosshairProfiles, !profiles.isEmpty {
				ReconSectionHeader("Riot Cloud Slots", systemImage: "icloud.fill", tint: appAccent) {
					HStack(spacing: 6) {
						if isUploadingToCloud { ProgressView().controlSize(.mini) }
						Text("\(profiles.count)/\(parsedCloud?.maxCrosshairSlots ?? 15)")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
				}
				LazyVGrid(columns: gridColumns, spacing: 8) {
					ForEach(Array(profiles.enumerated()), id: \.offset) { index, profile in
						let isActive = index == parsedCloud?.activeCrosshairIndex
						let tileID = "cloud-\(index)"
						CrosshairTileView(
							profile: profile,
							badge: isActive ? String(localized: "Active · #\(index + 1)") : String(localized: "Slot \(index + 1)"),
							isActive: isActive,
							isSelected: selectedTileID == tileID,
							isCopied: copiedTileID == tileID,
							colorScheme: colorScheme,
							appAccent: appAccent,
							onSelect: { onSelect(profile, tileID) },
							onCopy: { onCopy(profile.shareCode, tileID) }
						)
						.equatable()
						.disabled(isUploadingToCloud)
						.contextMenu {
							Button { onCopy(profile.shareCode, tileID) } label: {
								Label("Copy Code", systemImage: "doc.on.doc")
							}
							Button { onEdit(profile) } label: {
								Label("Edit Copy", systemImage: "slider.horizontal.3")
							}
							Button { onCompare(profile) } label: {
								Label("Compare with Selected", systemImage: "square.split.2x1")
							}
							if profiles.count > 1 {
								Button(role: .destructive) { onDelete(index, profile) } label: {
									Label("Delete from In-Game", systemImage: "trash")
								}
								.disabled(isValorantRunning || isUploadingToCloud)
							}
						}
					}
				}
			} else {
				Text(cloudError ?? String(localized: "No in-game crosshairs loaded yet. Pull down to refresh."))
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(16)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
}

struct CrosshairLibrarySectionView: View {
	let savedCrosshairs: [CrosshairProfile]
	let isValorantRunning: Bool
	let selectedTileID: String?
	let copiedTileID: String?
	let onSelect: (CrosshairProfile, String) -> Void
	let onCopy: (String, String) -> Void
	let onEdit: (CrosshairProfile) -> Void
	let onAddToGame: (CrosshairProfile) -> Void
	let onDelete: (CrosshairProfile) -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			ReconSectionHeader("Saved Library", systemImage: "bookmark.fill", tint: appAccent) {
				Text("\(savedCrosshairs.count)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			if savedCrosshairs.isEmpty {
				VStack(spacing: 8) {
					Text("No saved crosshairs yet.")
						.font(.subheadline.weight(.semibold))
					Text("Tap + to build a crosshair or import a code from your clipboard.")
						.font(.caption)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
				}
				.frame(maxWidth: .infinity)
				.padding(24)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			} else {
				LazyVGrid(columns: gridColumns, spacing: 8) {
					ForEach(savedCrosshairs) { profile in
						let tileID = "saved-\(profile.id)"
						CrosshairTileView(
							profile: profile,
							badge: String(localized: "Saved"),
							isActive: false,
							isSelected: selectedTileID == tileID,
							isCopied: copiedTileID == tileID,
							colorScheme: colorScheme,
							appAccent: appAccent,
							onSelect: { onSelect(profile, tileID) },
							onCopy: { onCopy(profile.shareCode, tileID) }
						)
						.equatable()
						.contextMenu {
							Button { onEdit(profile) } label: { Label("Edit", systemImage: "slider.horizontal.3") }
							Button { onAddToGame(profile) } label: {
								Label("Add to In-Game", systemImage: "icloud.and.arrow.up")
							}
							.disabled(isValorantRunning)
							Button(role: .destructive) { onDelete(profile) } label: {
								Label("Delete", systemImage: "trash")
							}
						}
					}
				}
			}
		}
	}
}

struct CrosshairDatabaseSectionView: View {
	@ObservedObject var databaseStore: CrosshairDatabaseStore
	@Binding var searchQuery: String
	@Binding var databaseFilter: CrosshairDatabaseFilter
	@Binding var selectedTraits: Set<CrosshairTraitFilter>
	@Binding var loadedItems: [CrosshairDatabasePageItem]
	@Binding var totalMatchingCount: Int
	@Binding var isLoadingMore: Bool
	@Binding var hasCompletedInitialQuery: Bool
	
	let selectedCrosshairID: UUID
	let selectedCode: String
	let selectedTileID: String?
	let copiedTileID: String?
	let onSelect: (CrosshairDatabasePageItem) -> Void
	let onCopy: (String, String) -> Void
	let onCompare: (CrosshairProfile) -> Void
	let onLoadMore: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	private let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)
	
	var body: some View {
		VStack(alignment: .leading, spacing: 12) {
			LoadoutPickerSearchField(prompt: "Search pro, team, or crosshair code", text: $searchQuery)
			
			filterChips
			
			traitChips
			
			Group {
				if !databaseStore.isLoaded || !hasCompletedInitialQuery {
					skeletonGrid
						.transition(.opacity)
				} else if loadedItems.isEmpty {
					Text("No crosshairs match \"\(searchQuery)\".")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(16)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
						.transition(.opacity)
				} else {
					resultsGrid
						.transition(.opacity)
				}
			}
			.skeletonCrossfade(value: databaseStore.isLoaded && hasCompletedInitialQuery)
		}
	}
	
	private var filterChips: some View {
		ReconSegmentedBar(
			options: CrosshairDatabaseFilter.allCases,
			selection: $databaseFilter,
			label: { filter in
				switch filter {
				case .all: return String(localized: "All")
				case .team: return String(localized: "Pro / Team")
				case .fun: return String(localized: "Fun")
				}
			}
		)
	}
	
	private var traitChips: some View {
		ScrollView(.horizontal, showsIndicators: false) {
			HStack(spacing: 6) {
				ForEach(CrosshairTraitFilter.allCases) { trait in
					let isActive = selectedTraits.contains(trait)
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							if isActive {
								selectedTraits.remove(trait)
							} else {
								selectedTraits.insert(trait)
							}
						}
					} label: {
						Text(trait.localizedTitle)
							.font(.caption2.weight(.semibold))
							.foregroundStyle(isActive ? Color.white : Color.secondary)
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(
								isActive ? appAccent : Color.secondary.opacity(Double(0.14)),
								in: Capsule()
							)
					}
					.buttonStyle(.reconCardPress)
				}
			}
		}
	}
	
	private var resultsGrid: some View {
		VStack(spacing: 12) {
			LazyVGrid(columns: gridColumns, spacing: 8) {
				ForEach(Array(loadedItems.enumerated()), id: \.element.id) { index, item in
					let tileID = "vcrdb-\(item.entry.id)"
					let isSelected = selectedTileID != nil
						? selectedTileID == tileID
						: (selectedCrosshairID == item.profile.id || selectedCode == item.entry.code)
					CrosshairTileView(
						profile: item.profile,
						badge: String(localized: "\(item.entry.formattedCopies) copies"),
						isActive: false,
						isSelected: isSelected,
						isCopied: copiedTileID == tileID,
						colorScheme: colorScheme,
						appAccent: appAccent,
						onSelect: { onSelect(item) },
						onCopy: { onCopy(item.entry.code, tileID) }
					)
					.equatable()
					.contextMenu {
						Button {
							onCopy(item.entry.code, tileID)
						} label: {
							Label("Copy Code", systemImage: "doc.on.doc")
						}
						Button {
							onCompare(item.profile)
						} label: {
							Label("Compare with Selected", systemImage: "square.split.2x1")
						}
					}
					.onAppear {
						if index >= loadedItems.count - 6, loadedItems.count < totalMatchingCount {
							onLoadMore()
						}
					}
				}
			}
			
			if loadedItems.count < totalMatchingCount {
				Button(action: onLoadMore) {
					HStack(spacing: 8) {
						if isLoadingMore {
							ProgressView().controlSize(.small)
						}
						Text("Load More (\(totalMatchingCount - loadedItems.count) remaining)")
							.font(.subheadline.weight(.semibold))
					}
					.foregroundStyle(appAccent)
					.frame(maxWidth: .infinity)
					.padding(.vertical, 11)
					.background(appAccent.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
				}
				.buttonStyle(.reconCardPress)
				.disabled(isLoadingMore)
			}
		}
	}
	
	private var skeletonGrid: some View {
		LazyVGrid(columns: gridColumns, spacing: 8) {
			ForEach(0..<9, id: \.self) { _ in
				VStack(alignment: .leading, spacing: 6) {
					RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
						.fill(Color(white: Double(0.14)))
						.frame(height: 66)
					VStack(alignment: .leading, spacing: 1) {
						Text("Crosshair Name")
							.font(.caption.weight(.semibold))
							.lineLimit(1)
						Text("000 copies")
							.font(.caption2)
							.foregroundStyle(.secondary)
							.lineLimit(1)
					}
				}
				.padding(8)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading crosshair database")
	}
}
