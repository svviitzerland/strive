// swift-tools-version:5.9
// Unit tests for the watch protocol code (no watch needed): `make test`. The iOS app itself is built from project.yml;
// this package only compiles the files listed in "sources".
import PackageDescription

let package = Package(
    name: "StriveCore",
    platforms: [.macOS(.v13), .iOS(.v17)],
    targets: [
        .target(
            name: "StriveCore",
            path: "Strive",
            exclude: ["Resources"],
            sources: [
                "Core/Watch/Protocol/CredentialStore.swift",
                "Core/Watch/Protocol/HiChainJSON.swift",
                "Core/Watch/Protocol/HiChainLite.swift",
                "Core/Watch/Protocol/HuaweiAuth.swift",
                "Core/Watch/Protocol/HuaweiProtocol.swift",
                "Core/Watch/Protocol/PairingSetup.swift",
                "Core/Watch/Faces/HWTAnalyzer.swift",
                "Core/Watch/Faces/WatchFacePackage.swift",
                "Core/Watch/Faces/WatchFaceSupport.swift",
            ]
        ),
        .testTarget(
            name: "StriveCoreTests",
            dependencies: ["StriveCore"],
            path: "Tests/StriveCoreTests"
        ),
    ]
)
