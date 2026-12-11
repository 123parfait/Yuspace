# YUSPACE 设计规范

界面采用低饱和深色表面、清晰层级和可辨识的键盘焦点。组件内容优先，用户保存的卡片外观由实例单独管理。

| 用途 | 颜色 |
| --- | --- |
| 应用背景 | #191E26 |
| 弹窗表面 | #222A35 |
| 输入表面 | #2C3643 |
| 边框 | #3B4655 |
| 强调色 | #9BBFD5 |
| 主要文字 | #F2F3F5 |
| 次要文字 | #C4CED9 |
| 危险操作 | #CD777B |

默认卡片采用低饱和度的 Bento 风格，时钟为 #304D60，日历为 #45485F。未来倒计时或任务、便签、AI 助手的参考颜色分别为 #435A4C、#665744、#584652。

使用 Godot 默认字体。正文 14 px，区域标题 18 px，弹窗标题 22 px。间距采用 4、8、12、16、24、32 px。弹窗和默认 Widget 圆角为 16 px，控件圆角 8 px。弹窗内边距目标为 24 px，常规控件高度约 36–40 px。

## 主题与状态

`assets/themes/DesktopTheme.tres` 是桌面公共主题，主场景将其传递给子控件和弹窗。状态样式覆盖 normal、hover、pressed、focus 和 disabled。焦点使用强调色边框，状态间的内容边距保持一致。CheckBox 保留 8 px 图标间距。

按钮默认使用次要样式。需要强调时将 `theme_type_variation` 设置为 `PrimaryButton`，危险操作使用 `DangerButton`，图标按钮使用 `IconButton`，显式次要按钮使用 `SecondaryButton`。这些名称派生自 Button。标签变体包括 `MutedLabel`、`SectionHeading` 和 `DialogHeading`。

日期和时间弹出面板保留 `PickerPopupTheme.tres` 的紧凑几何样式，并由 ThemeManager 结合当前主题生成独立样式。其他公共组件位于 `ui/components/`，可直接实例化 DatePicker、TimePicker、ColorSelector 和 ToggleSwitch。组件的读写接口见 README。

复杂弹窗使用固定标题、可伸缩滚动内容和固定底部操作栏。内容变化不得把 Close、Refresh、Apply、Cancel 或 Save 推出可用区域；需要时使用 Godot 原生 ScrollContainer，并保留键盘焦点滚动。打开时按父窗口和屏幕可用空间限制尺寸，动态内容布局完成后再校正，重复打开时避免旧的延迟计算覆盖新尺寸。资源列表优先显示名称，类型、状态和统计作为次要信息，完整标识放在提示中。测试应检查按钮实际边界并覆盖首次打开、重复打开、小窗口和内容变化。

实例级外观设置通过 WidgetFrame 自有的 StyleBox 应用，修改前复制共享资源。Windows 原生窗口标题栏由操作系统绘制，其颜色与圆角受系统设置控制。

Widget 前景按主题通用值、组件专属值和实例覆盖解析；前景在实际背景上的对比度不足时，渲染时选择可读的深色或浅色，不更改用户保存的背景。普通文字以 4.5:1 为目标，视觉边框以 3:1 为目标。自定义日程颜色属于用户数据，不随主题改变。
