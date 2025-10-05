// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "PushToTalkToggle",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "PushToTalkToggle",
            targets: ["PushToTalkToggle"])
    ],
    targets: [
        .executableTarget(
            name: "PushToTalkToggle",
            path: "PushToTalkToggle")
    ]
)
