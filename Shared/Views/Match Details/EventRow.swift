import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct EventRow: View, Equatable {
	let event: PositionedEvent
	let matchData: MatchViewData
	let isActive: Bool
	let isFuture: Bool
	let streamerMode: Bool
	let colorScheme: ColorScheme
	let onSelect: () -> Void
	
	@Environment(\.assets) private var assets
	@Environment(\.appAccent) private var appAccent
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.event.id == rhs.event.id
			&& lhs.isActive == rhs.isActive
			&& lhs.isFuture == rhs.isFuture
			&& lhs.streamerMode == rhs.streamerMode
			&& lhs.colorScheme == rhs.colorScheme
			&& lhs.matchData.details.id == rhs.matchData.details.id
	}
	
	private var roundEvent: RoundEvent { event.event }
	private var tintColor: Color { event.relativeColor ?? .secondary }
	
	var body: some View {
		Button(action: onSelect) {
			HStack(spacing: 10) {
				Capsule()
					.fill(tintColor)
					.frame(width: 3, height: 34)
				
				roundEvent.formattedTime()
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(isActive ? tintColor : Color.secondary)
					.frame(width: 36, alignment: .leading)
				
				if let kill = roundEvent as? Kill {
					killContent(for: kill)
				} else if let bombEvent = roundEvent as? BombEvent {
					bombEventContent(for: bombEvent)
				}
			}
			.padding(.horizontal, 10)
			.padding(.vertical, 8)
			.frame(minHeight: 52)
			.reconSurface(
				radius: AppRadius.card,
				colorScheme: colorScheme,
				accentTint: isActive ? tintColor : nil
			)
			.overlay {
				if isActive {
					RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
						.strokeBorder(appAccent.opacity(Double(0.75)), lineWidth: 1.5)
				}
			}
			.opacity(isFuture ? Double(0.72) : 1)
			.contentShape(RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
		}
		.buttonStyle(.reconCardPress)
	}
	
	@ViewBuilder
	private func killContent(for kill: Kill) -> some View {
		let damageType = kill.finishingDamage.type
		let killer = matchData.player(kill.killer)
		let victim = matchData.player(kill.victim)
		
		// Killer side
		HStack(spacing: 6) {
			actorBadge(player: killer, isSpike: damageType == .bomb, fallbackTint: tintColor)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(damageType == .bomb ? String(localized: "Spike") : displayName(for: killer))
					.font(.caption.weight(.bold))
					.foregroundStyle(.primary)
					.lineLimit(1)
				
				if !event.assistantAgentIDs.isEmpty {
					HStack(spacing: 3) {
						Text("+\(event.assistantAgentIDs.count)")
							.scaledFont(size: 9, weight: .bold, relativeTo: .caption2, maxSize: 11, monospacedDigit: true)
							.foregroundStyle(.secondary)
						HStack(spacing: -4) {
							ForEach(Array(event.assistantAgentIDs.prefix(3).enumerated()), id: \.offset) { _, agentID in
								AgentImage.icon(agentID, outlineRadius: 0)
									.frame(width: 12, height: 12)
									.clipShape(Circle())
							}
						}
					}
				}
			}
		}
		.frame(maxWidth: .infinity, alignment: .leading)
		
		// Weapon / damage + headshot indicator
		VStack(spacing: 2) {
			damageIcon(for: kill, killer: killer)
				.frame(height: 18)
			
			if event.isHeadshot {
				HStack(spacing: 2) {
					Image(systemName: "scope")
						.font(.system(size: 8.5, weight: .bold))
					Text("HS")
						.scaledFont(size: 8.5, weight: .heavy, relativeTo: .caption2, maxSize: 10)
				}
				.foregroundStyle(Color.valorantGold)
			}
		}
		.frame(width: 56)
		
		// Victim side
		HStack(spacing: 6) {
			Text(displayName(for: victim))
				.font(.caption.weight(.semibold))
				.foregroundStyle(.secondary)
				.lineLimit(1)
			
			actorBadge(
				player: victim,
				isSpike: false,
				fallbackTint: victim.flatMap(matchData.relativeColor) ?? .valorantRed
			)
		}
		.frame(maxWidth: .infinity, alignment: .trailing)
	}
	
	@ViewBuilder
	private func bombEventContent(for bombEvent: BombEvent) -> some View {
		let actor = matchData.player(bombEvent.actor)
		let siteSuffix = event.plantSite.flatMap { $0.isEmpty ? nil : $0 }
		
		HStack(spacing: 6) {
			actorBadge(player: actor, isSpike: false, fallbackTint: tintColor)
			Text(displayName(for: actor))
				.font(.caption.weight(.bold))
				.foregroundStyle(.primary)
				.lineLimit(1)
		}
		
		Spacer(minLength: 4)
		
		HStack(spacing: 5) {
			Image.bundledAsset("\(bombEvent.isDefusal ? "Defuse" : "Spike") Icon", renderingMode: .template)
				.resizable()
				.scaledToFit()
				.frame(width: 14, height: 14)
				.foregroundStyle(tintColor)
			
			Group {
				if bombEvent.isDefusal {
					Text("Spike Defused")
				} else if let siteSuffix {
					Text("Planted · Site \(siteSuffix)")
				} else {
					Text("Spike Planted")
				}
			}
			.font(.caption.weight(.bold))
			.foregroundStyle(tintColor)
			.lineLimit(1)
		}
		.padding(.horizontal, 9)
		.padding(.vertical, 5)
		.background(tintColor.opacity(Double(0.14)), in: Capsule())
	}
	
	@ViewBuilder
	private func damageIcon(for kill: Kill, killer: Player?) -> some View {
		let damageType = kill.finishingDamage.type
		if damageType == .bomb {
			Image.bundledAsset("Spike Icon", renderingMode: .template)
				.resizable()
				.scaledToFit()
				.foregroundStyle(.secondary)
		} else if damageType == .weapon, let weaponID = kill.finishingDamage.weapon {
			WeaponImage.killStreamIcon(weaponID)
				.scaledToFit()
				.scaleEffect(x: -1, y: 1, anchor: .center)
				.foregroundStyle(.primary)
		} else if damageType == .melee {
			WeaponImage.killStreamIcon(.melee)
				.scaledToFit()
				.scaleEffect(x: -1, y: 1, anchor: .center)
				.foregroundStyle(.primary)
		} else if damageType == .ability,
				  let agentID = killer?.agentID,
				  let slot = AgentInfo.Ability.Slot(rawValue: kill.finishingDamage.remappedAbilitySlot) {
			AgentImage.ability(agentID, slot: slot)
				.scaledToFit()
				.foregroundStyle(.primary)
		} else {
			Image(systemName: "burst.fill")
				.font(.caption)
				.foregroundStyle(.secondary)
		}
	}
	
	private func actorBadge(player: Player?, isSpike: Bool, fallbackTint: Color) -> some View {
		let badgeColor = player.flatMap(matchData.relativeColor) ?? fallbackTint
		return Group {
			if isSpike {
				Image.bundledAsset("Spike Icon", renderingMode: .template)
					.resizable()
					.scaledToFit()
					.padding(5)
					.foregroundStyle(.white)
					.background(badgeColor)
			} else if let player, let agentID = player.agentID {
				AgentImage.icon(
					agentID,
					outlineRadius: 0,
					teamID: player.teamID,
					isOVariant: matchData.isGauntletOVariant(for: player)
				)
				.background(badgeColor.opacity(Double(0.35)))
			} else {
				Image(systemName: "person.fill")
					.font(.caption2)
					.foregroundStyle(.white)
					.background(badgeColor)
			}
		}
		.frame(width: 28, height: 28)
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
				.strokeBorder(badgeColor.opacity(Double(0.65)), lineWidth: 1)
		}
	}
	
	private func displayName(for player: Player?) -> String {
		guard let player else { return String(localized: "Unknown") }
		if streamerMode && player.id != matchData.myself?.id {
			return player.agentID.flatMap { assets?.agents[$0]?.displayName } ?? String(localized: "Player")
		}
		return player.gameName.isEmpty
			? (player.agentID.flatMap { assets?.agents[$0]?.displayName } ?? String(localized: "Player"))
			: player.gameName
	}
}

extension Kill.Damage {
	var weapon: Weapon.ID? {
		type == .weapon ? Weapon.ID(source.lowercased()) : nil
	}
}
