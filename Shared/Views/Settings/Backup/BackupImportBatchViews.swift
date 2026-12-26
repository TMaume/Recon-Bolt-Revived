import ReconBoltWidgetCore
import SwiftUI

enum BackupBatchFileStatus: Equatable {
	case pending
	case verifying
	case importing
	case succeeded(items: Int, modules: Int)
	case failed(String)
	
	var isDone: Bool {
		switch self {
		case .succeeded, .failed: return true
		default: return false
		}
	}
}

struct BackupBatchImportItem: Identifiable, Equatable {
	let id: UUID
	let url: URL
	var filename: String { url.lastPathComponent }
	var status: BackupBatchFileStatus
	
	init(id: UUID = UUID(), url: URL, status: BackupBatchFileStatus = .pending) {
		self.id = id
		self.url = url
		self.status = status
	}
}

struct BackupImportBatchReadyView: View {
	let items: [BackupBatchImportItem]
	@Binding var batchPassword: String
	let onRemoveItem: (UUID) -> Void
	let onAddMoreFiles: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	var body: some View {
		VStack(spacing: 16) {
			if items.count == 1 {
				SettingsHeroCard(
					icon: "doc.on.doc.fill",
					title: "Batch Import (1 File)",
					subtitle: "Archives are verified and merged one by one to keep memory usage low."
				)
			} else {
				SettingsHeroCard(
					icon: "doc.on.doc.fill",
					title: "Batch Import (\(items.count) Files)",
					subtitle: "Archives are verified and merged one by one to keep memory usage low."
				)
			}
			
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Queued Backups", systemImage: "doc.on.doc") {
					Text("\(items.count)")
						.font(.caption.weight(.bold).monospacedDigit())
						.foregroundStyle(.secondary)
				}
				
				LazyVStack(spacing: 0) {
					ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
						HStack(spacing: 12) {
							Text("\(index + 1)")
								.font(.caption.bold().monospacedDigit())
								.foregroundStyle(appAccent)
								.frame(width: 22, height: 22)
								.background(appAccent.opacity(Double(0.14)), in: Circle())
							
							Text(item.filename)
								.font(.subheadline)
								.lineLimit(1)
								.truncationMode(.middle)
							
							Spacer()
							
							Button {
								onRemoveItem(item.id)
							} label: {
								Image(systemName: "minus.circle.fill")
									.foregroundStyle(.secondary)
							}
							.buttonStyle(.plain)
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 11)
						.reconGroupedRow(
							position: index == 0 ? .top : .middle,
							radius: AppRadius.largeCard,
							colorScheme: colorScheme,
							dividerLeadingInset: 50
						)
					}
					
					Button(action: onAddMoreFiles) {
						HStack(spacing: 12) {
							Image(systemName: "plus.circle.fill")
								.foregroundStyle(appAccent)
							Text("Add More Files…")
								.font(.subheadline.weight(.semibold))
								.foregroundStyle(appAccent)
							Spacer()
						}
						.padding(.horizontal, 16)
						.padding(.vertical, 12)
						.contentShape(Rectangle())
					}
					.buttonStyle(.plain)
					.reconGroupedRow(
						position: items.isEmpty ? .single : .bottom,
						radius: AppRadius.largeCard,
						colorScheme: colorScheme
					)
				}
			}
			
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("Password (Optional)", systemImage: "lock.fill")
				
				VStack(alignment: .leading, spacing: 8) {
					SecureField("Shared Password (if protected)", text: $batchPassword)
						.textContentType(.password)
						.padding(.horizontal, 12)
						.padding(.vertical, 10)
						.background(Color.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
					
					Text("Leave blank if your backups are not password-protected. Multi-file imports always merge data.")
						.font(.caption)
						.foregroundStyle(.secondary)
				}
				.padding(16)
				.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			}
		}
	}
}

struct BackupImportBatchProgressView: View {
	let items: [BackupBatchImportItem]
	let totalImportedItems: Int
	let isFinished: Bool
	@Binding var batchPassword: String
	let onRetryFailed: () -> Void
	
	@Environment(\.colorScheme) private var colorScheme
	@Environment(\.appAccent) private var appAccent
	
	private var counts: (succeeded: Int, failed: Int, remaining: Int) {
		var succeeded = 0
		var failed = 0
		for item in items {
			switch item.status {
			case .succeeded: succeeded += 1
			case .failed: failed += 1
			default: break
			}
		}
		return (succeeded, failed, max(0, items.count - succeeded - failed))
	}
	
	var body: some View {
		let stats = counts
		let doneCount = stats.succeeded + stats.failed
		let fraction = Double(doneCount) / Double(max(1, items.count))
		
		VStack(spacing: 16) {
			heroCard(stats: stats, doneCount: doneCount)
			
			VStack(alignment: .leading, spacing: 10) {
				ZStack(alignment: .leading) {
					Capsule()
						.fill(Color.secondary.opacity(Double(0.18)))
					HorizontalFillCapsuleShape(fraction: fraction, minWidth: 6)
						.fill(stats.failed > 0 && isFinished ? Color.orange : appAccent)
				}
				.frame(height: 8)
				
				HStack(spacing: 16) {
					counterPill(label: "Passed", count: stats.succeeded, tint: .valorantPositive)
					counterPill(label: "Failed", count: stats.failed, tint: .valorantRed)
					counterPill(label: "Remaining", count: stats.remaining, tint: .secondary)
					Spacer()
				}
			}
			.padding(16)
			.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
			
			VStack(alignment: .leading, spacing: 8) {
				ReconSectionHeader("File Status", systemImage: "list.bullet.clipboard")
				
				LazyVStack(spacing: 0) {
					ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
						BackupBatchItemRow(
							item: item,
							position: .forIndex(index, count: items.count),
							colorScheme: colorScheme,
							appAccent: appAccent
						)
						.equatable()
					}
				}
			}
			
			if isFinished && stats.failed > 0 {
				VStack(spacing: 12) {
					SecureField("Password for protected files (if needed)", text: $batchPassword)
						.textContentType(.password)
						.padding(.horizontal, 12)
						.padding(.vertical, 10)
						.background(Color.groupedBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
						.padding(16)
						.reconSurface(radius: AppRadius.largeCard, colorScheme: colorScheme)
					
					Button(action: onRetryFailed) {
						Label("Retry Failed Files (\(stats.failed))", systemImage: "arrow.clockwise")
							.font(.headline)
							.foregroundStyle(appAccent)
							.frame(maxWidth: .infinity)
							.padding(.vertical, 14)
							.reconSurface(radius: AppRadius.compactCard, colorScheme: colorScheme)
					}
					.buttonStyle(.reconCardPress)
				}
			}
		}
	}
	
	@ViewBuilder
	private func heroCard(stats: (succeeded: Int, failed: Int, remaining: Int), doneCount: Int) -> some View {
		if isFinished {
			if stats.failed == 0 {
				SettingsHeroCard(
					icon: "checkmark.seal.fill",
					title: "Batch Import Complete",
					subtitle: "\(stats.succeeded) passed, \(stats.failed) failed • \(totalImportedItems) total items imported."
				)
			} else {
				SettingsHeroCard(
					icon: "exclamationmark.triangle.fill",
					title: "Batch Import Finished with Errors",
					subtitle: "\(stats.succeeded) passed, \(stats.failed) failed • \(totalImportedItems) total items imported."
				)
			}
		} else {
			SettingsHeroCard(
				icon: "arrow.triangle.2.circlepath",
				title: "Importing \(min(doneCount + 1, items.count)) of \(items.count)…",
				subtitle: "Verifying and merging files sequentially."
			)
		}
	}
	
	private func counterPill(label: LocalizedStringKey, count: Int, tint: Color) -> some View {
		HStack(spacing: 5) {
			Text("\(count)")
				.font(.subheadline.bold().monospacedDigit())
				.foregroundStyle(tint)
			Text(label)
				.font(.caption)
				.foregroundStyle(.secondary)
		}
	}
}

struct BackupBatchItemRow: View, Equatable {
	let item: BackupBatchImportItem
	let position: ReconGroupedRowPosition
	let colorScheme: ColorScheme
	let appAccent: Color
	
	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.item == rhs.item
			&& lhs.position == rhs.position
			&& lhs.colorScheme == rhs.colorScheme
			&& lhs.appAccent == rhs.appAccent
	}
	
	var body: some View {
		HStack(alignment: .top, spacing: 12) {
			Group {
				switch item.status {
				case .pending:
					Image(systemName: "clock").foregroundStyle(.tertiary)
				case .verifying, .importing:
					ProgressView().controlSize(.small)
				case .succeeded:
					Image(systemName: "checkmark.circle.fill").foregroundStyle(Color.valorantPositive)
				case .failed:
					Image(systemName: "xmark.circle.fill").foregroundStyle(Color.valorantRed)
				}
			}
			.frame(width: 22, height: 22)
			
			VStack(alignment: .leading, spacing: 3) {
				Text(item.filename)
					.font(.subheadline.weight(.medium))
					.lineLimit(1)
					.truncationMode(.middle)
				
				statusText
			}
			
			Spacer(minLength: 0)
		}
		.padding(.horizontal, 16)
		.padding(.vertical, 11)
		.reconGroupedRow(
			position: position,
			radius: AppRadius.largeCard,
			colorScheme: colorScheme,
			dividerLeadingInset: 50
		)
	}
	
	@ViewBuilder
	private var statusText: some View {
		switch item.status {
		case .pending:
			Text("Waiting in queue…")
				.font(.caption)
				.foregroundStyle(.secondary)
		case .verifying:
			Text("Verifying backup…")
				.font(.caption)
				.foregroundStyle(appAccent)
		case .importing:
			Text("Restoring data…")
				.font(.caption)
				.foregroundStyle(appAccent)
		case .succeeded(let items, let modules):
			Group {
				if items == 1 && modules == 1 {
					Text("Imported 1 item across 1 category")
				} else if items == 1 {
					Text("Imported 1 item across \(modules) categories")
				} else if modules == 1 {
					Text("Imported \(items) items across 1 category")
				} else {
					Text("Imported \(items) items across \(modules) categories")
				}
			}
			.font(.caption.monospacedDigit())
			.foregroundStyle(Color.valorantPositive)
		case .failed(let message):
			Text(message)
				.font(.caption)
				.foregroundStyle(Color.valorantRed)
				.fixedSize(horizontal: false, vertical: true)
		}
	}
}
