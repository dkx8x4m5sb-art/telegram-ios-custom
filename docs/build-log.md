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
| 12 | 49978863879 | compile | 有（01~04） | 失败 | 真机首次尝试：`08_prepare_device_codesigning.sh` 用 `security find-identity -v` 查自签证书身份，因未受系统信任返回 0 个有效身份（`0 valid identities found`），未进入编译 |
| 13 | 49979443623 | compile | 有（01~04） | 取消 | 修复身份解析后派发，随后按"构建未签名 IPA"需求主动取消，改用未签名模式 |
| 14 | **49979734860** | compile | **有（01~04）** | **全绿：真机未签名 IPA 构建 + 校验成功** | 补丁 4/4 应用、`swiftc -parse` 12 文件通过；跳过 Xcode 工程生成；拉源码 2.6 min；构建 **98.3 min**（05:00:35→06:38:51，Bazel `--features=disable_legacy_signing` 跳过 codesign，Bazel 12063 actions）；产物 `Telegram.ipa`（728,827,746 B，压缩包 219,546,608 B）；`09_verify_ipa.sh`（`CONFIGURATION=debug_arm64 EXPECT_UNSIGNED=1`）在 CI 与本地均通过：`iphoneos27.1`、`LC_BUILD_VERSION platform=2`、arm64、bundle id `org.d4b590ab5a123a9b.Telegram`、13.5 (16)、主 App 与 6 个 `.appex` 均无 `_CodeSignature`、含占位 `embedded.mobileprovision` |
| 15 | **50199355615** | compile | **有（01~05）** | **全绿：真机未签名 IPA（补丁 05 白屏修复）** | 含 `AppDelegate.swift` App Group 不可用回退沙盒 `Library/Application Support/Telegram`；`05_validate_sources.sh` 13 文件通过；作业 01:14:04→03:35:29（构建步骤 137.2 min，与 502 并行共享 runner 资源）；产物 `Telegram.ipa` 728,827,746 B，bundle id `org.4b0ecd3f2529ed0b.Telegram`、13.5 (17)；`09_verify_ipa.sh` 通过（iphoneos27.1 / platform=2 / arm64 / 全未签名）；此包生成时 Secrets 仍为旧占位凭证（二进制中不含测试 api_hash，登录会被拒） |
| 16 | **50205714106** | build | **有（01~05）** | **全绿：真机未签名 IPA（白屏修复 + 公开测试凭证）** | 提交 `1e3b7e9`（并发组改为按 `run_id` 独立，可与上一运行并行）；`生成构建配置` 使用 Secrets（api_id=2040 测试凭证）；作业 02:00:23→03:48:55（构建步骤 104.4 min）；产物 `Telegram.ipa` 728,827,746 B，bundle id `org.defc92dc21f11380.Telegram`、13.5 (19)；实测二进制 `TelegramUIFramework` 等含测试 api_hash；`09_verify_ipa.sh` 通过（iphoneos27.1 / platform=2 / arm64 / 全未签名） |
| 17 | 50222839136 | build | 有（01~05） | 取消 | 提交 `b2bac34`，原定重新签发 v1.3；因真机实测发现设置 → 语言页「翻译整个聊天」仍弹高级版付费墙，取消并改用补丁 06 重跑（取消请求生效前已进入构建步骤） |
| 18 | **50224356727** | build | **有（01~06）** | **全绿：真机未签名 IPA（补丁 06 翻译设置付费弹窗修复）** | 提交 `118a20a`；新增补丁 06：`LocalizationListControllerNode.swift` 语言页 `isPremium` 改用运行时开关（`TELEGRAM_CUSTOM_NO_PREMIUM=1` 可恢复），「翻译整个聊天」开关不再置灰/弹付费墙；`ChatControllerNode.swift` 聊天内翻译面板 `isPremium` 同步放行；`05_validate_sources.sh` 检查增至 15 个文件；作业 04:24:04→06:30:52（126.8 min）；产物 `Telegram.ipa` 728,827,898 B，bundle id `org.27f42250553735a5.Telegram`、13.5 (21)，含测试 api_hash；`09_verify_ipa.sh` 通过（iphoneos27.1 / platform=2 / arm64 / 主 App + 6 扩展全未签名）；与 build 19 对比 `TelegramUIFramework` 二进制哈希不同，确认补丁 06 已编译进入 |

## 结论（截至 2026-12-18 07:00 UTC）

- **最新真机未签名包（Run 50224356727，build 21，补丁 01~06）**：`Telegram-device-v1.3-run50224356727-translationfix.ipa`（728,827,898 B，sha256 `cb0749944cd5fe1867614a3a14bf404a908bd37c12155792b77b5ae2a78057a5`），bundle id `org.27f42250553735a5.Telegram`、13.5 (21)。在补丁 01~05 基础上新增补丁 06：设置 → 语言页「翻译整个聊天」开关与聊天内翻译面板不再受会员状态限制、不再弹高级版付费墙。含公开测试凭证 api_id=2040。**v1.3 Release 主资产已替换为此包。**
- **带白屏修复与公开测试凭证的真机未签名包（Run 50205714106）**：`Telegram-device-v1.3-run502-appgroupfix-testapi.ipa`（728,827,746 B，sha256 `58274c5fdb4b319ef5e69a5bdfbb763b78c8189480f9f3e69fad7cbf0d5d1987`），bundle id `org.defc92dc21f11380.Telegram`、13.5 (19)，含补丁 01~05（会员入口移除/翻译放行/下载限速放宽/调试开关/App Group 回退），二进制含测试 api_id=2040 的 api_hash。侧载重签后用于验证白屏是否消除及登录流程。
- **仅白屏修复、旧占位凭证的包（Run 50199355615）**：`Telegram-device-v1.2-run501-appgroupfix.ipa`（sha256 `cb9c6f19e005f9a6a25f8ca431b67fab53dfa364615897d621d2b75283db10e4`），bundle id `org.4b0ecd3f2529ed0b.Telegram`、13.5 (17)，不含测试 api_hash（生成配置时 Secrets 尚未更新），仅用于白屏回归对照。
- **真机未签名包构建成功并通过校验（Run 49979734860）**：`iphoneos27.1`、arm64、`LC_BUILD_VERSION platform=2`、bundle id `org.d4b590ab5a123a9b.Telegram`、13.5 (16)；主 App 与 6 个扩展均无 `_CodeSignature`（`--features=disable_legacy_signing`），含占位 `embedded.mobileprovision`；产物 `Telegram-device-unsigned.ipa`（696 MB，sha256 前缀 `934b49704926b68b`），Release `v1.1-device-unsigned`。交给侧载工具 + 企业证书重签后安装（iOS ≥ 15.0）。
- **带补丁 01~04 的模拟器包此前已验证（Run 49957125245）**：iOS 27.1 模拟器以调试账号模式跳过登录直达设置页，界面无 Premium / Business / Gift 入口，无崩溃；截图 `launch.png`。
- 两类包均使用占位 `api_id/api_hash`，无法登录官方服务器；翻译放行、下载限速需配置真实凭证后实测（见 `docs/acceptance.md`）。
- 历史对照：Run 49865008638 的 `launch.png` 备份为 `launch-onboarding.png`（未启用调试账号，停在引导页）。

## 已完成的本地/离线测试

- `bash -n` 全部脚本；YAML/JSON 解析校验（`scripts/selftest.sh` 全通过）
- `scripts/04_apply_patches.sh` 幂等性：首次应用 3 个补丁、重复执行全部跳过；`git apply --check` 通过
- `scripts/05_validate_sources.sh` 标记检查 9 个文件全部命中
- 解包基线 `Telegram.ipa`：`Payload/Telegram.app` 完整（702 MB，含资源），`Info.plist` `DTPlatformName=iphonesimulator`、`DTPlatformVersion=27.1`，可执行文件为 `Mach-O 64-bit arm64`
