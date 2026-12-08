// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FyrirtaekiKit",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [
        .library(name: "FyrirtaekiKit", targets: ["FyrirtaekiKit"]),
    ],
    dependencies: [
        .package(url: "https://github.com/MaxDesiatov/XMLCoder.git", from: "0.17.0"),
    ],
    targets: [
        .target(
            name: "FyrirtaekiKit",
            dependencies: [
                .product(name: "XMLCoder", package: "XMLCoder"),
            ],
            // Gogn/synigogn.xml — sýnigögnin sem FELAG býður í Help-valmyndinni
            // og eru hýst fyrir App Review. Eitt eintak af skránni þjónar
            // forritinu, prófunum og vefnum; hún er gerð með
            // AppStore/gera_synigogn.py.
            resources: [.copy("Gogn")]
        ),
        .testTarget(
            name: "FyrirtaekiKitTests",
            dependencies: ["FyrirtaekiKit"],
            // Gogn/ — gullskrár VSK-yfirlits og reikningayfirlits á sniði RUKK, nafnhreinsaðar.
            resources: [.copy("Gogn")]
        ),
    ]
)
