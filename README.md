# Auto Clicker

**English** | [简体中文](README.zh-CN.md)

Automate repeated clicks on your Mac. Place numbered targets on the screen,
set the timing for each one, and start or pause from a floating toolbar.
Supports macOS 13 or later on Apple Silicon and Intel Macs.

[Download](https://github.com/oyjt/auto-clicker/releases) · [Changelog](CHANGELOG.md) · [Report an issue](https://github.com/oyjt/auto-clicker/issues)

![Auto Clicker workspace in dark appearance](docs/previews/workspace-dark-en.png)

*Interface previews; window decorations and materials may differ on your Mac.*

## Features

- **One target or a sequence:** add up to 50 targets and run them in numbered order.
- **Adjust each click:** left, right or double-click, delay, hold duration, repeats,
  random position and random delay.
- **Stay in control:** start, pause and resume with a global shortcut; keep completed
  progress when pausing, or stop and reset when finished.
- **Fit your desktop:** multiple displays, movable floating controls, and light or
  dark appearance.
- **Keep it local:** clicking works offline, without accounts or telemetry. Update checks contact GitHub when About becomes visible or you check manually. Settings stay on your Mac.

## Install

1. Download `AutoClicker-X.Y.Z-universal.dmg` from
   [Releases](https://github.com/oyjt/auto-clicker/releases).
2. Open the DMG, drag the app into **Applications**, then eject the DMG and open the
   installed app. The bundle's filename is `自动点击器.app`.
3. Click **Enable in Settings** and turn on **Auto Clicker** in **System Settings → Privacy & Security → Accessibility**.
   If missing, drag the app from the floating guide into the list or click **+** to add it. Confirm any macOS prompts.
   Screen Recording permission is not required.

macOS may block builds without Apple notarization on first launch.
If you trust the download, follow [Apple's instructions for opening the app](https://support.apple.com/en-us/102445).

## Get started

1. Select **Show controls** in the workspace title bar.
2. Drag the numbered target to where you want to click. Hold it for 0.55 seconds,
   double-click or right-click to edit its settings. You can also double-click the corresponding row or select its pencil icon.
3. Hover over a row to highlight its marker. Use `+` to add targets, then select **Start** on the toolbar.
4. Select **Pause** to keep your progress, then **Resume** to continue.
   Use the square Stop button while running or paused to reset progress.

![Floating toolbar while clicking](docs/previews/toolbar-running.png)

*From left: drag handle, pause, status and count, stop, hide/show targets,
settings, close controls.*

Drag the six-dot handle to move the toolbar; its position is remembered. Moving it
or opening settings pauses fixed targets or cancels Follow pointer. Hiding target markers keeps clicking;
closing the controls stops and resets the session.

Choose **Fixed targets** to run the numbered sequence or **Follow pointer** to left-click at the current pointer using the default delay and hold duration. Switching modes resets progress and keeps your fixed targets. By default in pointer mode, Play starts a three-second countdown. The keyboard shortcut skips it. When the workspace is in the background, errors appear near the toolbar. Missing permissions reopen the workspace.

Follow pointer has no area limit by default. Choose **Select area** and drag a rectangle on one display. Drag a corner or edge to resize, or drag inside to move. Click ✓ or press Return to save. Click × or press Esc to keep your previous settings. Clicking stops outside the rectangle and resumes on reentry. The timer keeps running. Uncheck **Limit click area** to keep the selection for later, or choose **Clear** to delete it. The app remembers your choice. A translucent green disk expands and fades from each click. Toggle the animation and outline independently. **Cancel** resets progress during countdown or playback.

### Timing and safeguards

- After upgrading, review coordinates for unverified targets and choose **Confirm**. Drag markers to adjust them. Enabled unverified targets block fixed clicks.
- If settings cannot be read, saving and clicking stay disabled. **Back up and reset** saves a local backup of the original data before storing the current settings.
- Duration and cycles remember their last valid values separately. Failed safeguard checks preserve paused progress.
- Under **Default click settings → Stop after**, select a duration of 1–86,400 seconds. Countdown and pauses do not count.
- In **Settings → Run safeguards**, choose a button countdown or pause fixed targets on pointer movement. If Esc is unavailable, use the run shortcut to interrupt clicking. If both shortcuts are unavailable, resolve the conflict and select **Check again** in the workspace. This does not start clicking.
- If a display identity, origin or size changes, restore the layout, disable affected targets or use **Move here** and reposition them before starting.
- For Accessibility issues, use **Reveal running app in Finder** in Settings to check which copy to authorize. Copy the app to Applications before launching.

Press ⌘, to open **Settings**. Select a shortcut and press the new combination. Esc cancels and the circular arrow restores the default. Enable **Hold shortcut to run** to cancel on release in Follow pointer or pause fixed targets. Toolbar buttons still toggle playback. An unavailable combination leaves the previous binding in place. If registration fails at launch, free the shortcut and select **Retry registration**.

The toolbar shows completed actions during playback and pause. A double-click counts as one action. If the toolbar or an Auto Clicker window blocks a target, move it away and resume. No step is skipped.

### Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| Control + Option + Space | Start or cancel in Follow pointer, start/pause/resume for fixed targets |
| Control + Option + A | Add a fixed target at the pointer while idle or paused |
| Escape | Stop and reset while running, when the global key is available |
| Command + , | Open settings |

Use the keyboard to pause if automated mouse movement makes the toolbar hard to reach.

## Customize clicks

Click a row or marker to select it. Drag the leading grip to reorder targets. Use the row’s **More actions** menu or right-click to disable, enable, move up or move down. Select **Enable** on a disabled row to turn it back on. Disabled targets keep their number and coordinates but hide their marker and skip playback. In the workspace, Delete removes the selected target and ⌘Z restores a deletion from this session outside text fields.

New targets follow global delay, hold duration and radius. Double-click a target to change inheritance. Click type, repetitions and random delay stay independent. Turning off inheritance restores custom values.

If the original location is unavailable, undo tries a free position and asks you to check it. If no space is available, retry later. Save or cancel pending target edits before using Hold to Run.

The initial window height follows the saved mode unless macOS restores a previous size. Switching modes keeps the current window size.

Expand **Default click settings** in the workspace. Changing the plan resets paused progress. Switching back to fixed cycles restores the previous count. Press Return or leave the field to save valid defaults. Invalid entries stay visible and block starting or resuming. Correct the value or select **Restore** to use the last valid value. **Apply to all…** appears when at least one target uses custom settings. Save or cancel the target editor before applying bulk changes. Speed presets account for hold duration. Confirm bulk changes to link all targets to global delay, hold duration and radius.
Edit an individual target when it needs a different click type, timing or repeat
count. A cycle runs every target in order; choose **Until stopped** to keep going
until stopped. Delay is measured before each click and excludes hold duration;
actual speed depends on macOS and the target app.

![Click settings in light appearance](docs/previews/timing-light-en.png)

## Appearance and language

In **App settings**, choose **System**, **Light** or **Dark**, and **System default**,
**English** or **简体中文**. Changes take effect immediately. Both preferences follow
your system by default.

<details>
<summary>View app settings</summary>

![App settings in dark appearance](docs/previews/settings-dark-en.png)

</details>

## Common questions

**The app opens, but it does not click.** Check its Accessibility permission.
If you moved or replaced the app, remove its old entry from the Accessibility list
and add the copy in Applications again.

**What happens to a paused run?** Completed progress is kept. An interrupted click
is retried in full on resume. Changing target positions or click settings resets
the paused plan; changing appearance, language or marker visibility does not.

**What if my Mac sleeps or a display disconnects?** Clicking stops on sleep,
display-layout changes or loss of Accessibility permission. Clicks inside the
floating toolbar are skipped to keep its controls accessible.

**How do I update?** Scroll to About in Settings for an automatic check. Results are reused for five minutes. Click Check for Updates to refresh immediately. When an update is available, click Download to get the DMG in your browser, quit the app, and replace the copy in Applications. Release notes appear offline on first launch after upgrading. Verify displays and positions before starting.

<details>
<summary>Verify a download</summary>

Download the matching `.sha256` file beside the DMG, then run in that folder:

```sh
shasum -a 256 -c AutoClicker-X.Y.Z-universal.dmg.sha256
```

</details>

For source builds and contributions, see the [development guide](docs/DEVELOPING.md).
Maintainers can follow the [release guide](docs/RELEASING.md).
