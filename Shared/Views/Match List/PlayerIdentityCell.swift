import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import HandyOperators

struct PlayerIdentityCell: View {
	let user: User?
	let identity: Player.Identity?
	
	@Environment(\.assets) private var assets
	@Environment(\.shouldAnonymize) private var shouldAnonymize
	@Environment(\.colorScheme) private var colorScheme
	@AppStorage("UserLabel.canCopy") private var canCopy = true
	@AppStorage(AppSettings.PrivacyKeys.streamerMode) private var streamerMode = false
	@State private var didCopyName = false
	@State private var copyResetTask: Task<Void, Never>?
	
	var body: some View {
		VStack(spacing: 0) {
			VStack(alignment: .leading, spacing: 3) {
				HStack(spacing: 6) {
					HStack(spacing: 4) {
						if let user, !shouldAnonymize(user.id) {
							if streamerMode {
								Text("•••••")
									.fontWeight(.semibold)
									.lineLimit(1)
								
								Text("#••••")
									.foregroundStyle(.secondary)
									.lineLimit(1)
							} else {
								Text(user.gameName)
									.fontWeight(.semibold)
									.lineLimit(1)
								
								Text("#\(user.tagLine)")
									.foregroundStyle(.secondary)
									.lineLimit(1)
							}
						} else {
							Text("Player")
								.fontWeight(.semibold)
								.foregroundStyle(.secondary)
								.placeholder(if: user == nil)
						}
					}
					
					if didCopyName {
						Label("Copied", systemImage: "checkmark.circle.fill")
							.font(.caption.weight(.semibold))
							.foregroundStyle(Color.valorantPositive)
							.transition(.opacity)
					}
					
					Spacer(minLength: 0)
				}
				.contentShape(Rectangle())
				.onTapGesture {
					guard canCopy, !streamerMode, let user, !shouldAnonymize(user.id) else { return }
					UIPasteboard.general.string = "\(user.gameName)#\(user.tagLine)"
					AppHaptics.impact(.light)
					withAnimation(.easeInOut(duration: Double(0.15))) {
						didCopyName = true
					}
					copyResetTask?.cancel()
					copyResetTask = Task {
						try? await Task.sleep(for: .seconds(1.4))
						guard !Task.isCancelled else { return }
						withAnimation(.easeInOut(duration: Double(0.2))) {
							didCopyName = false
						}
					}
				}
				
				if let identity, let title = assets?.playerTitles[identity.titleID]?.titleText, !title.isEmpty {
					Text(title)
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
			
			if let identity {
				Divider().zIndex(1).overlay {
					Text("LVL \(identity.accountLevel)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.primary)
						.padding(.horizontal, 10)
						.padding(.vertical, 4)
						.background(Color.secondaryGroupedBackground, in: Capsule())
						.overlay(
							Capsule()
								.strokeBorder(Color.cardBorder(for: colorScheme), lineWidth: 1)
						)
				}
			}
			
			PlayerCardImage.wide(identity?.cardID)
				.fixedSize(horizontal: false, vertical: true) // idk why i suddenly need this but i do
			
			Divider()
		}
		.onDisappear { copyResetTask?.cancel() }
		.listRowInsets(.init())
		.listRowSeparator(.hidden, edges: .bottom) // the separator is inset, which doesn't look great
	}
}

#if DEBUG
struct PlayerIdentityCell_Previews: PreviewProvider {
	static var previews: some View {
		Group {
			PlayerIdentityCell(user: PreviewData.user, identity: PreviewData.userIdentity)
			PlayerIdentityCell(user: PreviewData.user, identity: PreviewData.userIdentity <- {
				$0.accountLevel = 6
				$0.cardID = .init("8d82ec0a-4c3b-8458-d0b6-e1bb900671cf")!
			})
		}
		.previewLayout(.sizeThatFits)
	}
}
#endif
