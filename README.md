# YUSPACE

YUSPACE 是一个使用 Godot 4.3 和 GDScript 开发的跨平台、模块化、本地优先个人工作空间。用户可以把独立的组件放到工作区，调整位置、尺寸和外观，并在下次启动时恢复布局。长期目标平台包括 Windows、macOS、Linux、Android、iOS、Web 和 PWA。目前以 Windows 为首要开发和测试平台。

## 跨平台开发方向

- 优先使用 Godot 原生跨平台 API，保持 Core、Widgets、Layout、Theme 和 Services 的职责分离。核心业务逻辑避免硬编码 Windows 专属路径或系统接口。
- 平台专属功能集中管理，提供能力检测和合理的降级方案。新功能应考虑平台限制，按实际需求逐步实现适配。
- 界面设计考虑不同屏幕尺寸、DPI，以及鼠标、键盘和触屏交互。优先保持 Compatibility 渲染器及 GDScript 的 Web 导出兼容性。
- 用户业务数据、主题和布局独立存储。不同设备可以共享业务数据，同时允许各自保存独立布局。
- 主题配置应可跨平台复用。未来的主题导入计划支持文件夹安装和软件内部文件导入。

## 运行

使用 Godot 4.3 的项目管理器导入根目录的 `project.godot`，打开项目后按 **F5**。启动场景为 `res://app/Bootstrap.tscn`；恢复门禁通过后进入 `res://app/Main.tscn`。也可在根目录运行 `godot --path .`（命令名取决于本机引擎安装）。

## 使用

- 点击工具栏中的加号图标打开组件库，可添加多个 Date & Time、Calendar、Countdown、Tasks、Habit Tracker、Quick Links、Quick Notes 或 Smart Notes 实例。方格图标进入布局编辑，齿轮图标打开全局设置；悬停图标可查看名称。
- 使用工具栏中的工作空间下拉框切换布局，选择 **Manage Workspaces…** 可以创建空工作空间、重命名或删除。不能删除最后一个工作空间；删除只移除布局，笔记、任务、习惯和快捷入口数据保留在 Data Library。切换前会保存当前布局和待保存内容；保存或加载失败时保留当前工作空间。
- 时钟显示本地时间、日期及年度进度。月历按周一到周日排列，支持前后翻月和 **Today** 返回本月。
- Countdown 按本地日历日期显示剩余天数或周数，可在 Widget Settings 中设置名称、目标日期、可选的进度起始日期与显示选项。目标为今天显示 Today，过去的日期显示已过去的天数；设置起始日期后可启用进度条。
- Tasks 支持输入后按 Enter 连续添加、勾选、点击标题编辑、确认删除及 All / Active / Completed 筛选。完成率基于整个列表；设置中的 **Show completed in All** 只影响 All 筛选。每个组件使用独立列表，任务保存在 `user://tasks.json`。保存失败时修改保留在内存，点击 Retry 重试；正常关闭前会再次保存。删除非空组件需要确认，任务数据仍保留在文件中。已移除的非空列表可在 Data Library 中恢复，可在用户数据目录中备份或查看 `tasks.json`。
- Quick Notes 在普通模式下直接编辑，正文延迟 750 ms 自动保存为 `user://notes/<随机ID>.md`；字符数按 Unicode 码点统计，并非中文词数或字素簇数。保存失败时点击状态重试，正常关闭时会先保存待写入内容。删除组件不会删除 Markdown 文件；已移除的笔记可通过 Data Library 恢复。Windows 默认位置为 `%APPDATA%\Godot\app_userdata\AI Desktop\notes\`；其他平台以 Godot 的 `user://` 目录为准。
- Smart Notes 使用独立 Markdown 文件，**Read** 查看基础排版，**Edit** 返回原文；列表行末按 Enter 可延续项目。任务清单在阅读模式下只读。当前支持一级至三级标题、粗体、斜体、删除线、列表、引用、行内代码、围栏代码块与分隔线；不执行代码、自动打开链接或加载远程资源。
- 点击日期可查看每日日程，有日程的日期带圆点。点击邻月日期会翻到对应月份。日历高度达到 352 px 时展示日程区域。点击 **Add Event** 创建本地日程，日期默认为选中日期。定时日程填写 24 小时制起止时间，全天日程开启 **All-day event**。在 **More options** 中可开启跨日、选择颜色并填写描述。**Create Event** 保存成功后同步更新所有日历。
- 日程独立保存在 `user://calendar_events.json`（`schema_version: 1`）。起止时间使用 ISO 8601 本地墙上时间，例如 `2028-02-29T09:30:00`；创建与更新时间使用带 `Z` 的 UTC 时间。删除组件后日程仍保留。
- 普通模式下点击每日日程列表中的一项可查看详情。**Edit Event** 打开原日程，**Save Changes** 保存修改；**Delete Event** 会先显示日程名称，再由 **Delete** 确认删除。跨天日程关闭 **Multi-day event** 时，需要确认将结束日期改为开始日期。修改日期后，各日历实例会刷新旧日期和新日期的标记。
- 进入布局编辑后可以拖动组件或沿八个方向缩放。编辑工具区中的 **Snap to Grid** 和 **Snap to Widgets** 独立控制 32 px 网格和 8 px 范围的组件磁吸。组件对齐优先，辅助线标出对齐轴；相邻摆放可吸附到 12 px 间距。关闭两项可自由布局，**Done Editing** 退出编辑。窄窗口可横向滚动编辑工具区。
- **Align to Grid** 会将所有现有卡片的位置和尺寸对齐至有效格线并保存。新时钟默认 320 × 224，月历默认 352 × 352。旧布局保留保存的几何尺寸，布局恢复仍按可用工作区执行边界保护。
- 编辑模式下可点击卡片选中实例，也可在底部工具区按类型和实例 ID 选择目标，再点击 **Widget Settings** 或 **Remove**。这里可调整各组件外观，以及时钟的时间格式、显示项和字体大小。
- Widget Settings 默认打开 **Content** 标签，组件外观位于 **Appearance** 标签；两页共享草稿并支持实时预览。**Apply** 提交，**Cancel** 撤销。外观可选择 **Follow theme** 或 **Custom appearance**，**Reset to theme** 清除全部外观覆盖，各属性旁的 **Reset** 单独恢复继承。**Restore Defaults** 预览默认内容设置并恢复主题外观。组件布局、个性化配置、主窗口及吸附状态保存到当前用户的 `user://workspace.json`。
- 顶部 **Settings → Appearance** 可浏览主题颜色预览并使用 **Apply Theme**。**Import Theme** 选择包含 `manifest.json` 和 `theme.json` 的本地文件夹，**Open Themes Folder** 打开用户主题目录，手动复制后可用 **Refresh** 重新扫描。项目中的 `examples/themes/nordic/` 可作为导入示例。

## 源码目录

| 目录 | 内容 |
| --- | --- |
| `app/` | 主场景和应用入口 |
| `core/` | Widget Registry、Layout Manager |
| `widgets/base/` | 共享外框和编辑交互 |
| `widgets/clock/`、`widgets/calendar/`、`widgets/countdown/`、`widgets/tasks/`、`widgets/habit_tracker/`、`widgets/quick_links/`、`widgets/quick_notes/`、`widgets/smart_notes/` | 时钟、月历、倒计时、任务及笔记场景和脚本 |
| `ui/dialogs/library/`、`ui/dialogs/settings/` | 组件库与个性化设置弹窗 |
| `ui/workspace/` | 辅助网格及吸附计算 |
| `ui/components/date_picker/` | 公共日期输入框和月历选择面板 |
| `ui/components/time_picker/` | 公共 24 小时时间输入框和选择面板 |
| `ui/components/color_selector/`、`ui/components/toggle_switch/` | 公共颜色选择器和开关 |
| `assets/themes/` | 桌面公共主题 |

## Backup & Restore (Step 12.6B.1)

Open **Settings > Backup & Restore** to export a ZIP or validate a ZIP without changing user data. Restore remains disabled; development of the in-place transactional restore is deferred. Existing files are never deliberately overwritten: choose a new backup filename. Backups contain personal content and are not encrypted. Do not place credentials in notes, event descriptions or other user-authored data; the exporter cannot reliably identify or redact secrets embedded in free text.

Validation reads a size-limited archive into one immutable in-memory snapshot before ZIP preflight, entry decompression, and checksum verification. This avoids validating one archive and later reopening a different file at the same path; it does not authenticate the archive's origin.

Startup now passes through a recovery gate before the data-service autoloads. If `user://yuspace_restore_transaction` exists, or the user-data directory is unavailable, the app blocks business data loading and writes and shows a recovery error instead of opening the workspace. The gate reads the journal and checks recorded snapshots/results for diagnostics only. Every transaction state remains blocked: prepared transactions have no supported persisted authorization, and the application cannot yet prove exclusive access to the data directory. Preserve the marker and safety copies; do not remove them without first understanding their contents and preserving a copy. Startup cannot yet automatically apply or roll back a transaction.

The recovery gate is process-local. A YUSPACE process that was already running before the marker appeared can continue writing, as a two-process test demonstrates. Automatic recovery and Restore therefore remain disabled; the gate is not a lock against other application versions or external programs. Future restore design should prioritize **Non-destructive Restore**: import into a separate data profile and verify it before switching, rather than overwriting the current user data. This is a design direction, not an implemented feature, and any future switching mechanism must also address concurrent access and data safety.

The isolated, non-UI restore engine stores a versioned journal and individually hashed staged and rollback files in that marker directory. It retains full original settings for rollback and merges only the backed-up `theme_id` into device settings. It records which managed files existed, treats omitted optional files as absent in the restored snapshot, and leaves unrelated files untouched. Apply checks both snapshots and the current original files before replacing anything; a failed operation attempts rollback and keeps the gate blocked. The snapshot is an internal unencrypted copy and can contain sensitive local settings. On Windows, sufficiently long user-data paths can prevent staging directory creation; preparation fails with the marker retained and no replacement. `flush()` and rename provide no verified power-loss durability guarantee across supported filesystems; concurrent external file modification and link substitution cannot be completely excluded. This engine is not wired to startup recovery or the UI and must not be treated as a production restore facility.

The version 1 manifest lists each permitted data path, byte size and SHA-256. Workspace and sanitized `theme_id` settings are required; calendar, task, habit, shortcut files, managed notes and valid user themes are included when present. Logs, caches, temporary files, local application authorization, and targets of shortcuts are excluded. SHA-256 checksums detect file mismatches but do not authenticate the backup against deliberate tampering. ZIP validation is read-only and does not extract or run files. It accepts at most 2,048 entries including the manifest, 8 MiB per entry, 32 MiB total uncompressed and 40 MiB archive size. ZIP64, encrypted archives, data descriptors, extra fields, comments, directory entries, unrecognized paths, and Unix symlinks/special files are rejected. Godot 4.3 does not expose all ZIP file-type metadata; no claim is made that read-only validation is sufficient for safe extraction. Empty task lists and shortcut groups have no independent records, so validation reports their associations as uncertain instead of distinguishing empty from missing. Current snapshot coordination covers this application process; concurrent external writers are not locked.

## Data Library

Open **Settings > Data Library** to search managed notes, task lists, habits and shortcut groups. Filter by type or current workspace usage, then select **Restore to workspace** for an unused resource. Notes with no saved type can be restored as Quick Notes or Smart Notes. List and group names were not stored independently, so detached resources use their IDs and can be given a new display title. Empty task lists and shortcut groups without persisted entries cannot be recovered. Restoring does not duplicate business data or launch shortcuts.

Data Library keeps Refresh and Close in the fixed footer and scrolls the resource list. Resource names lead each row; type, usage and counts are secondary, and full IDs are available in tooltips. Global Settings, Backup & Restore, Task Editor and Shortcut Editor also scroll their content in smaller windows while keeping their main action buttons accessible.

## Workspaces

All workspaces share the same local business stores and global theme. Each has its own widget layout and stable ID; an editable resource may be attached to only one workspace. Data Library checks every saved workspace before offering a resource for restoration. A maximum of 100 workspaces is supported.

Existing single-workspace `user://workspace.json` files load as the Default workspace without regenerating widget or resource IDs. On a subsequent save, the same JSON file retains the active layout in its existing top-level fields and adds `active_workspace_id` and `workspaces` entries containing each name, ID and layout. The write uses the existing safe JSON replacement; no business files are duplicated. Backup Export includes this complete file and validates every workspace. Older single-workspace backups remain readable by the validator. Older YUSPACE versions do not understand the multi-workspace extension and should not be used to edit a migrated file.

## Quick Links

Quick Links stores independent website groups in `user://shortcuts.json`. Add websites with **+** and use each shortcut's menu to edit, reorder or delete it. Removing a nonempty widget keeps its group data. Use Data Library to restore a retained nonempty group. Websites accept HTTP and HTTPS, with ASCII host names (including punycode) or bracketed IPv6. On Windows, local shortcuts may target documents, folders or `.exe` applications selected with the file picker. To avoid network or redirected paths, this version only allows the system drive and rejects UNC paths, links and junctions. Documents are limited to TXT, Markdown, PDF and common raster image extensions. Applications launch directly without arguments; confirmation binds the shortcut ID, path and SHA-256 digest for this process only. Restarting or changing the executable requires confirmation again. Other platforms retain local records but cannot open them. Godot uses the system file association for documents; the system controls that association. Windows local launching is currently limited to the system drive; reliable identification of other local disks versus mapped network drives remains future work. Real Windows file opening, application launching and native file picker behavior have not yet been manually verified. Web export and browser popup restrictions have not yet been verified.

## Habit Tracker

Each Habit Tracker has an independent local habit. Use **Check in today** to check in or undo today; selecting a heatmap date opens a confirmation before changing history. The data is stored in `user://habits.json`. Failed writes can be retried. Removing a widget keeps its habit and history. Use Data Library to restore a retained habit.

## 开发进度

Step 12.6C adds independent workspace layouts, workspace management, cross-workspace resource-use checks and complete multi-workspace backup validation.

Step 12.6B.3 corrects Data Library sizing after dynamic rows settle, fixes confirmed small-window overflow in Global Settings, Backup & Restore, Task Editor and Shortcut Editor, and adds dialog geometry regression coverage.

Step 12.6B.1 provides local backup export and read-only validation. Step 12.6B.2A provides the fail-closed startup gate and immutable archive validation. Step 12.6B.2B adds an isolated restore transaction engine and fault-injection tests. **Step 12.6B.2C — Startup Recovery and Process Interruption Tests: Deferred**; its read-only diagnostics and interruption tests are retained, but automatic recovery is incomplete. **Step 12.6B.2D — Restore Interface and Controlled Restart: Deferred**. Restore remains disabled. The next planned stage is **Step 12.6B.3 — Global Dialog Layout Fix**.

Step 12.6A adds Data Library and recovery for existing managed notes, nonempty task lists, habits and nonempty shortcut groups.

Step 12.5B extends Quick Links with locally selected Windows documents, folders and applications, with session-only launch authorization. Other platforms retain entries without launching them.

Step 12.5A adds local website shortcuts with independent groups, editable icons, ordering and safe HTTP/HTTPS opening.

Step 12.4: Habit Tracker provides local daily check-ins, historical corrections, derived streaks and a responsive heatmap. Reminders, multiple daily entries and cloud sync are not implemented.

Step 12.3.1 extends Tasks with due dates, priorities, filtering and stable sorting; version 1 task data remains compatible.

Step 12.3 introduced independent task lists and safe local storage.

Step 12.2.2A 提供独立的 Markdown Live Preview 实验场景 `res://widgets/smart_notes/live_preview/LivePreviewPrototype.tscn`：在 Godot 中打开该场景并按 F6 可运行。实验仅使用内存示例文本，不读写笔记文件，也没有接入正式 Smart Notes。Source、Reading 和 Live Preview 可切换；Live Preview 按两个换行分块，点击块后编辑原文，失焦后重新渲染。当前点击只定位到块末尾；不支持跨块选择、删除或合并，也没有跨块和跨模式的统一撤销历史。新增空行产生的块要切换模式后重新划分。中文输入法组合输入尚未人工验证，因此该方案暂不适合正式笔记编辑。

Step 12.2.1 区分轻量 Quick Notes 与支持 Markdown 阅读的 Smart Notes；两者通过共享本地存储能力分别管理各自文件。外部 Markdown、Obsidian 同步、冲突处理与 AI 属于后续方向，尚未实现。

Step 12.2 加入 Quick Notes：多实例独立编辑、UTF-8 Markdown 本地保存、保存失败重试及删除时保留正文文件。

Step 12.1.1 将 Widget Settings 分为 Content 与 Appearance 标签，两页独立滚动并共享同一份设置草稿。

Step 12.1 加入可独立配置和保存的 Countdown Widget，支持日期差、周数显示、可选进度及主题继承。

Step 10.3.5G 扩展 Widget 主题的主次文字、强调色及按组件类型覆盖，并改进浅色主题下的控件、选择器和旧自定义背景的文字可读性。旧主题和保存的外观继续使用；协议与兼容限制见 `docs/THEME_SPEC.md`。

Step 10.3.4F 将 Widget Library 改为由注册信息生成的响应式卡片，支持搜索、分类筛选和跟随主题的示例预览。添加成功后关闭组件库；尚未实现的组件不可添加，空间不足时显示提示。浏览预览不会创建工作区组件或读取日程。

Step 10.3.4E 优化日程编辑器，将跨日、颜色与描述放入可展开的 More options，并根据内容和窗口空间调整弹窗高度。

Step 10.3.5F 将主工具栏整理为图标操作及独立布局编辑工具区。桌面窗口继续使用系统原生标题栏、窗口按钮和边缘缩放。

Step 10.3.5E 提供主题模板、Nordic、Warm Paper 与 Retro 示例，以及面向用户的 `docs/THEME_CREATION_GUIDE.md`。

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

Step 01–09 已完成桌面框架、时钟、布局编辑、组件管理、持久化与个性化设置。Step 10.1 已加入基础月历，Step 10.1.1 完成目录整理。Step 10.2 加入日期选择和每日日程展示。Step 10.3.1 已用可创建并持久化的单日本地日程替换模拟数据。后续改动遵循根目录的 `AGENTS.md`。
