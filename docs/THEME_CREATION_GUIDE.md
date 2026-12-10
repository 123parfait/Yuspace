# 制作和分享 YUSPACE 主题

主题是两个文本文件，使用普通文本编辑器即可制作。YUSPACE 0.1.0 支持在桌面端选择主题文件夹，颜色、字号和卡片外观的字段范围见 [主题格式](THEME_SPEC.md)。

## 从模板开始

1. 复制 `examples/themes/template/` 文件夹，给副本起一个容易识别的名字。
2. 使用文本编辑器打开副本中的 `manifest.json`。将 `id` 改成独一无二的名字，例如 `my-cozy-theme`。只使用小写英文字母、数字、连字符和下划线，最多 64 个字符，不能使用 `builtin`。
3. 修改 `name`、`author`、`version` 和 `description`。版本使用三段数字，例如 `1.0.0`。保留 `schema_version: 1`，`min_app_version` 写支持该主题的最低软件版本，例如 `0.1.0`。
4. 打开 `theme.json` 修改颜色或数值。以 UTF-8 保存两个文件，保留双引号和大括号。JSON 最后一项后不要加逗号，也不要写注释。

例如，将 `"accent": "#9bbfd5"` 改成 `"accent": "#d0a878"` 可以更换强调色。颜色使用井号和六位十六进制数字。颜色、字体大小、圆角、间距和 Widget 默认外观的字段均可省略，程序会使用内置默认值。字号范围是 10–48，圆角为 0–30，弹窗内边距为 0–48，Widget 不透明度为 0.2–1.0。

## 安装和更新

在 YUSPACE 顶部打开 **Settings → Appearance**，点击 **Import Theme** 并选择包含两个 JSON 文件的文件夹。导入成功后选择主题，查看颜色预览，再点击 **Apply Theme**。主题 ID 已存在时，导入会提示冲突，避免覆盖已有文件。

也可以点击 **Open Themes Folder**，将主题文件夹复制进去。文件夹名必须与 manifest 中的 ID 一致。回到 YUSPACE 点击 **Refresh**，然后选择和应用主题。用户目录使用 Godot 的 `user://themes/`，与软件安装文件分开。

修改已安装主题后，在 Appearance 点击 **Refresh**。如果修改的是当前主题，先应用 **YUSPACE Default**，再选择并应用修改后的主题，以重新读取其视觉参数。保留想要的原文件备份；使用文件导入时，先将修改版设为新的 ID，或自行管理原有主题文件夹。

## 如果效果不符合预期

- 列表显示 invalid 或导入失败时，检查两个文件是否存在、JSON 能否解析、ID 与文件夹名是否一致、版本格式和字段范围是否正确。每个 JSON 文件不能超过 65536 字节。
- 主题选择成功但 Widget 颜色没有变化时，进入 **Edit Layout**，选择该 Widget 并打开 **Widget Settings**。在 Appearance 选择 **Follow theme** 或点击 **Reset to theme**，然后点 **Apply**。各属性的 **Reset** 也能单独恢复继承。旧布局保存过的外观会优先保留。
- 更换其他主题后再切回默认主题，可检查是否是主题本身的字段造成的问题。
- 可在 `widget` 设置通用 Widget 颜色、文字、次要文字、强调色、透明度和圆角，也可在 `widgets` 按 `date_time`、`calendar` 分别覆盖，字段示例和范围见主题规范。使用新字段的主题不能导入尚不支持这些字段的旧版本。
- 软件会在 Widget 的文字与背景对比不足时自动选择可读前景，不改变已保存的用户背景。仍建议检查主题中按钮、输入框和弹窗的颜色组合。

## 分享与版本

分享包含 `manifest.json`、`theme.json` 和可选 `README.md` 的文件夹。导入时只安装经过校验的两个 JSON 文件。请不要附带脚本、可执行文件或其他资源。可选 `preview.png` 当前不会被导入或显示。

每次发布修改时更新 `version`。使用当前支持的字段和 `schema_version`，将 `min_app_version` 设为实际需要的最低版本。软件升级后，`user://themes/` 中的文件保留；建议发布前在目标版本验证导入和对比度。
