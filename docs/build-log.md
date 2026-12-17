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
| 8 | 49822922727 / 49826347350 | compile | 有 | 失败（取消） | 排队 15 分钟未分到 `xcode-27` runner 被取消（runner_id=0），非代码问题；脚本自动重派 |
| 9 | 49829871545 | compile | 有 | 失败 | 补丁 02 把 `let hasPremium = true` 后 Swift 6 报 `TextProcessingScreen.swift:1086:51: error: will never be executed`（常量分支被判定不可达）→ 改为运行时开关 `ProcessInfo.processInfo.environment["TELEGRAM_CUSTOM_NO_PREMIUM"] != "1"` |
| 10 | **49865008638** | compile | **有** | **构建成功 + 冒烟启动成功**（作业末尾因 runner 磁盘写日志 ENOSPC 被标失败） | 补丁应用 3/3、`swiftc -parse` 9 文件通过；源码 2.6 min、生成工程 19.9 min、构建 **147.9 min**（12,107 actions，18:22:38→20:50:48）；产物 `Telegram.ipa`（220,877,971 B 压缩包）上传成功；模拟器（iPhone 18 Pro）安装并启动，PID 88408，截图 `launch.png` 显示 Telegram 引导页（"Start Messaging"）；`launch.log` 因磁盘仅剩 ~3.3 GiB 写入失败，且上传完冒烟产物后 runner 自身 `_diag` 日志写满磁盘导致作业结论为 failure（与代码无关） |
| 11 | **49957125245** | compile | **有（01~04）** | **全绿：构建 + 冒烟（跳过登录直达设置页）成功** | 补丁 4/4 应用、`swiftc -parse` 12 文件通过；拉源码 2.75 min、生成工程 14.75 min、构建 **117.5 min**（02:29:25→04:26:55）；上传产物后清理中间产物（磁盘 ~10 GiB 可用），冒烟成功采集 `launch.log`（12K）；调试账号模式下启动后自动进入**设置页**：显示 `Debug User`、My Profile / Saved Messages / Recent Calls / Devices / Chat Folders / Notifications and Sounds / Privacy and Security 等，**无 Premium / Business / Gift 行**，进程无崩溃；作业结论 success |

## 结论（截至 2026-12-17 04:37 UTC）

- **带补丁 01~04 的模拟器包编译成功、冒烟全绿**：在 iOS 27.1 模拟器（iPhone 18 Pro）中以调试账号模式启动，跳过登录直接进入主界面并自动打开设置页，截图见 `launch.png`；界面无 Premium / Business / Gift 入口，无崩溃。
- Bundle ID：`org.c32d14f8c4f030e0.Telegram`；版本 13.5 (12)；SDK `iphonesimulator27.1`；架构 arm64。
- 调试账号为离线状态（无网络授权），只验证界面层；翻译放行、下载限速需用真实 `api_id/api_hash` 登录后实测（占位凭证只能编译不能登录，见 `docs/acceptance.md`）。
- 历史对照：Run 49865008638 的 `launch.png` 备份为 `launch-onboarding.png`（未启用调试账号，停在引导页）。

## 已完成的本地/离线测试

- `bash -n` 全部脚本；YAML/JSON 解析校验（`scripts/selftest.sh` 全通过）
- `scripts/04_apply_patches.sh` 幂等性：首次应用 3 个补丁、重复执行全部跳过；`git apply --check` 通过
- `scripts/05_validate_sources.sh` 标记检查 9 个文件全部命中
- 解包基线 `Telegram.ipa`：`Payload/Telegram.app` 完整（702 MB，含资源），`Info.plist` `DTPlatformName=iphonesimulator`、`DTPlatformVersion=27.1`，可执行文件为 `Mach-O 64-bit arm64`
