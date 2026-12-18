# Metro UI for Godot

**把会动的「开始」屏带进 Godot。**

一个独立的 Metro 风格 Godot 组件库。动态磁贴、全景浏览、页面过场和中文排版都在里面。你可以先玩完整示例，也可以只把组件复制进自己的项目。

[`Godot 4.8`](https://godotengine.org/download/archive/4.8-stable/) · [`MIT`](LICENSE) · [下载组件包](https://github.com/conganeordo/godot-metro-ui/releases) · [快速开始](#快速开始) · [界面预览](#界面预览) · [接入项目](#接入项目) · [参与开发](#参与开发)

![Metro UI for Godot：Windows 实际运行画面，左侧是桌面开始屏的彩色动态磁贴，右侧是窄屏手机开始页](docs/media/hero.png)

## 快速开始

下载 [Godot 4.8 标准版](https://godotengine.org/download/archive/4.8-stable/) 和 [项目源码 ZIP](https://github.com/conganeordo/godot-metro-ui/archive/refs/heads/main.zip)，或用 Git 克隆：

```sh
git clone https://github.com/conganeordo/godot-metro-ui.git
cd godot-metro-ui
```

**Windows**：双击 [`Play-Metro-Full.cmd`](Play-Metro-Full.cmd) 进入完整示例。想只看某一块，用 [`Play-Metro-Phone.cmd`](Play-Metro-Phone.cmd) 或 [`Play-Live-Tiles.cmd`](Play-Live-Tiles.cmd)。找不到 Godot 时，启动器会提示选择 `.exe`；也可将 Godot 加进 `PATH`，或设置 `GODOT_BIN`。首次启动会导入资源。

**任意桌面平台的 Godot 编辑器**：导入 [`project.godot`](project.godot) 后按 **F5**。也可直接运行：

```sh
godot --headless --path . --import
godot --path .
```

如果默认渲染器不可用，试试在命令末尾加 `--rendering-method gl_compatibility`。示例不依赖 .NET、Windows SDK 或额外插件。

## 界面预览

**动态磁贴工作台 · Windows**

![动态磁贴工作台：不同尺寸的磁贴并列展示数字通知、列表和照片等内容](docs/media/live-tiles.png)

**窄屏开始页与桌面对话框 · Windows**

<img src="docs/media/phone-start.png" width="275" alt="窄屏开始页：深色主题，中文磁贴、邮件、日历、通勤磁贴和圆形底部导航">

![桌面消息框：屏幕中央是横贯窗口的 Metro 消息区域，包含中文标题与操作按钮](docs/media/desktop-dialog.png)

以上来自在 Windows 上运行的 Godot 示例。手机布局是在桌面窗口中展示的，不是 Android 真机截图。

## 接入项目

只需要组件库？从 [GitHub Releases](https://github.com/conganeordo/godot-metro-ui/releases) 下载 `metro-addon-*.zip`，解压到你的项目根目录；ZIP 已包含相应许可证与字体。可用随附 SHA-256 校验和验证下载。也可以从源码把整个 [`addons/metro/`](addons/metro/) 目录复制到 `res://addons/metro/`，保留其路径和许可证。不用启用插件，也不用注册 Autoload。下面的脚本可挂到全屏 `Control`，用一块带未读数的磁贴起步：

```gdscript
extends Control

const Metro = preload("res://addons/metro/metro.gd")

func _ready() -> void:
    theme = Metro.Tokens.theme_for(false, Color("#007f86"))
    var board = Metro.make_board(self, [{
        "title": "应用", "columns": 4, "tiles": [{
            "id": "mail", "label": "邮件", "icon": "mail",
            "size": "medium", "kind": "badge", "badge": "3", "color": "#166ca4"
        }]
    }], {"cell": 72, "gap": 6})
    board.activated.connect(func(id): print(id))
    board.update_tile("mail", {"badge": "4"})
```

| 可以做什么 | 在哪看 |
| --- | --- |
| **动态磁贴和布局**：内容翻转与轮换、不同尺寸、数据驱动、长按后排序 | [磁贴示例](demo/scenes/live_tiles_play.tscn) · [开始页数据](demo/data/start.json) |
| **导航和组件**：旋转门进出、相册滑动、Panorama、Pivot、下拉框和对话框 | [完整示例](demo/main.tscn) · [公共 API](addons/metro/metro.gd) |
| **主题和输入**：中文字体、亮暗主题、减少动效、鼠标、键盘、触摸和手柄 | [设置场景源码](demo/screens/settings/settings_screen.gd) · [独立集成示例](tests/consumer/consumer_main.gd) |

<details>
<summary>从源码导出 Android 开发包</summary>

安装与编辑器版本匹配的导出模板，在 Godot 里打开 **Project → Setup Android Build…** 配置 SDK/JDK，再从 **Project → Export → Android Metro** 导出调试 APK。也可以按 [Godot Android 导出指南](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) 配好工具链后运行：

```sh
godot --headless --path . --import
mkdir -p dist/android
godot --headless --path . --export-debug 'Android Metro' dist/android/Metro-UI-Android-dev.apk
```

Windows PowerShell 可用 `New-Item -ItemType Directory -Force dist/android` 创建目录。密钥与构建产物只留在本机。Android 示例提供 Full / Phone × 横竖屏选择和应用内返回；具体厂商设备上的系统手势仍需真机复测。

</details>

## 参与开发

组件在 [`addons/metro/`](addons/metro/)，示例在 [`demo/`](demo/)，回归与独立集成测试在 [`tests/`](tests/)。改动公共 API 时请同步更新示例和测试。提交界面或动效 PR 时，附上复现步骤、平台和一张实际运行截图或录屏；不要把导出包、本地路径或密钥提交进仓库。

打开、重新打开或更新 PR 时，GitHub Actions 会用官方 Godot 4.8 在 Linux 上把组件打成 ZIP，核对许可证，并把它安装进一个不依赖演示项目的空白工程。首次外部贡献的检查可能需要维护者批准运行。用 PowerShell 7 可在本地复现同一项检查：

```powershell
./tools/release/build-addon.ps1 -Name metro-local-check
./tests/consumer/test-addon-zip.ps1 -Archive ./dist/metro-local-check.zip -Godot /path/to/godot
```

如果 Godot 已在 PATH 上，可省略 -Godot。Windows 上也可运行 tools/qa/Invoke-Smoke.ps1 做窗口交互回归。
可用 [`build-addon.ps1`](tools/release/build-addon.ps1) 准备独立组件包。窗口回归使用 Godot 输入事件，不代替外接设备或手机真机验证。

## 许可证

项目原创代码和图形使用 [MIT](LICENSE)。字体独立使用 SIL OFL 1.1，随库再分发时请保留相应的版权声明与全文：

- [Lato Light / Regular 2.015](https://github.com/google/fonts/tree/main/ofl/lato) · [Lato OFL](addons/metro/fonts/OFL.txt)
- [Noto Sans SC 2.004](https://github.com/notofonts/noto-cjk/blob/Sans2.004/Sans/Variable/TTF/Subset/NotoSansSC-VF.ttf) · [Noto OFL](addons/metro/fonts/NotoSansSC-OFL.txt)

Godot 引擎单独许可。仓库不包含引擎二进制；导出时适用 [Godot MIT](demo/licenses/GODOT-LICENSE.txt) 与[引擎第三方许可](demo/licenses/GODOT-COPYRIGHT.txt)。本项目与 Microsoft 无隶属关系。
