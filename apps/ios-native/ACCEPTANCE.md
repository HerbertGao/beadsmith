# 原生移动端验收清单（iOS 首发，Android 复用）

与 Flutter `apps/mobile` 主路径能力对齐。每项可在 iOS 手动测，或用 Maestro `maestro/flow.yaml` 做回归。

## 主路径

- [ ] **启动**：显示「拼豆匠」与选图入口
- [ ] **选图**：从相册选择照片，进入裁剪
- [ ] **裁剪**：可调比例（1:1 / 4:3 / 3:4 / 16:9）、缩放/平移、旋转/镜像，确认后得到裁剪图
- [ ] **参数**：尺寸锁定裁剪比例；预设 50/80/100；宽/高 1–1000；色板列表（14 种内置）
- [ ] **生成模式**：分阶段 / Gerstner
- [ ] **限制颜色**：开关 + 数值；关闭时不传 `max_colors`
- [ ] **去斑**：开关 + 阈值；关闭时不传 `despeckle`
- [ ] **拼板边框圈数**：0–8，结果页可临时调整
- [ ] **生成**：成功进入结果；失败显示错误文案，不崩溃
- [ ] **结果网格**：缩放/平移；点击格显示色号
- [ ] **统计**：各颜色数量列表
- [ ] **汇总**：复制 `summary` 到剪贴板
- [ ] **保存**：`grid_png` 写入相册（需授权）
- [ ] **设置持久化**：色板/模式/开关/宽度/边框默认值重启后保留（与 Flutter 键名一致）

## 契约（Rust）

- [ ] `compute_locked_grid_pair` / `compute_presets_for_aspect` 与 Flutter `lockedGridPair` 一致
- [ ] `generate_pattern` 与 CLI / `bead-ffi` 同参同果（抽样对比）
- [ ] `list_builtin_palettes` 顺序与 `palette_registry.dart` 一致

## 未覆盖（本 PR）

- TestFlight / App Store 提交
- Android Jetpack Compose 客户端
- 删除 Flutter 工程
- 与 Flutter 像素级 UI 一致