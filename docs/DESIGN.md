---
name: 自动点击器 / Auto Clicker
description: A quiet native macOS utility for placing, pausing and running numbered click targets.
colors:
  wechat-green: "#07C160"
  action: "#008548"
  light-glyph-green: "#037D3E"
typography:
  heading:
    fontFamily: "-apple-system"
    fontSize: "20pt"
    fontWeight: 600
  section-title:
    fontFamily: "-apple-system"
    fontSize: "14pt"
    fontWeight: 600
  body:
    fontFamily: "-apple-system"
    fontSize: "13pt"
  supporting:
    fontFamily: "-apple-system"
    fontSize: "11pt"
rounded:
  navigation: "8pt"
  toolbar-hover: "7pt"
  target-list: "12pt"
  workspace-card: "12pt"
  floating-toolbar: "10pt"
spacing:
  compact: "8pt"
  editor-inset: "20pt"
  card-inset: "16pt"
  section: "24pt"
  page-stack: "16pt"
  page-inset: "20pt"
---

# Design System: 自动点击器 / Auto Clicker

## Overview

**Creative North Star: "A quiet Mac utility"**

The built interface follows macOS: a compact workspace, grouped settings, system controls and SF Symbols. Its hierarchy keeps configuration in the main window and execution in a compact floating toolbar with numbered desktop targets. The V3 design and prototype guide spacing, hierarchy and controls.

The app name is 自动点击器 in Chinese and Auto Clicker in English. Appearance supports System, Light and Dark; language supports System default, 简体中文 and English. Both default to the system, persist locally and update the interface immediately. System language uses Chinese when the preferred language starts with `zh`, otherwise English.

**Key Characteristics:**
- Native system typography, semantic colors and regular material.
- WeChat green with readable adaptive glyphs and plain toolbar icons.
- Restrained state transitions that respect Reduce Motion.
- Dense grouped forms within a spacious, scrollable configuration window.

## Colors

The green values in frontmatter come from `ClickerTheme.swift`; neutral surfaces remain dynamic macOS colors.

### Primary
- **WeChat Green** (`wechat-green`): brand surfaces and running toolbar wash. Selected mode uses an inset surface with adaptive green text; list badges use 9% at rest and 20% while running. Background errors use a click-through message beside the toolbar for five seconds. Missing permissions reopen the workspace. Run and Stop use intrinsic widths, 16 pt horizontal insets, 16 pt icon slots, 6 pt icon gaps, 36 pt height, 8 pt corners and a 10 pt gap. Primary actions use white text on #008548, #007A42 on hover and #006B39 when pressed. The 12 pt unboxed shortcut hint occupies the Stop slot when idle.
- **Adaptive Glyph Green**: `light-glyph-green` in Light and `wechat-green` in Dark. Use for thin symbols, selected navigation text, target numbers and crosshairs. Running preserves neutral secondary icons and adds an 8% brand-green wash to the whole toolbar. Running targets use a 10% green tint over an 86% window surface for number contrast.

### Neutral
- **Window Background** (`NSColor.windowBackgroundColor`): idle desktop targets, at 94% opacity on targets.
- **Canvas and surface** use adaptive neutral pairs defined in ClickerTheme. Light mode uses white with fine gray borders. Dark mode uses a charcoal canvas with lighter panels. Share clickPanel across status, target rows and timing. ClickButtonStyle defines primary, outline, ghost and selected segment variants.
- **Primary / Secondary**: labels and supporting information; the ready dot uses brand green, while paused and blocked states use orange. Toolbar icons use primary at 80% when idle, apart from the adaptive green run action. Hover adds a 6% neutral fill.

### Status
- Orange identifies paused progress and missing permission; red identifies invalid values. Accessibility allowed uses the system green. Running has green feedback plus explicit text and a Pause symbol; paused has orange feedback plus Resume text.

**The Plain Toolbar Rule.** Toolbar symbols have no independent colored backgrounds. Preserve the neutral hover treatment and subtle whole-toolbar running wash.

## Typography

Use SwiftUI `.system`, AppKit system fonts and native control typography. The font resolves through macOS, including Chinese glyphs; no external typeface is loaded.

Page headings use the heading token; the target-list title uses section-title; body and supporting tokens cover navigation, labels and details. The run-state title is 15pt semibold. The source also uses 12pt descriptions, 13pt medium row labels and rounded 15pt target-list numerals. Desktop target numbers are 20pt medium monospaced digits. Coordinates use monospaced type; counters use monospaced digits. Preserve native Form and caption styles rather than forcing every control onto a custom scale.

Allow translated explanatory text to wrap vertically. Keep labels and number/unit relationships legible in both languages.

## Layout

The main scene requests 520 × 480pt for fixed targets or 520 × 370pt for a saved Follow pointer session, with a 470 × 360pt minimum. Use the launch preference only. Switching modes preserves the window size and macOS may restore an existing frame. The native window toolbar hosts the controls toggle and Settings. Mode and run controls stay above the scrolling target list and timing settings with 20pt insets and 16pt spacing. Collapsed click settings show delay and stop condition. Disclosure rows use a 36 pt minimum height and an 8 pt corner radius. Extend the neutral hover background 10 pt beyond each side without moving the label or chevron. Expand inline to edit the radius alongside delay and hold duration. The stop picker shares a row with the duration or cycle count. App settings open in a separate 500 × 600pt window with full-height scrolling groups. Preferences save immediately. Show the bulk default action only when a fixed target has custom settings.

The floating panel fits the visible controls and localized status text, with 8 pt horizontal insets and 52 pt overall height. The status reserves the intrinsic width of a monospaced timer to avoid shifting as counts grow. The material surface sits 4 pt inside the panel with 10 pt corners. Mode changes preserve the center where screen bounds allow. Resize only the width using the unconstrained SwiftUI row measurement. Verify mode changes on the same panel to catch clipping. It starts centered 16pt below the menu bar, using the screen's visible frame. The run control is 36 × 32pt; secondary buttons are 32 × 32pt; the left six-dot drag handle is 24 × 32pt. The last dragged center is restored on its display and clamped horizontally if the new width would cross an edge. Invalid or offscreen positions fall back to top center. Each desktop target has a 64 × 64pt panel. The editor is a fixed 440 × 410pt content window with General / Advanced tabs, grouped forms and a separate footer. It is a native desktop layout, with no mobile breakpoints or responsive web grid.

## Elevation & Depth

Regular material distinguishes the floating toolbar. The toolbar uses a continuous rounded material boundary with no added border. Workspace surfaces rely on semantic background contrast and dividers rather than custom shadows. Floating panels explicitly disable their window shadows, remain above normal windows, do not activate the app and can join Spaces/full-screen contexts. The editor uses a titled, closable floating NSWindow.

Source declares these materials and window affordances; offscreen content captures do not verify live vibrancy, traffic lights, unified titlebar, tab chrome or compositing against another app.

## Shapes

Use the frontmatter's local radii for custom navigation, toolbar hover surfaces, target lists, workspace cards and floating toolbar. Use native text editing in 100 × 32 pt fields with 12 pt horizontal padding. Reserve 24 pt for units after a 6 pt gap. Menus reserve 36 pt on the right for a 14 pt chevron inset by 12 pt. Target-list badges use 8pt rounded squares; desktop targets are crosshairs with a centered circular boundary and number. SF Symbols provide control imagery. The A1 app icon (`Resources/AppIcon.png`) uses a #008548 outer C, 45° cursor and three click rays, with a #72CE9D inner ring on a #F8FAF9 tile. The 1024px master uses 54px and 40px strokes with rounded ends. Keep the gaps around the pointer clear. The 18pt menu bar template omits the tile and uses monochrome artwork with heavier rays.

## Components

Selected targets use a green outline, 7% green tint and a stronger desktop ring. Highlight uses 5%. Drag the leading grip to reorder. The top and bottom halves accept drops before and after the row respectively. Disabled targets retain their number and coordinates and show an Enable action. Running leaves the drag grip in place but disables dragging. Display mismatches use an amber border. Hide their desktop marker until re-enabled.

- **Workspace:** show mode above a single run card. Replace the card with Accessibility steps when needed. The entire troubleshooting row toggles the instructions. Show the running copy first and collapse other copies behind a separate full-width control. Display progress, active time, pause and reset together. The gear opens Settings and pauses active execution.
- **Multi-target list:** The heading and Add target button scroll with the target rows and settings. Show a 12 pt noninteractive fade with a 6 pt top shadow only after scrolling down. Preserve the current visible target list, Add target and row edit/remove actions. Do not collapse or remove multi-target entry. Single-target hints explain how to show and position the marker. The row menu and context menu share enable, disable and reorder actions. Expose one-step moves to accessibility clients. Double-click a row to edit. Edit, Delete and More use 28 pt hit areas, 6 pt spacing and 120 ms green/red/neutral hover feedback unless Reduce Motion is enabled. Rows retain click summaries and coordinates; modifications disable while running, with at least one and at most 50 targets.
- **Native forms:** right-aligned numeric fields with units, system pickers and grouped sections. Keep invalid input visible with limits and a Restore action. Block starting, resuming and bulk application until corrected. Appearance shares the sliding segment indicator with click mode and speed presets. Language, countdown, stop condition and click type use NSPopUpButton with a shared SwiftUI field. Focus, disabled and keyboard behavior comes from SwiftUI/AppKit.
- **Floating controls:** left six-dot grip, Start / Pause / Resume, add/remove, visibility, settings and close. Stop appears while running or paused and lives in the context menu, main window and menu bar; the context menu also resets toolbar placement to top center. All icon buttons expose help and accessibility labels. The grip is drawn in SwiftUI over an AppKit view that handles mouse-down/drag/up events. Hover shows an open hand, dragging shows a closed hand, release restores the appropriate cursor and saves the position. Starting a drag pauses clicking without resuming automatically. The eye expresses the next action: `eye.slash` hides visible targets; `eye` shows hidden targets. Hiding preserves execution. Opening settings pauses; closing controls stops and resets.
- **Desktop targets and editor:** drag to position; hold for 550ms, double-click or right-click to edit. Targets pass mouse events through while running. The editor retains native Cancel/Save shortcuts and invalid-range feedback. Invalid target input keeps the previous valid number and disables Save in both the footer and the close prompt. Changing the plan invalidates a paused checkpoint; appearance, language and visibility changes preserve it.
- **Progress and menus:** pause cancels pending waits and releases a pressed mouse button, preserving completed clicks and the sequence checkpoint. Resume retries an interrupted operation with its delay; Stop & reset clears counts. The menu bar exposes the same run action and separate reset. ⌃⌥Space starts / pauses / resumes globally. Runtime-only Carbon Esc registration stops and resets while running and is released on pause/stop; registration is best effort. Show the run-card Esc hint only when available; retain ⌃⌥Space and toolbar/menu controls as fallbacks. ⌘, opens settings.

Motion uses 200ms ease-out for target-row state and 180ms ease-out for toolbar running tint, plus a 180ms toolbar reveal fade. Reduce Motion removes these custom transitions and fade. AppKit-drawn targets redraw immediately; no continuous pulse or animated target movement is implemented.

## Do's and Don'ts

### Do:
- Do retain semantic system colors, regular material and native control feedback in both appearances.
- Do keep English and Chinese text readable, with wrapping and page scrolling where provided.
- Do distinguish green running / Pause from orange paused / Resume, with Stop & reset available in the context menu, main window and menu bar.
- Do preserve Reduce Motion behavior, icon accessibility labels and visible multi-target entry.

### Don't:
- Don't replace native grouped forms or window behavior with a web dashboard or phone overlay.
- Don't hard-code screenshot colors as replacements for dynamic macOS colors.
- Don't describe offscreen previews as verification of live window chrome, tab chrome or material composition.

Single-target previews: [Chinese](previews/single-light-zh.png) and [English](previews/single-dark-en.png).

Evidence: `Sources/Clicker/ClickerTheme.swift`, `MainView.swift`, `PointEditor.swift`, `OverlayController.swift`, `Preferences.swift`, `ClickEngine.swift` and `AutoClickerApp.swift`; offscreen previews `docs/previews/workspace-light-zh.png`, `workspace-dark-en.png`, `workspace-paused-zh.png`, `toolbar-ready.png` and `toolbar-running.png`. The local native desktop service is unavailable; live shortcuts, mouse delivery and material compositing remain unverified. Web-only design detectors do not apply to this native application. The sidecar records native metadata; it supplies no fabricated HTML/CSS replicas of AppKit controls.

## Pointer mode and shortcuts

The workspace mode selector uses two equal segments with selected accessibility traits. A single indicator slides between Fixed targets and Follow pointer over 200 ms after the mode change is accepted. Reduce Motion makes the change immediate. Speed presets share this indicator, sized to each option including Custom. Hover leaves inactive segments unfilled. Follow mode hides the retained targets. Running and paused controls replace add/remove with status and an action counter. Settings records supported shortcut combinations with Esc to cancel. The run shortcut defaults to ⌃⌥Space and optionally pauses fixed targets or cancels pointer clicking on release. Follow pointer uses one Start/Cancel control. A single card groups area selection, outline visibility and click animation. The area limit defaults to off. A dimmed desktop surrounds a movable selection with eight handles. Keep the size, cancel and save controls on screen. Only confirmation applies the selection. A translucent green disk expands and fades over 380 ms. Reduce Motion uses one stationary fading disk.
