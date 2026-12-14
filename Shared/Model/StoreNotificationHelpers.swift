import Foundation

enum StoreNotificationScheduleMath {
	struct BattlePassReminder: Equatable {
		let key: String
		let fireDate: Date
		let remainingHours: Int
	}
	
	static func isWithinQuietHours(
		_ date: Date,
		enabled: Bool,
		startHour: Int,
		endHour: Int,
		calendar: Calendar = .current
	) -> Bool {
		guard enabled else { return false }
		let start = ((startHour % 24) + 24) % 24
		let end = ((endHour % 24) + 24) % 24
		guard start != end else { return false }
		
		let hour = calendar.component(.hour, from: date)
		if start > end {
			return hour >= start || hour < end
		}
		return hour >= start && hour < end
	}
	
	static func adjustForQuietHours(
		_ date: Date,
		enabled: Bool,
		startHour: Int,
		endHour: Int,
		calendar: Calendar = .current
	) -> Date {
		guard isWithinQuietHours(
			date,
			enabled: enabled,
			startHour: startHour,
			endHour: endHour,
			calendar: calendar
		) else {
			return date
		}
		let start = ((startHour % 24) + 24) % 24
		let end = ((endHour % 24) + 24) % 24
		let hour = calendar.component(.hour, from: date)
		let startOfDay = calendar.startOfDay(for: date)
		
		let targetDay: Date
		if start > end && hour >= start {
			targetDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
		} else {
			targetDay = startOfDay
		}
		return calendar.date(bySettingHour: end, minute: 0, second: 0, of: targetDay) ?? date
	}
	
	static func battlePassReminderDates(
		endDate: Date,
		leadTimeHours: Int,
		isComplete: Bool,
		now: Date = Date()
	) -> [BattlePassReminder] {
		guard !isComplete, endDate > now else { return [] }
		let normalizedLead = max(1, leadTimeHours)
		var candidateHours = [normalizedLead]
		if normalizedLead < 72 {
			candidateHours.append(72)
		}
		
		var reminders: [BattlePassReminder] = []
		var seenHours: Set<Int> = []
		for hours in candidateHours where seenHours.insert(hours).inserted {
			let fireDate = endDate.addingTimeInterval(-TimeInterval(hours) * TimeInterval(3_600))
			guard fireDate > now else { continue }
			reminders.append(BattlePassReminder(
				key: "\(hours)h",
				fireDate: fireDate,
				remainingHours: hours
			))
		}
		return reminders.sorted { $0.fireDate < $1.fireDate }
	}
}

extension StoreNotificationContentBuilder {
	static func nightMarketLeavingSoon(
		remainingHours: Int,
		wishlistMatchCount: Int
	) -> NotificationPreviewContent {
		let phrase = remainingHoursPhrase(remainingHours)
		let body: String
		if wishlistMatchCount > 0 {
			let itemLabel = wishlistMatchCount == 1 ? "1 wishlisted skin" : "\(wishlistMatchCount) wishlisted skins"
			body = "Your Night Market closes in \(phrase) with \(itemLabel) still discounted."
		} else {
			body = "Your Night Market closes in \(phrase) — check your discounted offers before they're gone."
		}
		return NotificationPreviewContent(
			title: "Night Market Ending Soon",
			subtitle: nil,
			body: truncateText(body, limit: 140),
			routeExpandNightMarket: true,
			routeTarget: .store
		)
	}
	
	static func battlePassEndingSoon(
		name: String,
		currentTier: Int,
		totalTiers: Int,
		remainingHours: Int
	) -> NotificationPreviewContent {
		let phrase = remainingHoursPhrase(remainingHours)
		let passName = name.isEmpty ? "Battle Pass" : name
		let body = "\(passName) ends in \(phrase) — currently Tier \(currentTier)/\(totalTiers)."
		return NotificationPreviewContent(
			title: "Battle Pass Ending Soon",
			subtitle: nil,
			body: truncateText(body, limit: 140),
			routeExpandNightMarket: false,
			routeTarget: .battlePass
		)
	}
}
