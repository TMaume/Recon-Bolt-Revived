import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct MatchDetailsContainer: View {
	let matchID: Match.ID
	let userID: User.ID
	
	@LocalData var details: MatchDetails?
	@LocalData var matchList: MatchList?
	
	init(matchID: Match.ID, userID: User.ID) {
		self.matchID = matchID
		self.userID = userID
		self._details = .init(id: matchID)
		self._matchList = .init(id: userID)
	}
	
	var body: some View {
		Group {
			if let details {
				if details.players.isEmpty {
					Text("Match data unavailable.")
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, maxHeight: .infinity)
						.background(Color.groupedBackground)
				} else {
					let competitiveUpdate = matchList?.matches.first(where: { $0.id == matchID })
					MatchDetailsView(
						data: .init(details: details, userID: userID),
						competitiveUpdate: competitiveUpdate
					)
					.transition(.opacity)
				}
			} else {
				MatchDetailsLoadingSkeletonView()
					.transition(.opacity)
			}
		}
		.skeletonCrossfade(value: details != nil)
		.withLocalData($details, id: matchID, shouldAutoUpdate: true, shouldReportErrors: true)
		.withLocalData($matchList, id: userID)
	}
}

struct MatchDetailsLoadingSkeletonView: View {
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			VStack(spacing: 12) {
				heroSkeleton
				tabBarSkeleton
				summaryCardSkeleton(rowCount: 3)
				summaryCardSkeleton(rowCount: 4)
			}
			.padding(.horizontal, 16)
			.padding(.top, 8)
			.padding(.bottom, 24)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.redacted(reason: .placeholder)
		.accessibilityLabel("Loading match details")
	}
	
	private var heroSkeleton: some View {
		VStack(spacing: 0) {
			HStack(spacing: 10) {
				Circle()
					.fill(Color.secondary.opacity(Double(0.22)))
					.frame(width: 22, height: 22)
				VStack(alignment: .leading, spacing: 3) {
					Text("Competitive")
						.font(.subheadline.weight(.bold))
					Text("Ascent · Frankfurt")
						.font(.caption.weight(.medium))
				}
				Spacer()
				Text("VICTORY")
					.font(.caption2.weight(.heavy))
					.padding(.horizontal, 10)
					.padding(.vertical, 4)
					.background(Color.secondary.opacity(Double(0.18)), in: Capsule())
			}
			Spacer()
			HStack {
				RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
					.fill(Color.secondary.opacity(Double(0.2)))
					.frame(width: 48, height: 48)
				Spacer()
				Text("13 – 9")
					.font(.system(size: 32, weight: .heavy, design: .rounded))
					.monospacedDigit()
				Spacer()
				RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
					.fill(Color.secondary.opacity(Double(0.2)))
					.frame(width: 48, height: 48)
			}
			Spacer()
			HStack(spacing: 16) {
				ForEach(0..<3, id: \.self) { _ in
					Text("18 / 12 / 6")
						.font(.caption.weight(.bold).monospacedDigit())
				}
			}
		}
		.padding(16)
		.frame(height: 188)
		.frame(maxWidth: .infinity)
		.reconSurface(radius: AppRadius.hero, colorScheme: colorScheme)
	}
	
	private var tabBarSkeleton: some View {
		HStack(spacing: 4) {
			ForEach(0..<4, id: \.self) { index in
				Text("Summary")
					.font(.subheadline.weight(.semibold))
					.frame(maxWidth: .infinity)
					.padding(.vertical, 8)
					.background(
						index == 0 ? Color.elevatedSegmentThumb : Color.clear,
						in: Capsule()
					)
			}
		}
		.padding(4)
		.background(Color.tertiaryGroupedBackground, in: Capsule())
	}
	
	private func summaryCardSkeleton(rowCount: Int) -> some View {
		VStack(alignment: .leading, spacing: 10) {
			HStack(spacing: 6) {
				RoundedRectangle(cornerRadius: 4, style: .continuous)
					.fill(Color.secondary.opacity(Double(0.2)))
					.frame(width: 14, height: 14)
				Text("MATCH SUMMARY")
					.font(.caption2.weight(.bold))
				Spacer()
			}
			
			VStack(spacing: 10) {
				ForEach(0..<rowCount, id: \.self) { _ in
					HStack {
						Text("Average Combat Score")
							.font(.subheadline)
						Spacer()
						Text("248")
							.font(.subheadline.weight(.bold).monospacedDigit())
					}
				}
			}
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
		}
	}
}
