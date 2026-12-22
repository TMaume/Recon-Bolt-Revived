import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import Combine

@available(iOS 16.0, *)
struct LoadingSection: View {
	var matchList: MatchList
	@Binding var fetchedMatches: [MatchDetails]
	
	@State var fetchCount = 20
	@StateObject private var fetcher = MatchFetcher()
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.colorScheme) private var colorScheme
	
	private var sublist: ArraySlice<CompetitiveUpdate> {
		matchList.matches.prefix(fetchCount)
	}
	
	var body: some View {
		let fetchedCount = sublist.count { fetcher.matches.keys.contains($0.id) }
		let progressFraction: CGFloat = fetchCount > 0 ? CGFloat(fetchedCount) / CGFloat(fetchCount) : 0
		
		ScrollView {
			VStack(alignment: .leading, spacing: 18) {
				SettingsHeroCard(
					icon: "arrow.down.circle.fill",
					title: "Load Data",
					subtitle: "To gather statistics, we first need to load matches to process. Note that large amounts can take a long time, especially when downloading for the first time!"
				)
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Matches to load", systemImage: "tray.and.arrow.down.fill") {
						Text("\(fetchedCount)/\(fetchCount) loaded", comment: "Stats: match loading")
							.font(.caption.weight(.bold).monospacedDigit())
							.foregroundStyle(.secondary)
					}
					
					VStack(spacing: 14) {
						VStack(spacing: 4) {
							Text("Matches to load: **\(fetchCount)**", comment: "Stats: match loading")
								.font(.headline.weight(.bold).monospacedDigit())
							
							if let oldestTime = sublist.last?.startTime {
								Text("Data going back to \(oldestTime, format: .dateTime.year().month().day())", comment: "Stats: match loading")
									.foregroundStyle(.secondary)
									.font(.caption)
							}
						}
						.frame(maxWidth: .infinity)
						
						GeometryReader { _ in
							ZStack(alignment: .leading) {
								Capsule()
									.fill(Color.tertiaryGroupedBackground)
								if progressFraction > 0 {
									HorizontalFillCapsuleShape(fraction: Double(progressFraction), minWidth: 8)
										.fill(Color.accentColor)
								}
							}
						}
						.frame(height: 8)
						
						HStack(spacing: 8) {
							changeButtons(magnitude: 1)
							changeButtons(magnitude: 10)
							changeButtons(magnitude: 100)
							
							Button {
								fetchCount = matchList.matches.count
							} label: {
								Text("All \(matchList.matches.count)", comment: "Stats: match loading")
									.font(.caption.weight(.bold).monospacedDigit())
									.foregroundStyle(fetchCount == matchList.matches.count ? .secondary : Color.accentColor)
									.frame(maxWidth: .infinity, maxHeight: .infinity)
									.padding(.horizontal, 8)
									.padding(.vertical, 8)
									.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
							}
							.buttonStyle(.reconCardPress)
							.disabled(fetchCount == matchList.matches.count)
						}
						.onAppear {
							fetchCount = clamp(fetchCount)
						}
						
						Button {
							fetcher.fetchMatches(withIDs: sublist.lazy.map(\.id), load: load)
						} label: {
							HStack(spacing: 8) {
								Image(systemName: "arrow.down.circle.fill")
								Text("Load Latest \(fetchCount) Match(es)", comment: "Stats: match loading")
									.font(.body.weight(.semibold))
							}
							.foregroundStyle(.white)
							.frame(maxWidth: .infinity)
							.padding(.vertical, 12)
							.background(Color.accentColor, in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous))
						}
						.buttonStyle(.reconCardPress)
					}
					.padding(14)
					.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
				}
				
				if !fetcher.errors.isEmpty {
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Errors", systemImage: "exclamationmark.triangle.fill", tint: .valorantRed)
						
						NavigationLink {
							errorList()
						} label: {
							HStack(spacing: 12) {
								Image(systemName: "exclamationmark.triangle.fill")
									.font(.system(size: 15, weight: .bold))
									.foregroundStyle(Color.valorantRed)
									.frame(width: 34, height: 34)
									.background(Color.valorantRed.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
								
								VStack(alignment: .leading, spacing: 2) {
									Text("\(fetcher.errors.count) Error(s)", comment: "Stats: match loading")
										.font(.subheadline.weight(.bold).monospacedDigit())
										.foregroundStyle(.primary)
									
									Text("The remaining \(fetcher.matches.count) match(es) loaded correctly and are displayed below.", comment: "Stats: match loading")
										.font(.caption.monospacedDigit())
										.foregroundStyle(.secondary)
								}
								
								Spacer()
								
								Image(systemName: "chevron.right")
									.font(.caption.weight(.semibold))
									.foregroundStyle(.tertiary)
							}
							.padding(14)
							.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .valorantRed)
						}
						.buttonStyle(.reconCardPress)
					}
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.onReceive(fetcher.objectWillChange
			.debounce(for: 0.2, scheduler: DispatchQueue.main)
		) { _ in
			fetchedMatches = sublist.compactMap { fetcher.matches[$0.id] }
		}
		.task(id: fetchCount) {
			let ids = sublist.map(\.id)
			await fetcher.preloadCached(for: ids)
			let updated = ids.compactMap { fetcher.matches[$0] }
			if !updated.isEmpty {
				fetchedMatches = updated
			}
		}
		.onDisappear {
			fetcher.cancelFetching()
		}
	}
	
	func errorList() -> some View {
		let errorMatches = matchList.matches.compactMap { match -> (match: CompetitiveUpdate, error: Error)? in
			guard let error = fetcher.errors[match.id] else { return nil }
			return (match, error)
		}
		return ScrollView {
			LazyVStack(spacing: 0) {
				ForEach(Array(errorMatches.enumerated()), id: \.element.match.id) { index, item in
					if index > 0 {
						SettingsRowDivider(leadingInset: 16)
					}
					NavigationLink {
						errorDetails(item.error, for: item.match)
					} label: {
						HStack {
							Text(item.match.startTime, format: .dateTime.year().month().day().hour().minute())
								.font(.subheadline.weight(.medium).monospacedDigit())
								.foregroundStyle(.primary)
							Spacer()
							Image(systemName: "chevron.right")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.tertiary)
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 12)
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
				}
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Match Loading Errors")
	}
	
	func errorDetails(_ error: Error, for match: CompetitiveUpdate) -> some View {
		ScrollView {
			VStack(alignment: .leading, spacing: 16) {
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Match", systemImage: "gamecontroller.fill")
					
					VStack(alignment: .leading, spacing: 6) {
						if let mapID = match.mapID {
							MapImage.LabelText(mapID: mapID)
								.font(.headline.weight(.bold))
						}
						Text(match.id.description)
							.font(.caption.monospaced())
							.foregroundStyle(.secondary)
					}
					.frame(maxWidth: .infinity, alignment: .leading)
					.padding(14)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
				}
				
				VStack(alignment: .leading, spacing: 8) {
					ReconSectionHeader("Error", systemImage: "exclamationmark.triangle.fill", tint: .valorantRed)
					
					Text(error.localizedDescription)
						.font(.subheadline)
						.foregroundStyle(.primary)
						.frame(maxWidth: .infinity, alignment: .leading)
						.padding(14)
						.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .valorantRed)
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationBarTitleDisplayMode(.inline)
		.navigationTitle("Error Details")
		.toolbar {
			Button {
				UIPasteboard.general.string = "\(match.id)\n\(error.localizedDescription)"
			} label: {
				Label(String(localized: "Copy Error", comment: "Stats: error details: accessibility label"), systemImage: "doc.on.doc")
			}
		}
	}
	
	@ViewBuilder
	func changeButtons(magnitude: Int) -> some View {
		if magnitude <= matchList.matches.count {
			VStack(spacing: 6) {
				changeButton(increment: +magnitude)
				changeButton(increment: -magnitude)
			}
		}
	}
	
	func changeButton(increment: Int) -> some View {
		let isDisabled = clamp(fetchCount + increment) == fetchCount
		return Button {
			fetchCount = clamp(fetchCount + increment)
		} label: {
			Text(increment > 0 ? "+\(increment)" : "\(increment)")
				.font(.caption.weight(.bold).monospacedDigit())
				.foregroundStyle(isDisabled ? .tertiary : .primary)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 7)
				.background(Color.tertiaryGroupedBackground, in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
		}
		.buttonStyle(.reconCardPress)
		.disabled(isDisabled)
	}
	
	func clamp(_ count: Int) -> Int {
		guard !matchList.matches.isEmpty else { return 0 }
		return count.clamped(to: 1...matchList.matches.count)
	}
}

@MainActor
private final class MatchFetcher: ObservableObject {
	private static let maxConcurrentFetches = 4
	
	@Published var matches: [Match.ID: MatchDetails] = [:]
	@Published var errors: [Match.ID: Error] = [:]
	@Published var fetchCount = 0 // so fetching less matches still changes the object
	private var tokens: [Match.ID: AnyCancellable] = [:]
	private var fetchTask: Task<Void, Never>?
	
	func cancelFetching() {
		fetchTask?.cancel()
		fetchTask = nil
	}
	
	func preloadCached(for ids: [Match.ID]) async {
		let cached = await LocalDataProvider.shared.matchDetailsManager.cachedObjects(for: ids)
		for match in cached {
			matches[match.id] = match
		}
	}
	
	func fetchMatches(withIDs ids: some Collection<Match.ID>, load: @escaping ValorantLoadFunction) {
		fetchTask?.cancel()
		fetchCount = ids.count
		
		var seen: Set<Match.ID> = []
		var missingIDs: [Match.ID] = []
		for match in ids where seen.insert(match).inserted {
			if tokens[match] == nil {
				tokens[match] = LocalDataProvider.shared.matchDetailsManager
					.objectPublisher(for: match)
					.receive(on: DispatchQueue.main)
					.sink { [weak self] in
						self?.matches[match] = $0.value
						self?.errors[match] = nil
					}
			}
			if matches[match] == nil {
				missingIDs.append(match)
			}
		}
		
		guard !missingIDs.isEmpty else { return }
		fetchTask = Task { @MainActor [weak self] in
			await load { client in
				await withTaskGroup(of: Void.self) { group in
					var nextIndex = 0
					for _ in 0..<min(Self.maxConcurrentFetches, missingIDs.count) {
						let match = missingIDs[nextIndex]
						nextIndex += 1
						group.addTask {
							await self?.fetchSingleMatch(match, using: client)
						}
					}
					for await _ in group {
						if Task.isCancelled { break }
						if nextIndex < missingIDs.count {
							let nextMatch = missingIDs[nextIndex]
							nextIndex += 1
							group.addTask {
								await self?.fetchSingleMatch(nextMatch, using: client)
							}
						}
					}
				}
			}
		}
	}
	
	private func fetchSingleMatch(_ match: Match.ID, using client: ValorantClient) async {
		guard !Task.isCancelled else { return }
		do {
			try await MatchDetails.autoUpdate(for: match, using: client)
		} catch is CancellationError {
			return
		} catch let urlError as URLError where urlError.code == .cancelled {
			return
		} catch {
			guard !Task.isCancelled else { return }
			self.errors[match] = error
		}
	}
}

#if DEBUG
@available(iOS 16.0, *)
struct LoadingSection_Previews: PreviewProvider {
	static var previews: some View {
		Container(matchList: PreviewData.matchList)
			.withToolbar()
	}
	
	struct Container: View {
		var matchList: MatchList
		@State var fetchedMatches: [MatchDetails] = []
		
		var body: some View {
			LoadingSection(matchList: matchList, fetchedMatches: $fetchedMatches)
		}
	}
}
#endif
