// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TuttofareCore",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "TuttofareCore", targets: ["TuttofareCore"]),
        .library(name: "TuttofareCloud", targets: ["TuttofareCloud"])
    ],
    dependencies: [.package(url: "https://github.com/supabase/supabase-swift.git", exact: "2.55.6")],
    targets: [
        .target(name: "TuttofareCore"),
        .target(name: "TuttofareCloud", dependencies: ["TuttofareCore", .product(name: "Supabase", package: "supabase-swift")]),
        .testTarget(name: "TuttofareCloudTests", dependencies: ["TuttofareCloud"]),
        .testTarget(name: "TuttofareCoreTests", dependencies: ["TuttofareCore"], resources: [.copy("cloud-pilot-snapshot.json"),.copy("cloud-workflow-snapshot.json"),.copy("cloud-files-snapshot.json"),.copy("cloud-operations-snapshot.json")])
    ]
)
