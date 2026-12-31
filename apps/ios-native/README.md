# 拼豆匠 — 原生 iOS（SwiftUI + UniFFI）

SwiftUI 壳应用，通过 **UniFFI** 调用 `crates/bead-uniffi`（内部仍只走 `bead-core::pipeline::generate_pattern`）。这是 iOS 上的主客户端；未来 Android 将共用同一 `bead-uniffi` 契约。

主界面为底部 **TabView**：**创作**（选图→裁剪→参数→结果）、**收藏**（本地 `Documents/projects/{id}/` 方案库）、**我的**（关于 / 隐私 / 主题 / 语言）。创作流程全屏时自动隐藏 Tab 栏。

## 前置条件

- macOS + **Xcode 15+**（部署目标 **iOS 17**；使用 `PhotosPicker`、`NavigationStack`、`ContentUnavailableView` 等 API）
- 品牌资源在 `Beadsmith/Assets.xcassets`（`AppIcon`、`AccentColor` 珊瑚红、`BrandIcon`）
- Rust **stable** 需满足当前 `Cargo.lock`（含 `cargo-platform` 0.3.5 等）；本地请 `rustup update stable`
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)：`brew install xcodegen`
- Rust（rustup）及 iOS 目标：
  ```bash
  rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios
  ```

## 生成 Xcode 工程

```bash
cd apps/ios-native
bash scripts/generate-xcodeproj.sh   # xcodegen + iPad plist keys + verify
open Beadsmith.xcodeproj
```

首次构建前可选手动预编译 Rust（Xcode「Build Rust」脚本也会在编译前执行）：

```bash
# 仓库根目录
chmod +x crates/bead-uniffi/scripts/build-ios.sh
./crates/bead-uniffi/scripts/build-ios.sh
cp crates/bead-uniffi/../../apps/ios-native/RustLibs/aarch64-apple-ios-sim/libbead_uniffi.a \
   apps/ios-native/RustLibs/libbead_uniffi.a   # 或让 Xcode 脚本写入
```

## 重新生成 Swift 绑定

修改 `crates/bead-uniffi` 的 UniFFI 面后：

```bash
chmod +x crates/bead-uniffi/scripts/generate-swift.sh
./crates/bead-uniffi/scripts/generate-swift.sh
```

（在 Linux CI 上对 `libbead_uniffi.so` 生成；在 macOS 上也可对 `.a` 运行 bindgen。）

## 运行

1. 在 Xcode 中选择 **iOS Simulator** 或真机。
2. **Product → Run**。Bundle ID：`com.beadsmith.beadsmith`，显示名「拼豆匠」。

色板 JSON 在构建阶段由 `scripts/copy-palettes.sh` 从仓库根目录 `palettes/` 复制到 App 包内。

## 与引擎的关系

| 组件 | 角色 |
|------|------|
| `bead-core` | 图像→拼豆图案的全部算法 |
| `bead-uniffi` | Swift 可调用的生成契约与包装 |
| `apps/ios-native` | UI、本地方案库、相册导出 |

`SettingsStore` 仍读取带 `flutter.` 前缀的 UserDefaults 键，便于从旧版 Flutter 客户端升级时保留偏好。

## 验收

见 [ACCEPTANCE.md](ACCEPTANCE.md) 与 [maestro/flow.yaml](maestro/flow.yaml)（Maestro 需在 macOS 上安装后运行）。