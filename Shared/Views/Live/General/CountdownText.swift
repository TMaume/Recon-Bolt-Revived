import ReconBoltWidgetCore
import SwiftUI
import HandyOperators

struct CountdownText: View {
	var target: Date
	
	private static let alignedReferenceDate = Date(timeIntervalSinceReferenceDate: 0)
	
	private static let formatter = DateComponentsFormatter() <- {
		// DateComponentsFormatter gives us more control than RelativeDateTimeFormatter
		$0.unitsStyle = .positional
		$0.allowedUnits = [.day, .hour, .minute, .second]
	}
	
	private static let dayFormatter = DateComponentsFormatter() <- {
		$0.unitsStyle = .abbreviated
		$0.allowedUnits = [.day, .hour, .minute]
		$0.maximumUnitCount = 2
	}
	
	var body: some View {
		let now = Date.now
		let remaining = target.timeIntervalSince(now)
		if target <= now {
			Text("0:00")
				.monospacedDigit()
		} else if remaining < 24 * 3600, #available(iOS 16.0, *) {
			// this works better for sub-minute times, but shows days as hours, so we'll only use it for targets less than a day away
			Text(timerInterval: now...target)
				.monospacedDigit()
		} else {
			TimelineView(.periodic(from: Self.alignedReferenceDate, by: 60)) { context in
				if context.date >= target {
					Text("0:00")
						.monospacedDigit()
				} else {
					Text(Self.dayFormatter.string(from: context.date, to: target) ?? Self.formatter.string(from: context.date, to: target) ?? "0:00")
						.monospacedDigit()
				}
			}
		}
	}
}

#if DEBUG
struct CountdownText_Previews: PreviewProvider {
	static var previews: some View {
		VStack(spacing: 20) {
			ForEach([10, 100, 1000, 10_000, 100_000], id: \.self) { (length: TimeInterval) in
				CountdownText(target: .init(timeIntervalSinceNow: length))
			}
		}
		.padding()
		.previewLayout(.sizeThatFits)
	}
}
#endif
