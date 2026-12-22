import os

public enum AppLogger {
	private static let subsystem = "com.dtl21.Recon-Bolt"
	
	public static let app = Logger(subsystem: subsystem, category: "App")
	public static let auth = Logger(subsystem: subsystem, category: "Auth")
	public static let assets = Logger(subsystem: subsystem, category: "Assets")
	public static let storage = Logger(subsystem: subsystem, category: "Storage")
	public static let store = Logger(subsystem: subsystem, category: "Store")
	public static let network = Logger(subsystem: subsystem, category: "Network")
	public static let widgets = Logger(subsystem: subsystem, category: "Widgets")
	public static let crosshair = Logger(subsystem: subsystem, category: "Crosshair")
	public static let backup = Logger(subsystem: subsystem, category: "Backup")
	public static let iap = Logger(subsystem: subsystem, category: "IAP")
	public static let deeplink = Logger(subsystem: subsystem, category: "DeepLink")
}
