// swift-tools-version:5.9
import PackageDescription

// GULP · Bureau : le monstre de l'encoche dévore le fond d'écran du Mac (exploration du 23/10).
let package = Package(
    name: "GulpBureau",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "GulpBureau", path: "Sources/GulpBureau")
    ]
)
