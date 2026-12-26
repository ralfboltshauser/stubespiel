# Godot WebRTC Native

This distribution uses the desktop libraries from [webrtc-native 1.2.2-stable](https://github.com/godotengine/webrtc-native/releases/tag/1.2.2-stable) for Godot 4. The upstream archive is `godot-extension-webrtc_native.zip`, SHA-256 `98e9446921740d995bd9ca1be48798dc3c2ceed51e044a25ce18b3cff11f56e5`. The source tree keeps only the macOS universal and Linux and Windows x86-64 and ARM64 builds. Platform signing may change the packaged binaries.

## Source code for MPL 2.0 components

The complete source of the two Mozilla Public License 2.0 libraries used by this release is available for free at the following links. The commit IDs match the submodules of the upstream release.

- [libdatachannel 0.24.6 source](https://github.com/paullouisageneau/libdatachannel/tree/6b1e2e620f1e37f0eafeee702eaea0043cb305fd) · [MPL 2.0](LICENSE.libdatachannel)
- [libjuice 1.7.4 source](https://github.com/paullouisageneau/libjuice/tree/b89c792e3612faf2f12cf35bcc56857313a06be3) · [MPL 2.0](LICENSE.libjuice)

To obtain the extension together with its dependencies and build scripts, use `git clone --recursive --branch 1.2.2-stable https://github.com/godotengine/webrtc-native.git`.

## Other bundled code

- [webrtc-native](https://github.com/godotengine/webrtc-native/tree/1.2.2-stable) · [MIT](LICENSE.webrtc-native)
- [godot-cpp](https://github.com/godotengine/godot-cpp/tree/507ed9d840c01a3c5b2a39af8bb4000bfac30bf5) · [MIT](LICENSE.godot-cpp)
- [libsrtp](https://github.com/cisco/libsrtp/tree/24b3bf8f19b6f5ab4cd2bcceb4f4064efca86fd5) · [BSD 3-Clause](LICENSE.libsrtp)
- [Mbed TLS](https://github.com/Mbed-TLS/mbedtls/tree/068ff080b369adfac81509f9b57b2afabaf82dc5) · [Apache 2.0 option](LICENSE.mbedtls)
- [plog](https://github.com/SergiusTheBest/plog/tree/94899e0b926ac1b0f4750bfbd495167b4a6ae9ef) · [MIT](LICENSE.plog)
- [usrsctp](https://github.com/sctplab/usrsctp/tree/fec583d54493f879d2ae44a743423bf8a04371ab) · [BSD 3-Clause](LICENSE.usrsctp)
