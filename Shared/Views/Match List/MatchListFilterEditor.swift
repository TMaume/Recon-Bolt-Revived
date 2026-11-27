import SwiftUI
import ValorantAPI

struct MatchListFilterEditor: View {
	@Binding var filter: MatchListFilter
	@Environment(\.dismiss) private var dismiss
	
	var body: some View {
		NavigationStack {
			Form {
				Section {
					FilterSection(
						allowList: $filter.queues,
						toggleLabel: "Filter Queues",
						systemImage: "list.bullet",
						disclosureLabel: { Text("\($0) queue(s) selected", comment: "Match List Filter") },
						selectedCount: filter.queues.allowed.count
					)
				}
				
				Section {
					FilterSection(
						allowList: $filter.maps,
						toggleLabel: "Filter Maps",
						systemImage: "map",
						disclosureLabel: { Text("\($0) map(s) selected", comment: "Match List Filter") },
						selectedCount: filter.maps.allowed.count
					)
				}
				
				Section {
					Toggle(isOn: $filter.shouldShowUnfetched) {
						Label("Show Unfetched Matches", systemImage: "icloud.and.arrow.down")
					}
				} footer: {
					Text("""
						A match's queue is unknown until its details are fetched (by tapping it or performing the swipe action).
						Competitive matches after your placements can be identified without their details, however.
						""", comment: "Match List Filter"
					)
				}
			}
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
		
		var toggleLabel: LocalizedStringKey
		var systemImage: String
		var disclosureLabel: (Int) -> Text
		var selectedCount: Int
		
		@Environment(\.assets) var assets
		
		var body: some View {
			Toggle(isOn: $allowList.isEnabled) {
				Label(toggleLabel, systemImage: systemImage)
			}
			.font(.headline)
			.padding(.vertical, 6)
			
			DisclosureGroup {
				ForEach(ID.knownIDs(assets: assets), id: \.self) { id in
					Button {
						allowList.toggle(id)
					} label: {
						HStack {
							let isAllowed = allowList.allowed.contains(id)
							
							Image(systemName: "checkmark.circle")
								.symbolVariant(isAllowed ? .fill : .none)
							
							id.label
								.foregroundColor(.primary)
								.opacity(isAllowed && allowList.isEnabled ? 1 : 0.5)
						}
					}
				}
			} label: {
				disclosureLabel(selectedCount)
					.monospacedDigit()
			}
			.disabled(!allowList.isEnabled)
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
