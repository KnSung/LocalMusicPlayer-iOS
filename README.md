# 本地音乐播放器（SwiftUI / iOS 15+）

一个纯本地文件优先的 SwiftUI 音乐播放器。支持从 iOS“文件”App 的 Documents 目录扫描音乐、文件 App 打开方式导入、双播放引擎、队列编辑、播放记忆、睡眠定时、倍速、后台播放与锁屏控制。

> 交付环境为 Linux，未安装 Xcode，因此**没有在本环境编译或生成 IPA**。仓库已做文件完整性、`Info.plist` 解析、`project.pbxproj` 括号平衡和 Audius 公开接口连通性检查；Mac 上的编译、真机安装和后台/锁屏行为仍需按下方步骤验证。

## 1. 功能范围

### 本地曲库

- 首次启动自动创建：`Documents/Music`。
- 扫描 `Documents` 根目录与 `Documents/Music`，递归枚举并按标准路径去重。
- 支持扩展名：`mp3`、`m4a`、`aac`、`wav`、`flac`、`aiff`、`aif`。
- 不支持的音频扩展名（如 `ape`、`dsd`、`dff`、`dsf`、`opus`、`ogg`、`wma` 等）会跳过，并在扫描结果中汇总数量。
- 读取标题、艺术家、专辑、时长和内嵌封面；没有标签时使用文件名，没有封面时使用占位图。
- 支持按歌曲 / 艺术家 / 专辑 / 文件夹浏览，按名称或时长排序。
- 支持歌名、艺术家、专辑模糊搜索。
- 显示当前扫描目录和 `Documents/Music` 绝对路径。

### 播放与队列

- 播放 / 暂停、上一首 / 下一首、进度条拖动。
- 列表循环、单曲循环、随机播放。
- 播放队列支持查看、拖拽排序、删除单曲、清空队列。
- 播放位置、队列、进度、模式、倍速和引擎选择会持久化；重开 App 后尝试恢复。
- 睡眠定时：15 / 30 / 60 分钟，到时暂停。
- 倍速：0.5x–2.0x；`AVPlayer` 与 `AVAudioPlayer` 均尝试保持音调（系统能力支持时）。
- 迷你播放器常驻，点击展开全屏播放页。

### 两个播放引擎

- **播放器 A**：`AVPlayer` / `AVURLAsset`，支持本地文件和 Audius 在线流式试听。
- **播放器 B**：`AVAudioPlayer`，独立的播放控制、定时器和视觉反馈；面向本地可解码文件。
- 切换引擎时尽量保留当前歌曲、进度和播放状态。
- 在线曲目切到 B 时会提示：`AVAudioPlayer` 不适合作为远程流式播放器，自动/手动回退到 A。

### 后台与锁屏

- `UIBackgroundModes` 仅保留 `audio`。
- 后台播放音频会话使用 `.playback`。
- `MPNowPlayingInfoCenter` 显示标题、艺术家、专辑、封面、进度和播放速率。
- `MPRemoteCommandCenter` 支持播放、暂停、上下首、拖动进度和速率命令。

### 文件 App 与导入

- 已开启：
  - `UIFileSharingEnabled = true`
  - `LSSupportsOpeningDocumentsInPlace = true`
- `CFBundleDocumentTypes` 声明支持上述音频扩展名。
- 可在“文件”App 中把文件放入：`我的 iPhone/本地音乐播放器/Music`。
- 也可在“文件”App 中选择音频 → 共享/打开方式 → 本地音乐播放器；导入文件会复制到 `Documents/Music`。

### Audius 在线试听（可选）

仅接入 Audius 官方公开 API：

- 搜索：`https://discoveryprovider.audius.co/v1/tracks/search?query=...&app_name=LocalMusicPlayer`
- 流式播放：`https://discoveryprovider.audius.co/v1/tracks/{id}/stream?app_name=LocalMusicPlayer`
- 搜索结果可直接播放，也可加入当前队列，与本地歌曲混排。
- **不提供在线歌曲下载**，不接入 JioSaavn、音频直链抓取、版权绕过或其他非官方下载逻辑。
- Audius 不可用、限流或网络失败时，会显示友好错误，不影响本地扫描和播放。
- 开发时实测搜索接口可返回 `id/title/duration/user.name/artwork`，stream 端点会重定向到音频 CDN 并支持 Range；实际可用性仍以 Audius 服务端和网络环境为准。

### 明确不做

- APE / DSD / Opus 等未列入白名单的格式，不集成 FFmpeg。
- NAS、云盘、WebDAV、CarPlay、频谱可视化、标签编辑、在线歌词。
- 在线歌曲下载、版权保护绕过、JioSaavn 或其他第三方非官方音频源。

## 2. 目录结构

```text
local-music-player/
├── MusicApp.xcodeproj/
│   └── project.pbxproj                 # Xcode 工程；Bundle ID=com.local.musicplayer，iOS 15，关闭签名
├── MusicApp/
│   ├── Info.plist                      # 文件共享、打开方式、后台 audio、文档类型
│   ├── MusicAppApp.swift               # 启动创建 Music 目录、处理文件 App 打开 URL
│   ├── ContentView.swift               # 旧模板占位，实际入口为 MainTabView
│   ├── Assets.xcassets/                # 颜色、App Icon 占位资源
│   ├── Models/
│   │   ├── AudioFile.swift             # 歌曲模型、展示字段、封面 URL
│   │   ├── FileManager.swift           # Documents/Music、递归扫描、去重、导入复制
│   │   ├── AudioMetadataManager.swift # AVFoundation 元数据/封面、锁屏信息
│   │   ├── AudioManager.swift          # 曲库、队列、播放、定时、记忆、远程命令
│   │   ├── PlaybackState.swift         # 持久化状态模型
│   │   └── PlaybackStateManager.swift  # UserDefaults JSON 持久化
│   ├── PlaybackEngines.swift           # AVPlayerEngine / AVAudioPlayerEngine
│   ├── Services/
│   │   └── AudiusService.swift         # Audius 官方搜索与 stream URL
│   └── Views/
│       ├── MainTabView.swift           # 曲库/队列/在线/设置 + 迷你播放器 + 全屏页
│       ├── LibraryView.swift           # 扫描按钮、空目录引导、搜索、分类、排序
│       ├── QueueView.swift             # 队列拖拽、删除、清空
│       ├── OnlineSearchView.swift      # Audius 搜索、试听、加入队列
│       ├── NowPlayingView.swift        # 全屏播放页、双引擎、速度、睡眠定时
│       ├── MiniPlayerBar.swift         # 底部迷你播放器
│       ├── SettingsView.swift          # 引擎、速度、目录、导入说明、记忆清理
│       └── PlayerUIHelpers.swift       # 封面占位、空状态、按钮样式
├── scripts/
│   ├── build_unsigned_ipa.sh           # Mac 一键 archive + Payload 打包 unsigned IPA
│   └── ExportOptions.example.plist     # 可选签名导出配置示例
└── README.md
```

## 3. Mac 构建未签名 IPA

### 3.1 环境要求

- macOS + Xcode 16 或更新版本（继承的工程使用 Xcode 16 同步文件夹组格式）。
- 最低部署目标已设为 iOS 15.0。
- 不需要 Apple Developer 账号即可执行未签名 archive/打包；但安装到真机时仍需用全能签等工具签名。

### 3.2 一键脚本

```bash
cd local-music-player
chmod +x scripts/build_unsigned_ipa.sh
./scripts/build_unsigned_ipa.sh
```

成功后产物：

```text
dist/LocalMusicPlayer-unsigned.ipa
```

脚本会执行：

1. `xcodebuild archive`，并显式关闭代码签名：
   `CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" DEVELOPMENT_TEAM=""`
2. 从 archive 中取出 `MusicApp.app`。
3. 组装 `Payload/MusicApp.app`。
4. 压缩为 IPA，并输出 SHA256。

### 3.3 手动命令

如果希望手动执行：

```bash
cd local-music-player

rm -rf .build dist
mkdir -p .build/archive dist

xcodebuild archive \
  -project MusicApp.xcodeproj \
  -target MusicApp \
  -configuration Release \
  -destination 'generic/platform=iOS' \
  -archivePath .build/archive/MusicApp.xcarchive \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  DEVELOPMENT_TEAM=""

APP_PATH=".build/archive/MusicApp.xcarchive/Products/Applications/MusicApp.app"
mkdir -p .build/ipa/Payload
cp -a "$APP_PATH" .build/ipa/Payload/

cd .build/ipa
zip -q -r -y ../../dist/LocalMusicPlayer-unsigned.ipa Payload
cd ../..
```

### 3.4 可选：Xcode 签名导出

如果已有开发者证书和描述文件，可先在 Xcode 中配置签名，或复制导出配置：

```bash
cp scripts/ExportOptions.example.plist scripts/ExportOptions.plist
# 填入 teamID、signingCertificate、provisioningProfiles

xcodebuild -exportArchive \
  -archivePath .build/archive/MusicApp.xcarchive \
  -exportOptionsPlist scripts/ExportOptions.plist \
  -exportPath dist
```

### 3.5 GitHub Actions 云端打包

仓库已包含 `.github/workflows/build-unsigned-ipa.yml`。推送到 `main`/`master` 分支，或在 GitHub Actions 页面手动运行 `Build Unsigned IPA`，云端会在 macOS Runner 上执行打包脚本，并把 `LocalMusicPlayer-unsigned.ipa` 作为 Artifact 上传。

下载步骤：

1. 打开仓库的 **Actions** 页面。
2. 进入最新一次 `Build Unsigned IPA` 运行。
3. 在 **Artifacts** 中下载 `LocalMusicPlayer-unsigned-ipa`。
4. 解压下载的 ZIP，得到未签名 IPA。
5. 用全能签等工具写入本机证书和描述文件后再安装。

GitHub Actions 产物默认保留 30 天；未签名 IPA 仍不能绕过真机签名安装。

## 4. 全能签安装注意事项

1. 使用 `dist/LocalMusicPlayer-unsigned.ipa`，不要把源码 ZIP 当作 IPA。
2. 在全能签中选择可用的签名证书/描述文件后再安装。
3. 建议签名时保持 Bundle ID 为：

   ```text
   com.local.musicplayer
   ```

   如果修改 Bundle ID，iOS 会把它视为另一个 App，“文件”App 中的 Documents 目录也会对应新的容器；旧目录里的文件不会自动出现在新 Bundle ID 的目录中。
4. 安装后如提示“未受信任的企业级开发者”，进入：
   `设置 → 通用 → VPN 与设备管理`，信任对应描述文件。
5. 免费证书通常有有效期和设备数量限制；签名过期后需要重新签名安装。
6. 若安装失败，优先确认：
   - IPA 确实由 Mac/Xcode 构建，而不是 Linux 上伪造的空文件；
   - 设备 iOS 版本不低于 15.0；
   - 签名证书、设备 UDID、描述文件匹配；
   - 旧版本 Bundle ID 与当前一致，或先卸载旧版本。

## 5. 使用文件 App 导入音乐

### 方式一：直接放入 Documents/Music

1. 首次启动 App，让它自动创建 `Music` 目录。
2. 打开 iOS“文件”App。
3. 进入：

   ```text
   浏览 → 我的 iPhone → 本地音乐播放器 → Music
   ```

4. 把 MP3/M4A/AAC/WAV/FLAC/AIFF 文件复制到该目录。
5. 回到 App，点击首页明显的“扫描音乐”按钮。
6. 空目录时会显示引导：

   > 把音乐文件放到“我的 iPhone/本地音乐播放器/Music”，然后点扫描

### 方式二：从文件 App 打开方式导入

1. 在“文件”App 中选中一个或多个音频文件。
2. 点击分享/共享。
3. 选择“打开方式”或“拷贝到本地音乐播放器”。
4. App 会把文件复制到 `Documents/Music` 并重新扫描。

### 如果“文件”App 中看不到文件夹

按以下顺序排查：

1. 必须先在设备上启动过一次 App；`Music` 目录是首次启动时创建的。
2. 确认 `Info.plist` 同时包含：
   - `UIFileSharingEnabled`
   - `LSSupportsOpeningDocumentsInPlace`
3. 修改过 `Info.plist` 或 Bundle ID 后，建议删除设备上的旧 App，重新构建并安装。
4. 确认查看的是“我的 iPhone”而不是 iCloud Drive 或其他云盘位置。
5. 确认文件确实是受支持的音频扩展名；不支持的文件不会出现在曲库中，但仍可能留在文件目录里。
6. 首页和设置页会显示当前 `Music` 与 `Documents` 路径，可直接复制核对。

## 6. 已做的静态检查与未验证项

### 已在 Linux 环境检查

- `MusicApp/Info.plist` 可被 plist 解析。
- `project.pbxproj` 大括号/圆括号数量平衡。
- 已移除旧的 `FLACMetadataKit` 远程 Swift Package 依赖和 `Package.resolved`。
- 工程目标配置为：
  - Bundle ID：`com.local.musicplayer`
  - 部署目标：iOS 15.0
  - `CODE_SIGNING_ALLOWED=NO`
  - `CODE_SIGNING_REQUIRED=NO`
  - `DEVELOPMENT_TEAM=""`
- 源码文件均位于 `MusicApp/` 同步文件夹组内，新增文件无需逐个手动加入 pbxproj。
- Audius 搜索与 stream 端点在开发环境进行过实际 HTTP 请求验证。

### 未在本环境验证（必须在 Mac/真机完成）

- Swift 编译、链接、archive 和 IPA 打包。
- 真机安装、全能签签名和描述文件信任流程。
- 后台播放、锁屏封面、远程控制、进度拖动和速率命令。
- 各格式在具体 iOS 版本和设备上的解码表现，尤其是 FLAC、AIFF、WAV。
- `AVAudioPlayer` 对部分文件的实际解码失败提示。
- “文件”App 目录显示、打开方式导入、安全作用域访问和重名文件复制。
- Audius 服务端限流、返回字段变化、stream 重定向、CDN 有效期和网络错误提示。
- 旧单元测试/UI 测试 target 未作为本次打包重点；主 App target 可独立构建。若要运行测试，需另行更新测试代码与测试签名配置。
- App Icon 当前只有资源目录占位，没有提供 1024x1024 实际图片；不影响编译和安装，Xcode 可能给出资源警告。

## 7. 隐私与网络说明

- 本地扫描、播放、队列、睡眠定时和播放记忆不需要网络。
- 不集成统计 SDK、广告 SDK、崩溃上报 SDK 或第三方音乐下载 SDK。
- 仅在用户主动使用“在线”搜索时访问 Audius 官方 API；搜索词和播放请求发送至 Audius。
- 本地播放状态保存在设备 `UserDefaults`，不会上传。
