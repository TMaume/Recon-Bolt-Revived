import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import HandyOperators

struct KillBreakdownView: View {
	let data: MatchViewData
	@Binding var highlight: PlayerHighlightInfo
	@AppStorage("KillBreakdownView.isCompact")
	private var isCompact = false
	@Environment(\.colorScheme) private var colorScheme
	
	nonisolated static func canDisplay(for data: MatchViewData) -> Bool {
		data.details.teams.count == 2
			&& data.details.roundResults.count > 1
	}
	
	// I tried to do this with alignment guides but this solution ended up being cleaner
	@State private var topHeight = 0.0
	@State private var bottomHeight = 0.0
	@State private var rounds: [Round] = []
	
	var body: some View {
		VStack(spacing: 12) {
			HStack {
				Text("Kills by Round", comment: "Match Details: section")
					.font(.headline)
				
				Spacer()
				
				Button { isCompact.toggle() } label: {
					Image(
						systemName: isCompact
							? "arrowtriangle.left.fill.and.line.vertical.and.arrowtriangle.right.fill"
							: "arrowtriangle.right.fill.and.line.vertical.and.arrowtriangle.left.fill"
					)
				}
			}
			.padding(.horizontal, 14)
			
			ScrollView(.horizontal, showsIndicators: false) {
				HStack(spacing: 2) {
					ForEach(rounds) { roundBreakdown(for: $0) }
				}
				.padding(.horizontal, 14)
			}
			.onPreferenceChange(TopHeight.self) { topHeight = $0 }
			.onPreferenceChange(BottomHeight.self) { bottomHeight = $0 }
		}
		.padding(.vertical, 14)
		.background(Color.secondaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		.cardStroke(AppRadius.card, colorScheme: colorScheme)
		.padding(.horizontal, 16)
		.task(id: data.details.id) {
			let matchData = data
			let built = await Task.detached(priority: .userInitiated) {
				Self.buildRoundData(for: matchData)
			}.value
			guard !Task.isCancelled else { return }
			rounds = built
		}
	}
	
	private nonisolated static func buildRoundData(for data: MatchViewData) -> [Round] {
		assert(Self.canDisplay(for: data))
		
		// order players by number of kills, with self in first place
		let killsByPlayer = Dictionary(
			grouping: data.details.validKills(),
			by: \.killer!
		)
		let order = killsByPlayer
			.sorted { data.player($0.key)?.score ?? 0 }
				then: { $0.key.description }
			.map(\.key)
			.reversed()
			.movingToFront { $0 == data.myself?.id }
		let playerOrder = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($0.element, $0.offset) })
		
		let orderedTeams = data.details.teams
			.movingToFront { $0.id == data.myself?.teamID }
		
		return zip(
			data.details.roundResults,
			data.details.killsByRound()
		).map { result, kills in
			Round(
				result: result,
				kills: kills,
				killsByTeam: orderedTeams.map { team in
					kills
						.filter { data.player($0.killer)?.teamID == team.id }
						.sorted { playerOrder[$0.killer!] ?? .max }
				}
			)
		}
	}
	
	private var spacing: CGFloat { isCompact ? 3 : 8 }
	
	@ScaledMetric private var roundNumberSize = 20
	
	@ViewBuilder
	private func roundBreakdown(for round: Round) -> some View {
		let width = isCompact ? 30.0 : 50.0
		
		VStack(spacing: 1) {
			let backgroundOpacity = 0.25
			let relativeColor = data.relativeColor(of: round.result.winningTeam)
			
			killIcons(for: round.killsByTeam[0].reversed())
				.measuring(\.height, as: TopHeight.self)
				.frame(height: topHeight, alignment: .bottom)
				.background(
					AnyShapeStyle(LinearGradient(
						gradient: .init(.valorantBlue),
						startPoint: .bottom, endPoint: .top
					))
					.opacity(backgroundOpacity)
				)
			
			let roundNumber = round.result.number
			NavigationLink {
				RoundInfoContainer(matchData: data, roundNumber: roundNumber)
			} label: {
				Text("R\(roundNumber + 1)")
					.font(.system(size: roundNumberSize * (isCompact ? 0.56 : 0.72), weight: .bold).monospacedDigit())
					.foregroundStyle(relativeColor ?? .primary)
					.padding(.vertical, spacing)
					.frame(maxWidth: .infinity)
					.background((relativeColor ?? .secondary).opacity(backgroundOpacity), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
					.overlay(
						RoundedRectangle(cornerRadius: 6, style: .continuous)
							.strokeBorder((relativeColor ?? .secondary).opacity(Double(0.35)), lineWidth: 0.75)
					)
			}
			
			killIcons(for: round.killsByTeam[1])
				.measuring(\.height, as: BottomHeight.self)
				.frame(height: bottomHeight, alignment: .top)
				.background(
					AnyShapeStyle(LinearGradient(
						gradient: .init(.valorantRed),
						startPoint: .top, endPoint: .bottom
					))
					.opacity(backgroundOpacity)
				)
		}
		.frame(width: width)
		.opacity(round.result.outcome == .surrendered ? Double(0.5) : 1)
	}
	
	@ViewBuilder
	private func killIcons(for kills: [Kill]) -> some View {
		VStack(spacing: spacing) {
			ForEach(Array(kills.enumerated()), id: \.offset) { _, kill in
				playerIcon(for: kill.killer!)
			}
		}
		.padding(spacing)
		.frame(maxWidth: .infinity)
	}
	
	@ViewBuilder
	private func playerIcon(for playerID: Player.ID) -> some View {
		if let player = data.players[playerID] {
			let relativeColor = data.relativeColor(of: player) ?? .valorantRed
			
			Group {
				if let agentID = player.agentID {
					AgentImage.icon(
						agentID,
						outlineRadius: 1,
						teamID: player.teamID,
						isOVariant: data.isGauntletOVariant(for: player)
					)
						.aspectRatio(1, contentMode: .fit)
						.fixedSize(horizontal: false, vertical: true)
				} else {
					Image(systemName: "person.fill")
						.aspectRatio(1, contentMode: .fit)
				}
			}
			.background(Circle().fill(relativeColor).opacity(Double(0.35)).padding(1))
			.clipShape(Circle())
			.padding(1)
			.overlay(Circle().strokeBorder(relativeColor, lineWidth: 1.5))
			.opacity(highlight.shouldFade(playerID) ? 0.45 : 1)
			.onTapGesture {
				highlight.switchHighlight(to: player)
			}
		}
	}
}

private typealias TopHeight = MaxHeightPreference<TopMarker>
private enum TopMarker {}

private typealias BottomHeight = MaxHeightPreference<BottomMarker>
private enum BottomMarker {}

private struct MaxHeightPreference<Marker>: PreferenceKey {
	static var defaultValue: CGFloat { 0 }
	static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
		value = max(value, nextValue())
	}
}

#if DEBUG
struct KillBreakdownView_Previews: PreviewProvider {
	static var previews: some View {
		// computing these previews takes a long time, so we'll limit ourselves to one match
		KillBreakdownView(data: PreviewData.singleMatchData, highlight: .constant(.init()))
			.previewInterfaceOrientation(.landscapeRight)
			//.padding(.vertical)
			//.inEachColorScheme()
			//.frame(maxWidth: 800, minHeight: 600)
			//.previewLayout(.sizeThatFits)
	}
}
#endif

private struct Round: Identifiable {
	var id: Int { result.number }
	
	let result: RoundResult
	let kills: [Kill]
	let killsByTeam: [[Kill]]
}

extension MatchDetails {
	func validKills() -> [Kill] {
		let teams = Dictionary(uniqueKeysWithValues: players.map { ($0.id, $0.teamID) })
		
		return kills
			.lazy
			.filter { $0.finishingDamage.type != .bomb } // no bomb kills
			.filter { $0.killer != nil } // some kills don't list a killer for some reason
			.filter { teams[$0.killer!] != teams[$0.victim] } // no team kills
	}
	
	func killsByRound() -> [[Kill]] {
		Array(
			repeating: [] as [Kill],
			count: roundResults.count
		) <- {
			for kill in validKills() {
				if let round = kill.round, $0.indices.contains(round) {
					$0[round].append(kill)
				}
			}
		}
	}
}
