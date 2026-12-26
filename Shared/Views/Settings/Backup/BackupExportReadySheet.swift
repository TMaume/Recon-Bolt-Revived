import ReconBoltWidgetCore
import SwiftUI
import UIKit

struct BackupExportReadySheet: View {
	let result: BackupExportResult
	@Binding var documentExportURLs: [URL]
	let onDone: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		ScrollView {
			LazyVStack(spacing: 16) {
				heroCard
				summaryCard
				
				if result.isMultiFile {
					generatedArchivesSection
				}
				
				actionButtons
			}
			.padding(16)
		}
		.background(Color.groupedBackground.ignoresSafeArea())
		.navigationTitle("Export Complete")
		.navigationBarTitleDisplayMode(.inline)
		.toolbar {
			ToolbarItem(placement: .confirmationAction) {
				Button("Done", action: onDone)
			}
		}
		.background(
			DocumentExporterPresenter(urls: $documentExportURLs)
				.frame(width: 0, height: 0)
		)
	}
	
	private var heroCard: some View {
		Group {
			if result.isMultiFile {
				SettingsHeroCard(
					icon: "checkmark.seal.fill",
					title: "Backups Ready",
					subtitle: "\(result.parts.count) verified .rbbackup files have been created and sealed against tampering."
				)
			} else {
				SettingsHeroCard(
					icon: "checkmark.seal.fill",
					title: "Backup Ready",
					subtitle: "Your verified .rbbackup file has been created and sealed against tampering."
				)
			}
		}
	}
	
	private var summaryCard: some View {
		VStack(spacing: 0) {
			if result.isMultiFile {
				summaryRow(title: "Files", value: "\(result.parts.count)", position: .top)
				summaryRow(title: "Total Size", value: result.byteCount.formatted(.byteCount(style: .file)), position: .middle)
			} else {
				summaryRow(title: "File Name", value: result.fileURL.lastPathComponent, position: .top)
				summaryRow(title: "Archive Size", value: result.byteCount.formatted(.byteCount(style: .file)), position: .middle)
			}
			summaryRow(title: "Categories", value: "\(result.moduleCount)", position: .middle)
			summaryRow(title: "Items", value: "\(result.totalItems)", position: .middle)
			summaryRow(title: "Players", value: "\(result.playerCount)", position: .middle)
			summaryRow(
				title: "Protection",
				value: result.isEncrypted ? String(localized: "Password Protected") : String(localized: "Verified & Signed"),
				position: .middle
			)
			summaryRow(title: "Verification ID", value: result.fingerprint, monospaced: true, position: .bottom)
		}
	}
	
	private var generatedArchivesSection: some View {
		VStack(alignment: .leading, spacing: 8) {
			ReconSectionHeader("Generated Files", systemImage: "doc.on.doc.fill") {
				Text("\(result.parts.count)")
					.font(.caption.weight(.bold).monospacedDigit())
					.foregroundStyle(.secondary)
			}
			
			LazyVStack(spacing: 0) {
				ForEach(Array(result.parts.enumerated()), id: \.element.id) { index, part in
					archivePartRow(part: part, position: .forIndex(index, count: result.parts.count))
				}
			}
		}
	}
	
	private func archivePartRow(part: BackupExportPart, position: ReconGroupedRowPosition) -> some View {
		let formattedBytes = part.byteCount.formatted(.byteCount(style: .file))
		return HStack(spacing: 12) {
			Image(systemName: "lock.doc.fill")
				.font(.system(size: 16))
				.foregroundStyle(appAccent)
				.frame(width: 22)
			
			VStack(alignment: .leading, spacing: 2) {
				Text(part.label)
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(.primary)
				Text(part.fileURL.lastPathComponent)
					.font(.caption2.monospaced())
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.truncationMode(.middle)
				Group {
					if part.itemCount == 1 {
						Text("1 item • \(formattedBytes)")
					} else {
						Text("\(part.itemCount) items • \(formattedBytes)")
					}
				}
				.font(.caption.monospacedDigit())
				.foregroundStyle(.secondary)
			}
			
			Spacer()
			
			Button {
				documentExportURLs = [part.fileURL]
			} label: {
				Image(systemName: "folder.badge.plus")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(appAccent)
					.padding(8)
					.background(appAccent.opacity(Double(0.12)), in: Circle())
			}
			.buttonStyle(.plain)
			
			ShareLink(
				item: part.fileURL,
				preview: SharePreview(part.fileURL.lastPathComponent, icon: Image(systemName: "lock.doc"))
			) {
				Image(systemName: "square.and.arrow.up")
					.font(.subheadline.weight(.semibold))
					.foregroundStyle(appAccent)
					.padding(8)
					.background(Color.groupedBackground, in: Circle())
			}
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 10)
		.reconGroupedRow(
			position: position,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 50
		)
	}
	
	private var actionButtons: some View {
		VStack(spacing: 12) {
			Button {
				documentExportURLs = result.fileURLs
			} label: {
				Label(
					result.isMultiFile
						? String(localized: "Save All \(result.parts.count) Files to Files…")
						: String(localized: "Save to Files…"),
					systemImage: "folder.badge.plus"
				)
				.font(.headline)
				.foregroundStyle(.white)
				.frame(maxWidth: .infinity)
				.padding(.vertical, 14)
				.background(appAccent, in: RoundedRectangle(cornerRadius: AppRadius.compactCard, style: .continuous))
			}
			.buttonStyle(.reconCardPress)
			
			if result.isMultiFile {
				ShareLink(
					items: result.fileURLs,
					preview: { url in
						SharePreview(url.lastPathComponent, icon: Image(systemName: "lock.doc"))
					}
				) {
					Label("Share All via AirDrop / Apps…", systemImage: "square.and.arrow.up")
						.font(.headline)
						.foregroundStyle(appAccent)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 14)
						.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
				}
			} else {
				ShareLink(
					item: result.fileURL,
					preview: SharePreview(result.fileURL.lastPathComponent, icon: Image(systemName: "lock.doc"))
				) {
					Label("Share via AirDrop / Apps…", systemImage: "square.and.arrow.up")
						.font(.headline)
						.foregroundStyle(appAccent)
						.frame(maxWidth: .infinity)
						.padding(.vertical, 14)
						.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
				}
			}
		}
	}
	
	private func summaryRow(
		title: LocalizedStringKey,
		value: String,
		monospaced: Bool = false,
		position: ReconGroupedRowPosition
	) -> some View {
		HStack {
			Text(title)
				.font(.body)
				.foregroundStyle(.secondary)
			Spacer()
			Text(value)
				.font(monospaced ? .footnote.monospaced() : .body.monospacedDigit())
				.foregroundStyle(.primary)
				.lineLimit(1)
				.truncationMode(.middle)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 12)
		.reconGroupedRow(
			position: position,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 16
		)
	}
}

struct DocumentExporterPresenter: UIViewControllerRepresentable {
	@Binding var urls: [URL]
	
	func makeCoordinator() -> Coordinator {
		Coordinator(parent: self)
	}
	
	func makeUIViewController(context: Context) -> UIViewController {
		UIViewController()
	}
	
	func updateUIViewController(_ uiViewController: UIViewController, context: Context) {
		context.coordinator.parent = self
		guard !urls.isEmpty, context.coordinator.presentedPicker == nil else { return }
		
		let picker = UIDocumentPickerViewController(forExporting: urls, asCopy: true)
		picker.delegate = context.coordinator
		context.coordinator.presentedPicker = picker
		
		DispatchQueue.main.async {
			let host: UIViewController?
			if uiViewController.viewIfLoaded?.window != nil, uiViewController.presentedViewController == nil {
				host = uiViewController
			} else {
				host = Self.topViewController()
			}
			guard let host, host.presentedViewController == nil else {
				context.coordinator.presentedPicker = nil
				self.urls = []
				return
			}
			host.present(picker, animated: true)
		}
	}
	
	private static func topViewController() -> UIViewController? {
		let keyWindow = UIApplication.shared.connectedScenes
			.compactMap { $0 as? UIWindowScene }
			.flatMap(\.windows)
			.first(where: \.isKeyWindow)
			?? UIApplication.shared.connectedScenes
			.compactMap { $0 as? UIWindowScene }
			.flatMap(\.windows)
			.first
		var current = keyWindow?.rootViewController
		while let presented = current?.presentedViewController {
			current = presented
		}
		return current
	}
	
	final class Coordinator: NSObject, UIDocumentPickerDelegate {
		var parent: DocumentExporterPresenter
		weak var presentedPicker: UIDocumentPickerViewController?
		
		init(parent: DocumentExporterPresenter) {
			self.parent = parent
		}
		
		func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
			finish()
		}
		
		func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
			finish()
		}
		
		private func finish() {
			presentedPicker = nil
			Task { @MainActor [weak self] in
				self?.parent.urls = []
			}
		}
	}
}
