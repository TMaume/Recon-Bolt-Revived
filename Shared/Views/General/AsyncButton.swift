import ReconBoltWidgetCore
import SwiftUI

struct AsyncButton<Label: View>: View {
	var role: ButtonRole? = nil
	var action: () async -> Void
	@ViewBuilder let label: () -> Label
	
	@MainActor
	@State private var isRunning = false
	@MainActor
	@State private var runningTask: Task<Void, Never>?
	
	var body: some View {
		Button(role: role) {
			guard runningTask == nil else { return }
			withAnimation(.easeInOut(duration: Double(0.15))) {
				isRunning = true
			}
			runningTask = Task { @MainActor in
				defer {
					runningTask = nil
					withAnimation(.easeInOut(duration: Double(0.15))) {
						isRunning = false
					}
				}
				await action()
			}
		} label: {
			label()
				.opacity(Double(isRunning ? 0.25 : 1))
				.overlay {
					if isRunning {
						ProgressView()
					}
				}
		}
		.disabled(isRunning)
		.onDisappear {
			runningTask?.cancel()
			runningTask = nil
			isRunning = false
		}
	}
}

extension AsyncButton where Label == Text {
	init(
		_ titleKey: LocalizedStringKey,
		role: ButtonRole? = nil,
		action: @escaping () async -> Void
	) {
		self.init(role: role, action: action) { Text(titleKey) }
	}
}

#if DEBUG
struct AsyncButton_Previews: PreviewProvider {
	static var previews: some View {
		Group {
			AsyncButton { AppLogger.app.debug("quick") } label: {
				Text(verbatim: "Quick")
			}
			
			AsyncButton {
				AppLogger.app.debug("long starting")
				await Task.sleep(seconds: 2, tolerance: 0.1)
				AppLogger.app.debug("long done")
			} label: {
				Text(verbatim: "Long")
			}
		}
		.padding()
		.buttonStyle(.bordered)
		.previewLayout(.sizeThatFits)
	}
}
#endif
