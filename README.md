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
| 1 | 环境与基线锁定 | 脚本 `00_env_check.sh`、`01_fetch_upstream.sh` 已就绪，待在你的 Mac 上执行 |
| 2 | 原版构建跑通 | 脚本 `02_generate_project.sh`、`03_build.sh` 已就绪，待执行 |
| 3 | 改造点勘察 | `scripts/recon.sh` + `docs/recon.md` 已就绪 |
| 4 | 逐项改造与回归 | 未开始（需要阶段 3 的定位结果） |
| 5 | 签名分发与验收 | `docs/acceptance.md` 已就绪 |

## 前置条件

- Apple Silicon Mac（Xcode 27 仅支持 Apple Silicon），macOS 27
- Xcode 27.1 或更高（自带 iOS 27 SDK）
- 可用磁盘 ≥ 150GB（仓库 + submodules + Bazel 缓存）
- 自己的 `api_id` / `api_hash`：<https://my.telegram.org/apps>
- 签名：免费 Apple ID（7 天有效，需重签）或付费开发者账号（1 年）

## 目录结构

```
config/dev.example.json     构建配置模板（复制为 dev.json 后填写，dev.json 不入库）
config/upstream.commit      上游 commit 锁定记录（由 01 脚本生成）
scripts/00_env_check.sh     环境检查：macOS / Xcode / iOS SDK / 磁盘 / 工具 / 配置
scripts/01_fetch_upstream.sh  克隆或更新上游源码（含 submodules）
scripts/02_generate_project.sh 生成 Xcode 工程（支持 SIM_ONLY=1 免签名模拟器）
scripts/03_build.sh         构建真机包，产物输出到 dist/
scripts/recon.sh            阶段 3 勘察：grep 会员/翻译/下载相关判定，输出报告
docs/recon.md               勘察方法与待填表格
docs/acceptance.md          功能回归、翻译、会员残留、下载测速验收清单
.github/workflows/build.yml 自托管 macOS runner 构建流水线（手动触发）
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

# 3) 拉取上游源码（较慢，首次约数十分钟）
bash scripts/01_fetch_upstream.sh

# 4) 生成并打开 Xcode 工程（真机签名走 Xcode 自动管理）
bash scripts/02_generate_project.sh
#    只跑模拟器、不签名：
SIM_ONLY=1 bash scripts/02_generate_project.sh

# 5) 构建真机包（release_arm64），产物在 dist/
bash scripts/03_build.sh
```

可选环境变量：

| 变量 | 作用 |
|---|---|
| `SIM_ONLY=1` | `generateProject` 时加 `--disableProvisioningProfiles`，跳过签名 |
| `OVERRIDE_XCODE=1` | 跳过 Xcode 版本校验（`--overrideXcodeVersion`），上游升级后版本不一致时用 |
| `CONFIGURATION=debug_arm64` | `03_build.sh` 构建配置，默认 `release_arm64` |
| `BUILD_NUMBER=...` | 构建号，默认按时间生成 |
| `UPSTREAM_DIR=...` | 上游源码目录，默认 `upstream/Telegram-iOS` |

## CI 说明

- **不使用 GitHub 托管 runner**：Telegram-iOS 全量 Bazel 构建的缓存与中间产物远超托管 macOS runner 的磁盘配额（约 14GB），且托管镜像通常不提供 Xcode 27.1 这一较新工具链。
- 如需远程触发，在你自己的 Mac 上注册 self-hosted runner（仓库 Settings → Actions → Runners → New self-hosted runner，按页面命令执行，保持默认 label `self-hosted` + `macOS`），然后在 Actions 页手动触发 `build-ios`。
- 流水线依赖 runner 本机存在 `config/dev.json`（含 `api_id`/`api_hash`），**不要把密钥提交进仓库**；首次在 runner 上跑前，在仓库根目录手动放一份 `config/dev.json` 即可（`upstream/` 与 `dist/` 都在 .gitignore 里）。

## 已知问题（来自上游 FAQ）

- Xcode 卡在 `build-request.json not updated yet`：取消当前构建再重跑。
- 重启后报 `Telegram_xcodeproj: no such package`：重新执行 `scripts/02_generate_project.sh`。
