import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct MatchListFilterEditor: View {
	@Binding var filter: MatchListFilter
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		NavigationStack {
			ScrollView {
				VStack(alignment: .leading, spacing: 18) {
					FilterSection(
						allowList: $filter.queues,
						sectionTitle: "Queues",
						toggleLabel: "Filter Queues",
						systemImage: "list.bullet",
						disclosureLabel: { Text("\($0) queue(s) selected", comment: "Match List Filter") },
						selectedCount: filter.queues.allowed.count
					)
					
					FilterSection(
						allowList: $filter.maps,
						sectionTitle: "Maps",
						toggleLabel: "Filter Maps",
						systemImage: "map",
						disclosureLabel: { Text("\($0) map(s) selected", comment: "Match List Filter") },
						selectedCount: filter.maps.allowed.count
					)
					
					VStack(alignment: .leading, spacing: 8) {
						ReconSectionHeader("Unfetched Matches", systemImage: "icloud.and.arrow.down")
						
						SettingsToggleCard(
							icon: "icloud.and.arrow.down",
							title: "Show Unfetched Matches",
							isOn: $filter.shouldShowUnfetched,
							footer: """
								A match's queue is unknown until its details are fetched (by tapping it or performing the swipe action).
								Competitive matches after your placements can be identified without their details, however.
								"""
						)
					}
				}
				.padding(16)
			}
			.background(Color.groupedBackground.ignoresSafeArea())
			.navigationTitle("Filter Match List")
			.navigationBarTitleDisplayMode(.inline)
			.toolbar {
				if filter.isActive {
					ToolbarItem(placement: .cancellationAction) {
						Button("Reset", role: .destructive) {
							filter = MatchListFilter()
						}
					}
				}
				ToolbarItem(placement: .confirmationAction) {
					Button { dismiss() } label: {
						Text("Done").fontWeight(.semibold)
					}
				}
			}
		}
	}
	
	private struct FilterSection<ID: FilterableID>: View {
		@Binding var allowList: MatchListFilter.AllowList<ID>
		
		var sectionTitle: LocalizedStringKey
		var toggleLabel: LocalizedStringKey
		var systemImage: String
		var disclosureLabel: (Int) -> Text
		var selectedCount: Int
		
		@Environment(\.assets) private var assets
		@Environment(\.colorScheme) private var colorScheme
		@State private var isExpanded = false
		
		var body: some View {
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader(sectionTitle, systemImage: systemImage)
				
				SettingsCard {
					Toggle(isOn: $allowList.isEnabled.animation(.spring(response: Double(0.28), dampingFraction: Double(0.84)))) {
						HStack(spacing: 12) {
							Image(systemName: systemImage)
								.font(.system(size: 15, weight: .semibold))
								.foregroundStyle(Color.accentColor)
								.frame(width: 28, height: 28)
								.background(Color.accentColor.opacity(Double(0.14)), in: RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous))
							
							Text(toggleLabel)
								.font(.body.weight(.medium))
								.foregroundStyle(.primary)
						}
					}
					.padding(.horizontal, 14)
					.padding(.vertical, 12)
					
					SettingsRowDivider(leadingInset: 54)
					
					Button {
						withAnimation(.spring(response: Double(0.28), dampingFraction: Double(0.84))) {
							isExpanded.toggle()
						}
					} label: {
						HStack(spacing: 8) {
							disclosureLabel(selectedCount)
								.font(.subheadline.weight(.medium))
								.monospacedDigit()
								.foregroundStyle(allowList.isEnabled ? .primary : .secondary)
							
							Spacer()
							
							Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
								.font(.caption.weight(.semibold))
								.foregroundStyle(.secondary)
						}
						.padding(.horizontal, 14)
						.padding(.vertical, 12)
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
					.disabled(!allowList.isEnabled)
					
					if isExpanded && allowList.isEnabled {
						SettingsRowDivider(leadingInset: 14)
						
						VStack(spacing: 0) {
							ForEach(Array(ID.knownIDs(assets: assets).enumerated()), id: \.element) { index, id in
								if index > 0 {
									SettingsRowDivider(leadingInset: 48)
								}
								let isAllowed = allowList.allowed.contains(id)
								Button {
									allowList.toggle(id)
								} label: {
									HStack(spacing: 12) {
										Image(systemName: isAllowed ? "checkmark.circle.fill" : "circle")
											.font(.body.weight(.semibold))
											.foregroundStyle(isAllowed ? Color.accentColor : Color.secondary.opacity(Double(0.6)))
											.frame(width: 22)
										
										id.label
											.font(.subheadline.weight(isAllowed ? .semibold : .regular))
											.foregroundStyle(.primary)
											.opacity(isAllowed ? 1 : Double(0.6))
										
										Spacer()
									}
									.padding(.horizontal, 14)
									.padding(.vertical, 10)
									.contentShape(Rectangle())
								}
								.buttonStyle(.reconCardPress)
							}
						}
					}
				}
			}
		}
	}
}

#if DEBUG
struct MatchListFilterEditor_Previews: PreviewProvider {
    static var previews: some View {
		HelperView()
    }
	
	struct HelperView: View {
		@State var filter = MatchListFilter(
			queues: .init(isEnabled: true, allowed: [.unrated, .competitive, .escalation]),
			maps: .init(isEnabled: true, allowed: [.haven, .bind])
		)
		
		var body: some View {
			MatchListFilterEditor(filter: $filter)
		}
	}
}
#endif
