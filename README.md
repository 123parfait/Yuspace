# YUSPACE

YUSPACE 是一个使用 Godot 4.3 和 GDScript 开发的跨平台、模块化、本地优先个人工作空间。用户可以把独立的组件放到工作区，调整位置、尺寸和外观，并在下次启动时恢复布局。长期目标平台包括 Windows、macOS、Linux、Android、iOS、Web 和 PWA。目前以 Windows 为首要开发和测试平台。

## 跨平台开发方向

- 优先使用 Godot 原生跨平台 API，保持 Core、Widgets、Layout、Theme 和 Services 的职责分离。核心业务逻辑避免硬编码 Windows 专属路径或系统接口。
- 平台专属功能集中管理，提供能力检测和合理的降级方案。新功能应考虑平台限制，按实际需求逐步实现适配。
- 界面设计考虑不同屏幕尺寸、DPI，以及鼠标、键盘和触屏交互。优先保持 Compatibility 渲染器及 GDScript 的 Web 导出兼容性。
- 用户业务数据、主题和布局独立存储。不同设备可以共享业务数据，同时允许各自保存独立布局。
- 主题配置应可跨平台复用。未来的主题导入计划支持文件夹安装和软件内部文件导入。

## 运行

使用 Godot 4.3 的项目管理器导入根目录的 `project.godot`，打开项目后按 **F5**。启动场景为 `res://app/Main.tscn`。也可在根目录运行 `godot --path .`（命令名取决于本机引擎安装）。

## 使用

- 点击工具栏中的加号图标打开组件库，可添加多个 Date & Time 或 Calendar 实例。方格图标进入布局编辑，齿轮图标打开全局设置；悬停图标可查看名称。
- 时钟显示本地时间、日期及年度进度。月历按周一到周日排列，支持前后翻月和 **Today** 返回本月。
- 点击日期可查看每日日程，有日程的日期带圆点。点击邻月日期会翻到对应月份。日历高度达到 352 px 时展示日程区域。点击 **Add Event** 创建本地日程，日期默认为选中日期。定时日程填写 24 小时制起止时间，全天日程开启 **All-day event**。在 **More options** 中可开启跨日、选择颜色并填写描述。**Create Event** 保存成功后同步更新所有日历。
- 日程独立保存在 `user://calendar_events.json`（`schema_version: 1`）。起止时间使用 ISO 8601 本地墙上时间，例如 `2028-02-29T09:30:00`；创建与更新时间使用带 `Z` 的 UTC 时间。删除组件后日程仍保留。
- 普通模式下点击每日日程列表中的一项可查看详情。**Edit Event** 打开原日程，**Save Changes** 保存修改；**Delete Event** 会先显示日程名称，再由 **Delete** 确认删除。跨天日程关闭 **Multi-day event** 时，需要确认将结束日期改为开始日期。修改日期后，各日历实例会刷新旧日期和新日期的标记。
- 进入布局编辑后可以拖动组件或沿八个方向缩放。编辑工具区中的 **Snap to Grid** 和 **Snap to Widgets** 独立控制 32 px 网格和 8 px 范围的组件磁吸。组件对齐优先，辅助线标出对齐轴；相邻摆放可吸附到 12 px 间距。关闭两项可自由布局，**Done Editing** 退出编辑。窄窗口可横向滚动编辑工具区。
- **Align to Grid** 会将所有现有卡片的位置和尺寸对齐至有效格线并保存。新时钟默认 320 × 224，月历默认 352 × 352。旧布局保留保存的几何尺寸，布局恢复仍按可用工作区执行边界保护。
- 编辑模式下可点击卡片选中实例，也可在底部工具区按类型和实例 ID 选择目标，再点击 **Widget Settings** 或 **Remove**。这里可调整各组件外观，以及时钟的时间格式、显示项和字体大小。
- Widget Settings 支持实时预览，**Apply** 提交，**Cancel** 撤销。外观可选择 **Follow theme** 或 **Custom appearance**，**Reset to theme** 清除全部外观覆盖，各属性旁的 **Reset** 单独恢复继承。**Restore Defaults** 预览默认内容设置并恢复主题外观。组件布局、个性化配置、主窗口及吸附状态保存到当前用户的 `user://workspace.json`。
- 顶部 **Settings → Appearance** 可浏览主题颜色预览并使用 **Apply Theme**。**Import Theme** 选择包含 `manifest.json` 和 `theme.json` 的本地文件夹，**Open Themes Folder** 打开用户主题目录，手动复制后可用 **Refresh** 重新扫描。项目中的 `examples/themes/nordic/` 可作为导入示例。

## 源码目录

| 目录 | 内容 |
| --- | --- |
| `app/` | 主场景和应用入口 |
| `core/` | Widget Registry、Layout Manager |
| `widgets/base/` | 共享外框和编辑交互 |
| `widgets/clock/`、`widgets/calendar/` | 时钟和月历各自的场景、脚本 |
| `ui/dialogs/library/`、`ui/dialogs/settings/` | 组件库与个性化设置弹窗 |
| `ui/workspace/` | 辅助网格及吸附计算 |
| `ui/components/date_picker/` | 公共日期输入框和月历选择面板 |
| `ui/components/time_picker/` | 公共 24 小时时间输入框和选择面板 |
| `ui/components/color_selector/`、`ui/components/toggle_switch/` | 公共颜色选择器和开关 |
| `assets/themes/` | 桌面公共主题 |

## 开发进度

Step 10.3.4E 优化日程编辑器，将跨日、颜色与描述放入可展开的 More options，并根据内容和窗口空间调整弹窗高度。

Step 10.3.5F 将主工具栏整理为图标操作及独立布局编辑工具区。桌面窗口继续使用系统原生标题栏、窗口按钮和边缘缩放。

Step 10.3.5E 提供主题模板、Nordic、Warm Paper 与 Retro 示例，以及面向用户的 `docs/THEME_CREATION_GUIDE.md`。当前部分选择器和 Widget 内容仍使用固定局部样式，浅色主题的所有文字组合尚无法由主题单独调整。

Step 10.3.5D 支持 Widget 外观逐项继承主题或保留用户覆盖。历史布局中已保存的外观保持原值，可在 Widget Settings 中主动恢复继承。

Step 10.3.5C 更新 YUSPACE 官方默认配色，时钟与日历采用不同的默认卡片颜色和 16 px 圆角。旧布局中保存的组件外观继续优先生效。

Step 10.3.5A 建立纯数据主题架构，Step 10.3.5B 加入 Appearance 页面、本地文件夹导入和主题选择保存。用户主题存放于 `user://themes/<id>/`，主题选择保存在 `user://settings.json`。主题不可用时启动回退至内置主题。字段和兼容规则见 `docs/THEME_SPEC.md`。

Step 10.3.4D 统一桌面深色主题及弹窗控件样式，公共设计规范见 `docs/DESIGN_SYSTEM.md`。

Step 10.3.2 已完成本地日程详情、编辑及确认删除，沿用 Step 10.3.1 的日程文件格式。

Step 10.3.3 支持单日及跨日的定时、全天日程。在创建或编辑窗口填写起止日期，勾选 **All-day event** 可隐藏时间。全天日程包含界面中填写的最后一天，文件中保存次日零点作为结束时间。例如 12 月 24–26 日的全天日程结束于 27 日零点，仅在 24–26 日显示。定时日程也使用左闭右开区间。Agenda 优先显示全天日程，跨日定时项标注 **Multi-day**。沿用版本 1 的本地日程文件，旧版单日日程可直接读取。

Step 10.3.4A 为 EventEditor 的起止日期接入公共 DatePicker。可键入 `YYYY-MM-DD`，也可点击日历图标，按月翻页、直接选择月份或输入年份。方向键移动日期焦点，Enter 选定，Esc 关闭面板，**Today** 选中系统今天。将开始日期移到原结束日期之后时，结束日期会跟随到同一天。

复用时实例化 `DatePicker.tscn`。用 `get_date()` 读取有效日期，输入不完整或非法时返回空字符串。`set_date(value)` 接受有效日期并返回是否成功。有效日期发生变化时发出 `date_changed(date)`，单纯浏览月份不会触发。

Step 10.3.4B 为 EventEditor 的起止时间接入公共 TimePicker。可直接键入 `09:37`，也可展开面板选择小时和每隔 5 分钟的快捷项，或在 **Minute** 中输入精确分钟。**Now** 将草稿设为系统本地时间；**Done** 将草稿填回编辑器。**Cancel**、Esc 和点击面板外部均放弃草稿。点击编辑器中的 **Save Event** 后，时间才写入日程文件。

复用时实例化 `TimePicker.tscn`。`get_time()` 返回有效的 `HH:mm`，输入非法或不完整时返回空字符串。`set_time(value)` 返回设置是否成功。`time_changed(time)` 在有效时间改变时发出。各实例独立保存面板草稿。

Step 10.3.4C 在日程编辑器中加入圆形颜色选择器和全天开关。颜色和全天状态作为表单草稿，保存时提交，取消或关闭时丢弃。已有日程的非预设颜色也会显示并保留。

复用时实例化 `ColorSelector.tscn`，使用 `set_palette({"名称": Color(...)})` 设置有序预设，`get_color()` 读取颜色，`set_color(value)` 选择预设并返回是否成功，颜色变化时发出 `color_changed(color)`。实例化 `ToggleSwitch.tscn` 后可使用原生 `button_pressed`、`disabled` 和 `toggled` 信号控制和读取状态。

在 Windows PowerShell 中运行 `./tests/run_calendar_event_ranges.ps1 -Godot 'Godot 控制台版可执行文件的路径'` 可复测。脚本在临时项目和独立用户数据目录中分别启动旧数据准备、界面交互和重启恢复三个进程。

Step 01–09 已完成桌面框架、时钟、布局编辑、组件管理、持久化与个性化设置。Step 10.1 已加入基础月历，Step 10.1.1 完成目录整理。Step 10.2 加入日期选择和每日日程展示。Step 10.3.1 已用可创建并持久化的单日本地日程替换模拟数据。Countdown 和 Quick Notes 目前为组件库占位项。后续改动遵循根目录的 `AGENTS.md`。
