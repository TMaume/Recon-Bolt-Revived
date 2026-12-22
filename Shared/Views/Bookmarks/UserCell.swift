import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct UserCell: View {
	let userID: User.ID
	var isSelected: Binding<Bool>? = nil
	var shouldAutoUpdate = false
	var usesCardSurface = false
	
	@LocalData var identity: Player.Identity?
	@LocalData var summary: CareerSummary?
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		if let isSelected {
			TransparentNavigationLink(isActive: isSelected) {
				MatchListView(userID: userID)
			} label: {
				rowContent
			}
			.if(usesCardSurface) { $0.buttonStyle(.reconCardPress) }
			.if(!usesCardSurface) { $0.padding(.vertical, 4) }
			.withLocalData($identity, id: userID)
			.withLocalData($summary, id: userID, shouldAutoUpdate: shouldAutoUpdate)
		} else {
			NavigationLink {
				MatchListView(userID: userID)
			} label: {
				rowContent
			}
			.if(usesCardSurface) { $0.buttonStyle(.reconCardPress) }
			.if(!usesCardSurface) { $0.padding(.vertical, 4) }
			.withLocalData($identity, id: userID)
			.withLocalData($summary, id: userID, shouldAutoUpdate: shouldAutoUpdate)
		}
	}
	
	private var rowContent: some View {
		let artworkSize = 54.0
		let rankSize = 50.0
		
		return HStack(spacing: 12) {
			Group {
				if let identity {
					PlayerCardImage.small(identity.cardID)
				} else {
					ZStack {
						Color.primary.opacity(Double(0.08))
						Image(systemName: "person.fill")
							.font(.title3)
							.foregroundStyle(.secondary)
					}
				}
			}
			.frame(width: artworkSize, height: artworkSize)
			.clipShape(RoundedRectangle(cornerRadius: AppRadius.compactCard - 2, style: .continuous))
			.cardStroke(AppRadius.compactCard - 2, colorScheme: colorScheme)
			
			VStack(alignment: .leading, spacing: 3) {
				UserLabel(userID: userID, shouldAutoUpdate: false)
					.lineLimit(1)
				
				if let identity {
					Text("Level \(identity.accountLevel)", comment: "Bookmark/Player List: player level")
						.font(.subheadline.monospacedDigit())
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
			}
			
			Spacer(minLength: 8)
			
			RankInfoView(summary: summary, size: rankSize)
			
			if usesCardSurface {
				Image(systemName: "chevron.right")
					.font(.caption.weight(.semibold))
					.foregroundStyle(.tertiary)
			}
		}
		.if(usesCardSurface) {
			$0
				.padding(12)
				.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
		}
	}
}

extension UserCell {
	init(userID: User.ID, isSelected: Binding<Bool>, shouldAutoUpdate: Bool = false) {
		self.init(
			userID: userID,
			isSelected: isSelected,
			shouldAutoUpdate: shouldAutoUpdate,
			usesCardSurface: false,
			identity: .init(id: userID),
			summary: .init(id: userID)
		)
	}
	
	init(userID: User.ID, shouldAutoUpdate: Bool = false, usesCardSurface: Bool = true) {
		self.init(
			userID: userID,
			isSelected: nil,
			shouldAutoUpdate: shouldAutoUpdate,
			usesCardSurface: usesCardSurface,
			identity: .init(id: userID),
			summary: .init(id: userID)
		)
	}
}

#if DEBUG
struct UserCell_Previews: PreviewProvider {
	static var previews: some View {
		List {
			UserCell(userID: PreviewData.userID, isSelected: .constant(false))
			
			UserCell(
				userID: PreviewData.userID,
				isSelected: .constant(false),
				identity: .init(preview: PreviewData.userIdentity),
				summary: .init(preview: PreviewData.summary)
			)
			.lockingLocalData()
		}
		.withToolbar()
	}
}
#endif
