import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct EventRow: View, Animatable {
	let event: PositionedEvent
	let matchData: MatchViewData
	var opacity: Double = 1
	
	@Binding var roundData: RoundData
	@Environment(\.colorScheme) private var colorScheme
	
	private var roundEvent: RoundEvent { event.event }
	
	var body: some View {
		let proximity = roundData.proximity(of: event)
		let tintColor = event.relativeColor ?? .secondary
		
		HStack(spacing: 0) {
			Rectangle()
				.fill(tintColor)
				.frame(width: 3)
			
			roundEvent.formattedTime()
				.padding(8)
				.foregroundColor(event.relativeColor)
			
			HStack(spacing: 8) {
				if let kill = roundEvent as? Kill {
					killContent(for: kill)
				} else if let bombEvent = roundEvent as? BombEvent {
					bombEventContent(for: bombEvent)
				} else {
					EmptyView()
				}
			}
		}
		.background(Color.secondaryGroupedBackground)
		.overlay {
			tintColor.opacity(0.10 + pow(proximity, 1.3) * 0.14)
				.allowsHitTesting(false)
		}
		.clipShape(RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
		.overlay(
			RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
				.strokeBorder(
					proximity > 0.5 ? tintColor.opacity(Double(0.45)) : Color.cardBorder(for: colorScheme),
					lineWidth: proximity > 0.5 ? 1 : 0.5
				)
		)
		.opacity(opacity)
		.onTapGesture {
			withAnimation {
				roundData.currentPosition = event.position
			}
		}
	}
	
	@ViewBuilder
	private func killContent(for kill: Kill) -> some View {
		let damageType = kill.finishingDamage.type
		
		icon {
			if damageType == .bomb {
				iconImage(name: "Spike")
			} else if let actor = matchData.player(event.event.actor), let agentID = actor.agentID {
				AgentImage.icon(
					agentID,
					outlineRadius: 1,
					teamID: actor.teamID,
					isOVariant: matchData.isGauntletOVariant(for: actor)
				)
			}
		}
		
		let killer = matchData.player(kill.killer)
		Group {
			// no switch in view builders yet :(
			if damageType == .bomb {
				Text("Exploded", comment: "Round Details: killed by spike")
					.fontWeight(.medium)
			} else if damageType == .weapon {
				if let weaponID = kill.finishingDamage.weapon {
					WeaponImage.killStreamIcon(weaponID)
						.scaleEffect(x: -1, y: 1, anchor: .center)
						.padding(4)
				} else {
					Text("Unknown Weapon", comment: "Round Details: killed by unknown/unspecified weapon")
						.foregroundStyle(.secondary)
				}
			} else if damageType == .melee {
				WeaponImage.killStreamIcon(.melee)
					.scaleEffect(x: -1, y: 1, anchor: .center)
					.padding(4)
			} else if damageType == .ability {
				let slotName = kill.finishingDamage.remappedAbilitySlot
				if let agentID = killer?.agentID, let slot = AgentInfo.Ability.Slot(rawValue: slotName) {
					AgentImage.ability(agentID, slot: slot)
				} else {
					Text("Unknown Ability", comment: "Round Details: killed by unknown ability")
						.foregroundStyle(.secondary)
				}
			} else {
				Text("Unknown Type", comment: "Round Details: killed by unknown damage source/type")
					.foregroundStyle(.secondary)
			}
		}
		.frame(maxWidth: .infinity)
		
		if let victim = matchData.player(kill.victim) {
			icon {
				if let agentID = victim.agentID {
					AgentImage.icon(
						agentID,
						outlineRadius: 1,
						teamID: victim.teamID,
						isOVariant: matchData.isGauntletOVariant(for: victim)
					)
						.background(matchData.relativeColor(of: victim))
				}
			}
		}
	}
	
	@ViewBuilder
	private func bombEventContent(for bombEvent: BombEvent) -> some View {
		icon {
			if let actor = matchData.player(event.event.actor), let agentID = actor.agentID {
				AgentImage.icon(
					agentID,
					outlineRadius: 1,
					teamID: actor.teamID,
					isOVariant: matchData.isGauntletOVariant(for: actor)
				)
			}
		}
		
		Group {
			if bombEvent.isDefusal {
				Text("Spike Defused", comment: "Round Details: Spike Event")
			} else {
				Text("Spike Planted", comment: "Round Details: Spike Event")
			}
		}
		.font(.body.weight(.medium))
		.frame(maxWidth: .infinity)
		
		icon {
			iconImage(name: bombEvent.isDefusal ? "Defuse" : "Spike")
		}
		.aspectRatio(1, contentMode: .fit)
	}
	
	private func iconImage(name: String) -> some View {
		Image.bundledAsset("\(name) Icon", renderingMode: .template)
			.resizable()
			.padding(4)
			.foregroundStyle(.thickMaterial)
	}
	
	func icon<Content: View>(@ViewBuilder content: () -> Content) -> some View {
		content()
			.aspectRatio(1, contentMode: .fit)
			.fixedSize(horizontal: true, vertical: false)
			.background(event.relativeColor)
	}
}

extension Kill.Damage {
	var weapon: Weapon.ID? {
		type == .weapon ? Weapon.ID(source.lowercased()) : nil
	}
}
