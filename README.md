# Ask DSH Go

为 **DSH Go**（[ccch1mneyyy/dsh-Go](https://github.com/ccch1mneyyy/dsh-Go)）做的一套 Android 快捷入口，在 **Xiaomi Mi 9（cepheus）/ LineageOS 24.0** 上开发并验证：

- **底部搜索栏 → “问问 DSH Go”**：把桌面底部的搜索条换成带发光小球的“问问 DSH Go”胶囊；点按后从底部弹出一个 Siri 风格的提问面板（输入文字 → 发送 → DSH Go 打开并预填问题）。
- **左侧 AI 键 → DSH Go 语音输入**（Magisk 模块）：按下 Mi 9 的 AI 硬件键（Linux key 689），通过 root 直接触发 DSH Go 自己的“语音输入”快捷方式，使用 DSH Go 的语音识别，不调用 Google 语音。
- 可选：把本应用设为系统默认数字助理，这样系统助理手势也会弹出同一个提问面板。

> 非官方项目，与 DSH Go、LineageOS、Xiaomi 均无关联。仅包含本项目自己编写的代码；不包含 DSH Go 或任何第三方 APK、二进制、签名密钥。

**正式 Release**：<https://github.com/oniyaasdf/ask-dsh-go/releases/tag/v1.1>

## 目录

```text
ask-dsh-go/
├── app/                         Android 应用源码（无 AndroidX / Gradle 依赖，纯 framework）
│   ├── AndroidManifest.xml
│   ├── src/com/cepheus/askdshgo/
│   │   ├── AskActivity.java        底部提问面板（ACTION_ASSIST / 桌面小组件入口）
│   │   └── AskWidgetProvider.java  “问问 DSH Go” 搜索框小组件
│   └── res/                        布局、颜色、动画、字符串
├── magisk/
│   └── ai-key-dsh-voice/       Mi 9 AI 键 → DSH Go 语音（Magisk 模块，root）
│       ├── module.prop
│       ├── service.sh               监听 /dev/input/event* 的 key 689
│       └── action.sh                Magisk 管理器里手动触发一次
├── scripts/
│   ├── build_apk.ps1           用 JDK 17 + Android build-tools 直接构建并签名 APK
│   └── build_module.py         把 Magisk 模块目录打成可安装 zip
├── docs/
│   └── architecture.md         工作流程与限制说明
├── LICENSE                     MIT
└── .gitignore
```

## 功能与原理

### 1. Ask DSH Go 应用（`com.cepheus.askdshgo`）

- **搜索框小组件**：声明为 `home_screen|searchbox` 的 AppWidget，样式是深蓝渐变胶囊 + 发光圆点 + “问问 DSH Go”。
- **Siri 风格面板**：半透明 Activity，从底部滑入；中央发光圆球带呼吸动画；包含输入框、“发送”按钮；键盘弹出时自动把面板顶到键盘上方。
- **提交**：通过 `Intent.ACTION_SEND`（`text/plain`，`setPackage("io.github.ccch1mneyyy.dsh_app")`）把文字交给 DSH Go。DSH Go 打开主界面，并把问题预填到输入框，用户再点发送。
- **不申请任何权限**，没有 `INTERNET` 权限；不保存输入内容，也不含统计/Google 语音代码。

### 2. 底部搜索栏替换

LineageOS 24 的 Trebuchet 桌面支持用 `selected_search_engine` 指定搜索提供方包名；如果该包提供 AppWidget，桌面会把它的组件放进底部搜索栏位置：

```sh
adb shell settings put secure selected_search_engine com.cepheus.askdshgo
adb shell am force-stop com.android.launcher3
adb shell input keyevent KEYCODE_HOME
```

恢复默认搜索栏：

```sh
adb shell settings delete secure selected_search_engine
adb shell am force-stop com.android.launcher3
```

> 不同桌面/ROM 的行为可能不同；如果底部没有变成“问问 DSH Go”，可手动在桌面添加小组件或换用支持自定义搜索栏的桌面。

### 3. 把 Ask DSH Go 设为默认数字助理（可选）

```sh
adb shell cmd role add-role-holder android.app.role.ASSISTANT com.cepheus.askdshgo
```

也可以在系统设置 → 应用 → 默认应用 → 数字助理应用里选择。之后系统助理手势会打开本应用的底部提问面板（文字输入）。

### 4. Magisk 模块 `ai-key-dsh-voice`（Mi 9 AI 键 → DSH Go 语音）

- `service.sh` 在开机后查找带 `KEY_MACRO_RECORD_ST` 能力的输入设备（Mi 9 上是 `/dev/input/event3`），用 `getevent -l` 监听；
- 检测到 `KEY_MACRO_RECORD_STOP`（key 689）按下时，以 root 执行：

```sh
am start -a io.github.ccch1mneyyy.dsh_app.action.VOICE_INPUT \
  -n io.github.ccch1mneyyy.dsh_app/.shortcuts.EntryActivity
```

  即 DSH Go 自带的“语音输入”快捷方式；若启动失败则回退为打开 DSH Go 主界面；
- 不使用 Google RecognizerIntent；DSH Go 具体用哪种识别方式由 DSH Go 自己的 设置 → 语音 决定（例如 DeepSeek）。

打包与安装：

```sh
python scripts/build_module.py magisk/ai-key-dsh-voice dist/cepheus_ai_key_dshgo.zip
adb push dist/cepheus_ai_key_dshgo.zip /sdcard/Download/
# 在 Magisk App → 模块 → 从本地安装，选择该 zip，重启
```

## 安装指南（Release v1.1）

从 [Releases](https://github.com/oniyaasdf/ask-dsh-go/releases/tag/v1.1) 下载：

| 文件 | 用途 |
| --- | --- |
| `AskDSHGo.apk` | 底部搜索栏“问问 DSH Go” + Siri 风格提问面板 |
| `cepheus_ai_key_dshgo.zip` | Magisk 模块：Mi 9 左侧 AI 键 → DSH Go 自带语音输入 |
| `SHA256SUMS` | 上面两个文件的 SHA-256 校验值 |

前置条件：手机已安装 **DSH Go**（包名 `io.github.ccch1mneyyy.dsh_app`）；AI 键语音模块需要 **Magisk root**。当前在小米 9（cepheus）+ LineageOS 24.0（Android 17）+ Magisk 31.1 上验证；其他机型/系统需要自行调整键值或桌面设置。

### 1. 安装 AskDSHGo.apk

1. 把 `AskDSHGo.apk` 传到手机（或直接在手机下载），点击安装；系统提示“未知来源”时允许本次安装。
2. 应用**不申请任何权限**，也没有 INTERNET 权限；安装后桌面/小组件列表里会出现“问问 DSH Go”。
3. 替换 LineageOS 桌面底部搜索栏（Trebuchet）：

```sh
adb shell settings put secure selected_search_engine com.cepheus.askdshgo
adb shell am force-stop com.android.launcher3
adb shell input keyevent KEYCODE_HOME
```

也可以重启桌面/手机后生效；底部应显示“问问 DSH Go”胶囊。恢复默认搜索栏：

```sh
adb shell settings delete secure selected_search_engine
adb shell am force-stop com.android.launcher3
```

4. 可选：设为系统默认数字助理，让系统助理手势也弹出该面板：

```sh
adb shell cmd role add-role-holder android.app.role.ASSISTANT com.cepheus.askdshgo
```

或在系统「设置 → 应用 → 默认应用 → 数字助理应用」中选择“问问 DSH Go”。

> 这个面板是**纯文字输入**：输入问题点“发送”后，DSH Go 会打开并把问题预填到输入框，你在 DSH Go 里再点发送。语音请用下面的 AI 键方案。

### 2. 刷入 Magisk 模块（AI 键语音）

1. 下载 `cepheus_ai_key_dshgo.zip`（**不要解压**）。
2. 打开 **Magisk App → 底部「模块」→「从本地安装」**（右下角按钮），选择该 zip，确认安装，等待出现 **“安装 - 完成！”**。
   - 如果 zip 在电脑上：先 `adb push cepheus_ai_key_dshgo.zip /sdcard/Download/`，再在 Magisk 里选择。
3. 安装完成后**重启手机**。
4. 重启后进入 Magisk → 模块，确认列表中有 **`Mi 9 AI Key -> DSH Voice Input`**（v1.3）。
   - 模块卡片上会有 **「操作」** 按钮：点它会手动触发一次 DSH Go 语音输入，可用来快速测试模块是否正常。
5. 如果之前用过旧版 `Mi 9 AI Key -> Assistant` 模块，请先在 Magisk 中移除并重启，避免两个模块同时监听 AI 键。

> 模块是 Magisk **systemless** 的（位于 `/data/adb/modules/cepheus_ai_key_dshgo`），不修改 `/system`，也不需要 LSPosed。

### 3. 开启/使用 AI 键语音

1. 先确认 DSH Go 已登录/可正常对话。在 **DSH Go → 设置 → 语音 → 语音输入识别方式** 里选择 **DeepSeek**（或你配置的可兼容服务），不要选“系统/Google”，这样语音由 DSH Go 自己处理。登录了 DeepSeek 账号时通常默认就走 DeepSeek。
2. 按一下小米 9 左侧的 **AI 键**（Linux key 689）。
3. 正常现象：DSH Go 打开，并自动进入语音输入（顶部出现**绿色麦克风**指示）；说话后文字会填入 DSH Go 输入框。
4. 如果没反应，按顺序排查：
   - 确认 DSH Go 包名仍是 `io.github.ccch1mneyyy.dsh_app`，且能正常打开；
   - 确认 Magisk 模块已安装且**重启过**；
   - 去 Magisk → 模块 → 点本模块的「操作」按钮：能打开 DSH Go 语音说明模块本身正常，再检查按键是否被其他键值/自动化模块占用；
   - 查看 `logcat` 里 `DSHGoAIKey` 日志（监听设备通常是 `/dev/input/event3`）；
   - 如果 DSH Go 更新后改了语音快捷方式的 action/Activity 名，需要同步修改模块里的 `service.sh` 和 `action.sh`。

> 模块只负责“按 AI 键 → 触发 DSH Go 自己的语音输入快捷方式”，不包含、不替代 DSH Go 的语音识别/模型；不会调用 Google 语音。

### 4. 卸载与回滚

**A. 移除 AI 键语音模块（恢复 AI 键原行为）**

1. 打开 **Magisk App → 模块**，找到 **`Mi 9 AI Key -> DSH Voice Input`**；
2. 点它右侧的 **「移除」**（如果按钮变成「还原」，说明已标记待移除）；
3. **重启手机**。重启后 `/data/adb/modules/cepheus_ai_key_dshgo` 被删除，AI 键恢复系统默认行为（无动作），不会影响其他 Magisk 模块/数据。

**B. 卸载 Ask DSH Go**

1. 先把底部搜索栏恢复默认：

```sh
adb shell settings delete secure selected_search_engine
adb shell am force-stop com.android.launcher3
```

（或直接重启；也可以在桌面设置里改回默认搜索。）

2. 如果把它设为了默认数字助理，移除角色：

```sh
adb shell cmd role remove-role-holder android.app.role.ASSISTANT com.cepheus.askdshgo
```

也可以在系统「设置 → 应用 → 默认应用 → 数字助理应用」改回其他/无。

3. 长按桌面图标卸载，或 `adb uninstall com.cepheus.askdshgo`；桌面小组件随应用一并移除。

**C. 卸载后的状态**

- 卸载 Magisk 模块 + 重启：不会留下系统文件改动；
- 卸载 Ask DSH Go：只恢复桌面搜索栏设置和默认助理角色即可，应用本身无数据/无权限残留；
- 极端情况下无法正常开机：Magisk 模块为 systemless，可进入 Magisk 安全模式/恢复环境删除 `/data/adb/modules/cepheus_ai_key_dshgo` 后重启，或刷回原来的 `boot.img`；**不要把 bootloader 重新锁上**。

## 构建

环境要求：

- Windows PowerShell 5.1+（当前脚本）或按脚本内命令移植到 Linux/macOS；
- **JDK 17**（`JAVA_HOME`）；
- **Android SDK**：`build-tools`（含 aapt2 / d8 / zipalign / apksigner）和 `platforms/android-35`（`ANDROID_HOME`）。

```powershell
./scripts/build_apk.ps1 -AndroidSdk "$env:LOCALAPPDATA\Android\Sdk" -JdkHome "$env:JAVA_HOME"
```

脚本不依赖 Gradle/AndroidX，直接执行 `aapt2 compile → aapt2 link → javac → d8 → jar → zipalign → apksigner`，输出 `dist/AskDSHGo.apk`。未提供 `-Keystore` 时会在 `dist/` 自动生成一个本地调试用 keystore；公开分发请使用你自己的发布密钥，且**不要提交 keystore**。

构建 Magisk 模块：

```sh
python scripts/build_module.py magisk/ai-key-dsh-voice dist/cepheus_ai_key_dshgo.zip
```

## 已验证环境

- Xiaomi Mi 9（`cepheus`，SM8150），LineageOS 24.0（Android 17，2026-12-18 nightly），Magisk 31.1（Zygisk 开）
- DSH Go 2.3.3（`io.github.ccch1mneyyy.dsh_app`）
- 构建：Microsoft OpenJDK 17.0.21.1 + Android build-tools 35 + platform android-35

## 限制与注意事项

- 提交问题后只是**预填到 DSH Go 输入框**，最后一步发送需要用户在 DSH Go 里点一下；DSH Go 没有提供外部直接发送消息的接口。
- DSH Go 的“语音输入”快捷方式目标 Activity 是 `exported=false`，所以 `ai-key-dsh-voice` 需要 Magisk root 启动；普通 App 无法拉起它。
- 如果 DSH Go 更新后修改了快捷方式 action 或 Activity 名称，需要同步调整 `service.sh` / `action.sh`。
- 桌面底部的搜索栏替换依赖 LineageOS Trebuchet 的 `selected_search_engine` 行为；其他桌面可能需要手动添加小组件。
- 本应用只是 DSH Go 的入口壳，不包含 DSH Go 本体，也不提供模型/API；DSH Go 的模型、账号、语音识别设置请自行配置。
- 修改系统设置和安装 Magisk 模块有风险；请自行备份并确保能从 fastboot 恢复。

## 致谢与许可

- 集成目标：[ccch1mneyyy/dsh-Go](https://github.com/ccch1mneyyy/dsh-Go)（独立开源项目，不在本仓库内分发）
- 桌面搜索栏行为：LineageOS `packages_apps_Trebuchet`
- 本项目代码采用 [MIT License](LICENSE)；第三方名称/商标归各自所有者。
