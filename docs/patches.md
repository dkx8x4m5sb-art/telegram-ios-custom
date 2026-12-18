# 改造补丁说明

所有补丁位于 `patches/`，按文件名顺序由 `scripts/04_apply_patches.sh` 幂等应用到上游（`git apply`）。
补丁内容均为最小改动，并以 `[custom]` 注释标记，便于升级上游时冲突定位。

| 补丁 | 需求 | 改动文件 | 作用 | 边界 |
|---|---|---|---|---|
| `01-premium-display.patch` | 去掉会员系统（展示层） | `AccountContext.swift`、`SettingsRows.swift`、`PeerInfoSettingsItems.swift`、`ChatEntityKeyboardInputNode.swift`、`EmojiPagerContentSignals.swift` | `AccountContext.isPremium` 固定 `true`（`userLimits` 仍按真实账号）；新旧设置页删除 Premium/Business/Premium Gift 行；贴纸/Emoji 的 `hasPremium` 固定 `true` | 界面不再出现会员入口/引导；服务端按真实订阅下发的上限（上传大小、贴纸包数等）仍然生效 |
| `02-translation-unlocked.patch` | 全局翻译不需要会员 | `TextProcessingScreen.swift`、`TextProcessingTranslateContentComponent.swift` | 两处 `hasPremium` 改为运行时开关（默认放行）；AI 文本处理收到 `AICOMPOSE_FLOOD_PREMIUM` 时不再展示「升级会员」按钮 | 普通消息/聊天翻译本身上游已无会员门；服务端 AI 额度限制无法绕过 |
| `03-download-unthrottle.patch` | 去除下载限速 | `FetchV2.swift`、`ChatControllerLoadDisplayNode.swift` | 并发 16→32、CDN 并行 32→64、初始窗口 6→16、分片 128K→256K / 512K→1M、吞吐阈值下调；关闭「下载限速，开通会员提速」弹窗 | 服务端 `FLOOD_PREMIUM_WAIT` 限速仍在；本地测速按 `docs/acceptance.md` 验证收益 |
| `04-debug-skip-login.patch` | 离线预览界面（调试用） | `Account.swift`、`SharedAccountContext.swift`、`TelegramRootController.swift` | 运行时环境变量 `TELEGRAM_CUSTOM_DEBUG_ACCOUNT=1` 时：无账户则创建账户记录，并在 postbox 播种 `AuthorizedAccountState` + 本地 `Debug User` 好友，跳过登录直接进入主界面；`TELEGRAM_CUSTOM_DEBUG_OPEN_SETTINGS=1` 时启动 3 秒后自动打开设置页 | 仅运行时开关生效，默认为关；无网络授权，聊天/翻译/下载等依赖服务端的功能不可用，仅用于验证界面 |
| `05-app-group-fallback.patch` | 企业证书重签后白屏修复 | `AppDelegate.swift` | `containerURL(forSecurityApplicationGroupIdentifier:)` 返回 nil 时回退到 App 沙盒的 `Library/Application Support/Telegram` 作为数据根目录，不再直接停在 Error 2/白屏 | 始终生效；正常签名（App Groups 可用）时行为不变；回退模式下扩展无法与主 App 共享数据 |
| `06-translation-settings-unlock.patch` | 关闭「翻译整个聊天」的会员解锁弹窗 | `LocalizationListControllerNode.swift`、`ChatControllerNode.swift` | 设置 → 语言页的 `isPremium` 改为运行时开关（默认放行），「翻译整个聊天」开关不再置灰、点击不再弹 Telegram 高级版付费墙；聊天内翻译面板的 `isPremium` 同样放行，可直接开关自动翻译 | 仅前端解锁；服务端仍可能按真实订阅限制自动翻译/AI 额度；`TELEGRAM_CUSTOM_NO_PREMIUM=1` 可恢复上游行为 |
| `ci-sim-disable-provisioning-profiles.patch` | CI 构建开关（模拟器/真机） | `build-system/Make/Make.py` | `SIM_ONLY=1` 且 `TELEGRAM_DISABLE_PROVISIONING_PROFILES=1` 时注入 `--//Telegram:disableProvisioningProfiles`；真机且 `TELEGRAM_UNSIGNED_IPA=1` 时注入 `--features=disable_legacy_signing`（跳过 codesign，产出未签名 IPA） | 模拟器：免 profile；真机：未签名，供侧载工具重签 |

## 应用与校验

```bash
bash scripts/01_fetch_upstream.sh      # 按 config/upstream.pin 检出上游
bash scripts/04_apply_patches.sh       # 幂等应用 patches/0*.patch
bash scripts/05_validate_sources.sh    # 标记检查 + swiftc -parse 语法检查（需 macOS）
bash scripts/02_generate_project.sh
bash scripts/03_build.sh
```

## 调试开关（补丁 04）

- `TELEGRAM_CUSTOM_DEBUG_ACCOUNT=1`：跳过登录，创建离线调试账号并进入主界面。
- `TELEGRAM_CUSTOM_DEBUG_OPEN_SETTINGS=1`：进入主界面后 3 秒自动切换到设置页（常与上一个开关一起用）。
- 模拟器启动时需加 `SIMCTL_CHILD_` 前缀传递环境变量，例如：

```bash
SIMCTL_CHILD_TELEGRAM_CUSTOM_DEBUG_ACCOUNT=1 \
SIMCTL_CHILD_TELEGRAM_CUSTOM_DEBUG_OPEN_SETTINGS=1 \
xcrun simctl launch booted org.<hex>.Telegram
```

## 回滚

上游工作区是独立 git 仓库，直接还原即可（不改 `config/upstream.pin` 的提交）：

```bash
git -C upstream/Telegram-iOS checkout -- .
```

或单独撤销某个补丁：

```bash
git -C upstream/Telegram-iOS apply --reverse patches/01-premium-display.patch
```
