import ReconBoltWidgetCore
import SwiftUI

struct UnwrappingView<Value, Content: View>: View {
	let value: Value?
	let placeholder: Text
	var placeholderIcon: String? = nil
	@ViewBuilder var content: (Value) -> Content
	
	init(
		value: Value?,
		placeholder: LocalizedStringKey,
		placeholderIcon: String? = nil,
		@ViewBuilder content: @escaping (Value) -> Content
	) {
		self.init(value: value, placeholder: Text(placeholder), placeholderIcon: placeholderIcon, content: content)
	}
	
	init(
		value: Value?,
		placeholder: Text,
		placeholderIcon: String? = nil,
		@ViewBuilder content: @escaping (Value) -> Content
	) {
		self.value = value
		self.placeholder = placeholder
		self.placeholderIcon = placeholderIcon
		self.content = content
	}
	
	init(value: Value?, placeholder: Text) where Value == String, Content == Text {
		self.init(value: value, placeholder: placeholder) { Text($0) }
	}
	
	var body: some View {
		if let value {
			content(value)
		} else if let placeholderIcon {
			VStack(spacing: 10) {
				Image(systemName: placeholderIcon)
					.font(.system(size: 34, weight: .light))
					.foregroundStyle(.secondary)
				placeholder
					.font(.headline)
					.foregroundStyle(.secondary)
					.multilineTextAlignment(.center)
			}
			.padding(24)
			.frame(maxWidth: .infinity, maxHeight: .infinity)
			.background(Color.groupedBackground)
		} else {
			placeholder
				.foregroundColor(.secondary)
				.frame(maxWidth: .infinity, maxHeight: .infinity)
		}
	}
}

struct DefaultAssetsLoadingView: View {
	var body: some View {
		VStack(spacing: 12) {
			ProgressView()
			Text("Loading Assets…")
				.font(.subheadline.weight(.medium))
				.foregroundStyle(.secondary)
		}
		.padding(24)
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(Color.groupedBackground.ignoresSafeArea())
	}
}

struct AssetsUnwrappingView<Content: View, LoadingPlaceholder: View>: View {
	@ViewBuilder var loadingPlaceholder: () -> LoadingPlaceholder
	@ViewBuilder var content: (_ assets: AssetCollection) -> Content
	
	@Environment(\.assets) private var assets
	@Environment(\.assetManager) private var assetManager
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	
	init(
		@ViewBuilder loadingPlaceholder: @escaping () -> LoadingPlaceholder,
		@ViewBuilder content: @escaping (_ assets: AssetCollection) -> Content
	) {
		self.loadingPlaceholder = loadingPlaceholder
		self.content = content
	}
	
	var body: some View {
		Group {
			if let assets {
				content(assets)
					.transition(.opacity)
			} else if let assetManager {
				AssetLoadingGate(assetManager: assetManager, loadingPlaceholder: loadingPlaceholder)
					.transition(.opacity)
			} else {
				assetsErrorView(assetManager: nil)
					.transition(.opacity)
			}
		}
		.animation(reduceMotion ? nil : .easeOut(duration: Double(0.18)), value: assets != nil)
	}
}

extension AssetsUnwrappingView where LoadingPlaceholder == DefaultAssetsLoadingView {
	init(@ViewBuilder content: @escaping (_ assets: AssetCollection) -> Content) {
		self.loadingPlaceholder = { DefaultAssetsLoadingView() }
		self.content = content
	}
}

private struct AssetLoadingGate<LoadingPlaceholder: View>: View {
	@ObservedObject var assetManager: AssetManager
	@ViewBuilder var loadingPlaceholder: () -> LoadingPlaceholder
	
	var body: some View {
		if assetManager.isLoadingInitialAssets || assetManager.isDownloadingAssets || assetManager.error == nil {
			loadingPlaceholder()
		} else {
			assetsErrorView(assetManager: assetManager)
		}
	}
}

@ViewBuilder
private func assetsErrorView(assetManager: AssetManager?) -> some View {
	VStack(spacing: 12) {
		Image(systemName: "square.stack.3d.up.slash")
			.font(.system(size: 34, weight: .light))
			.foregroundStyle(.secondary)
		Text("Assets not loaded!")
			.font(.headline)
			.foregroundStyle(.secondary)
			.multilineTextAlignment(.center)
		if let assetManager {
			AsyncButton {
				await assetManager.tryLoadAssets()
			} label: {
				Label("Retry", systemImage: "arrow.clockwise")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.white)
					.padding(.horizontal, 18)
					.padding(.vertical, 9)
					.background(.tint, in: Capsule())
			}
			.buttonStyle(.plain)
			.padding(.top, 4)
		}
	}
	.padding(24)
	.frame(maxWidth: .infinity, maxHeight: .infinity)
	.background(Color.groupedBackground.ignoresSafeArea())
}

extension View {
	func skeletonCrossfade<V: Equatable>(value: V) -> some View {
		modifier(SkeletonCrossfadeModifier(value: value))
	}
}

private struct SkeletonCrossfadeModifier<V: Equatable>: ViewModifier {
	let value: V
	@Environment(\.accessibilityReduceMotion) private var reduceMotion
	
	func body(content: Content) -> some View {
		content.animation(reduceMotion ? nil : .easeOut(duration: Double(0.18)), value: value)
	}
}
