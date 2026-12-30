# Apple Music library

`libyomeru_bridge.a` (arm64, iOS 15+) is built from:

1. rustunes at commit `ac43aecd87d2eba8b20baf131c8947fc57d22aa9`, with `patches/rustunes.patch` applied and `bridge/` copied to `crates/yomeru-bridge`.
2. idevice 0.1.68 from crates.io, with `patches/idevice-0.1.68.patch` applied, in `../idevice-src` beside the rustunes checkout.

Build with Rust 1.98.1: `cargo build --release -p yomeru-bridge --target aarch64-apple-ios`. Pass `--remap-path-prefix` for your home directory in RUSTFLAGS, or its path ends up in the library.
