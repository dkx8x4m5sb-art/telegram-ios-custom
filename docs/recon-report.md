# 勘察报告（自动生成）

- 生成时间：2026-12-16 20:12:35
- 上游 commit：未记录
- 说明：仅统计 Swift 文件命中情况，用于定位改造点；具体判断留空待人工填写到 docs/recon.md。

## 会员判定（账号状态计算与消费点）

```
isPremium|premiumStatus|isPremiumAccount|premiumPurchase
```

命中文件数：243

| 命中行数 | 文件 |
|---:|---|
| 59 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/Chat/ChatRecentActionsController/Sources/ChatRecentActionsHistoryTransition.swift` |
| 55 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/EntityKeyboard/Sources/EmojiPagerContentSignals.swift` |
| 50 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/TelegramEngine/Stickers/SearchStickers.swift` |
| 41 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/PremiumUI/Sources/PremiumLimitScreen.swift` |
| 41 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/TelegramEngine/Peers/ChatFolders.swift` |
| 36 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/PremiumUI/Sources/PremiumIntroScreen.swift` |
| 26 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/PeerInfoData/Sources/PeerInfoData.swift` |
| 24 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/ChatEntityKeyboardInputNode/Sources/ChatEntityKeyboardInputNode.swift` |
| 24 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/Stories/StoryContainerScreen/Sources/StoryChatContent.swift` |
| 21 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Sources/ChatControllerContentData.swift` |
| 20 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/CreateBotScreen/Sources/CreateBotScreen.swift` |
| 19 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/AvatarEditorScreen/Sources/AvatarEditorScreen.swift` |
| 19 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/Chat/ChatInputDictation/Tests/SpeechRecognitionSettingsTests.swift` |
| 19 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/MediaEditorScreen/Sources/MediaEditorScreen.swift` |
| 18 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Sources/ChatInterfaceStateContextMenus.swift` |

## 翻译（入口、模型与会员门）

```
translateText|translateMessage|TranslationManager|canTranslate|translationEnabled
```

命中文件数：33

| 命中行数 | 文件 |
|---:|---|
| 11 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/ProfileModel/Tests/ProfileRowInteractionsTests.swift` |
| 9 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/TelegramEngine/Messages/Translate.swift` |
| 6 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/ProfileScreen/Sources/ProfileSnapshotAdapter.swift` |
| 6 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TranslateUI/Tests/RichMessageTranslationTests.swift` |
| 5 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/ProfileModel/Sources/ProfileRowInteractions.swift` |
| 5 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TranslateUI/Sources/Translate.swift` |
| 4 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/ProfileModel/Sources/ProfileMenus.swift` |
| 3 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/TelegramEngine/Messages/TelegramEngineMessages.swift` |
| 3 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/ProfileModel/Tests/ProfileMenusTests.swift` |
| 3 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/ProfileModel/Tests/ProfileMyProfileTests.swift` |
| 3 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Sources/ChatInterfaceStateContextMenus.swift` |
| 3 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TranslateUI/Sources/ChatTranslation.swift` |
| 2 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen/Sources/PeerInfoScreenOpenBio.swift` |
| 2 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen/Sources/PeerInfoScreenOpenPeerInfoContextMenu.swift` |
| 2 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Components/PeerInfo/ProfileModel/Tests/ProfileChannelContentTests.swift` |

## 下载（分片、并发、速度）

```
partSize|maxPart|partCount|downloadPart|maxConnections|downloadSpeed|filePartSize
```

命中文件数：11

| 命中行数 | 文件 |
|---:|---|
| 30 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/Network/FetchV2.swift` |
| 19 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/Network/MultipartUpload.swift` |
| 19 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Tests/MultipartUploadTests.swift` |
| 14 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/SyncCore/SyncCore_SecretChatOutgoingOperation.swift` |
| 6 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/SecretChats/SecretChatOutgoingOperation.swift` |
| 4 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramUI/Sources/ChatInterfaceStateContextMenus.swift` |
| 3 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Tests/NetworkRequestGateReleaseTests.swift` |
| 2 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/Network/MultipartFetch.swift` |
| 2 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/PendingMessages/PendingMessageUploadedContent.swift` |
| 2 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Sources/State/Holes.swift` |
| 1 | `/root/.codebuddy/artifact/tg/Telegram-iOS/submodules/TelegramCore/Tests/FetchV2PrioritySelectionTests.swift` |

