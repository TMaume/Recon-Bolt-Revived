import SwiftUI
import ValorantAPI

struct LoginForm: View {
	@ObservedObject var accountManager: AccountManager
	@ObservedObject var webViewModel: RiotLoginWebViewModel
	@State var isSigningIn = false
	
	@Environment(\.loadWithErrorAlerts) private var load
	@Environment(\.dismiss) private var dismiss
	@Environment(\.colorScheme) private var colorScheme
	
	var body: some View {
		ZStack {
			RiotLoginWebView(model: webViewModel)
				.opacity(isSigningIn || webViewModel.loadError != nil ? 0.25 : 1)
				.disabled(isSigningIn || webViewModel.loadError != nil)
			
			if let loadError = webViewModel.loadError, !isSigningIn {
				VStack(spacing: 14) {
					Image(systemName: "wifi.exclamationmark")
						.font(.system(size: 32, weight: .semibold))
						.foregroundStyle(Color.valorantRed)
					
					Text("Could Not Load Sign-In Page")
						.font(.headline)
						.multilineTextAlignment(.center)
					
					Text(loadError)
						.font(.footnote)
						.foregroundStyle(.secondary)
						.multilineTextAlignment(.center)
					
					Button {
						webViewModel.reload()
					} label: {
						Label("Retry", systemImage: "arrow.clockwise")
							.font(.subheadline.weight(.semibold))
							.foregroundStyle(.white)
							.frame(maxWidth: .infinity)
							.padding(.vertical, 10)
							.background(
								Color.accentColor,
								in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous)
							)
					}
					.buttonStyle(.plain)
				}
				.padding(20)
				.frame(maxWidth: 320)
				.background(
					Color.secondaryGroupedBackground,
					in: RoundedRectangle(cornerRadius: AppRadius.largeCard, style: .continuous)
				)
				.cardStroke(AppRadius.largeCard, colorScheme: colorScheme)
				.padding(.horizontal, 24)
			} else if isSigningIn || webViewModel.isLoading {
				ProgressView {
					if isSigningIn {
						Text("signing in…", comment: "Login Form")
					}
				}
				.padding()
				.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: AppRadius.nested, style: .continuous))
				.cardStroke(AppRadius.nested, colorScheme: colorScheme)
			}
		}
		.frame(maxWidth: .infinity, maxHeight: .infinity)
		.background(Color.groupedBackground.ignoresSafeArea())
		.overlay(alignment: .top) {
			if webViewModel.isLoading && webViewModel.estimatedProgress > Double(0) && webViewModel.estimatedProgress < Double(1) {
				ZStack(alignment: .leading) {
					Rectangle()
						.fill(Color.accentColor.opacity(0.15))
					HorizontalFillCapsuleShape(fraction: webViewModel.estimatedProgress, minWidth: 8)
						.fill(Color.accentColor)
				}
				.frame(height: 2.5)
				.animation(.easeOut(duration: 0.2), value: webViewModel.estimatedProgress)
			}
		}
		.onAppear {
			webViewModel.onAuthRedirect = { url, cookies in
				Task {
					await completeSignIn(redirectURL: url, cookies: cookies)
				}
			}
			webViewModel.loadIfNeeded()
		}
		.interactiveDismissDisabled(isSigningIn)
		.navigationTitle(Text("Sign In with your Riot account", comment: "Login Form"))
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItemGroup(placement: .cancellationAction) {
				Button { dismiss() } label: {
					Text("Cancel")
				}
			}
			ToolbarItemGroup(placement: .primaryAction) {
				if webViewModel.canGoBack {
					Button {
						webViewModel.goBack()
					} label: {
						Image(systemName: "chevron.backward")
					}
					.disabled(isSigningIn)
				}
				
				Button {
					webViewModel.reload()
				} label: {
					Image(systemName: "arrow.clockwise")
				}
				.disabled(isSigningIn)
			}
		}
		.withToolbar(allowLargeTitles: false)
	}
	
	func completeSignIn(redirectURL: URL, cookies: [HTTPCookie]) async {
		isSigningIn = true
		defer { isSigningIn = false }
		
		await load {
			try await accountManager.addAccount(redirectURL: redirectURL, cookies: cookies)
			dismiss()
		}
	}
}

#if DEBUG
struct LoginForm_Previews: PreviewProvider {
	static var previews: some View {
		LoginForm(accountManager: .mocked, webViewModel: .init())
			.withToolbar()
	}
}
#endif
