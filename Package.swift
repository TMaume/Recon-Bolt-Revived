// swift-tools-version: 5.9

import PackageDescription

let package = Package(
	name: "ReconBolt",
	defaultLocalization: "en",
	platforms: [
		.iOS(.v16),
	],
	products: [
		.library(
			name: "Recon_Bolt",
			targets: ["Recon_Bolt"]
		),
		.library(
			name: "Recon_Bolt_Widgets",
			targets: ["Recon_Bolt_Widgets"]
		),
	],
	dependencies: [
		.package(path: "../ValorantAPI-Revived"),
		.package(url: "https://github.com/juliand665/CGeometry.git", from: "0.4.0"),
		.package(url: "https://github.com/juliand665/HandyOperators.git", from: "2.1.0"),
		.package(url: "https://github.com/juliand665/UserDefault.git", from: "1.0.2"),
		.package(url: "https://github.com/juliand665/SwifUI-Missing-Pieces.git", revision: "b61ba8552b0ebc21e82efa7f92b24c533f0a3072"),
		.package(url: "https://github.com/apple/swift-algorithms.git", from: "1.0.0"),
	],
	targets: [
		.target(
			name: "ReconBoltWidgetCore",
			dependencies: [
				.product(name: "ValorantAPI", package: "ValorantAPI-Revived"),
				.product(name: "CGeometry", package: "CGeometry"),
				.product(name: "HandyOperators", package: "HandyOperators"),
				.product(name: "UserDefault", package: "UserDefault"),
				.product(name: "SwiftUIMissingPieces", package: "SwifUI-Missing-Pieces"),
				.product(name: "Algorithms", package: "swift-algorithms"),
			],
			path: "Shared/WidgetCore"
		),
		.target(
			name: "ReconBoltCore",
			dependencies: [
				"ReconBoltWidgetCore",
				.product(name: "ValorantAPI", package: "ValorantAPI-Revived"),
				.product(name: "CGeometry", package: "CGeometry"),
				.product(name: "HandyOperators", package: "HandyOperators"),
				.product(name: "UserDefault", package: "UserDefault"),
				.product(name: "SwiftUIMissingPieces", package: "SwifUI-Missing-Pieces"),
				.product(name: "Algorithms", package: "swift-algorithms"),
			],
			path: "Shared",
			exclude: [
				"WidgetCore",
				"Assets.xcassets",
				"BundledAssets",
				"BundledIcons",
				"Preview Content/Preview Assets.xcassets",
				"Preview Content/Data",
				"Products.storekit",
				"Strings",
			],
			linkerSettings: [
				.linkedLibrary("sqlite3"),
			]
		),
		.target(
			name: "Recon_Bolt",
			dependencies: [
				"ReconBoltCore",
			],
			path: "AppEntry",
			linkerSettings: [
				.unsafeFlags([
					"-Xlinker", "-platform_version", "-Xlinker", "ios", "-Xlinker", "16.0", "-Xlinker", "26.0",
					"-Xlinker", "-dead_strip",
				]),
			]
		),
		.target(
			name: "Recon_Bolt_Widgets",
			dependencies: [
				"ReconBoltWidgetCore",
				.product(name: "ValorantAPI", package: "ValorantAPI-Revived"),
				.product(name: "CGeometry", package: "CGeometry"),
				.product(name: "HandyOperators", package: "HandyOperators"),
				.product(name: "UserDefault", package: "UserDefault"),
				.product(name: "SwiftUIMissingPieces", package: "SwifUI-Missing-Pieces"),
				.product(name: "Algorithms", package: "swift-algorithms"),
			],
			path: "Widgets",
			exclude: [
				"Assets.xcassets",
				"Info.plist",
				"Base.lproj",
				"Metadata.appintents",
				"ar.lproj",
				"cs.lproj",
				"da.lproj",
				"de.lproj",
				"es-419.lproj",
				"es.lproj",
				"fr.lproj",
				"hu.lproj",
				"id.lproj",
				"it.lproj",
				"ja.lproj",
				"ko.lproj",
				"pl.lproj",
				"pt-BR.lproj",
				"pt-PT.lproj",
				"pt.lproj",
				"ro.lproj",
				"ru.lproj",
				"sv.lproj",
				"th.lproj",
				"tr.lproj",
				"vi.lproj",
				"zh-Hans.lproj",
				"zh-Hant.lproj",
			],
			swiftSettings: [
				.define("WIDGETS"),
			],
			linkerSettings: [
				.unsafeFlags([
					"-Xlinker", "-platform_version", "-Xlinker", "ios", "-Xlinker", "16.0", "-Xlinker", "26.0",
					"-Xlinker", "-u", "-Xlinker", "_main",
					"-Xlinker", "-dead_strip",
				]),
			]
		),
	]
)
