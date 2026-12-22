import ReconBoltWidgetCore
import SwiftUI
import ValorantAPI

struct MultifactorPromptView: View {
	let prompt: MultifactorPrompt
	var didSessionExpire = false
	
	@State var digits: [Int] = []
	
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ScrollView {
			VStack(spacing: 20) {
				VStack(spacing: 14) {
					Text("2-Factor Authentication")
						.font(.title2.weight(.semibold))
					
					HStack(spacing: 8) {
						ForEach(0..<prompt.info.codeLength, id: \.self) { i in
							let size = 30.0
							let isFilled = digits.indices.contains(i)
							let isActiveSlot = i == digits.count && digits.count < prompt.info.codeLength
							
							Text(digits.elementIfValid(at: i).map(String.init) ?? "_")
								.font(.system(size: size, weight: .medium))
								.monospacedDigit()
								.frame(width: size, height: size)
								.padding(8)
								.opacity(isFilled ? 1 : Double(0.45))
								.background(
									Color.secondaryGroupedBackground,
									in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
								)
								.overlay {
									RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
										.strokeBorder(
											isActiveSlot ? Color.accentColor : Color.cardBorder(for: colorScheme),
											lineWidth: isActiveSlot ? 1.5 : 0.5
										)
								}
						}
					}
					.overlay {
						CodeEntry(digits: $digits, maxLength: prompt.info.codeLength)
					}
					.onChange(of: digits) {
						if $0.count == prompt.info.codeLength {
							submit()
						}
					}
				}
				.padding(.top, 20)
				
				VStack(alignment: .leading, spacing: 10) {
					if didSessionExpire {
						Text("Your session has expired! Recon Bolt has tried to refresh it for you, but needs 2FA confirmation.")
							.font(.subheadline)
							.foregroundStyle(.primary)
							.frame(maxWidth: .infinity, alignment: .leading)
					}
					
					Text("A 2FA code has been sent to your email address \(prompt.info.email)")
						.font(.subheadline)
						.foregroundStyle(.secondary)
						.frame(maxWidth: .infinity, alignment: .leading)
				}
				.padding(16)
				.background(
					Color.secondaryGroupedBackground,
					in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
				)
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
			}
			.padding(.horizontal, 16)
			.padding(.vertical, 12)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Enter 2FA Code")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .cancellationAction) {
				Button { dismiss() } label: {
					Text("Cancel")
				}
			}
		}
		.withToolbar(allowLargeTitles: false)
	}
	
	func submit() {
		let code = digits.map(String.init).joined()
		prompt.completion(.success(code))
	}
}

struct CodeEntry: UIViewRepresentable {
	@Binding var digits: [Int]
	var maxLength: Int
	
	func makeUIView(context: Context) -> UIViewType {
		.init(digits: $digits, maxLength: maxLength)
	}
	
	func updateUIView(_ uiView: UIViewType, context: Context) {
		uiView.maxLength = maxLength
	}
	
	final class UIViewType: UIView, UIKeyInput, UITextInputTraits {
		@Binding var digits: [Int]
		var maxLength: Int
		
		var hasText: Bool { !digits.isEmpty }
		
		var keyboardType = UIKeyboardType.numberPad // has to be mutable to satisfy protocol requirement
		var textContentType: UITextContentType! = .oneTimeCode
		
		init(digits: Binding<[Int]>, maxLength: Int) {
			self._digits = digits
			self.maxLength = maxLength
			super.init(frame: .null)
			
			isUserInteractionEnabled = true
			addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(becomeFirstResponder)))
		}
		
		required init?(coder: NSCoder) {
			return nil
		}
		
		override func didMoveToWindow() {
			super.didMoveToWindow()
			becomeFirstResponder()
		}
		
		override var canBecomeFirstResponder: Bool { true }
		override var canBecomeFocused: Bool { true }
		
		func insertText(_ text: String) {
			let remaining = max(0, maxLength - digits.count)
			guard remaining > 0 else { return }
			let parsed = text.filter(\.isWholeNumber).compactMap { Int(String($0)) }
			guard !parsed.isEmpty else { return }
			digits.append(contentsOf: parsed.prefix(remaining))
		}
		
		func deleteBackward() {
			guard !digits.isEmpty else { return }
			digits.removeLast()
		}
	}
}

#if DEBUG
struct MultifactorPromptView_Previews: PreviewProvider {
	static var previews: some View {
		MultifactorPromptView(
			prompt: .init(
				info: .mocked(codeLength: 6, email: "jul***@***.com"),
				completion: { _ in }
			),
			didSessionExpire: true,
			digits: [4, 2, 0]
		)
	}
}
#endif
