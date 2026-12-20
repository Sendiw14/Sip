// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SipCore",
    platforms: [.iOS(.v26), .macOS(.v26), .watchOS(.v26)],
    products: [.library(name: "SipCore", targets: ["SipCore"])],
    targets: [
        .target(name: "SipCore"),
        .testTarget(name: "SipCoreTests", dependencies: ["SipCore"]),
    ]
)
