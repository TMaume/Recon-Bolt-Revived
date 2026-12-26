import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - Shared Card & Typography Helpers

func wrappedSectionLabel(_ text: LocalizedStringKey, tint: Color = .accentColor) -> some View {
	Text(text)
		.textCase(.uppercase)
		.font(.system(size: 11, weight: .black))
		.tracking(1.3)
		.foregroundStyle(tint)
}

func wrappedCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
	content()
		.padding(14)
		.frame(maxWidth: .infinity, alignment: .leading)
		.background(Color.white.opacity(Double(0.07)), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
		.overlay {
			RoundedRectangle(cornerRadius: 16, style: .continuous)
				.strokeBorder(.white.opacity(Double(0.11)), lineWidth: 0.75)
		}
}

func wrappedStatChip(title: LocalizedStringKey, value: String, tint: Color) -> some View {
	VStack(alignment: .leading, spacing: 3) {
		Text(title)
			.font(.system(size: 10, weight: .bold))
			.tracking(0.6)
			.foregroundStyle(.white.opacity(Double(0.55)))
			.lineLimit(1)
			.minimumScaleFactor(0.72)
		Text(value)
			.font(.headline.weight(.black).monospacedDigit())
			.foregroundStyle(tint)
			.lineLimit(1)
			.minimumScaleFactor(0.7)
	}
	.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
	.padding(11)
	.background(Color.white.opacity(Double(0.07)), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
	.overlay {
		RoundedRectangle(cornerRadius: 12, style: .continuous)
			.strokeBorder(.white.opacity(Double(0.1)), lineWidth: 0.75)
	}
}

func wrappedMetricTile(title: LocalizedStringKey, value: String, subtitle: String? = nil, tint: Color = .white) -> some View {
	VStack(alignment: .leading, spacing: 4) {
		Text(title)
			.textCase(.uppercase)
			.font(.system(size: 10, weight: .bold))
			.tracking(0.6)
			.foregroundStyle(.white.opacity(Double(0.55)))
			.lineLimit(1)
			.minimumScaleFactor(0.75)
		Text(value)
			.font(.title3.weight(.black).monospacedDigit())
			.foregroundStyle(tint)
			.lineLimit(1)
			.minimumScaleFactor(0.65)
		if let subtitle {
			Text(subtitle)
				.font(.caption2)
				.foregroundStyle(.white.opacity(Double(0.6)))
				.lineLimit(2)
				.minimumScaleFactor(0.85)
		}
	}
	.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
	.padding(12)
	.background(Color.white.opacity(Double(0.07)), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
	.overlay {
		RoundedRectangle(cornerRadius: 14, style: .continuous)
			.strokeBorder(.white.opacity(Double(0.1)), lineWidth: 0.75)
	}
}

func wrappedTintColor(_ name: String) -> Color {
	switch name {
	case "gold": return .valorantGold
	case "red": return .valorantRed
	case "green": return .valorantPositive
	default: return .accentColor
	}
}

func wrappedRankName(for tier: Int?, seasons: SeasonCollection.Accessor?, actID: Act.ID? = nil) -> String {
	guard let tier, tier > 0 else { return String(localized: "Unranked") }
	let act = actID.flatMap { seasons?.act($0) } ?? seasons?.currentAct()
	return seasons?.tierInfo(number: tier, in: act)?.name ?? String(localized: "Tier \(tier)")
}

func wrappedFormatDuration(_ seconds: TimeInterval) -> String {
	let mins = Int(seconds / Double(60))
	let hours = mins / 60
	let remMins = mins % 60
	if hours > 0 {
		return String(localized: "\(hours)h \(remMins)m")
	}
	return String(localized: "\(remMins)m")
}

// MARK: - Interactive Quiz Card

struct ActWrappedQuizCard<Content: View>: View {
	let question: ActWrappedQuizQuestion
	@Binding var isRevealed: Bool
	@ViewBuilder let revealedContent: () -> Content

	@State private var selectedID: String?

	var body: some View {
		if isRevealed {
			revealedContent()
				.transition(.opacity.combined(with: .scale(scale: 0.97)))
		} else {
			wrappedCard {
				VStack(alignment: .leading, spacing: 12) {
					HStack {
						Label("GUESS YOUR STAT", systemImage: "questionmark.circle.fill")
							.font(.system(size: 11, weight: .black))
							.tracking(1.1)
							.foregroundStyle(Color.valorantGold)
						Spacer()
						Button("Reveal") {
							withAnimation(.spring(response: Double(0.35), dampingFraction: Double(0.85))) {
								isRevealed = true
							}
						}
						.font(.caption.weight(.bold))
						.foregroundStyle(.white.opacity(Double(0.65)))
					}

					Text(question.prompt)
						.font(.headline.weight(.bold))
						.foregroundStyle(.white)

					VStack(spacing: 8) {
						ForEach(question.options) { option in
							let isPicked = selectedID == option.id
							Button {
								selectedID = option.id
								let feedback = UINotificationFeedbackGenerator()
								feedback.notificationOccurred(option.isCorrect ? .success : .warning)
								DispatchQueue.main.asyncAfter(deadline: .now() + 0.55) {
									withAnimation(.spring(response: Double(0.35), dampingFraction: Double(0.85))) {
										isRevealed = true
									}
								}
							} label: {
								HStack {
									Text(option.title)
										.font(.subheadline.weight(.bold))
										.foregroundStyle(.white)
									Spacer()
									if isPicked {
										Image(systemName: option.isCorrect ? "checkmark.circle.fill" : "xmark.circle.fill")
											.foregroundStyle(option.isCorrect ? Color.valorantPositive : Color.valorantRed)
									} else {
										Image(systemName: "chevron.right")
											.font(.caption.weight(.bold))
											.foregroundStyle(.white.opacity(Double(0.4)))
									}
								}
								.padding(.horizontal, 12)
								.padding(.vertical, 10)
								.background(
									(isPicked
										? (option.isCorrect ? Color.valorantPositive.opacity(Double(0.24)) : Color.valorantRed.opacity(Double(0.24)))
										: Color.white.opacity(Double(0.08))),
									in: RoundedRectangle(cornerRadius: 11, style: .continuous)
								)
							}
							.buttonStyle(.plain)
							.disabled(selectedID != nil)
						}
					}
				}
			}
		}
	}
}

// MARK: - Hour Clock Bar Chart

struct ActWrappedHourClockChart: View {
	let buckets: [ActWrappedHourBucket]

	var body: some View {
		let maxMatches = max(1, buckets.map(\.matches).max() ?? 1)
		HStack(alignment: .bottom, spacing: 6) {
			ForEach(buckets) { bucket in
				let ratio = Double(bucket.matches) / Double(maxMatches)
				let tint: Color = bucket.matches == 0
					? .white.opacity(Double(0.12))
					: (bucket.winRate >= Double(52) ? Color.valorantPositive : (bucket.winRate >= Double(46) ? Color.valorantGold : Color.valorantRed))
				VStack(spacing: 4) {
					if bucket.matches > 0 {
						Text("\(Int(bucket.winRate.rounded()))%")
							.font(.system(size: 9, weight: .bold).monospacedDigit())
							.foregroundStyle(.white.opacity(Double(0.75)))
					}
					RoundedRectangle(cornerRadius: 5, style: .continuous)
						.fill(tint)
						.frame(height: max(6, CGFloat(ratio) * 64))
					Text(bucket.label)
						.font(.system(size: 9, weight: .semibold).monospacedDigit())
						.foregroundStyle(.white.opacity(Double(0.55)))
				}
				.frame(maxWidth: .infinity)
			}
		}
		.frame(height: 98, alignment: .bottom)
	}
}

// MARK: - RR Progression Canvas

struct ActWrappedRRChart: View {
	let points: [ActWrappedRRPoint]

	var body: some View {
		GeometryReader { geo in
			Canvas { context, size in
				guard points.count >= 2 else { return }
				let elos = points.map(\.elo)
				let minElo = elos.min() ?? 0
				let maxElo = max(minElo + 20, elos.max() ?? 100)
				let span = CGFloat(maxElo - minElo)
				let stepX = size.width / CGFloat(max(1, points.count - 1))

				var path = Path()
				var cgPoints: [CGPoint] = []
				for (idx, pt) in points.enumerated() {
					let x = CGFloat(idx) * stepX
					let normalizedY = CGFloat(pt.elo - minElo) / span
					let y = size.height - 8 - normalizedY * (size.height - 16)
					let p = CGPoint(x: x, y: y)
					cgPoints.append(p)
					if idx == 0 {
						path.move(to: p)
					} else {
						path.addLine(to: p)
					}
				}

				context.stroke(
					path,
					with: .linearGradient(
						Gradient(colors: [.accentColor, .valorantGold]),
						startPoint: .zero,
						endPoint: CGPoint(x: size.width, y: 0)
					),
					lineWidth: 2.2
				)

				for (idx, p) in cgPoints.enumerated() {
					let item = points[idx]
					if item.isPromo {
						let rect = CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)
						context.fill(Path(ellipseIn: rect), with: .color(.valorantPositive))
					} else if item.isDerank {
						let rect = CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)
						context.fill(Path(ellipseIn: rect), with: .color(.valorantRed))
					}
				}
			}
		}
		.frame(height: 82)
	}
}

// MARK: - Spatial Minimap Heatmap

struct ActWrappedHeatmapCanvas: View {
	let mapID: MapID
	let killPoints: [CGPoint]
	let deathPoints: [CGPoint]
	let showKills: Bool
	let showDeaths: Bool
	var minimapBucket: ImageBucket? = nil

	var body: some View {
		MapImage.minimap(mapID, bucket: minimapBucket)
			.overlay {
				Canvas { context, size in
					if showKills {
						for pt in killPoints {
							let center = CGPoint(x: pt.x * size.width, y: pt.y * size.height)
							let outer = CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)
							let inner = CGRect(x: center.x - 2.5, y: center.y - 2.5, width: 5, height: 5)
							context.fill(Path(ellipseIn: outer), with: .color(.valorantPositive.opacity(Double(0.22))))
							context.fill(Path(ellipseIn: inner), with: .color(.valorantPositive.opacity(Double(0.9))))
						}
					}
					if showDeaths {
						for pt in deathPoints {
							let center = CGPoint(x: pt.x * size.width, y: pt.y * size.height)
							let outer = CGRect(x: center.x - 8, y: center.y - 8, width: 16, height: 16)
							let inner = CGRect(x: center.x - 2.5, y: center.y - 2.5, width: 5, height: 5)
							context.fill(Path(ellipseIn: outer), with: .color(.valorantRed.opacity(Double(0.24))))
							context.fill(Path(ellipseIn: inner), with: .color(.valorantRed.opacity(Double(0.92))))
						}
					}
				}
				.drawingGroup()
			}
			.background(Color(red: 0.06, green: 0.08, blue: 0.12))
			.clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
			.overlay {
				RoundedRectangle(cornerRadius: 14, style: .continuous)
					.strokeBorder(.white.opacity(Double(0.12)), lineWidth: 0.75)
			}
	}
}
