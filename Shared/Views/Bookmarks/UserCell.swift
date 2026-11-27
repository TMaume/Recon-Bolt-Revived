import SwiftUI
import ValorantAPI

struct UserCell: View {
	let userID: User.ID
	@Binding var isSelected: Bool
	var shouldAutoUpdate = false
	
	@LocalData var identity: Player.Identity?
	@LocalData var summary: CareerSummary?
	
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		let artworkSize = 58.0
		let rankSize = 52.0
		
		TransparentNavigationLink(isActive: $isSelected) {
			MatchListView(userID: userID)
		} label: {
			HStack(spacing: 12) {
				Group {
					if let identity {
						PlayerCardImage.small(identity.cardID)
					} else {
						ZStack {
							Color.primary.opacity(0.08)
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
			}
		}
		.padding(.vertical, 4)
		.withLocalData($identity, id: userID)
		.withLocalData($summary, id: userID, shouldAutoUpdate: shouldAutoUpdate)
	}
}

extension UserCell {
	init(userID: User.ID, isSelected: Binding<Bool>, shouldAutoUpdate: Bool = false) {
		self.init(
			userID: userID,
			isSelected: isSelected,
			shouldAutoUpdate: shouldAutoUpdate,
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
