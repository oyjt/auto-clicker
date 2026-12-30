# Changelog

User-visible changes are recorded here. Add upcoming changes under `Unreleased`.
Before publishing, move them into a dated `## [X.Y.Z] - YYYY-MM-DD` section.
Release tags use `vX.Y.Z`; see [the release guide](docs/RELEASING.md).

## [Unreleased]

## [1.10.4] - 2026-12-30

### 改进

- 优化：外观设置与点击模式、速度预设使用相同的分段滑块，切换时选中背景平滑移动。

### Changes

- Improved: The appearance selector now uses the same sliding indicator as click mode and speed presets.

## [1.10.3] - 2026-12-30

### 改进

- 修复：手动输入的延迟与按住时间符合预设速度时，仍可能显示为自定义。
- 优化：滚动工作台时，内容在顶部渐隐，轻微阴影提示上方还有内容。
- 优化：切换点击模式或速度预设时，选中背景会滑到对应选项。
- 修复：检查更新结束后，刷新图标仍旋转或反复点击后越转越快。
- 优化：跟随鼠标模式的复选框选中时统一使用主题绿色。

### Changes

- Fixed: Manually entered delay and hold times matching a speed preset could still appear as Custom.
- Improved: Workspace content fades at the top as you scroll, with a subtle shadow to indicate more content above.
- Improved: The selection indicator slides to the selected click mode or speed preset.
- Fixed: The refresh icon could keep spinning or speed up after repeated update checks.
- Improved: Selected checkboxes in Follow Pointer now use the app’s green accent.

## [1.10.2] - 2026-12-30

### 改进

- 新增：在设置中滚动到「关于」时自动检查更新。
- 新增：发现新版后，点击下载按钮即可获取安装包。
- 新增：升级后首次打开应用，可离线查看更新内容。
- 优化：调整版本号和按钮位置，让更新状态更清晰。

### Changes

- Added: Check for updates when About comes into view in Settings.
- Added: Download the installer directly when an update is available.
- Added: Read what’s new offline on first launch after an upgrade.
- Improved: See the current version and update status more clearly in About.

## [1.10.1] - 2026-12-30

### 改进

- 安装窗口采用淡绿色背景和更大的图标，新增拖拽箭头和中英文安装提示。

### Changes

- The installer now uses a soft green background, larger icons, a drag arrow and installation instructions in Chinese and English.

## [1.10.0] - 2026-12-30

### 改进

- 在设置的「关于」中手动检查更新，新版安装包就绪后可前往 GitHub 下载。

### Changes

- Check for updates under About in Settings and open GitHub once the new installer is ready.

## [1.9.0] - 2026-12-28

### 改进

- 缩小位置列表上下间距，为默认点击参数栏留出更多空间。
- 折叠栏的悬停背景两侧增加留白，更多按钮改用相同的中性灰高亮。
- 统一位置列表中编辑、删除和更多按钮的尺寸、间距与悬停效果。
- 悬停在可用按钮、开关和复选框上时显示手型指针。统一按钮的中性灰悬停底色，改善滚动列表和输入框之间的光标切换。
- 为清除、框选、取消和保存范围补充悬停与按下反馈。下拉菜单、撤销删除和重试注册也会在悬停时高亮。
- 应用图标采用深浅双色绿色圆环和斜向指针，菜单栏图标同步更新为单色版本。
- 移除设置窗口底栏，更改仍会自动保存。仅在有自定义位置时显示「应用到所有位置…」。
- 悬停在 GitHub 链接和图标按钮上时显示手型指针，链接文字显示下划线。工具栏按钮、折叠区域、位置列表、数字输入框和授权指引新增鼠标交互反馈。

### Changes

- Tightened spacing around the target list to make room for the default click settings row.
- Added horizontal padding to disclosure highlights and used the same neutral highlight for More.
- Matched the size, spacing and hover feedback of Edit, Delete and More in the target list.
- Enabled buttons, switches and checkboxes now show a pointing hand. Unified neutral button highlights and improved cursor transitions in scrolling lists and text fields.
- Added hover and press feedback to clear, select, cancel and save area controls. Menus, Undo Delete and Retry Registration now highlight on hover.
- Updated the app icon with two-tone green rings and a diagonal pointer, with a matching monochrome menu bar icon.
- Removed the settings footer. Changes still save automatically. “Apply to all…” appears only when a target uses custom settings.
- Hovering over the GitHub link or an icon button shows a pointing hand. The link also gains an underline. Toolbar buttons, expandable rows, targets, numeric fields and the permission guide give clearer pointer feedback.

## [1.8.0] - 2026-12-27

### 改进

- 跟随鼠标默认不限范围，框选后可拖动边角调整大小、移动选区，点绿色 ✓ 保存或红色 × 取消。新增实心圆扩散点击动画，可单独关闭。
- 跟随鼠标模式简化为开始和取消，固定位置仍可暂停和继续。
- 应用和菜单栏图标换成双圈鼠标指针。

### Changes

- Follow pointer defaults to unrestricted clicking. Move and resize the selection, then use the green checkmark to save or the red × to cancel. Optionally show a translucent disk expanding from each click.
- Follow pointer now uses Start and Cancel. Fixed targets keep Pause and Resume.
- Updated the app and menu bar icons with a pointer and two rings.

## [1.7.0] - 2026-12-27

### 改进

- 缩小主窗口的初始高度，允许将窗口调得更矮。位置编辑窗口也更紧凑。跟随鼠标模式首次打开时使用较矮的窗口，切换模式时保持窗口大小。
- 默认点击参数填错后会显示范围并保留输入，修正或还原后才能启动或继续。
- 单个位置显示靶点定位提示，显示器变化时会提示确认或迁移位置。列表行新增「更多操作」，可逐行移动、启用或停用位置。
- 运行和暂停时明确提示关闭操作栏会重置进度。

### Changes

- Reduced the initial height of the main window and made the target editor more compact. You can resize the main window to a shorter height. Follow pointer opens in a shorter window by default. Switching modes keeps the current window size.
- Invalid entries in Default click settings stay visible alongside the allowed range. Correct them or choose Restore before starting or resuming.
- Added guidance for positioning a single target and confirming or moving it when the display layout changes. Use More actions on a target row to move it up or down, enable it, or disable it.
- Clarified that closing the floating toolbar resets progress while clicking is active or paused.

## [1.6.0] - 2026-12-27

### 改进

- 点击「去开启」直达辅助功能设置。列表中找不到自动点击器时，可将浮栏下方的应用条拖入列表，拖动时显示带图标和名称的缩略条。检测到授权后，浮栏自动关闭。

### Changes

- Choose Enable in Settings to open Accessibility settings directly. If Auto Clicker is missing from the list, drag the app row from the floating setup guide into the list. A compact drag preview shows the app icon and name. The guide closes automatically once access is granted.

## [1.5.0] - 2026-12-27

### 改进

- 工作台固定显示运行状态和操作按钮，滚动位置列表时也能暂停或停止。标题栏可开关操作栏和打开设置。
- 悬浮操作栏随模式、语言和运行状态调整宽度，修复切回固定位置时两端被裁切的问题。靠近屏幕边缘时优先保留原位置。
- 权限帮助支持整行展开，标出当前运行的应用副本。位置编辑器保留无效输入并提示修正，定时结束后显示实际用时。
- 按住运行时显示对应提示。暂停快捷键和 Esc 冲突解除后，可在工作台重新检测，无需重启。

### Changes

- Kept run controls visible while scrolling. Moved settings and toolbar controls to the title bar and added quick actions for disabled targets and unavailable displays.
- Sized the toolbar to its contents across modes and languages. Fixed clipped controls and kept the toolbar on its display near screen edges.
- Made the entire permission help row clickable and identified the running app copy. Invalid target inputs stay visible for correction. Completed timers show elapsed time.
- Added hold-to-run hints and a way to recheck stop shortcuts without restarting or losing paused progress.

## [1.4.0] - 2026-12-27

**升级提示** 从 v1.3.0 升级后，请在工作台核对标为「待确认」的坐标，逐个点击「确认位置」或停用对应位置，再启动固定位置点击。

**Upgrade note** After upgrading from v1.3.0, review each unverified target in the workspace. Choose Confirm or disable it before starting fixed clicks.

本版新增定时停止、可选启动倒计时和移动鼠标暂停。屏幕布局变化时保留原位置，启动保护检查失败时保留暂停进度。设置页可在访达中定位当前应用副本。

### Added

- Review unbound coordinates before clicking and back up unreadable settings before resetting.
- Remember timed and fixed-cycle limits independently. Keep progress when shortcut or pointer monitoring checks fail.
- Stop after a set duration, choose a button countdown and optionally pause fixed targets on mouse movement.
- Check the running copy in Finder and identify other registered copies when troubleshooting Accessibility.

### Fixed

- Keep targets on their original display. Block execution on a mismatched display until targets are moved, disabled or reconnected.
- Warn when Esc is unavailable and prevent unattended clicking if neither global control shortcut is available.

## [1.3.0] - 2026-12-27

**升级提示** 本版使用独立的点击方案，旧版位置和点击参数不会迁移。请在首次运行前重新配置并核对位置。

**Upgrade note** This version starts with a new click plan. Recreate and verify your targets and timing before starting. Previous plans remain stored separately.

### Added

- Select and reorder targets, temporarily disable them, and undo deletions in the workspace.
- New targets follow global timing and radius. Double-click a target to customize it.

### Fixed

- Preserve custom values when linking targets. Keep disabled positions stationary when displays change.
- Avoid restoring a target over another target. Block hold-to-run while edits are pending.
- Ask before discarding pending target edits. Skip disabled targets and avoid extra validation and idle permission checks.

## [1.2.0] - 2026-12-16

### Fixed

- Keep invalid input out of saved targets and pointer mode. Finish editing a target before applying bulk changes.
- Retry unavailable shortcuts from Settings and show errors next to floating controls when the workspace is in the background.
- Avoid unnecessary cycle counter updates during multi-target runs.

### Changed

- Matched the run and Stop controls, improved text contrast and made Stop available on the toolbar during playback.
- Highlight corresponding markers and rows on hover and show the estimated default single-click rate.
- Double-click a target row to edit it. Pencil and trash buttons highlight on hover.
- Remember the last fixed cycle count and warn before changing paused settings.
- Pause when Auto Clicker covers the click location in either mode. Removed extra startup waits.
- Report conflicts while recording shortcuts.
- Simplified the workspace with inline click settings, speed presets, elapsed time and completion feedback.
- Moved app settings into a separate window with shortcut recording and the installed version.
- Added a three-second countdown for pointer-mode playback buttons and a visible stop button when paused.
- Added Accessibility troubleshooting and removed the extra permission prompt when opening System Settings.

## [1.1.0] - 2026-12-16

### Added

- Follow the pointer without losing fixed targets. Customize the run and add-at-pointer shortcuts, with optional hold-to-run and release-to-pause.
- View running or paused status and completed actions on the floating toolbar.

### Fixed

- New automatic targets avoid occupied positions. Toolbar obstructions now prevent starting or pause playback without advancing the sequence.

## [1.0.0] - 2026-11-08

### Added

- Native macOS app with up to 50 numbered click targets and a floating toolbar.
- Per-target left, right and double clicks, delay, hold duration, repetitions,
  random position and random delay; finite or continuous cycles.
- Pause and resume with progress preservation; separate Stop & reset action.
- Global Control + Option + Space shortcut and runtime-only Escape shortcut.
- Multi-display positioning, remembered toolbar placement and local settings.
- System, Light and Dark appearance; English and Simplified Chinese interface.
- Accessibility permission checks and automatic stop on sleep, display changes
  or permission loss.
- English default README with a Chinese version and documented release process.
- GitHub Release workflow producing a universal macOS DMG, SHA-256 checksum
  and version-specific release notes.

### Changed

- Focused the English and Chinese READMEs on installation and everyday use,
  with workspace, toolbar and settings previews in both languages.
- Moved build instructions and implementation notes to the development guide.
- Grouped product and design documentation under `docs/` and added repository
  guidance for AI-assisted development in `AGENTS.md`.
