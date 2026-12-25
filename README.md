# 英语填字游戏

一个使用生成式填字游戏练习英语词汇的 Flutter 应用。应用内置 7,061 个英语词汇，按小学、初中、高中、大学英语四级（CET4）和大学英语六级（CET6）分类。用户可以使用横向与纵向提示、查看或显示答案、选择美式或英式拼写与发音，并记录学习进度。

应用还包含中文释义、可搜索的词汇表、明亮/深色/跟随系统主题、自定义主题色、本地保存/加载以及数据备份导入/导出。

## 下载

可以直接从本项目的 GitHub Release 页面下载已构建好的 Android 或 macOS 安装包。

**macOS 用户请特别注意：** 下载 macOS 版压缩包后，先将压缩包解压，再将解压后的 `Crossword English.app` 拖到 macOS 的 `Applications` 文件夹，然后在终端运行：

```sh
xattr -c /Applications/Crossword\ English.app
```

## 功能

- 生成包含最多 12 个单词的 31×31 填字游戏
- 支持美式英语与英式英语拼写和发音
- 支持小学、初中、高中、CET4、CET6 等词汇级别
- 提供英文释义和中文释义
- 记录答对次数、已学会和已掌握状态
- 支持保存游戏，以及 JSON 格式的备份导入/导出
- 支持浅色、深色、跟随系统和自定义主题色
- 支持 Flutter 桌面、移动端和网页构建

## 中文文档中的通用开发环境

需要先安装以下工具：

- Flutter SDK，并保证 `flutter doctor` 检查没有影响目标平台构建的错误
- Dart SDK（随 Flutter SDK 提供）
- Git
- Android 构建：Android Studio、Android SDK、Android SDK Command-line Tools、JDK 17
- macOS 构建：macOS、最新稳定版 Xcode、Xcode Command Line Tools，以及有效的 Apple Developer 签名身份（用于发布）

检查环境：

```sh
flutter doctor
flutter pub get
```

运行测试：

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## Android 构建

Android 构建需要 Android Studio 或已安装的 Android SDK，以及 JDK 17。

Android 发布版本使用本地的 `android/key.properties` 和上传密钥。密钥和密钥配置文件不得提交到 Git。

示例 `android/key.properties`：

```properties
storePassword=<密钥库密码>
keyPassword=<密钥密码>
keyAlias=upload
storeFile=app/upload-keystore.jks
```

构建签名 APK：

```sh
flutter build apk --release
```

输出文件：

```text
build/app/outputs/flutter-apk/app-release.apk
```

Android application ID：

```text
io.github.sheepstand.crossword_english
```

请安全备份上传密钥。丢失密钥后，后续更新可能无法使用相同的 Android application identity 签名。

## macOS 构建

macOS 构建需要 macOS、Xcode 和 Xcode Command Line Tools。发布到 macOS App Store 或在其他 Mac 上分发时，还需要有效的 Apple Developer 签名身份、开发者团队和相应的签名/公证配置。

构建发布版 macOS 应用：

```sh
flutter build macos --release
```

输出位置：

```text
build/macos/Build/Products/Release/
```

构建完成后，将 `Crossword English.app` 拖入 macOS 的“应用程序”文件夹。拖入后，在终端运行：

```sh
xattr -c /Applications/Crossword\ English.app
```

macOS Bundle Identifier：

```text
io.github.sheepstand.crossword-english
```

如需签名或公证，请在 Xcode 中打开 `macos/Runner.xcworkspace`，并为 **Runner** target 配置开发者团队。

## 网页构建

网页构建需要启用 Flutter Web。构建发布版网页：

```sh
flutter build web --release
```

构建完成后，可以在本地临时预览：

```sh
cd build/web
python3 -m http.server 8000
```

然后在浏览器中打开 `http://localhost:8000`。

## 资源与许可

词汇和发音资源位于 `assets/`。**本项目中的所有单词发音音频均可在无需许可的情况下再分发。**公开发布前，请确认词汇数据的来源许可允许再分发。

- 开发者：代码由 SheepStand 与 Github Copilot 编写，单词读音由 Phonon 模型生成，单词表由 Doubao 生成
- 许可证：GNU GPLv3

---

# Crossword English

A Flutter app for practicing English vocabulary through generated crossword puzzles. It includes a bundled vocabulary of 7,061 words, organized into primary, junior high, senior high, CET4, and CET6 levels. Players can use across and down clues, reveal answers, choose American or British spelling and audio, and track learning progress.

The app also includes Chinese translations, a searchable word list, customizable themes, local save/load, and backup import/export.

## Download

You can download prebuilt Android or macOS packages directly from this project's GitHub Releases page.

**macOS users:** After downloading the macOS archive, extract it first. Drag the extracted `Crossword English.app` into the macOS `Applications` folder, then run this command in Terminal:

```sh
xattr -c /Applications/Crossword\ English.app
```

## Features

- Generated 31×31 crossword puzzles with up to 12 words
- American and British English spelling and pronunciation
- Vocabulary grouped by primary, junior high, senior high, CET4, and CET6 levels
- English and Chinese meanings
- Learning progress and manually marked learned words
- Saved games and JSON backup import/export
- Light, dark, system, and custom-accent themes
- Flutter desktop, mobile, and web builds

## Development dependencies

Install the following tools:

- Flutter SDK with no unresolved target-platform issues from `flutter doctor`
- Dart SDK (included with the Flutter SDK)
- Git
- Android build: Android Studio, Android SDK, Android SDK Command-line Tools, and JDK 17
- macOS build: macOS, the latest stable Xcode, Xcode Command Line Tools, and a valid Apple Developer signing identity for distribution

Check the environment:

```sh
flutter doctor
flutter pub get
```

Run validation:

```sh
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

## Android release build

The Android release build requires Android Studio or an installed Android SDK and JDK 17.

The Android release configuration reads a local `android/key.properties` file.
Keep the keystore and `key.properties` outside version control.

Example `android/key.properties`:

```properties
storePassword=<keystore password>
keyPassword=<key password>
keyAlias=upload
storeFile=app/upload-keystore.jks
```

Build the signed APK:

```sh
flutter build apk --release
```

Output:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Android application ID:

```text
io.github.sheepstand.crossword_english
```

Back up the upload keystore securely. Losing it may prevent future releases
from being signed with the same Android application identity.

## macOS release build

The macOS build requires macOS, Xcode, and Xcode Command Line Tools. Apple Developer signing is also required for App Store, notarized, or other distributed builds.

Build the macOS application:

```sh
flutter build macos --release
```

Output:

```text
build/macos/Build/Products/Release/
```

After building, drag `Crossword English.app` into the macOS Applications folder.
Then run this command in Terminal:

```sh
xattr -c /Applications/Crossword\ English.app
```

macOS bundle identifier:

```text
io.github.sheepstand.crossword-english
```

For signing or notarization, open `macos/Runner.xcworkspace` in Xcode and
configure the development team for the **Runner** target.

## Web build

The web build requires Flutter Web support. Build the release web application:

```sh
flutter build web --release
```

To preview the output locally:

```sh
cd build/web
python3 -m http.server 8000
```

Then open `http://localhost:8000` in a browser.

## Assets and licensing

The bundled word list and pronunciation audio are under `assets/`. **All word
pronunciation audio files in this project may be redistributed without
permission.** Before public distribution, verify that the vocabulary data's
source license permits redistribution.

- Developers: code by SheepStand and Github Copilot, audio by Phonon, word list by Doubao
- License: GNU GPLv3

# Star History

<a href="https://www.star-history.com/?repos=sheepstand%2Fcrossword_english&type=date&legend=top-left">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=sheepstand/crossword_english&type=date&theme=dark&legend=bottom-right" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=sheepstand/crossword_english&type=date&legend=bottom-right" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=sheepstand/crossword_english&type=date&legend=bottom-right" />
 </picture>
</a>
