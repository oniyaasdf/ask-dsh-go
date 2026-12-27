# 架构与工作流程

```mermaid
flowchart TD
    A[桌面底部搜索栏] -->|selected_search_engine = com.cepheus.askdshgo| B["Ask DSH Go 小组件<br/>问问 DSH Go"]
    B -->|点按 PendingIntent| C["AskActivity<br/>Siri 风格底部面板"]
    C -->|输入文字 / 点发送| D["Intent.ACTION_SEND<br/>text/plain → DSH Go"]
    D --> E["DSH Go 主界面<br/>问题预填到输入框"]
    AP[系统默认数字助理 / 助理手势] --> C

    K[Mi 9 左侧 AI 键<br/>Linux key 689] --> L["Magisk service.sh<br/>getevent -l /dev/input/event*"]
    L -->|root am start| M["DSH Go EntryActivity<br/>action.VOICE_INPUT"]
    M --> N["DSH Go 自己的语音输入<br/>（识别方式由 DSH Go 设置决定）"]
```

## 组件一：Ask DSH Go（Android 应用）

- 包名：`com.cepheus.askdshgo`，minSdk 28，targetSdk 35，无第三方库、无权限、无网络权限。
- `AskWidgetProvider`：`home_screen|searchbox` 分类的 AppWidget；点击后打开 `AskActivity`。
- `AskActivity`：
  - 声明了 `android.intent.action.ASSIST` 过滤器，可作为默认数字助理；
  - 半透明底部面板，`WindowInsets.Type.ime()` 处理键盘遮挡；
  - `submit()` 构造 `Intent.ACTION_SEND` + `setPackage("io.github.ccch1mneyyy.dsh_app")` 并启动 DSH Go。
- DSH Go 接受 `ACTION_SEND` 后会把文字预填到当前/新对话输入框（实测）。

## 组件二：底部搜索栏替换

LineageOS 的 Trebuchet（Launcher3）`QsbContainerView` 会读取：

```text
settings secure selected_search_engine
```

值为包名时，桌面会寻找该包的 AppWidget（优先 `searchbox` 分类）并嵌到底部搜索栏位置。本应用提供 `home_screen|searchbox` 小组件，因此设置：

```sh
settings put secure selected_search_engine com.cepheus.askdshgo
```

并重启桌面后，底部即显示“问问 DSH Go”。

> 该设置是 LineageOS Trebuchet 的实现细节，并非 Android 公共 API；其他启动器不保证支持。

## 组件三：AI 键 → DSH Go 语音（`magisk/ai-key-dsh-voice`）

Mi 9 的 AI 键是 `gpio-keys` 上的 `KEY_MACRO_RECORD_STOP`（Linux key 689）。Magisk 模块的 `service.sh`：

1. 开机后遍历 `/dev/input/event*`，用 `getevent -pl` 找出包含 `KEY_MACRO_RECORD_ST` 的设备；
2. `getevent -l` 持续监听，匹配 `KEY_MACRO_RECORD_ST*DOWN*`；
3. 以 root 执行：

```sh
am start -a io.github.ccch1mneyyy.dsh_app.action.VOICE_INPUT \
  -n io.github.ccch1mneyyy.dsh_app/.shortcuts.EntryActivity
```

这是 DSH Go 静态桌面快捷方式“语音输入”使用的 action。目标 `EntryActivity` 未导出，普通应用无法启动，因此必须由 Magisk/root 执行。成功时 DSH Go 进入自己的语音输入；失败时回退打开 DSH Go 主界面。

`action.sh` 是 Magisk App 模块卡片里的“操作”按钮，作用相同，便于手动测试。

## 已知边界

- DSH Go 没有对外提供“直接发送消息”或嵌入式聊天 API；Ask 面板只能把问题**预填**过去，用户在 DSH Go 内点发送。
- DSH Go 语音识别不是本项目实现的；具体走 DeepSeek/其他服务取决于 DSH Go 内“设置 → 语音”的配置。
- `EntryActivity` 的 `exported=false`、action 名称和快捷键定义来自 DSH Go 2.3.3；上游更新可能改动。
- 应用没有 Google 语音/Google 助理代码；设置默认助理时，Android 系统助理手势会直接打开本面板。
- 修改 `settings secure` 与安装 Magisk 模块需自行承担风险。
