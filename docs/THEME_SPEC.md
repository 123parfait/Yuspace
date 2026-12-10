# YUSPACE 主题格式 v1

用户主题放在 `user://themes/<id>/`，包含 `manifest.json` 和 `theme.json`，可以另放 `preview.png`。当前版本不会读取预览图片。目录由程序创建，应用更新不会写入或覆盖其内容。

```json
{
  "id": "my-theme",
  "name": "My Theme",
  "author": "Author",
  "version": "1.0.0",
  "schema_version": 1,
  "min_app_version": "0.1.0",
  "description": "A dark theme"
}
```

ID 最长 64 字符，只允许小写英文字母、数字、下划线和连字符，必须与目录名一致。名称、作者、描述最多 512 字符，名称和作者不能为空。版本为三段非负整数；最低应用版本高于当前应用版本时拒绝加载。每个 JSON 文件最大 65536 字节。仅接受 schema 1 和下表列出的纯数据字段。文件无法解析、类型或范围错误、未知字段或不兼容版本均回退内置主题。主题不加载脚本、可执行文件或 Godot 资源。

## theme.json

所有小节和字段均可省略。颜色为 `#RRGGBB`。数值除 opacity 外均为整数，范围包含端点。

| 小节 | 字段及默认值 | 合法范围或用途 |
| --- | --- | --- |
| colors | app_background `#191e26`、dialog_surface `#222a35`、input_surface `#2c3643`、border `#3b4655`、accent `#9bbfd5`、text `#f2f3f5`、secondary_text `#c4ced9` | RGB 颜色 |
| controls | hover `#384656`、pressed `#273f55`、disabled `#252d36` | 常规控件交互状态背景 |
| font_sizes | body 14、section 18、dialog 22 | 10–48 px |
| radii | dialog 16、control 8 | 0–30 px |
| spacing | dialog_padding 24 | 0–48 px |
| widget | color `#304d60`、opacity 1.0、radius 16；可选 text、secondary_text、accent | RGB 颜色；透明度 0.2–1；圆角 0–30 px。文字与强调色缺省时取 colors 对应字段 |
| widgets | 以组件类型 ID 为键，值为 widget 字段的子集 | 按类型覆盖通用 Widget 属性；ID 最长 64 字符，仅小写字母、数字、下划线和连字符，最多 128 项 |

例如：`{"widget":{"color":"#d5e3e8","text":"#35434b"},"widgets":{"calendar":{"color":"#e9e5dd"}}}`。以上字段均可省略；这些配置仅接受纯数据，禁止未知字段。

`assets/themes/default_theme.json` 是默认值来源，`DesktopTheme.tres` 是内置 Godot 主题基础。加载主题时复制 StyleBox 并应用已提供字段，缺失字段保留内置资源视觉效果。紧凑日期和时间面板的专有单元样式以及 Widget 内容场景中已有的局部样式仍沿用各自资源。

## 使用与兼容

全局 **Settings → Appearance** 显示内置主题和用户主题，选择列表项只更新颜色预览，**Apply Theme** 才应用并保存。选择保存在 `user://settings.json` 的 `theme_id`，其中 `builtin` 代表内置主题。软件启动时恢复选择，主题不可用时回退内置主题并保留设置文件的其余内容。无法解析的设置文件保持原样，修复文件前无法保存新的选择。

桌面平台可通过 **Import Theme** 选择文件夹，或使用 **Open Themes Folder** 打开目录后手动复制并点击 **Refresh**。导入会先验证数据，通过临时目录安装，不覆盖同 ID 的主题，仅复制两个 JSON 文件。源文件夹可包含 `README.md` 与 `preview.png`，两者目前不会导入或读取，界面预览使用颜色参数。Web 和移动端的导入按钮不可用。制作步骤见 [主题制作指南](THEME_CREATION_GUIDE.md)。

`ThemeManager.select_theme(id)` 在保存设置成功后应用主题，失败时保留当前主题。`ThemeManager.apply_theme(id)` 提供运行时加载，失败时回退内置主题；`ThemeManager.apply_builtin()` 恢复内置主题。后两者不会保存选择。

Widget 外观按属性合并，优先使用已保存的 `settings.appearance` 字段，然后使用主题的组件专属值、主题通用值和内置默认值。新实例缺少的字段跟随主题；用户修改某项后仅该项成为覆盖。设置中的 **Follow theme** 和 **Reset to theme** 清除全部外观覆盖，各属性旁的 **Reset** 清除该项覆盖，**Following** 表示该项正在继承。**Apply** 保存草稿，**Cancel** 恢复打开前状态。为保证自定义背景上的可读性，渲染时若前景与实际合成背景对比度不足 4.5:1，会自动选用较深或较浅的前景；此过程不修改已保存的值。

旧数据中无法区分用户主动选择与曾经保存的默认值，因此所有已有字段都视作显式设置，缺失字段才使用主题。无需更改布局 schema，已有设置可由用户主动恢复继承。切换主题不会改写布局、日程或实例设置。

内置默认主题对日历使用 #45485f，对时钟使用 #304d60。外部主题省略 `widget.color` 和相应类型颜色时继续使用这些内置类型颜色；明确提供通用颜色时应用通用颜色，类型颜色可再次覆盖。

## 实际作用范围

应用背景和 Widget 的颜色、不透明度、圆角及前景支持主题配置。弹窗、输入框、边框、强调色、主次文字、字号、圆角和间距覆盖 ThemeManager 映射的 Godot 控件及状态。字号字段影响主题默认字号及对应标题变体，场景中已覆盖字号的节点不受影响；`dialog_padding` 影响对话框面板，不能调整全部容器间距。`hover`、`pressed`、`disabled` 作用于映射的通用控件状态。事件颜色等业务数据不由主题覆盖。极端颜色组合及不同平台的原生控件仍需实际验证。

外部主题不支持字体文件、控件尺寸或任意脚本资源。旧版应用会拒绝新字段；当前应用版本号尚未区分本扩展，主题作者向旧版用户分享时应提供不含新字段的版本。没有新字段的旧主题仍可使用。

后续新增可选字段时应定义默认值并保持缺省回退；不兼容的语义变更需要新的 schema 版本。旧应用拒绝不认识的字段和版本，避免将未经校验的数据传入 UI。
