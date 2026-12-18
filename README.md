# telegram-ios-custom

基于官方开源客户端 [Telegram-iOS](https://github.com/TelegramMessenger/Telegram-iOS) 的**自用**改造工程。本仓库不包含上游源码，只存放构建配置、自动化脚本、勘察与验收清单；上游源码由脚本拉取到 `upstream/`（已在 .gitignore 中忽略）。

## 目标与边界

| 需求 | 做法 | 边界 |
|---|---|---|
| 用 iOS 27 SDK 构建 | 对齐上游 `versions.json`（当前 master 声明 app 13.5 / Xcode 27.1 / macOS 27 / Bazel 9.2.0） | 受 Xcode 27.1+ 与 macOS 27 约束 |
| 保留原版客户端功能 | 直接 fork 上游源码，仅做最小改动 | 不重写 UI |
| 去掉会员系统 | 展示层按"是会员"处理，隐藏全部入口/引导；请求层保留账号真实状态 | 服务端按真实订阅下发的限制无法绕过 |
| 翻译不限会员 | 移除翻译入口与模型的会员判定 | 服务端额度策略仍可能生效 |
| 去除下载限速 | 阶段 3 先核实下载路径是否按 premium 分档（分片大小/并发），阶段 4 改后做对照测速 | 官方写明"更快的下载"属会员权益，若为服务端限速则客户端改动无效 |

> 硬性约束：客户端无法修改服务端限制；不要复用官方 api_id；上游为 GPL v2，自用不分发无义务，若日后分发须开源并改名换标。

## 五阶段与当前状态

| 阶段 | 内容 | 状态 |
|---|---|---|
| 1 | 环境与基线锁定 | 完成：`config/upstream.pin` 固定上游 `4334a02`（app 13.5 / Xcode 27.1 / macOS 27 / Bazel 9.2.0），`00/01` 脚本就绪 |
| 2 | 原版构建跑通 | 完成：原版（无补丁）与带补丁版本均在 GitHub 托管 `xcode-27` runner 完整编译成功（模拟器 arm64，约 2.0~2.5 小时） |
| 3 | 改造点勘察 | 完成：`docs/recon.md` 已按源码填写，报告见 `docs/recon-report.md` |
| 4 | 逐项改造与回归 | 编译+界面验证完成：模拟器包（补丁 01~04，调试账号跳过登录直达设置页，无会员入口）与**真机未签名包**（Run 49979734860，`iphoneos27.1`/arm64，`09_verify_ipa.sh` 校验通过，Release `v1.1-device-unsigned`，需侧载工具企业证书重签）均已产出；翻译放行与下载参数待真实凭证实测 |
| 5 | 签名分发与验收 | `docs/acceptance.md` 已就绪，待配置真实 `TG_API_ID`/`TG_API_HASH` 与真机签名后实测 |

## 前置条件

- Apple Silicon Mac（Xcode 27 仅支持 Apple Silicon），macOS 27
- Xcode 27.1 或更高（自带 iOS 27 SDK）
- 可用磁盘 ≥ 150GB（仓库 + submodules + Bazel 缓存）
- 自己的 `api_id` / `api_hash`：<https://my.telegram.org/apps>
- 签名：免费 Apple ID（7 天有效，需重签）或付费开发者账号（1 年）

## 目录结构

```
config/dev.example.json     构建配置模板（模拟器/普通构建；复制为 dev.json 后填写，dev.json 不入库）
config/device-fake.example.json 真机假签名构建模板（team_id 固定为自签证书团队 C67CF9S4VU）
config/upstream.pin         上游 commit 锁定（01 脚本会检出该提交）
config/upstream.commit      实际检出的上游短 commit（由 01 脚本生成）
patches/0*.patch            需求改造补丁：01 去会员展示 / 02 翻译放行 / 03 下载优化
patches/ci-sim-disable-provisioning-profiles.patch  Make.py 构建开关补丁（模拟器免 profile / 真机未签名，03 脚本自动应用）
scripts/00_env_check.sh     环境检查：macOS / Xcode / iOS SDK / 磁盘 / 工具 / 配置
scripts/01_fetch_upstream.sh  克隆或更新上游源码（含 submodules，遵循 upstream.pin）
scripts/02_generate_project.sh 生成 Xcode 工程（支持 SIM_ONLY=1 免签名模拟器）
scripts/03_build.sh         构建真机包，产物输出到 dist/
scripts/04_apply_patches.sh 幂等应用 patches/0*.patch
scripts/05_validate_sources.sh 补丁标记检查 + swiftc -parse 语法检查
scripts/06_smoke_simulator.sh 模拟器安装启动冒烟（截图 + 日志）
scripts/08_prepare_device_codesigning.sh 真机构建准备假签名材料（改写 bundle id 的未过期描述文件 + 自签证书）
scripts/09_verify_ipa.sh    校验产物的平台（iphoneos / iphonesimulator）、架构与签名结构
scripts/recon.sh            阶段 3 勘察：grep 会员/翻译/下载相关判定，输出报告
docs/recon.md               勘察结果（已填写）
docs/patches.md             补丁说明、应用、回滚
docs/acceptance.md          功能回归、翻译、会员残留、下载测速验收清单
.github/workflows/build.yml 自托管 macOS runner 真机构建（手动触发）
.github/workflows/build-hosted.yml GitHub 托管 xcode-27 镜像冒烟构建（手动触发）
```

## 快速开始（Mac 上）

```bash
# 0) 克隆本仓库
git clone https://github.com/dkx8x4m5sb-art/telegram-ios-custom.git
cd telegram-ios-custom

# 1) 环境检查
bash scripts/00_env_check.sh

# 2) 准备配置：填入 api_id / api_hash / bundle_id / team_id
cp config/dev.example.json config/dev.json

# 3) 拉取上游源码（按 config/upstream.pin 检出，较慢，首次约数十分钟）
bash scripts/01_fetch_upstream.sh

# 4) 应用并校验需求改造补丁（幂等；不需要改造可跳过）
bash scripts/04_apply_patches.sh
bash scripts/05_validate_sources.sh

# 5) 生成并打开 Xcode 工程（真机签名走 Xcode 自动管理）
bash scripts/02_generate_project.sh
#    只跑模拟器、不签名：
SIM_ONLY=1 bash scripts/02_generate_project.sh

# 6) 构建真机包（release_arm64），产物在 dist/
bash scripts/03_build.sh
```

可选环境变量：

| 变量 | 作用 |
|---|---|
| `SIM_ONLY=1` | 模拟器专用：`generateProject` 加 `--xcodeManagedCodesigning --disableProvisioningProfiles`，`build` 加 `--xcodeManagedCodesigning`（均不依赖本机证书） |
| `OVERRIDE_XCODE=1` | 跳过 Xcode 版本校验（`--overrideXcodeVersion`），上游升级后版本不一致时用 |
| `CONFIGURATION=debug_arm64` | `03_build.sh` 构建配置，默认 `release_arm64` |
| `BUILD_NUMBER=...` | 构建号，默认按时间生成 |
| `UPSTREAM_DIR=...` | 上游源码目录，默认 `upstream/Telegram-iOS` |

## CI 说明

当前有两条流水线，按需选择：

| 流水线 | runner | 用途 | 前提 |
|---|---|---|---|
| `build-ios-hosted`（`build-hosted.yml`） | GitHub 托管 `xcode-27` 镜像 | 阶段 1-2 冒烟：环境检查、拉源码、生成工程、模拟器构建 | 仓库 Secrets 配 `TG_API_ID` / `TG_API_HASH` |
| `build-ios`（`build.yml`） | 自托管 Mac runner | 真机构建/签名/产物 | runner 工作目录放好 `config/dev.json`；仓库 Settings → Actions → Runners → New self-hosted runner 注册（label 保持 `self-hosted`、`macOS`） |

`build-ios-hosted` 的参数：`mode`（`recon` 仅环境+拉源码+生成工程、`compile` 用占位凭证验证完整编译、`build` 需要真实 Secrets）、`configuration`（`debug_sim_arm64` / `release_sim_arm64` / `debug_arm64`）、`patches`（默认 `yes`，应用 `patches/0*.patch` 并做 `swiftc -parse` 语法检查）。

其中 `debug_arm64` 为**真机（iphoneos）未签名包**：不生成 Xcode 工程、直接用 Bazel 构建，并通过 `--features=disable_legacy_signing` 跳过 codesign（IPA 内无 `_CodeSignature`）。仍由 `scripts/08_prepare_device_codesigning.sh` 生成 bundle id 匹配的未过期假描述文件，仅用于满足规则对设备构建 profile 属性的要求。产物**不能直接安装**，需用侧载工具（企业证书 / AltStore 等）重签后安装；系统要求 iOS ≥ 15.0；构建后用 `09_verify_ipa.sh`（`EXPECT_UNSIGNED=1`）校验平台与未签名状态。

`build-ios-hosted` 的规格约束：`xcode-27` 镜像（macOS 27 + Xcode 27，arm64，2026-10-15 起 GA）约 3 核 / 7GB 内存，单作业上限 6 小时。仓库已改为公开，托管 runner 分钟数免费；但每次运行仍需重新克隆上游并生成工程（实测约 20 分钟），完整编译耗时更长。日志里每一步都打印了 `df -h /`，失败时据此判断是磁盘不足还是代码错误。

两条流水线都依赖本地/仓库配置里的 `api_id`、`api_hash`，**不要把密钥提交进仓库**：托管流水线从 Secrets 注入；自托管流水线读取 runner 本机的 `config/dev.json`（`upstream/` 与 `dist/` 都在 .gitignore 里）。

## 已知问题（来自上游 FAQ）

- Xcode 卡在 `build-request.json not updated yet`：取消当前构建再重跑。
- 重启后报 `Telegram_xcodeproj: no such package`：重新执行 `scripts/02_generate_project.sh`。
