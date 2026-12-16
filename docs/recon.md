# 阶段 3：改造点勘察（已完成）

勘察基于上游 `4334a025cfdfcbf10ed5d98d5f07914797e7c19f`（app 13.5 / Xcode 27.1 / macOS 27 / Bazel 9.2.0），
脚本 `scripts/recon.sh` 输出见 `docs/recon-report.md`。下面表格已按实际源码填写。

## 一、会员判断

| 模块 | 文件 | 判断字段 | 展示层 / 请求层 | 改法 | 风险 |
|---|---|---|---|---|---|
| TelegramUI | `submodules/TelegramUI/Sources/AccountContext.swift`（init 第 336 行、订阅回调第 625 行） | `AccountContext.isPremium`（94 处 UI 消费） | 展示层（统一开关） | init 与回调都固定为 `true`；**`self.userLimits` 仍按账号真实订阅计算**，请求参数不被伪造 | 低；少数用 `context.isPremium` 当请求能力判断的分支会放开，服务端不合规时返回错误 |
| 设置页（新） | `submodules/TelegramUI/Components/Settings/SettingsModel/Sources/SettingsRows.swift` | `showsPremium` / `.premium` `.business` `.sendGift` 行 | 展示层 | 删除 Premium / Business / Premium Gift 三行追加逻辑 | 无 |
| 设置页（旧） | `submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen/Sources/PeerInfoSettingsItems.swift` | `!isPremiumDisabled \|\| context.isPremium` | 展示层 | 删除 Premium / Business / Premium Gift 三处追加 | 无 |
| 贴纸 / Emoji | `ChatEntityKeyboardInputNode.swift`、`EmojiPagerContentSignals.swift` 的 `hasPremium(...)` | 直接读 `user.isPremium` | 展示层（锁 UI） | 固定返回 `.single(true)` | 低；服务端仍可能拒绝会员专属贴纸/表情的发送 |
| 服务端限制 | `UserLimitsConfiguration` / `PremiumConfiguration` | `userLimits`、`premiumLimit` | 请求层 / 服务端下发 | **不改** | 大文件上传上限、贴纸包数量等仍按真实账号生效 |

说明：`messages.translateText`、`messages.composeMessageWithAI` 等服务端接口按真实账号返回上限；客户端任何改动都无法绕开，只能去掉界面门与引导。

## 二、翻译

| 模块 | 文件 | 判断字段 | 改法 | 风险 |
|---|---|---|---|---|
| 普通消息 / 聊天翻译 | `submodules/TranslateUI/Sources/Translate.swift`（`canTranslateChats` / `canTranslateText`）、`submodules/TelegramCore/Sources/TelegramEngine/Messages/Translate.swift`（`_internal_translate`） | **无 `isPremium` 判断**：入口只受 `TranslationConfiguration`（服务端 appConfig）与系统语言识别控制 | 无需修改；13.5 上游已对普通翻译不做会员门 | 无 |
| AI 文本处理（翻译 / 润色 / 风格） | `submodules/TelegramUI/Components/TextProcessingScreen/Sources/TextProcessingScreen.swift`（两处 `let hasPremium = await ...`） | 读 `peer.isPremium` 后决定是否弹 `makePremiumDemoController` | 两处固定 `hasPremium = true`，不再进入升级会员分支 | 低 |
| AI 限流引导 | `submodules/TelegramUI/Components/TextProcessingScreen/Sources/TextProcessingTranslateContentComponent.swift` | 服务端 `AICOMPOSE_FLOOD_PREMIUM` → `.nonPremiumFlood` → `nonPremiumFloodTriggered = true` → 显示「升级会员提升额度」按钮 | 不再置位，界面不再弹会员引导 | 服务端对非会员的 AI 接口限流仍在（返回错误时仅静默结束，不再推会员） |

结论：**普通全局翻译在当前上游已不需要会员**；会员门只存在于 AI 文本处理（翻译风格/润色等），补丁 02 已移除客户端的会员判断与升级引导。服务端 AI 额度属于服务端策略，客户端无法修改。

## 三、下载

| 模块 | 文件 | 常量 / 字段 | 原值 | 改后 | 是否可调 | 依据 |
|---|---|---|---|---|---|---|
| 下载并发 | `submodules/TelegramCore/Sources/Network/FetchV2.swift` | `fastDownloadMasterPendingParts` | 16 | 32 | 客户端常量，可调 | Rust 引擎快速下载路径的并发上限 |
| 下载并发（CDN） | 同上 | `fastDownloadCdnPendingParts` | 32 | 64 | 客户端常量，可调 | CDN 分片并发上限 |
| 初始窗口 | 同上 | `fastDownloadInitialWindow` | 6 | 16 | 客户端常量，可调 | 自适应窗口初始值，窗口上限受 pending parts 限制 |
| 小分片 | 同上 | `fastDownloadSmallPartSize` | 128 KB | 256 KB | 客户端常量，可调 | `possiblePartLengths` 合法取值 |
| 大分片 | 同上 | `fastDownloadLargePartSize` | 512 KB | 1 MB | 客户端常量，可调 | 状态 `maxPartSize = 1 MB`，`possiblePartLengths` 含 1048576 |
| 分片切换阈值 | 同上 | `fastDownloadLargePartThroughput` / `fastDownloadSmallPartThroughput` | 4 MB/s / 1.5 MB/s | 2 MB/s / 0.75 MB/s | 客户端常量，可调 | 更早切到大分片，更不易降回小分片 |
| 限速提示弹窗 | `submodules/TelegramUI/Sources/Chat/ChatControllerLoadDisplayNode.swift`（`networkSpeedEventsDisposable`） | 收到 `FLOOD_PREMIUM_WAIT` 时弹「下载限速，开通会员提速 10 倍」 | 展示 | 提前 `return` 抑制弹窗 | 展示层，可直接关闭 |

结论：源码中**不存在按 `isPremium` 分档的下载分片/并发设置**（`FetchV2` 全文件无 premium 引用）；实际限速来自服务端对非会员返回的 `FLOOD_PREMIUM_WAIT` 错误，客户端只能调高并发/窗口并抑制会员引导。按 `docs/acceptance.md` 的测速方法做改前改后对比，才能判断客户端参数是否有实际收益。
