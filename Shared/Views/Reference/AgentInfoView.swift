import SwiftUI
import Algorithms

struct AgentInfoView: View {
	let agent: AgentInfo
	
	@Environment(\.colorScheme) private var colorScheme
	@State var fullscreenImages: AssetImageCollection?
	@State var activeAbilitySlot = AgentInfo.Ability.Slot.grenade // first ability
	@Namespace private var segmentNamespace
	
	private var primaryAgentColor: Color? {
		agent.backgroundGradientColors?.first?.wrappedValue
	}
	
	var body: some View {
		ScrollViewReader { scrollView in
			ScrollView {
				VStack(spacing: 16) {
					portrait
						.overlay(alignment: .bottomLeading) {
							portraitEditorialOverlay
						}
						.onTapGesture { fullscreenImages = [agent.fullPortrait, agent.displayIcon] }
					
					VStack(alignment: .leading, spacing: 18) {
						descriptionBox
						abilitiesBox(scrollView: scrollView)
					}
					.padding(16)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: primaryAgentColor)
					.padding(.horizontal, 16)
				}
				.padding(.bottom, 16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.coordinateSpace(name: "fixed")
		}
		.lightbox(for: $fullscreenImages)
		.navigationBarTitleDisplayMode(.inline)
	}
	
	private var portraitEditorialOverlay: some View {
		VStack(alignment: .leading, spacing: 6) {
			if let role = agent.role {
				HStack(spacing: 5) {
					role.displayIcon
						.view(renderingMode: .template, bucket: .icon)
						.frame(width: 12, height: 12)
					Text(role.displayName)
						.font(.system(size: 10.5, weight: .bold))
						.tracking(1.0)
						.textCase(.uppercase)
				}
				.foregroundStyle(.white)
				.padding(.horizontal, 10)
				.padding(.vertical, 4)
				.background(.black.opacity(0.45), in: Capsule())
			}
			
			HStack(alignment: .firstTextBaseline) {
				Text(agent.displayName)
					.font(.system(size: 32, weight: .black))
					.foregroundStyle(.white)
					.shadow(color: .black.opacity(0.45), radius: 6, y: 2)
				
				Spacer()
				
				Image(systemName: "arrow.up.left.and.arrow.down.right")
					.font(.caption.weight(.bold))
					.foregroundStyle(.white.opacity(0.85))
					.padding(8)
					.background(.black.opacity(0.4), in: Circle())
			}
		}
		.padding(18)
		.background(
			LinearGradient(
				colors: [.clear, .black.opacity(0.62)],
				startPoint: .top,
				endPoint: .bottom
			)
		)
	}
	
	@ViewBuilder
	var portrait: some View {
		let height: CGFloat = 500.0
		GeometryReader { geometry in
			let absoluteFrame = geometry.frame(in: .named("fixed"))
			let yOffset: CGFloat = -absoluteFrame.minY
			let yProgress: CGFloat = yOffset / height
			
			portraitImage
				.scaleEffect(1 - (0.25 * yProgress))
				.offset(y: 0.75 * yOffset)
				.background {
					textBackground
						.padding(.top, -64)
					// this looks ridiculous but it feels right ok
						.blur(radius: 16 * yProgress)
						.opacity(1.0 - 0.5 * yProgress)
						.offset(y: 0.4 * yOffset)
						.scaleEffect(1 + 0.1 * yProgress)
						.blendMode(.plusDarker)
				}
				.overlay(alignment: .top) {
					codeNameLabel
						.frame(height: 44)
						.offset(y: -44 + yOffset)
				}
			.padding(.bottom)
			.mask(alignment: .bottom) {
				Rectangle().frame(height: 1500)
			}
			.background {
				gradient
					.padding(.top, yOffset)
			}
			.navigationTitle(yOffset > 0 ? agent.displayName : "")
		}
		.frame(height: height)
	}
	
	var portraitImage: some View {
		AgentImage.fullPortrait(agent.id)
		// roundabout way to ignore the horizontal size of the image, since it's mostly transparent on the sides
			.frame(width: 2000)
			.frame(width: 1)
			.frame(maxWidth: .infinity)
	}
	
	var codeNameLabel: some View {
		Text("\"\(agent.developerName)\"")
			.font(.title3.weight(.medium))
			.foregroundStyle(.white)
			.padding(.horizontal, 12)
			.padding(.vertical, 4)
			.background(Color.black.opacity(0.32), in: Capsule())
	}
	
	var textBackground: some View {
		agent.background?.view(renderingMode: .template)
			.foregroundColor(.black)
			.opacity(0.15)
	}
	
	@ViewBuilder
	var gradient: some View {
		let colors = (agent.backgroundGradientColors ?? []).reversed().map { $0.wrappedValue ?? .clear }
		if let firstColor = colors.first {
			LinearGradient(
				stops: zip(colors, [0, 0.4, 0.8, 1]).map(Gradient.Stop.init),
				startPoint: .top,
				endPoint: .bottom
			)
			.overlay(alignment: .top) {
				let height: CGFloat = 1000
				firstColor.frame(height: height).offset(y: -height)
			}
			.padding(.top, -160)
		}
	}
	
	var descriptionBox: some View {
		VStack(alignment: .leading, spacing: 12) {
			ReconSectionHeader("Biography", systemImage: "person.fill", tint: primaryAgentColor ?? .accentColor)
			
			if let role = agent.role {
				HStack(spacing: 8) {
					role.displayIcon
						.view(renderingMode: .template)
						.frame(width: 16, height: 16)
						.foregroundStyle(primaryAgentColor ?? .accentColor)
						.frame(width: 28, height: 28)
						.background((primaryAgentColor ?? .accentColor).opacity(0.14), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
					
					Text(role.displayName)
						.font(.subheadline.weight(.bold))
					
					Spacer()
				}
			}
			
			if let description = agent.description {
				alignedMultilineText(description)
					.font(.subheadline)
					.foregroundStyle(.secondary)
			}
			
			Divider()
				.opacity(0.35)
		}
	}
	
	@ViewBuilder
	func abilitiesBox(scrollView: ScrollViewProxy) -> some View {
		let boxID = "ability box"
		VStack(alignment: .leading, spacing: 14) {
			ReconSectionHeader("Abilities", systemImage: "sparkles", tint: primaryAgentColor ?? .accentColor)
			
			HStack(spacing: 4) {
				ForEach(agent.abilitiesInOrder, id: \.slot) { ability in
					let isActive = activeAbilitySlot == ability.slot
					Button {
						withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
							activeAbilitySlot = ability.slot
							scrollView.scrollTo(boxID, anchor: .bottom)
						}
					} label: {
						icon(for: ability)
							.frame(height: 24)
							.padding(8)
							.frame(maxWidth: .infinity)
							.background {
								if isActive {
									Capsule()
										.fill(Color.elevatedSegmentThumb)
										.overlay {
											Capsule()
												.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.5)
										}
										.shadow(
											color: colorScheme == .light ? .black.opacity(0.08) : .clear,
											radius: 4, x: 0, y: 2
										)
										.matchedGeometryEffect(id: 0, in: segmentNamespace)
								}
							}
							.foregroundStyle(isActive ? (primaryAgentColor ?? Color.accentColor) : Color.secondary)
							.contentShape(Capsule())
					}
					.buttonStyle(.plain)
				}
			}
			.padding(4)
			.background(Color.tertiaryGroupedBackground, in: Capsule())
			.overlay {
				Capsule()
					.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 0.75)
			}
			
			if let ability = agent.ability(activeAbilitySlot) {
				VStack(alignment: .leading, spacing: 8) {
					HStack(spacing: 8) {
						Text(ability.displayName)
							.font(.headline.weight(.bold))
							.animation(nil, value: activeAbilitySlot)
						
						Text(slotDisplayName(ability.slot))
							.font(.caption2.weight(.bold))
							.foregroundStyle(primaryAgentColor ?? Color.accentColor)
							.padding(.horizontal, 8)
							.padding(.vertical, 3)
							.background((primaryAgentColor ?? Color.accentColor).opacity(0.14), in: Capsule())
					}
					
					alignedMultilineText(ability.description)
						.font(.subheadline)
						.foregroundStyle(.secondary)
				}
			}
		}
		.id(boxID)
	}
	
	private func slotDisplayName(_ slot: AgentInfo.Ability.Slot) -> LocalizedStringKey {
		switch slot {
		case .passive: return "Passive"
		case .grenade, .ability1: return "Basic"
		case .ability2: return "Signature"
		case .ultimate: return "Ultimate"
		}
	}
	
	func alignedMultilineText(_ text: String) -> some View {
		Text(text)
			.frame(maxWidth: .infinity, alignment: .leading)
	}
	
	@ViewBuilder
	func icon(for ability: AgentInfo.Ability) -> some View {
		if let icon = ability.displayIcon {
			icon.view(renderingMode: .template)
		} else {
			Text(ability.slot.rawValue)
				.font(.caption)
				.fontWeight(.semibold)
				.padding(.horizontal, 4)
		}
	}
}

#if DEBUG
struct AgentInfoView_Previews: PreviewProvider, PreviewProviderWithAssets {
	static func previews(assets: AssetCollection) -> some View {
		NavigationView {
			NavigationLink("Example" as String, isActive: .constant(true)) {
				AgentInfoView(agent: assets.agents[.harbor]!)
			}
		}
	}
}
#endif
