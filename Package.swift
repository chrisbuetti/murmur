// swift-tools-version:5.9
import PackageDescription

// Note: resources (the whisper-cli binary and models) are placed into the built
// Murmur.app by scripts/build_app.sh, not bundled by SwiftPM. This keeps the
// executable target simple and gives the packaging script full control over the
// final .app layout, which is what makes onboarding and permissions work.

let package = Package(
    name: "Murmur",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Murmur", targets: ["Murmur"])
    ],
    dependencies: [],
    targets: [
        .executableTarget(
            name: "Murmur",
            path: "Sources/Murmur"
        )
    ]
)
