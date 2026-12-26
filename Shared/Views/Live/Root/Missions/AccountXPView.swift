import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct AccountXPView: View {
	var accountXP: AccountXP?
	
	@State private var showAllHistory = false
	@State private var sortedEntries: [SortedHistoryEntry] = []
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	private struct SortedHistoryEntry: Identifiable, Equatable {
		let entry: AccountXP.HistoryEntry
		let dateText: String
		var id: Match.ID { entry.id }
	}
	
	var body: some View {
		Group {
			if let accountXP {
				VStack(alignment: .leading, spacing: 14) {
					accountLevelCard(accountXP)
					recentXPSection
				}
			} else {
				Text("Pull to refresh Contracts to load your Account Level and Recent XP history.")
					.font(.subheadline)
					.foregroundStyle(.secondary)
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(16)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
		.task(id: accountXP) {
			guard let history = accountXP?.history else {
				sortedEntries = []
				return
			}
			let built = await Task.detached(priority: .userInitiated) {
				history
					.sorted { $0.matchStart > $1.matchStart }
					.map { entry in
						SortedHistoryEntry(
							entry: entry,
							dateText: entry.matchStart.formatted(
								.dateTime.day().month(.twoDigits).year(.twoDigits).hour().minute()
							)
						)
					}
			}.value
			guard !Task.isCancelled else { return }
			sortedEntries = built
		}
	}
	
	private func accountLevelCard(_ xp: AccountXP) -> some View {
		let maxXP = 5000
		let current = min(maxXP, max(0, xp.progress.xp))
		let remaining = max(0, maxXP - current)
		let ratio = Double(current) / Double(maxXP)
		let firstWinAvailable: Bool = {
			guard let next = xp.nextTimeFirstWinAvailable else { return true }
			return next <= Date()
		}()
		
		return VStack(alignment: .leading, spacing: 14) {
			HStack(alignment: .center, spacing: 12) {
				VStack(alignment: .leading, spacing: 3) {
					ReconSectionHeader("Account Level", systemImage: "chart.line.uptrend.xyaxis", tint: appAccent)
					Text("\(current.formatted()) / 5,000 AP")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
						.padding(.horizontal, 4)
				}
				
				Spacer()
				
				Text("\(xp.progress.level)")
					.font(.system(size: 30, weight: .black, design: .rounded))
					.monospacedDigit()
					.foregroundStyle(appAccent)
					.padding(.horizontal, 14)
					.padding(.vertical, 6)
					.background(appAccent.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
			}
			
			VStack(spacing: 6) {
				Capsule()
					.fill(Color.primary.opacity(Double(0.10)))
					.overlay(alignment: .leading) {
						if ratio > Double(0) {
							HorizontalFillCapsuleShape(fraction: ratio, minWidth: 8)
								.fill(appAccent)
						}
					}
					.clipShape(Capsule())
					.frame(height: 8)
				
				HStack {
					Text("\(Int((ratio * Double(100)).rounded()))%")
						.font(.caption2.weight(.bold).monospacedDigit())
						.foregroundStyle(appAccent)
					Spacer()
					Text("\(remaining.formatted()) AP to next level")
						.font(.caption2.monospacedDigit())
						.foregroundStyle(.secondary)
				}
			}
			
			Divider().opacity(Double(0.28))
			
			HStack {
				Text("First Win of the Day")
					.font(.subheadline.weight(.medium))
					.foregroundStyle(.secondary)
				Spacer()
				if firstWinAvailable {
					HStack(spacing: 4) {
						Image(systemName: "checkmark.circle.fill")
						Text("Available (+1,000 AP)")
					}
					.font(.caption.weight(.bold))
					.foregroundStyle(Color.valorantPositive)
					.padding(.horizontal, 9)
					.padding(.vertical, 4)
					.background(Color.valorantPositive.opacity(Double(0.14)), in: Capsule())
				} else if let next = xp.nextTimeFirstWinAvailable {
					HStack(spacing: 4) {
						Image(systemName: "clock")
						Text(next, style: .relative)
					}
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
					.padding(.horizontal, 9)
					.padding(.vertical, 4)
					.background(Color.tertiaryGroupedBackground, in: Capsule())
				}
			}
		}
		.padding(16)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme, accentTint: appAccent)
	}
	
	@ViewBuilder
	private var recentXPSection: some View {
		if !sortedEntries.isEmpty {
			let visible = showAllHistory ? sortedEntries : Array(sortedEntries.prefix(3))
			
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Recent XP", systemImage: "clock.arrow.circlepath", tint: appAccent) {
					Text(
						showAllHistory
							? String(localized: "\(sortedEntries.count) matches")
							: String(localized: "Last \(visible.count)")
					)
					.font(.caption.weight(.semibold).monospacedDigit())
					.foregroundStyle(.secondary)
				}
				
				LazyVStack(spacing: 0) {
					ForEach(Array(visible.enumerated()), id: \.element.id) { index, item in
						VStack(alignment: .leading, spacing: 8) {
							HStack {
								Text("+\(item.entry.xpDelta.formatted()) XP")
									.font(.subheadline.weight(.bold).monospacedDigit())
									.foregroundStyle(appAccent)
								Spacer()
								Text(item.dateText)
									.font(.caption.monospacedDigit())
									.foregroundStyle(.secondary)
							}
							
							VStack(spacing: 5) {
								ForEach(item.entry.xpSources, id: \.id) { source in
									HStack(spacing: 8) {
										Image(systemName: iconForSource(source.id))
											.font(.caption2)
											.foregroundStyle(.secondary)
											.frame(width: 14)
										Text(labelForSource(source.id))
											.font(.caption)
											.foregroundStyle(.secondary)
										Spacer()
										Text("+\(source.amount.formatted())")
											.font(.caption.monospacedDigit())
											.foregroundStyle(.primary)
									}
								}
							}
							.padding(10)
							.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
						}
						.padding(14)
						.reconGroupedRow(
							position: .forIndex(index, count: visible.count),
							radius: AppRadius.largeCard,
							colorScheme: colorScheme,
							dividerLeadingInset: 14
						)
					}
				}
				
				if sortedEntries.count > 3 {
					Button {
						withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
							showAllHistory.toggle()
						}
					} label: {
						HStack(spacing: 6) {
							Text(showAllHistory ? LocalizedStringKey("Show Less") : LocalizedStringKey("Show More"))
							Image(systemName: showAllHistory ? "chevron.up" : "chevron.down")
								.font(.caption.weight(.bold))
						}
						.font(.subheadline.weight(.semibold))
						.foregroundStyle(.primary)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 11)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
					}
					.buttonStyle(.reconCardPress)
				}
			}
		}
	}
	
	private func iconForSource(_ id: String) -> String {
		switch id {
		case "time-played": return "clock"
		case "match-win": return "trophy"
		case "first-win-of-the-day": return "star.fill"
		default: return "sparkles"
		}
	}
	
	private func labelForSource(_ id: String) -> String {
		switch id {
		case "time-played": return String(localized: "Time Played")
		case "match-win": return String(localized: "Match Win")
		case "first-win-of-the-day": return String(localized: "First Win")
		default:
			return id
				.replacingOccurrences(of: "-", with: " ")
				.capitalized
		}
	}
}
