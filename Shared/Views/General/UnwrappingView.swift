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

struct AssetsUnwrappingView<Content: View>: View {
	@ViewBuilder var content: (_ assets: AssetCollection) -> Content
	
	@Environment(\.assets) private var assets
	
	var body: some View {
		UnwrappingView(
			value: assets,
			placeholder: "Assets not loaded!",
			placeholderIcon: "square.stack.3d.up.slash",
			content: content
		)
	}
}
