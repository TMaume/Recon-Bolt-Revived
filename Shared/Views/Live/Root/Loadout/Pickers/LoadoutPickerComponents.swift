import ReconBoltWidgetCore
import SwiftUI

enum LoadoutItemFilter: String, CaseIterable, Identifiable {
	case all = "All"
	case favoritesAndOwned = "Favorites + Owned"
	case onlyFavorites = "Only Favorites"
	case onlyOwned = "Only Owned"
	case onlyUnowned = "Only Unowned"
	
	var id: String { rawValue }
	
	var localizedTitle: String {
		switch self {
		case .all: return String(localized: "All")
		case .favoritesAndOwned: return String(localized: "Favorites + Owned")
		case .onlyFavorites: return String(localized: "Only Favorites")
		case .onlyOwned: return String(localized: "Only Owned")
		case .onlyUnowned: return String(localized: "Only Unowned")
		}
	}
	
	func matches(isOwned: Bool, isFavorited: Bool, isAlwaysShownFree: Bool = false) -> Bool {
		switch self {
		case .all:
			return true
		case .favoritesAndOwned:
			return isOwned || isFavorited || isAlwaysShownFree
		case .onlyFavorites:
			return isFavorited || isAlwaysShownFree
		case .onlyOwned:
			return isOwned || isAlwaysShownFree
		case .onlyUnowned:
			return !isOwned
		}
	}
}

struct LoadoutPickerFilterMenu: View {
	@Binding var filter: LoadoutItemFilter
	var includeFavorites: Bool = true
	
	@Environment(\.colorScheme) private var colorScheme
	
	private var isFiltered: Bool {
		filter != .all
	}
	
	private var visibleOptions: [LoadoutItemFilter] {
		if includeFavorites {
			return LoadoutItemFilter.allCases
		}
		return LoadoutItemFilter.allCases.filter {
			$0 != .onlyFavorites && $0 != .favoritesAndOwned
		}
	}
	
	var body: some View {
		Menu {
			ForEach(visibleOptions) { option in
				Button {
					filter = option
				} label: {
					HStack {
						Text(option.localizedTitle)
						if filter == option {
							Image(systemName: "checkmark")
						}
					}
				}
			}
		} label: {
			ZStack {
				Circle()
					.fill(isFiltered ? Color.accentColor : Color.secondaryGroupedBackground)
					.overlay {
						Circle()
							.strokeBorder(
								LinearGradient(
									colors: isFiltered
										? [Color.accentColor.opacity(Double(0.75)), Color.accentColor.opacity(Double(0.2))]
										: (colorScheme == .dark
											? [Color.white.opacity(Double(0.16)), Color.white.opacity(Double(0.04))]
											: [Color.black.opacity(Double(0.08)), Color.black.opacity(Double(0.02))]),
									startPoint: .top,
									endPoint: .bottom
								),
								lineWidth: 0.75
							)
					}
					.frame(width: 30, height: 30)
				
				Image(systemName: "line.3.horizontal.decrease")
					.font(.system(size: 13, weight: .semibold))
					.foregroundStyle(isFiltered ? Color.white : Color.primary)
			}
		}
	}
}

struct LoadoutPickerSearchField: View {
	let prompt: LocalizedStringKey
	@Binding var text: String
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		HStack(spacing: 8) {
			Image(systemName: "magnifyingglass")
				.font(.subheadline)
				.foregroundStyle(.secondary)
			
			TextField(prompt, text: $text)
				.textInputAutocapitalization(.never)
				.autocorrectionDisabled()
			
			if !text.isEmpty {
				Button {
					text = ""
				} label: {
					Image(systemName: "xmark.circle.fill")
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
				.buttonStyle(.plain)
				.accessibilityLabel("Clear search")
			}
		}
		.padding(.horizontal, 14)
		.padding(.vertical, 10)
		.reconSurface(radius: 999, colorScheme: colorScheme)
	}
}

struct LoadoutPickerStatsPill: View {
	let total: Int
	let shown: Int
	let favorites: Int?
	let owned: Int
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		HStack(spacing: 0) {
			statColumn(value: total, label: "Total", color: .secondary)
			pillDivider
			statColumn(value: shown, label: "Shown", color: .primary)
			if let favorites {
				pillDivider
				statColumn(value: favorites, label: "Favorites", color: .valorantGold)
			}
			pillDivider
			statColumn(value: owned, label: "Owned", color: .valorantPositive)
		}
		.padding(.horizontal, 12)
		.padding(.vertical, 10)
		.frame(maxWidth: .infinity)
		.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
	}
	
	private var pillDivider: some View {
		Rectangle()
			.fill(Color.primary.opacity(Double(0.08)))
			.frame(width: 1, height: 22)
	}
	
	private func statColumn(value: Int, label: LocalizedStringKey, color: Color) -> some View {
		VStack(spacing: 2) {
			Text("\(value)")
				.font(.system(.subheadline, design: .rounded).weight(.bold))
				.monospacedDigit()
				.foregroundStyle(color)
			Text(label)
				.font(.system(size: 10, weight: .bold))
				.tracking(0.8)
				.textCase(.uppercase)
				.foregroundStyle(.secondary)
				.lineLimit(1)
		}
		.frame(maxWidth: .infinity)
	}
}

struct LoadoutActionCircleButton: View {
	let icon: String
	var isActive: Bool = false
	var activeColor: Color = .accentColor
	var isLoading: Bool = false
	var isDisabled: Bool = false
	let action: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		Button(action: action) {
			ZStack {
				Circle()
					.fill(isActive ? activeColor.opacity(Double(0.16)) : Color.tertiaryGroupedBackground)
					.overlay {
						Circle()
							.strokeBorder(
								isActive ? activeColor.opacity(Double(0.45)) : Color.cardBorder(for: colorScheme),
								lineWidth: isActive ? 1.0 : 0.75
							)
					}
					.frame(width: 34, height: 34)
				
				if isLoading {
					ProgressView()
						.controlSize(.small)
				} else {
					Image(systemName: icon)
						.font(.system(size: 15, weight: .semibold))
						.foregroundStyle(
							isActive
								? AnyShapeStyle(activeColor)
								: (isDisabled ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.primary))
						)
				}
			}
		}
		.buttonStyle(.reconCardPress)
		.disabled(isLoading || isDisabled)
	}
}
