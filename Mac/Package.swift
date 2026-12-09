// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Etiquetas",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "Etiquetas", targets: ["Etiquetas"])
    ],
    targets: [
        .executableTarget(
            name: "Etiquetas",
            path: "Sources/Etiquetas"
        )
    ]
)
