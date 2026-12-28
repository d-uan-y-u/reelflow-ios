# ReelFlow 原生工程（SwiftUI，iPhone 16 Pro Max 440×956 基准）

> 目标：把 `../ReelFlow预览/index.html` 这份确认中的预览稿 1:1 实现成原生 iOS App，并按用户四项改版落地：
> 详情页「上排选源胶囊 + 下排 TMDB 逐集卡片（剧照/剧名/简介）」、乱标题自动识别为集号并升序、TMDB 精准匹配为图片/标题/简介、全屏播放页底部横排选集 + 抽屉 TMDB 剧集详情。

## 目录

| 路径 | 内容 |
| --- | --- |
| `project.yml` | XcodeGen 工程描述（iOS 17+，Bundle ID `com.qinghe.reelflow`） |
| `ReelFlow/App/ReelFlowApp.swift` | 入口、全局 `AppState`（页面路由 / 播放 / 收藏 / 历史 / 设置） |
| `ReelFlow/Theme/Theme.swift` | 设计令牌：暖棕环境光、玻璃材质、红色胶囊、iOS 弹簧曲线、440×956 视觉基准 |
| `ReelFlow/Models/Models.swift` | `MediaItem / Episode / PlaySource / SiteSource / EpisodeSource` |
| `ReelFlow/Core/EpisodeTitleParser.swift` | 乱标题 → 集号识别、中文数字、连写数字串（`1零11零2103`）、区间、清洗标题 |
| `ReelFlow/Core/TMDBService.swift` | TMDB 搜索/详情/季集，带多候选打分与图片 URL；baseURL 可配代理 |
| `ReelFlow/Core/CatVodEngine.swift` | JavaScriptCore 跑猫源 `.js.md5` 脚本：init/home/category/detail/player + 内置 pd/pdfh/pdfa/request 兼容层 |
| `ReelFlow/Features/*` | 各页面视图（对齐预览：首页/发现/搜索/我的/设置/站源管理/详情/播放/抽屉/AI 清洗） |

## 构建（需要 macOS 或 CI）

```bash
brew install xcodegen
cd ReelFlowNative
xcodegen generate
open ReelFlow.xcodeproj     # Xcode 里选真机/模拟器 Run
# 或命令行出未签名 IPA：
xcodebuild -project ReelFlow.xcodeproj -scheme ReelFlow -sdk iphoneos -configuration Release \
  CODE_SIGNING_ALLOWED=NO build
```

## 设计基准（iPhone 16 Pro Max）

- 逻辑尺寸 **440 × 956 pt**（@3x 1320×2868），灵动岛，顶部安全区 62 pt，底部安全区 34 pt。
- 颜色、圆角、间距、字号全部对齐 `index.html` 里的 CSS 数值；横向用自适应布局（`maxWidth: .infinity` + 固定间距），不同机型不会错位。
- 动效统一走 `Theme.spring`（`animation(.spring(response: 0.42, dampingFraction: 0.82))`）与 `.pressable()` 缩放 0.94。