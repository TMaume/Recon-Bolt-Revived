import ReconBoltWidgetCore
import SwiftUI

struct BackupMatchSplittingSection: View {
	@Binding var splitMode: BackupMatchSplitMode
	@Binding var isPeriodListExpanded: Bool
	let totalMatchesRaw: Int64
	let maxMonthlyEstBytes: Int64
	let maxWeeklyEstBytes: Int64
	let monthlyCount: Int
	let weeklyCount: Int
	let activeBuckets: [BackupMatchPeriodBucket]
	let activeSelectedPeriodIDs: Set<String>
	let selectedPeriodCount: Int
	let selectedPeriodEstBytes: Int64
	let hasOtherActiveModules: Bool
	let recommendation: BackupSplitRecommendation?
	let onTogglePeriod: (String) -> Void
	let onSetAllPeriods: (Bool) -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	private var activeModeSummary: String {
		switch splitMode {
		case .none:
			let totalEst = max(Int64(1024), Int64((Double(totalMatchesRaw) * Double(0.22)).rounded()))
			let estStr = totalEst.formatted(.byteCount(style: .file))
			return String(localized: "1 file • ~\(estStr) est.")
		case .monthly:
			let maxStr = maxMonthlyEstBytes.formatted(.byteCount(style: .file))
			return monthlyCount == 1
				? String(localized: "1 month • up to ~\(maxStr)/file")
				: String(localized: "\(monthlyCount) months • up to ~\(maxStr)/file")
		case .weekly:
			let maxStr = maxWeeklyEstBytes.formatted(.byteCount(style: .file))
			return weeklyCount == 1
				? String(localized: "1 week • up to ~\(maxStr)/file")
				: String(localized: "\(weeklyCount) weeks • up to ~\(maxStr)/file")
		}
	}
	
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Match History Splitting", systemImage: "calendar.badge.clock") {
				if let recommended = recommendation?.recommendedMode, recommended != splitMode {
					Button {
						withAnimation(.easeInOut(duration: Double(0.2))) {
							splitMode = recommended
							if recommended != .none {
								isPeriodListExpanded = true
							}
						}
					} label: {
						Text("Use \(recommended.localizedTitle)")
							.font(.caption2.weight(.bold))
							.foregroundStyle(Color.valorantPositive)
							.padding(.horizontal, 8)
							.padding(.vertical, 3)
							.background(Color.valorantPositive.opacity(Double(0.14)), in: Capsule())
					}
					.buttonStyle(.plain)
				} else if recommendation?.recommendedMode == splitMode {
					Text("Recommended")
						.font(.caption2.weight(.bold))
						.foregroundStyle(Color.valorantPositive)
						.padding(.horizontal, 8)
						.padding(.vertical, 3)
						.background(Color.valorantPositive.opacity(Double(0.14)), in: Capsule())
				}
			}
			
			ReconSegmentedBar(
				options: BackupMatchSplitMode.allCases,
				selection: $splitMode,
				label: \.localizedTitle
			)
			
			LazyVStack(spacing: 0) {
				summaryRow
				
				if splitMode != .none && !activeBuckets.isEmpty {
					expandToggleRow
					
					if isPeriodListExpanded {
						periodControlsHeader
						periodRows
					}
				}
			}
			
			if let reason = recommendation?.reason {
				SettingsFooter("\(reason) Split exports create separate .rbbackup files that can be imported together.")
			}
		}
	}
	
	private var summaryRow: some View {
		let isSingle = splitMode == .none || activeBuckets.isEmpty
		return HStack(spacing: 12) {
			Image(systemName: splitMode == .none ? "doc.fill" : "doc.on.doc.fill")
				.font(.system(size: 16))
				.foregroundStyle(appAccent)
				.frame(width: 24)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(splitMode.localizedTitle)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				Text(activeModeSummary)
					.font(.caption.monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			Spacer()
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
		.reconGroupedRow(
			position: isSingle ? .single : .top,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 52
		)
	}
	
	private var expandToggleRow: some View {
		Button {
			withAnimation(.easeInOut(duration: Double(0.2))) {
				isPeriodListExpanded.toggle()
			}
		} label: {
			HStack(spacing: 12) {
				Image(systemName: "calendar.badge.checkmark")
					.font(.system(size: 16))
					.foregroundStyle(appAccent)
					.frame(width: 24)
				
				VStack(alignment: .leading, spacing: 2) {
					Text("Select Periods")
						.font(.subheadline.weight(.medium))
						.foregroundStyle(.primary)
					let estStr = selectedPeriodEstBytes.formatted(.byteCount(style: .file))
					Text("\(selectedPeriodCount) of \(activeBuckets.count) selected • ~\(estStr) est.")
						.font(.caption.monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				Spacer()
				
				Image(systemName: isPeriodListExpanded ? "chevron.up" : "chevron.down")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.secondary)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			.contentShape(Rectangle())
		}
		.buttonStyle(.plain)
		.reconGroupedRow(
			position: isPeriodListExpanded ? .middle : .bottom,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 16
		)
	}
	
	private var periodControlsHeader: some View {
		HStack(spacing: 10) {
			if hasOtherActiveModules {
				Label("Other data in a separate file", systemImage: "doc.fill")
					.font(.caption2)
					.foregroundStyle(.secondary)
					.lineLimit(1)
			}
			Spacer()
			Button("All") { onSetAllPeriods(true) }
				.font(.caption.weight(.semibold))
				.foregroundStyle(appAccent)
			Button("Clear") { onSetAllPeriods(false) }
				.font(.caption.weight(.semibold))
				.foregroundStyle(appAccent)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 8)
		.reconGroupedRow(
			position: .middle,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 52
		)
	}
	
	private var periodRows: some View {
		ForEach(Array(activeBuckets.enumerated()), id: \.element.id) { index, bucket in
			let isSelected = activeSelectedPeriodIDs.contains(bucket.id)
			Button {
				onTogglePeriod(bucket.id)
			} label: {
				HStack(spacing: 12) {
					Image(systemName: isSelected ? "checkmark.square.fill" : "square")
						.font(.system(size: 18))
						.foregroundStyle(isSelected ? appAccent : Color.secondary.opacity(Double(0.5)))
						.frame(width: 24)
					
					VStack(alignment: .leading, spacing: 2) {
						Text(bucket.displayTitle)
							.font(.subheadline.weight(.medium))
							.foregroundStyle(isSelected ? .primary : .secondary)
						Text(bucket.subtitleText)
							.font(.caption.monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					Spacer()
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 10)
				.contentShape(Rectangle())
			}
			.buttonStyle(.plain)
			.reconGroupedRow(
				position: index == activeBuckets.count - 1 ? .bottom : .middle,
				radius: AppRadius.largeCard,
				colorScheme: colorScheme,
				dividerLeadingInset: 52
			)
		}
	}
}

struct BackupSecuritySection: View {
	@Binding var encryptWithPassword: Bool
	@Binding var password: String
	@Binding var confirmPassword: String
	let passwordValidationError: String?
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Protection", systemImage: "lock.shield.fill")
			
			VStack(spacing: 0) {
				HStack(alignment: .top, spacing: 14) {
					Image(systemName: "checkmark.shield.fill")
						.font(.system(size: 18))
						.foregroundStyle(Color.valorantPositive)
						.frame(width: 24)
					
					VStack(alignment: .leading, spacing: 2) {
						Text("Tamper-Protected Backup")
							.font(.body)
						Text("Every backup is compressed and verified against tampering on this device.")
							.font(.caption)
							.foregroundStyle(.secondary)
					}
					Spacer(minLength: 0)
				}
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
				.reconGroupedRow(
					position: .top,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 54
				)
				
				Toggle(isOn: $encryptWithPassword) {
					HStack(spacing: 14) {
						Image(systemName: "lock.fill")
							.font(.system(size: 18))
							.foregroundStyle(appAccent)
							.frame(width: 24)
						Text("Password Protection")
							.font(.body)
					}
				}
				.tint(appAccent)
				.padding(.horizontal, 16)
				.padding(.vertical, 12)
				.reconGroupedRow(
					position: encryptWithPassword ? .middle : .bottom,
					radius: AppRadius.largeCard,
					colorScheme: colorScheme,
					dividerLeadingInset: 16
				)
				
				if encryptWithPassword {
					VStack(spacing: 10) {
						SecureField("Backup Password", text: $password)
							.textContentType(.newPassword)
							.padding(.horizontal, 12)
							.padding(.vertical, 10)
							.background(Color.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
						
						SecureField("Confirm Password", text: $confirmPassword)
							.textContentType(.newPassword)
							.padding(.horizontal, 12)
							.padding(.vertical, 10)
							.background(Color.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
						
						if let validation = passwordValidationError {
							HStack(spacing: 6) {
								Image(systemName: "exclamationmark.triangle.fill")
									.font(.caption)
								Text(validation)
									.font(.caption)
								Spacer()
							}
							.foregroundStyle(.orange)
						}
					}
					.padding(16)
					.reconGroupedRow(
						position: .bottom,
						radius: AppRadius.largeCard,
						colorScheme: colorScheme
					)
				}
			}
			
			SettingsFooter("Optional password lock. If you forget your password, the backup cannot be unlocked.")
		}
	}
}

struct BackupExportSkeletonView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		VStack(spacing: 16) {
			HStack(spacing: 10) {
				ReconMetricTile(icon: "square.grid.2x2.fill", title: "Categories", value: "00")
				ReconMetricTile(icon: "person.2.fill", title: "Players", value: "All")
				ReconMetricTile(icon: "externaldrive.fill", title: "Est. Size", value: "00 MB")
			}
			
			HStack(spacing: 14) {
				RoundedRectangle(cornerRadius: 6, style: .continuous)
					.fill(Color.tertiaryGroupedBackground)
					.frame(width: 24, height: 24)
				Text("Included Players")
					.font(.body)
				Spacer()
				Text("All (000)")
					.font(.body.monospacedDigit())
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			
			HStack(spacing: 8) {
				ForEach(0..<4, id: \.self) { _ in
					Capsule()
						.fill(Color.secondaryGroupedBackground)
						.frame(width: 76, height: 30)
				}
				Spacer()
			}
			
			skeletonGroupCard(rowCount: 4)
			skeletonGroupCard(rowCount: 3)
		}
		.redacted(reason: .placeholder)
		.accessibilityLabel("Scanning cached data")
	}
	
	private func skeletonGroupCard(rowCount: Int) -> some View {
		VStack(alignment: .leading, spacing: 8) {
			RoundedRectangle(cornerRadius: 4, style: .continuous)
				.fill(Color.tertiaryGroupedBackground)
				.frame(width: 110, height: 12)
				.padding(.leading, 4)
			
			VStack(spacing: 0) {
				ForEach(0..<rowCount, id: \.self) { idx in
					HStack(spacing: 14) {
						RoundedRectangle(cornerRadius: 6, style: .continuous)
							.fill(Color.tertiaryGroupedBackground)
							.frame(width: 24, height: 24)
						VStack(alignment: .leading, spacing: 4) {
							Text("Category Placeholder")
								.font(.body)
							Text("123 items • 45 MB")
								.font(.caption)
						}
						Spacer()
						Capsule()
							.fill(Color.tertiaryGroupedBackground)
							.frame(width: 48, height: 28)
					}
					.padding(.horizontal, 16)
					.padding(.vertical, 12)
					.reconGroupedRow(
						position: .forIndex(idx, count: rowCount),
						radius: AppRadius.largeCard,
						colorScheme: colorScheme,
						dividerLeadingInset: 54
					)
				}
			}
		}
	}
}
