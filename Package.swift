// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "OnTheDial",
    products: [
        .library(name: "OnTheDialCore", targets: ["OnTheDialCore"])
    ],
    targets: [
        .target(
            name: "OnTheDialCore",
            path: "Sources/OnTheDialCore",
            resources: [
                .process("Resources")
            ]
        ),
        .testTarget(
            name: "OnTheDialCoreTests",
            dependencies: ["OnTheDialCore"],
            path: "Tests/OnTheDialCoreTests"
        )
    ]
)
