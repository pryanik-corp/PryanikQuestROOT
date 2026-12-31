// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CNIOBoringSSL",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [
        .library(name: "CNIOBoringSSL", targets: ["CNIOBoringSSL"]),
        .library(name: "CNIOBoringSSLShims", targets: ["CNIOBoringSSLShims"]),
    ],
    targets: [
        .target(
            name: "CNIOBoringSSL",
            path: "Sources/CNIOBoringSSL",
            exclude: ["CMakeLists.txt"],
            cSettings: [
                .define("_GNU_SOURCE"),
                .define("_POSIX_C_SOURCE", to: "200112L"),
                .define("_DARWIN_C_SOURCE"),
            ]
        ),
        .target(
            name: "CNIOBoringSSLShims",
            dependencies: ["CNIOBoringSSL"],
            path: "Sources/CNIOBoringSSLShims",
            exclude: ["CMakeLists.txt"],
            cSettings: [.define("_GNU_SOURCE")]
        ),
    ],
    cxxLanguageStandard: .cxx17
)
