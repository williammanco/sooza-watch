// swift-tools-version: 5.9
// Package.swift for SoozaWatch Firebase dependencies
// Note: This file is for reference - dependencies should be added via Xcode SPM

import PackageDescription

let package = Package(
    name: "SoozaWatch",
    platforms: [
        .watchOS(.v11)
    ],
    products: [
        .library(
            name: "SoozaWatch",
            targets: ["SoozaWatch"]),
    ],
    dependencies: [
        // Firebase iOS SDK
        .package(url: "https://github.com/firebase/firebase-ios-sdk.git", from: "11.0.0"),
    ],
    targets: [
        .target(
            name: "SoozaWatch",
            dependencies: [
                .product(name: "FirebaseAuth", package: "firebase-ios-sdk"),
                .product(name: "FirebaseFirestore", package: "firebase-ios-sdk"),
            ]),
    ]
)
