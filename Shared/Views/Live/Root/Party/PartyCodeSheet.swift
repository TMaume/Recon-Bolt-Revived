import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI
import UIKit

struct PartyCodeSheet: View {
	@Binding var party: Party
	let isOwner: Bool
	var onPartyChanged: () async -> Void = {}
	
	@State private var isUpdating = false
	@State private var didCopyCode = false
	@State private var copyResetTask: Task<Void, Never>?
	@State private var isShowingJoinAlert = false
	@State private var joinCodeInput = ""
	
	@Environment(\.valorantLoad) private var load
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	private var hasCode: Bool {
		!party.inviteCode.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
	}
	
	private var canModifyCode: Bool {
		isOwner && party.state != .inMatchmaking && !isUpdating
	}
	
	var body: some View {
		VStack(spacing: 18) {
			HStack {
				Color.clear
					.frame(width: 34, height: 34)
				
				Spacer()
				
				Text("Party Code")
					.font(.headline)
				
				Spacer()
				
				Button {
					dismiss()
				} label: {
					Image(systemName: "xmark")
						.font(.subheadline.weight(.bold))
						.foregroundStyle(Color.accentColor)
						.frame(width: 34, height: 34)
						.background(Color.tertiaryGroupedBackground, in: Circle())
				}
				.buttonStyle(.reconCardPress)
			}
			.padding(.top, 14)
			
			VStack(spacing: 0) {
				if hasCode {
					Button {
						UIPasteboard.general.string = party.inviteCode
						didCopyCode = true
						copyResetTask?.cancel()
						copyResetTask = Task {
							try? await Task.sleep(for: .seconds(1.5))
							guard !Task.isCancelled else { return }
							didCopyCode = false
						}
					} label: {
						HStack(spacing: 12) {
							Image(systemName: "doc.on.doc")
								.font(.body.weight(.medium))
								.foregroundStyle(Color.accentColor)
								.frame(width: 20)
							
							Text("Current Party Code")
								.foregroundStyle(.primary)
							Spacer()
							HStack(spacing: 8) {
								Text(party.inviteCode)
									.monospaced()
									.foregroundStyle(didCopyCode ? Color.valorantPositive : .secondary)
								Image(systemName: didCopyCode ? "checkmark" : "doc.on.doc")
									.font(.subheadline)
									.foregroundStyle(didCopyCode ? Color.valorantPositive : .secondary)
							}
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 14)
						.contentShape(Rectangle())
					}
					.buttonStyle(.reconCardPress)
					
					SettingsRowDivider(leadingInset: 48)
					
					Button {
						disableCode()
					} label: {
						rowLabel("Disable Code", systemImage: "xmark.circle", color: Color.accentColor)
					}
					.buttonStyle(.reconCardPress)
					.disabled(!canModifyCode)
					.opacity(canModifyCode ? 1 : Double(0.45))
				} else {
					Button {
						generateCode()
					} label: {
						rowLabel("Generate Code", systemImage: "plus.circle", color: Color.accentColor)
					}
					.buttonStyle(.reconCardPress)
					.disabled(!canModifyCode)
					.opacity(canModifyCode ? 1 : Double(0.45))
				}
				
				SettingsRowDivider(leadingInset: 48)
				
				Button {
					joinCodeInput = ""
					isShowingJoinAlert = true
				} label: {
					rowLabel("Join Party by Code", systemImage: "arrow.right.circle", color: Color.accentColor)
				}
				.buttonStyle(.reconCardPress)
				.disabled(isUpdating)
			}
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			.overlay {
				if isUpdating {
					RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
						.fill(.ultraThinMaterial)
						.overlay { ProgressView() }
				}
			}
			
			Spacer(minLength: 0)
		}
		.padding(.horizontal, 16)
		.background(Color.groupedBackground.ignoresSafeArea())
		.presentationDetents([.height(hasCode ? 260 : 220), .medium])
		.presentationDragIndicator(.visible)
		.onDisappear {
			copyResetTask?.cancel()
			copyResetTask = nil
		}
		.alert("Join Party", isPresented: $isShowingJoinAlert) {
			TextField("Party Code", text: $joinCodeInput)
				.textInputAutocapitalization(.characters)
				.autocorrectionDisabled()
			Button("Cancel", role: .cancel) {}
			Button("Join") {
				joinByCode()
			}
			.disabled(joinCodeInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
		} message: {
			Text("Enter the invite code of the party you want to join.")
		}
	}
	
	private func rowLabel(_ title: LocalizedStringKey, systemImage: String, color: Color) -> some View {
		HStack(spacing: 12) {
			Image(systemName: systemImage)
				.font(.body.weight(.medium))
				.foregroundStyle(color)
				.frame(width: 20)
			
			Text(title)
				.foregroundStyle(color)
			Spacer()
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 14)
		.contentShape(Rectangle())
	}
	
	private func generateCode() {
		Task {
			isUpdating = true
			defer { isUpdating = false }
			await load {
				party = try await $0.generatePartyCode(in: party.id)
			}
		}
	}
	
	private func disableCode() {
		Task {
			isUpdating = true
			defer { isUpdating = false }
			await load {
				party = try await $0.disablePartyCode(in: party.id)
			}
		}
	}
	
	private func joinByCode() {
		let normalized = joinCodeInput
			.trimmingCharacters(in: .whitespacesAndNewlines)
			.uppercased()
		guard !normalized.isEmpty else { return }
		Task {
			isUpdating = true
			defer { isUpdating = false }
			var joined = false
			await load {
				_ = try await $0.joinPartyByCode(normalized)
				joined = true
			}
			if joined {
				await onPartyChanged()
				dismiss()
			}
		}
	}
}
