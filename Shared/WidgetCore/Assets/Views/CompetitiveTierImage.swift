import SwiftUI

public struct CompetitiveTierImage: View {
	@Environment(\.seasons) private var seasons
	
	public var tier: Int
	public var tierInfo: CompetitiveTier?
	public var act: Act?
	public var actID: Act.ID?
	public var time: Date?
	
	public init(
		tier: Int = 0,
		tierInfo: CompetitiveTier? = nil,
		act: Act? = nil,
		actID: Act.ID? = nil,
		time: Date? = nil
	) {
		self.tier = tier
		self.tierInfo = tierInfo
		self.act = act
		self.actID = actID
		self.time = time
	}
	
	public var body: some View {
		if
			let tierInfo = tierInfo
				?? seasons?.tierInfo(number: tier, in: act)
				?? seasons?.tierInfo(number: tier, in: actID)
				?? seasons?.currentTierInfo(number: tier, at: time),
			let icon = tierInfo.icon
		{
			icon.view(shouldLoadImmediately: true)
				.scaledToFit()
		} else {
			Circle().opacity(Double(0.1))
				.aspectRatio(1, contentMode: .fit)
		}
	}
}

public extension CompetitiveTierImage {
	init(tierInfo: CompetitiveTier?) {
		self.tier = tierInfo?.number ?? 0
		self.tierInfo = tierInfo
	}
}

#if DEBUG
struct CompetitiveTierImage_Previews: PreviewProvider {
	static var previews: some View {
		VStack {
			CompetitiveTierImage(tier: 0)
			CompetitiveTierImage(tier: 14)
			CompetitiveTierImage(tier: 22)
			CompetitiveTierImage(tier: 24)
			CompetitiveTierImage(tier: 42)
		}
		.fixedSize()
		.padding()
		.background(Color(.darkGray))
		.previewLayout(.sizeThatFits)
	}
}
#endif
