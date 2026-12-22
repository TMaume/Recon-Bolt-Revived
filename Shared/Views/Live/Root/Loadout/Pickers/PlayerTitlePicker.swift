import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct PlayerTitlePicker: View {
	@Binding var selection: PlayerTitle.ID
	var inventory: Inventory
	
	@Environment(\.assets) private var assets
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var search = ""
	@State private var cachedTitles: [PlayerTitleInfo] = []
	
	private struct FilterKey: Equatable {
		let search: String
		let ownedCount: Int
		let assetsVersion: AssetVersion?
	}
	
	var body: some View {
		AssetsUnwrappingView { assets in
			let filterKey = FilterKey(
				search: search,
				ownedCount: inventory.titles.count,
				assetsVersion: assets.version
			)
			let items = cachedTitles
			
			ScrollView {
				VStack(spacing: 14) {
					LoadoutPickerSearchField(prompt: "Search titles", text: $search)
					
					if search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
						titleCard {
							Button {
								selection = .noTitle
								dismiss()
							} label: {
								HStack(spacing: 12) {
									Image(systemName: "nosign")
										.font(.body.weight(.semibold))
										.foregroundStyle(.secondary)
										.frame(width: 24)
									Text("No Title")
										.font(.body.weight(.medium))
										.foregroundStyle(.primary)
									Spacer()
									if selection == .noTitle {
										Image(systemName: "checkmark.circle.fill")
											.foregroundStyle(Color.accentColor)
									}
								}
								.padding(.horizontal, 16)
								.padding(.vertical, 13)
								.contentShape(Rectangle())
							}
							.buttonStyle(.tactileRow)
						}
					}
					
					titleCard {
						if items.isEmpty {
							VStack(spacing: 6) {
								Text("No matching titles")
									.font(.headline)
								Text("Adjust your search to find owned titles.")
									.font(.subheadline)
									.foregroundStyle(.secondary)
							}
							.frame(maxWidth: .infinity)
							.padding(.vertical, 28)
						} else {
							LazyVStack(spacing: 0) {
								ForEach(Array(items.enumerated()), id: \.element.id) { index, title in
									let isSelected = selection == title.id
									Button {
										selection = title.id
										dismiss()
									} label: {
										HStack(spacing: 12) {
											VStack(alignment: .leading, spacing: 3) {
												Text(title.titleText ?? title.displayName ?? String(localized: "Title"))
													.font(.body.weight(.medium))
													.foregroundStyle(.primary)
												if let name = title.displayName,
												   let text = title.titleText,
												   name != text {
													Text(name)
														.font(.caption)
														.foregroundStyle(.secondary)
												}
											}
											Spacer(minLength: 8)
											if isSelected {
												Image(systemName: "checkmark.circle.fill")
													.font(.system(size: 19))
													.foregroundStyle(Color.accentColor)
											}
										}
										.padding(.horizontal, 16)
										.padding(.vertical, 12)
										.contentShape(Rectangle())
									}
									.buttonStyle(.tactileRow)
									
									if index < items.count - 1 {
										Divider()
											.opacity(Double(0.25))
											.padding(.leading, 16)
									}
								}
							}
						}
					}
					
					Text("\(inventory.titles.count)/\(assets.playerTitles.count) owned")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(.horizontal, 4)
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Choose Title")
			.navigationBarTitleDisplayMode(.inline)
			.task(id: filterKey) {
				let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
				cachedTitles = inventory.titles
					.compactMap { assets.playerTitles[$0] }
					.filter { $0.id != .noTitle }
					.filter { query.isEmpty || $0.searchableText.localizedCaseInsensitiveContains(query) }
					.sorted {
						($0.titleText ?? $0.displayName ?? "")
							.localizedCaseInsensitiveCompare($1.titleText ?? $1.displayName ?? "") == .orderedAscending
					}
			}
		}
	}
	
	@ViewBuilder
	private func titleCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
		VStack(spacing: 0) {
			content()
		}
		.background(
			Color.secondaryGroupedBackground,
			in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
		)
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
	}
}

extension PlayerTitleInfo: SimpleSearchableAsset {
	static let assetPath = \AssetCollection.playerTitles
	static let inventoryPath = \Inventory.titles
	
	var searchableText: String {
		[displayName, titleText]
			.compactMap { $0 }
			.joined(separator: " ")
	}
	static var defaultItems: [ID] { [.noTitle] }
}

struct PlayerTitleLabel: View {
	var titleID: PlayerTitle.ID
	
	@Environment(\.assets) private var assets
	
	var body: some View {
		let blank = Text("No Title")
			.foregroundStyle(.secondary)
		
		if let title = assets?.playerTitles[titleID] {
			if let text = title.titleText {
				Text(text)
			} else {
				blank
			}
		} else if titleID.isPseudoNull {
			blank
		} else {
			Text("Unknown Title", comment: "placeholder")
				.foregroundStyle(.secondary)
		}
	}
}
