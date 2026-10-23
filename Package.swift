// swift-tools-version:5.9
import PackageDescription

// GULP · Bureau : le monstre de l'encoche se défend, sur ton vrai bureau (depuis l'exploration du 23/10).
let package = Package(
    name: "GulpBureau",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "GulpBureau", path: "Sources/GulpBureau")
    ]
)
