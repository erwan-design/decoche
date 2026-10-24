// swift-tools-version:5.9
import PackageDescription

// Décoche (ex-GULP · Bureau) : le monstre de l'encoche se défend, sur ton vrai bureau ; tu lui décoches tes curseurs.
let package = Package(
    name: "Decoche",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Decoche", path: "Sources/Decoche")
    ]
)
