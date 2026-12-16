# 构建与测试日志

## Runner 基线（xcode-27 托管镜像）

- macOS 27.0.1 / Xcode 27.1 / iPhoneOS SDK 27.1（与上游 `versions.json` 一致，无需 `--overrideXcodeVersion`）
- 3 核 CPU / 7 GiB 内存 / 磁盘 190 GiB（构建前可用 45 GiB）
- 上游 pin：`4334a025cfdfcbf10ed5d98d5f07914797e7c19f`（app 13.5 / Bazel 9.2.0）

## 运行记录

| 序号 | Run | 模式 | 补丁 | 结果 | 关键耗时 / 结论 |
|---|---|---|---|---|---|
| 1 | 49723557038 | recon | - | 失败 | 脚本 `$commit（` 变量展开 bug（已修复为 `${commit}`） |
| 2 | 49782082416 | recon | - | 失败 | `generateProject` 缺少签名来源（Make.py 三选一必填） |
| 3 | 49782794705 | recon | - | 失败 | `SIM_ONLY` 补上 `--xcodeManagedCodesigning` 后仍失败：缺 provisioning profile 规则（已补 `team_id` 占位） |
| 4 | 49784843432 | compile | - | 失败 | 生成工程成功，构建报缺 `provisioning:Share.mobileprovision`（补丁 `ci-sim-disable-provisioning-profiles.patch`） |
| 5 | 49787561043 | compile | - | 失败 | 补丁接入后仍在 `Telegram` 扩展阶段失败（补齐 `--//Telegram:disableProvisioningProfiles` 注入） |
| 6 | 49791586277 | compile | 无 | **成功** | 拉源码 3.6 min + 生成工程 17.1 min + 构建 122.7 min（12:21:47→14:24:30）；产物 `Telegram.ipa`，SDK `iphonesimulator27.1`，arm64，bundle id `org.<hex>.Telegram`，版本 13.5 (6)；构建后磁盘仅剩 3.2 GiB |
| 7 | 49819586068 | compile | 有 | 取消 | 排队 15 分钟未分到 `xcode-27` runner 被取消（runner_id=0），非代码问题 |
| 8 | 49822922727 | compile | 有 | 见下 | 应用 `patches/01~03` → `05_validate_sources.sh`（标记 + `swiftc -parse`）→ 生成工程 → 构建 → 冒烟 |

## 已完成的本地/离线测试

- `bash -n` 全部脚本；YAML/JSON 解析校验（`scripts/selftest.sh` 全通过）
- `scripts/04_apply_patches.sh` 幂等性：首次应用 3 个补丁、重复执行全部跳过；`git apply --check` 通过
- `scripts/05_validate_sources.sh` 标记检查 9 个文件全部命中
- 解包基线 `Telegram.ipa`：`Payload/Telegram.app` 完整（702 MB，含资源），`Info.plist` `DTPlatformName=iphonesimulator`、`DTPlatformVersion=27.1`，可执行文件为 `Mach-O 64-bit arm64`
