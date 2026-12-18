# Metro UI for Godot

可在 Godot 项目里直接引用的 Metro 风格组件库，附中文交互示例。支持动态磁贴、桌面与窄屏布局、过场、全景、对话框和基础输入控件。这是独立实现，不是微软的系统外壳，也不需要 Windows SDK 或运行时联网。

## 开跑

需要 [Godot 4.8 Stable（标准版）](https://godotengine.org/download/archive/4.8-stable/)。桌面需支持 Godot 的图形后端；如果默认 Mobile 渲染器不可用，可从编辑器选择 Compatibility，或在 CLI 加 `--rendering-method gl_compatibility`。示例无需 .NET、Node、Python 或额外插件。Windows 启动器使用系统自带的 Windows PowerShell；下方维护脚本建议用 PowerShell 7。

| Windows 启动器 | 打开 |
| --- | --- |
| `Play-Metro-Full.cmd` | 完整示例；开始页磁贴和「全部页面」可进入各个界面。 |
| `Play-Metro-Phone.cmd` | 直接进入 360×690 的手机开始页；不是 Android 模拟器。 |
| `Play-Live-Tiles.cmd` | 独立的交互式动态磁贴样例。 |

双击入口即可，或在 Godot 项目管理器导入 `project.godot`，按 F5。启动器按 `GODOT_BIN`（兼容旧 `METRO_GODOT_EXE`）→ 可选的 `.godot-path` → `PATH` → 文件选择框 的顺序找 Godot。`GODOT_BIN` 设置为不带嵌套引号的可执行文件路径或命令名；如果想记住选择，在 `.godot-path` 写一行真实路径（相对路径从项目根目录算），该文件不进 Git。文件选择框本身不会修改配置。Windows 启动器会在没有 Godot 资源缓存时先导入资产；要强制重新导入请运行下面的 `--import`。

终端示例（`godot` 换成你的命令或完整路径）：

```sh
godot --headless --path . --import
godot --path .
godot --path . --windowed --resolution 360x690 res://demo/main.tscn -- --phone-start
godot --path . res://demo/scenes/live_tiles_play.tscn
```

无人值守启动可设 `METRO_NO_PICKER=1` 禁用弹窗；设 `METRO_HEADLESS=1` 则不创建窗口并等待 Godot 退出，可配 `METRO_QUIT_AFTER=120` 做启动检查。日志写入被忽略的 `validation/`，偏好设置由 Godot 写入 `user://`。方向键或摇杆移动手柄焦点，A 确认，B 或 Esc 返回。开始页短滑滚动，长按后才可拖动排序；右击或长按放开可打开磁贴菜单。

## 在自己的 Godot 项目里使用

复制整个 `addons/metro/` 到 `res://addons/metro/`，保留其路径和许可证。无需启用插件或注册 Autoload。下例可挂到全屏 `Control`：

```gdscript
extends Control

const Metro = preload("res://addons/metro/metro.gd")

func _ready() -> void:
    theme = Metro.Tokens.theme_for(false, Color("#007f86"))
    var board = Metro.make_board(self, [{
        "title": "应用", "columns": 4, "tiles": [{
            "id": "mail", "label": "邮件", "icon": "mail",
            "size": "medium", "color": "#166ca4", "kind": "badge", "badge": "3",
            "interval": 5, "animation": "flip",
            "frames": [{"kind": "list", "eyebrow": "收件箱", "rows": ["项目更新", "新消息"]}]
        }]
    }], {"cell": 72, "gap": 6})
    board.activated.connect(func(id): print(id))
    board.update_tile("mail", {"badge": "4"})
```

`metro.gd` 还公开 `Tile`、`Frame`、`Choice`、`Panorama`、`Pivot`、`AppBar`、`Notice`、`Motion`、`Gamepad` 等入口。查看 `demo/data/start.json` 了解数据字段；集成示例见 `tests/consumer/consumer_main.gd`。80 种磁贴模板是布局，不代表 80 种独立动效。下游项目不应该依赖 `addons/metro/internal/` 或 `demo/`。

## 结构、测试和贡献

| 路径 | 用途 |
| --- | --- |
| `addons/metro/` | 可独立引用的库，包含主题资源、图标和字体。 |
| `demo/` | 示例场景、铺排数据、导航、输入、Android 入口。 |
| `tests/runtime/`、`tests/consumer/` | 实际 Godot 交互回归、独立项目集成测试。 |
| `tools/launch/`、`tools/qa/`、`tools/release/` | 共用 Windows 启动器、回归与可移植库打包。 |

在 Windows 用 PowerShell 7，从项目根目录运行：

```powershell
.\tools\qa\Invoke-Smoke.ps1
.\tools\qa\Invoke-Smoke.ps1 -Suite route-audit,desktop-dialog,phone-dialog,android-layout,android-touch
$stage = .\tools\release\build-addon.ps1 -StageOnly
.\tests\consumer\test-consumer.ps1 -AddonRoot (Join-Path $stage 'addons/metro')
.\tools\release\build-addon.ps1 -Name metro-addon
```

回归测试通过真实 Godot 窗口注入触控、鼠标和手柄事件，不代表真机设备测试。可移植 ZIP 产物在 `dist/`，只含运行时及其许可；`-StageOnly` 仅准备目录。提交改动时请说明复现步骤、Godot 版本、平台和验证结果。和动效或排版有关的改动可附截图或短录屏，但不要把录屏、导出文件、第三方检出、SDK、密钥或本机路径提交进源码。新增依赖请同时说明来源、许可与必要性；改动公共 API 时同步更新示例和独立集成测试。

## Android 开发包

安装与编辑器同版本的官方导出模板。在 Godot 4.8 使用 **Project → Setup Android Build…** 配置 SDK/JDK，或按[官方手动安装指南](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html)配置本机 SDK 和 JDK 17。打开项目后选 **Project → Export → Android Metro**，用本机个人调试密钥导出；或在安装完成后运行：

```sh
godot --headless --path . --import
mkdir -p dist/android
godot --headless --path . --export-debug 'Android Metro' dist/android/Metro-UI-Android-dev.apk
```

Windows PowerShell 用 `New-Item -ItemType Directory -Force dist/android` 代替 `mkdir -p`。使用 Godot 默认调试密钥或在本机设置 `GODOT_ANDROID_KEYSTORE_DEBUG_PATH`、`GODOT_ANDROID_KEYSTORE_DEBUG_USER`、`GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD`。不提交密钥、密码、SDK 或导出产物。自己签的开发 APK 无法覆盖不同证书的已装 APK；如需并存，使用自己的包名。

Android 冷启动先选四种 Full / Phone × 横屏 / 竖屏。Full 横屏默认可单行横滑，也可选自动换行。系统返回键先关闭弹层、返回上页，再回到选择页。桌面 Android 回归可验证布局和应用内行为；实际旋转、手势打断及厂商定制返回行为请在设备上复测。

## 许可

原创代码与图形使用 [MIT](LICENSE)。框架 [Godot Engine](https://godotengine.org/license/) 单独许可，源码仓库不带引擎二进制。Android 导出随包包含对应版本的 [Godot MIT](demo/licenses/GODOT-LICENSE.txt) 和 [引擎第三方版权及许可](demo/licenses/GODOT-COPYRIGHT.txt)；升级导出模板时一同更新这两份上游文件。以下三个字体文件随库分发，不是 MIT；再分发必须保留相邻的版权和 OFL 全文：

- [Lato Light / Regular](https://github.com/google/fonts/tree/main/ofl/lato)，2.015，tyPoland / Łukasz Dziedzic，[SIL OFL 1.1](addons/metro/fonts/OFL.txt)，保留名称 `Lato`。
- [Noto Sans SC Variable](https://github.com/notofonts/noto-cjk)，[2.004，官方简中可变版](https://github.com/notofonts/noto-cjk/blob/Sans2.004/Sans/Variable/TTF/Subset/NotoSansSC-VF.ttf)，Adobe / Noto CJK，`wght` 100–900，[SIL OFL 1.1](addons/metro/fonts/NotoSansSC-OFL.txt)，保留名称 `Source`。字体以完整文件随仓库分发；本项目未再裁剪或修改这些字体。Noto 字节指纹（SHA-256）：D68BAFCB48A2707749396AA12BBBD833CB70401F3A9A689FD2902C7E0D295964。
