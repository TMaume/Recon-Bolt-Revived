import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct ShopHistoryCalendarSheet: View {
	@EnvironmentObject private var shopHistoryStore: ShopHistoryStore
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	@State private var index = ShopCalendarIndex(daysByID: [:], bundlesByDayID: [:], sortedDayIDs: [])
	@State private var displayedMonth: Date = Self.monthStart(for: Date())
	@State private var selectedDayID: String = Self.dayKey(for: Date())
	@State private var hasInitializedSelection = false
	
	private struct BuildKey: Equatable {
		var revision: Int
		var accountID: User.ID?
	}
	
	private let calendar: Calendar = {
		var cal = Calendar.current
		return cal
	}()
	
	private static let localDayParser: DateFormatter = {
		let formatter = DateFormatter()
		formatter.locale = Locale(identifier: "en_US_POSIX")
		formatter.calendar = Calendar(identifier: .gregorian)
		formatter.timeZone = .autoupdatingCurrent
		formatter.dateFormat = "yyyy-MM-dd"
		return formatter
	}()
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					calendarCard
					selectedDateSection
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Shop Calendar")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				ToolbarItem(placement: .cancellationAction) {
					Button {
						dismiss()
					} label: {
						Image(systemName: "xmark")
							.font(.subheadline.weight(.bold))
							.foregroundStyle(.tint)
					}
				}
			}
			.task(id: BuildKey(
				revision: shopHistoryStore.revision,
				accountID: accountManager.activeAccount?.id
			)) {
				let built = shopHistoryStore.calendarIndex(for: accountManager.activeAccount?.id)
				index = built
				if !hasInitializedSelection {
					if let latest = built.sortedDayIDs.first {
						selectedDayID = latest
						displayedMonth = Self.monthStart(forDayID: latest) ?? Self.monthStart(for: Date())
					} else {
						let today = Self.dayKey(for: Date())
						selectedDayID = today
						displayedMonth = Self.monthStart(for: Date())
					}
					hasInitializedSelection = true
				}
			}
		}
	}
	
	private var calendarCard: some View {
		let monthYear = calendar.dateComponents([.year, .month], from: displayedMonth)
		let year = monthYear.year ?? 2026
		let month = monthYear.month ?? 1
		let daysCount = calendar.range(of: .day, in: .month, for: displayedMonth)?.count ?? 30
		let firstWeekday = calendar.component(.weekday, from: displayedMonth)
		let leadingBlanks = (firstWeekday - calendar.firstWeekday + 7) % 7
		let symbols = rotatedWeekdaySymbols()
		let gridColumns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)
		let latestMonthStart = index.sortedDayIDs.first.flatMap { Self.monthStart(forDayID: $0) }
		let showLatestPill = latestMonthStart != nil && latestMonthStart != displayedMonth
		
		let blankIDs = (0..<leadingBlanks).map { "blank-\(year)-\(month)-\($0)" }
		let dayCells: [(dayNumber: Int, key: String)] = (1...daysCount).map { dayNumber in
			(dayNumber, String(format: "%04d-%02d-%02d", year, month, dayNumber))
		}
		
		return VStack(spacing: 14) {
			HStack(spacing: 10) {
				Text(displayedMonth.formatted(.dateTime.month(.wide).year()))
					.font(.headline.weight(.bold))
					.foregroundStyle(.primary)
				
				if showLatestPill, let latestID = index.sortedDayIDs.first {
					Button {
						jumpToDay(latestID)
					} label: {
						Text("Latest")
							.font(.caption2.weight(.bold))
							.foregroundStyle(Color.accentColor)
							.padding(.horizontal, 8)
							.padding(.vertical, 4)
							.background(Color.accentColor.opacity(Double(0.14)), in: Capsule())
					}
					.buttonStyle(.reconCardPress)
				}
				
				Spacer()
				
				HStack(spacing: 6) {
					Button {
						shiftMonth(by: -1)
					} label: {
						Image(systemName: "chevron.left")
							.font(.caption.weight(.bold))
							.frame(width: 30, height: 30)
							.background(Color.tertiaryGroupedBackground, in: Circle())
					}
					.buttonStyle(.reconCardPress)
					
					Button {
						shiftMonth(by: 1)
					} label: {
						Image(systemName: "chevron.right")
							.font(.caption.weight(.bold))
							.frame(width: 30, height: 30)
							.background(Color.tertiaryGroupedBackground, in: Circle())
					}
					.buttonStyle(.reconCardPress)
				}
			}
			
			LazyVGrid(columns: gridColumns, spacing: 6) {
				ForEach(Array(symbols.enumerated()), id: \.offset) { _, symbol in
					Text(symbol)
						.font(.caption2.weight(.semibold))
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity)
				}
				
				ForEach(blankIDs, id: \.self) { _ in
					Color.clear
						.frame(height: 38)
				}
				
				ForEach(dayCells, id: \.key) { cell in
					let dayNumber = cell.dayNumber
					let key = cell.key
					let dayEntry = index.daysByID[key]
					let hasShop = dayEntry != nil
					let hasBundle = !(index.bundlesByDayID[key] ?? []).isEmpty
					let hasNM = !(dayEntry?.nightMarketLevelIDs ?? []).isEmpty
					let isSelected = key == selectedDayID
					let isRecorded = hasShop || hasBundle
					
					Button {
						withAnimation(.easeInOut(duration: Double(0.15))) {
							selectedDayID = key
						}
					} label: {
						VStack(spacing: 3) {
							Text("\(dayNumber)")
								.font(.subheadline.weight(isSelected || isRecorded ? .semibold : .regular).monospacedDigit())
								.foregroundStyle(
									isSelected ? .white
										: (isRecorded ? .primary : .secondary.opacity(Double(0.55)))
								)
								.frame(width: 30, height: 26)
								.background {
									if isSelected {
										Circle().fill(Color.accentColor)
									} else if isRecorded {
										Circle().fill(Color.tertiaryGroupedBackground)
									}
								}
							
							HStack(spacing: 2.5) {
								if hasShop {
									Circle()
										.fill(Color.accentColor)
										.frame(width: 4, height: 4)
								}
								if hasBundle {
									Circle()
										.fill(Color.valorantBlue)
										.frame(width: 4, height: 4)
								}
								if hasNM {
									Circle()
										.fill(Color.valorantGold)
										.frame(width: 4, height: 4)
								}
							}
							.frame(height: 4)
						}
						.frame(maxWidth: .infinity)
						.frame(height: 38)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
				}
			}
			
			Divider()
				.opacity(Double(0.25))
			
			HStack(spacing: 16) {
				legendItem(color: .accentColor, label: "Shop")
				legendItem(color: .valorantBlue, label: "Bundle")
				legendItem(color: .valorantGold, label: "Night Market")
				Spacer()
			}
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func legendItem(color: Color, label: LocalizedStringKey) -> some View {
		HStack(spacing: 5) {
			Circle()
				.fill(color)
				.frame(width: 6, height: 6)
			Text(label)
				.font(.caption2)
				.foregroundStyle(.secondary)
		}
	}
	
	@ViewBuilder
	private var selectedDateSection: some View {
		let selectedDate = Self.localDayParser.date(from: selectedDayID) ?? Date()
		let prevRecordedID = previousRecordedDayID()
		let nextRecordedID = nextRecordedDayID()
		
		VStack(alignment: .leading, spacing: 14) {
			HStack(spacing: 10) {
				VStack(alignment: .leading, spacing: 2) {
					Text(selectedDate.formatted(date: .complete, time: .omitted))
						.font(.headline.weight(.bold))
						.foregroundStyle(.primary)
				}
				
				Spacer()
				
				if !index.sortedDayIDs.isEmpty {
					HStack(spacing: 6) {
						Button {
							if let prevRecordedID {
								jumpToDay(prevRecordedID)
							}
						} label: {
							Image(systemName: "chevron.left")
								.font(.caption.weight(.bold))
								.frame(width: 30, height: 30)
								.background(Color.tertiaryGroupedBackground, in: Circle())
						}
						.buttonStyle(.reconCardPress)
						.disabled(prevRecordedID == nil)
						
						Button {
							if let nextRecordedID {
								jumpToDay(nextRecordedID)
							}
						} label: {
							Image(systemName: "chevron.right")
								.font(.caption.weight(.bold))
								.frame(width: 30, height: 30)
								.background(Color.tertiaryGroupedBackground, in: Circle())
						}
						.buttonStyle(.reconCardPress)
						.disabled(nextRecordedID == nil)
					}
				}
			}
			
			if let day = index.daysByID[selectedDayID] {
				ShopHistoryDayContentView(
					day: day,
					fallbackBundles: index.bundlesByDayID[selectedDayID] ?? []
				)
			} else if let bundles = index.bundlesByDayID[selectedDayID], !bundles.isEmpty {
				VStack(alignment: .leading, spacing: 12) {
					HStack(spacing: 8) {
						Image(systemName: "info.circle")
							.foregroundStyle(.secondary)
						Text("No daily offers recorded for this account on this date.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					.padding(12)
					.frame(maxWidth: .infinity, alignment: .leading)
					.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
					
					ReconSectionHeader("Featured Bundle", systemImage: "bag.fill")
					
					ForEach(bundles) { bundle in
						ShopHistoryBundleCard(
							bundle: bundle,
							contextText: selectedDate.formatted(date: .abbreviated, time: .omitted)
						)
					}
				}
			} else {
				VStack(spacing: 10) {
					Image(systemName: "calendar.badge.exclamationmark")
						.font(.system(size: 30, weight: .light))
						.foregroundStyle(.secondary)
					Text("No Shop Recorded")
						.font(.headline)
					Text("No shop or bundle data was recorded on this date.")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
					
					if let latest = index.sortedDayIDs.first {
						Button {
							jumpToDay(latest)
						} label: {
							Text("Jump to Latest Shop")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(.white)
								.padding(.horizontal, 16)
								.padding(.vertical, 8)
								.background(Color.accentColor, in: Capsule())
						}
						.buttonStyle(.reconCardPress)
						.padding(.top, 4)
					}
				}
				.frame(maxWidth: .infinity)
				.padding(24)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
	
	private func rotatedWeekdaySymbols() -> [String] {
		let raw = calendar.veryShortWeekdaySymbols
		let shift = max(0, min(raw.count - 1, calendar.firstWeekday - 1))
		return Array(raw[shift...]) + Array(raw[..<shift])
	}
	
	private func shiftMonth(by delta: Int) {
		guard let shifted = calendar.date(byAdding: .month, value: delta, to: displayedMonth) else { return }
		withAnimation(.easeInOut(duration: Double(0.18))) {
			displayedMonth = Self.monthStart(for: shifted)
		}
	}
	
	private func jumpToDay(_ dayID: String) {
		withAnimation(.easeInOut(duration: Double(0.18))) {
			selectedDayID = dayID
			if let month = Self.monthStart(forDayID: dayID) {
				displayedMonth = month
			}
		}
	}
	
	// sortedDayIDs is descending ("2026-12-07" > "2026-12-06")
	private func previousRecordedDayID() -> String? {
		index.sortedDayIDs.first { $0 < selectedDayID }
	}
	
	private func nextRecordedDayID() -> String? {
		index.sortedDayIDs.last { $0 > selectedDayID }
	}
	
	private static func dayKey(for date: Date) -> String {
		localDayParser.string(from: date)
	}
	
	private static func monthStart(for date: Date) -> Date {
		let cal = Calendar.current
		return cal.date(from: cal.dateComponents([.year, .month], from: date)) ?? date
	}
	
	private static func monthStart(forDayID dayID: String) -> Date? {
		guard let date = localDayParser.date(from: dayID) else { return nil }
		return monthStart(for: date)
	}
}
