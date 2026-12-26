import Combine
import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

// MARK: - VALORANT Running Warning Banner

struct ValorantRunningSettingsWarning: View {
	let message: LocalizedStringKey
	
	var body: some View {
		HStack(alignment: .top, spacing: 6) {
			Image(systemName: "exclamationmark.triangle.fill")
				.font(.caption.weight(.semibold))
				.foregroundStyle(.orange)
				.padding(.top, 1)
			Text(message)
				.font(.caption)
				.foregroundStyle(.secondary)
				.fixedSize(horizontal: false, vertical: true)
		}
		.frame(maxWidth: .infinity, alignment: .leading)
	}
}

// MARK: - Shared Riot Cloud Presence Guard

struct ValorantRunningObserver: ViewModifier {
	@Binding var isValorantRunning: Bool
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.socialManagerRef) private var socialManager
	
	private func refresh() {
		isValorantRunning = socialManager?.isValorantRunning(for: accountManager.activeAccount?.id) ?? false
	}
	
	func body(content: Content) -> some View {
		content
			.onAppear(perform: refresh)
			.onChange(of: accountManager.activeAccount?.id) { _ in
				refresh()
			}
			.onReceive(
				socialManager?.$myPresence.eraseToAnyPublisher()
					?? Empty(completeImmediately: false).eraseToAnyPublisher()
			) { _ in
				refresh()
			}
	}
}

extension View {
	func observingValorantRunning(_ isRunning: Binding<Bool>) -> some View {
		modifier(ValorantRunningObserver(isValorantRunning: isRunning))
	}
}

// MARK: - Add Crosshair to In-Game Slot Sheet

struct AddCrosshairToGameSheet: View {
	let profile: CrosshairProfile
	@State var cloudSettings: PlayerSettings?
	@State var parsedCloud: ParsedPlayerSettings?
	var onCompleted: (PlayerSettings, String) -> Void
	
	@EnvironmentObject private var accountManager: AccountManager
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	@State private var setAsActive = true
	@State private var isLoading = false
	@State private var isSaving = false
	@State private var errorText: String?
	@State private var isValorantRunning = false
	
	var body: some View {
		ScrollView {
			LazyVStack(alignment: .leading, spacing: 16) {
				previewHeaderCard
				
				activeToggleCard
				
				if isLoading {
					loadingCard
				} else if let parsedCloud {
					addToFreeSlotSection(parsedCloud)
					replaceSlotSection(parsedCloud)
				}
				
				if let errorText {
					HStack(alignment: .top, spacing: 8) {
						Image(systemName: "exclamationmark.triangle.fill")
							.foregroundStyle(Color.valorantRed)
						Text(errorText)
							.font(.caption)
							.foregroundStyle(Color.valorantRed)
					}
					.padding(14)
					.frame(maxWidth: .infinity, alignment: .leading)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme, accentTint: .valorantRed)
				}
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Add to In-Game")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .cancellationAction) {
				Button("Cancel") { dismiss() }
			}
		}
		.observingValorantRunning($isValorantRunning)
		.task {
			await CloudCrosshairCacheStore.shared.awaitLoaded()
			if cloudSettings == nil, let cached = CloudCrosshairCacheStore.shared.cachedSettings(for: accountManager.activeAccount?.id) {
				cloudSettings = cached
				parsedCloud = try? PlayerSettingsPayloadCodec.parse(cached.data)
			}
			if cloudSettings == nil || parsedCloud == nil {
				await loadCloud()
			}
		}
	}
	
	private var previewHeaderCard: some View {
		HStack(spacing: 12) {
			ZStack {
				RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
					.fill(Color(white: Double(0.14)))
				CrosshairCanvasView(layer: profile.primary, scale: 1.35)
			}
			.frame(width: 60, height: 60)
			
			VStack(alignment: .leading, spacing: 3) {
				Text(profile.name)
					.font(.headline.weight(.bold))
					.lineLimit(1)
				Text(profile.shareCode)
					.font(.system(.caption2, design: .monospaced))
					.foregroundStyle(.secondary)
					.lineLimit(2)
			}
			Spacer(minLength: 0)
		}
		.padding(14)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme, accentTint: appAccent)
	}
	
	private var activeToggleCard: some View {
		VStack(alignment: .leading, spacing: 8) {
			Toggle(isOn: $setAsActive) {
				VStack(alignment: .leading, spacing: 2) {
					Text("Set as Active Crosshair")
						.font(.subheadline.weight(.semibold))
					Text("Equip immediately after saving to your account.")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
			}
			.tint(appAccent)
			.padding(14)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			
			if isValorantRunning {
				ValorantRunningSettingsWarning(
					message: "VALORANT is currently running. Close the game on PC before uploading a crosshair so your changes aren't overwritten."
				)
				.padding(.horizontal, 4)
			} else {
				Text("Close VALORANT on PC before pushing — if the game is running, it will overwrite Riot Cloud when you exit.")
					.font(.caption)
					.foregroundStyle(.secondary)
					.padding(.horizontal, 4)
			}
		}
	}
	
	private var loadingCard: some View {
		HStack(spacing: 10) {
			ProgressView()
			Text("Checking available in-game crosshair slots...")
				.font(.subheadline)
				.foregroundStyle(.secondary)
			Spacer()
		}
		.padding(16)
		.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
	}
	
	private func addToFreeSlotSection(_ parsed: ParsedPlayerSettings) -> some View {
		let used = parsed.crosshairProfiles.count
		let total = parsed.maxCrosshairSlots
		let freeSlots = parsed.availableCrosshairSlots
		
		return VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("In-Game Slots", systemImage: "icloud.fill", tint: appAccent) {
				Text("\(used)/\(total) used")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			if freeSlots > 0 {
				Button {
					Task { await pushCrosshair(replacingSlot: nil) }
				} label: {
					HStack(spacing: 10) {
						if isSaving {
							ProgressView().tint(.white).controlSize(.small)
						} else {
							Image(systemName: "plus.circle.fill")
								.font(.subheadline.weight(.bold))
						}
						Text("Add to Next Free Slot (Slot \(used + 1))")
							.font(.subheadline.weight(.bold))
						Spacer()
					}
					.foregroundStyle(.white)
					.padding(.horizontal, 16)
					.padding(.vertical, 14)
					.background(
						(isValorantRunning || isSaving) ? Color.secondary.opacity(Double(0.35)) : appAccent,
						in: RoundedRectangle(cornerRadius: AppRadius.card, style: .continuous)
					)
				}
				.buttonStyle(.reconCardPress)
				.disabled(isSaving || isValorantRunning)
			} else {
				Text("All \(total) in-game slots are currently used. Tap a slot below to replace it.")
					.font(.caption)
					.foregroundStyle(.secondary)
					.padding(14)
					.frame(maxWidth: .infinity, alignment: .leading)
					.reconSurface(radius: AppRadius.card, colorScheme: colorScheme)
			}
		}
	}
	
	private func replaceSlotSection(_ parsed: ParsedPlayerSettings) -> some View {
		VStack(alignment: .leading, spacing: 0) {
			ReconSectionHeader("Or Replace an Existing Slot", systemImage: "arrow.triangle.2.circlepath")
				.padding(.bottom, 8)
			
			let profiles = parsed.crosshairProfiles
			ForEach(Array(profiles.enumerated()), id: \.offset) { index, existing in
				Button {
					Task { await pushCrosshair(replacingSlot: index) }
				} label: {
					HStack(spacing: 12) {
						ZStack {
							RoundedRectangle(cornerRadius: AppRadius.thumb, style: .continuous)
								.fill(Color(white: Double(0.14)))
							CrosshairCanvasView(layer: existing.primary, scale: 1.0)
						}
						.frame(width: 44, height: 44)
						
						VStack(alignment: .leading, spacing: 2) {
							Text(existing.name)
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(isValorantRunning ? .secondary : .primary)
								.lineLimit(1)
							Text(index == parsed.activeCrosshairIndex
								? LocalizedStringKey("Slot \(index + 1) · Active")
								: LocalizedStringKey("Slot \(index + 1)"))
								.font(.caption)
								.foregroundStyle(index == parsed.activeCrosshairIndex ? appAccent : .secondary)
						}
						
						Spacer()
						
						Text("Replace")
							.font(.caption.weight(.bold))
							.foregroundStyle(isValorantRunning ? Color.secondary : Color.valorantRed)
							.padding(.horizontal, 10)
							.padding(.vertical, 5)
							.background(
								(isValorantRunning ? Color.secondary : Color.valorantRed).opacity(Double(0.12)),
								in: Capsule()
							)
					}
					.padding(.horizontal, 14)
					.padding(.vertical, 10)
					.contentShape(Rectangle())
					.reconGroupedRow(
						position: .forIndex(index, count: profiles.count),
						radius: AppRadius.largeCard,
						colorScheme: colorScheme,
						dividerLeadingInset: 70
					)
				}
				.buttonStyle(.reconCardPress)
				.disabled(isSaving || isValorantRunning)
			}
		}
	}
	
	private func loadCloud() async {
		guard let client = accountManager.activeAccount?.client else {
			errorText = String(localized: "Sign in to access your Riot cloud settings.")
			return
		}
		isLoading = true
		errorText = nil
		defer { isLoading = false }
		
		do {
			let settings = try await client.getPlayerSettings()
			cloudSettings = settings
			parsedCloud = try PlayerSettingsPayloadCodec.parse(settings.data)
			CloudCrosshairCacheStore.shared.save(settings, for: accountManager.activeAccount?.id)
		} catch {
			errorText = error.localizedDescription
		}
	}
	
	private func pushCrosshair(replacingSlot slotIndex: Int?) async {
		guard !isValorantRunning else {
			errorText = String(localized: "VALORANT is currently running. Close the game on PC before uploading a crosshair.")
			return
		}
		guard let client = accountManager.activeAccount?.client,
			  let rawData = cloudSettings?.data else {
			errorText = String(localized: "Cloud settings not loaded.")
			return
		}
		isSaving = true
		errorText = nil
		defer { isSaving = false }
		
		do {
			let result = try PlayerSettingsPayloadCodec.addingCrosshairWithFormat(
				profile,
				into: rawData,
				replacingSlot: slotIndex,
				setActive: setAsActive
			)
			let logInfo = "format=\(result.wireFormat.rawValue) targetSlot=\(result.targetIndex)"
			AppLogger.crosshair.debug("[CrosshairPush] \(logInfo, privacy: .public) name=\(profile.name, privacy: .private)")
			try await client.savePlayerSettings(result.encodedData)
			
			var finalSettings = PlayerSettings(data: result.encodedData)
			var isVerified = false
			if let readBack = try? await client.getPlayerSettings(),
			   let parsedBack = try? PlayerSettingsPayloadCodec.parse(readBack.data) {
				let matchesSlot = parsedBack.crosshairProfiles.indices.contains(result.targetIndex)
					&& parsedBack.crosshairProfiles[result.targetIndex].name == profile.name
				if matchesSlot {
					finalSettings = readBack
					isVerified = true
				} else {
					let fallbackName = parsedBack.crosshairProfiles.elementIfValid(at: result.targetIndex)?.name
						?? String(localized: "previous settings")
					errorText = String(localized: "Upload succeeded, but Riot Cloud still shows \"\(fallbackName)\". Close VALORANT on PC and try again.")
					return
				}
			} else {
				AppLogger.crosshair.notice("[CrosshairPush] readBack skipped or failed; trusting HTTP 2xx")
			}
			
			CloudCrosshairCacheStore.shared.save(finalSettings, for: accountManager.activeAccount?.id)
			let msg = completionMessage(slotIndex: slotIndex, targetIndex: result.targetIndex, isVerified: isVerified)
			onCompleted(finalSettings, msg)
			dismiss()
		} catch {
			AppLogger.crosshair.error("[CrosshairPush] error=\(error.localizedDescription, privacy: .private)")
			errorText = error.localizedDescription
		}
	}
	
	private func completionMessage(slotIndex: Int?, targetIndex: Int, isVerified: Bool) -> String {
		if let slotIndex {
			return isVerified
				? String(localized: "Replaced Slot \(slotIndex + 1) with \"\(profile.name)\" (Verified in Riot Cloud).")
				: String(localized: "Replaced Slot \(slotIndex + 1) with \"\(profile.name)\".")
		}
		return isVerified
			? String(localized: "Added \"\(profile.name)\" to Slot \(targetIndex + 1) (Verified in Riot Cloud).")
			: String(localized: "Added \"\(profile.name)\" to Slot \(targetIndex + 1).")
	}
}
