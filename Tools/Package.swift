// swift-tools-version:5.9
import PackageDescription

/// The Unix commands of the terminal. They are the ones a-Shell uses: https://github.com/holzschu/ios_system (BSD licence).
let package = Package(
    name: "Tools",
    platforms: [.iOS(.v17)],
    products: [.library(name: "Tools", targets: ["ios_system", "awk", "curl_ios", "files", "shell", "ssh_cmd", "tar", "text", "network_ios", "libssh2", "openssl"])],
    targets: [
        .binaryTarget(name: "ios_system", url: "https://github.com/holzschu/ios_system/releases/download/v3.0.3/ios_system.xcframework.zip",
                      checksum: "50f1692873e73fd862f45f73f2c08745e822c01ff5e0a0e0aec7fed6bb946e7f"),
        .binaryTarget(name: "awk", url: "https://github.com/holzschu/ios_system/releases/download/v3.0.3/awk.xcframework.zip",
                      checksum: "428de9776d73b5ef6865b2b0057e962ebe680cff4e977d2cd038455b4728bbac"),
        .binaryTarget(name: "curl_ios", url: "https://github.com/holzschu/ios_system/releases/download/v3.0.3/curl_ios.xcframework.zip",
                      checksum: "59b437111a5e47039fc900ce207ca0a4b3a7d411cebb576beae3f0631a05922e"),
        .binaryTarget(name: "files", url: "https://github.com/holzschu/ios_system/releases/download/v3.0.3/files.xcframework.zip",
                      checksum: "3224a690a41747bd85e0e5d7868979cc83884e3517b39648e1f6a171ad192e21"),
        .binaryTarget(name: "shell", url: "https://github.com/holzschu/ios_system/releases/download/v3.0.3/shell.xcframework.zip",
                      checksum: "7c0c3321155a7e1df609566d6d4d887003cb68f5bf1bcc6eab2ca56f75f46758"),
        .binaryTarget(name: "ssh_cmd", url: "https://github.com/holzschu/ios_system/releases/download/v3.0.3/ssh_cmd.xcframework.zip",
                      checksum: "c7b197f5aeff4f6ba153b94d979e57916dc99a9afc9c37b394477b513f5fb8cd"),
        .binaryTarget(name: "tar", url: "https://github.com/holzschu/ios_system/releases/download/v3.0.3/tar.xcframework.zip",
                      checksum: "8cddd932df4ea609205372c657dee827aa8422fa6d21942d9bf1c7e8148b1ab3"),
        .binaryTarget(name: "text", url: "https://github.com/holzschu/ios_system/releases/download/v3.0.3/text.xcframework.zip",
                      checksum: "b1244f7612f755d5b1c04252955e37e5a8578c5cc7fd26b28b9bee3294f4e3d1"),
        .binaryTarget(name: "network_ios", url: "https://github.com/holzschu/network_ios/releases/download/v0.3/network_ios.xcframework.zip",
                      checksum: "9fe5f119b2d5568d2255e2540f36e76525bfbeaeda58f32f02592ca8d74f4178"),
        .binaryTarget(name: "libssh2", url: "https://github.com/holzschu/libssh2-apple/releases/download/v1.11.0/libssh2-dynamic.xcframework.zip",
                      checksum: "cacfe1789b197b727119f7e32f561eaf9acc27bf38cd19975b74fce107f868a6"),
        .binaryTarget(name: "openssl", url: "https://github.com/holzschu/openssl-apple/releases/download/v1.1.1w/openssl-dynamic.xcframework.zip",
                      checksum: "329e8317cf9bee8e138da5d032330a7a1bd2473cf44c9c083cb2f0636abb8b80"),
    ]
)
