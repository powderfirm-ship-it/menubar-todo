# Menubar Todo: design brief

Designed in [Paper](https://paper.design) (file: "Menubar Todo"). Screens exported to `screens/`; see [README.md](README.md) for a gallery.

## Direction
A quiet, native macOS menu-bar panel. The only colour is the evergreen check and the + button.
Mood: **alpine** (snow × evergreen). Done items sink into a collapsible "Completed" group.

## Palette
| Role | Light | Dark |
|---|---|---|
| Popover fill (over vibrancy) | `#FBFBFA` @ 94% | `#28282A` @ 94% |
| Primary text | `#1D1D1F` | `#F2F2F2` |
| Secondary text | `#6E6E73` | `#98989D` |
| Done text (strikethrough) | `#8E8E93` | `#808086` |
| Hairline | `#E3E3E1` | `#3D3D40` |
| Checkbox ring | `#C4C4C6` | `#6B6B70` |
| Accent | evergreen `#1F6B4F` | `#5BBF8F` (glyph on it `#0E2A1F`) |

## Type
SF Pro (system). Header 15 Bold · rows 13 Regular · section label 11 Semibold · footer 12/11 Medium.

## Layout
- Popover 340pt wide, 12pt radius, no arrow (`MenuBarExtra` `.window` style).
- Header: title + "N left" count, 26pt evergreen + button on the right.
- Rows 32pt tall, 16pt checkbox circle, 10pt gap, 6pt-radius row highlight on hover; delete × appears on hover.
- Completed group below a "⌄ Completed · N" label.
- Footer 36pt: "Clear completed" · shortcut hint · ••• menu (Launch at Login, Quit ⌘Q).

## Interaction
1. **+ or ⌘N** adds an empty row at the end of the open list and focuses it (white fill + evergreen focus ring).
2. **Return** saves the row and opens a new focused row below it. Return on an empty row, or Esc, ends the run and drops the empty row.
3. Clicking the circle completes a to-do; it moves into Completed. Clicking again restores it.
4. To-dos persist between launches.

## Screens
`screens/01-menu-bar-item.png` · `02-list-light` · `03-empty-light` · `04-add-new-row-focused` · `05-enter-next-row` · `06-list-dark`

---

# v2: black widget style (proposed, awaiting approval)

Paper page **v2 · Notch style**. Inspired by notch/widget apps, but the panel still drops from the menu-bar icon.

- **Panel:** solid `#000000`, 22pt radius on all corners, ~560pt wide, thin `rgba(255,255,255,0.10)` edge, soft shadow.
- **Top strip:** tab pills on the left (List is active in a `#2C2C2E` pill; the tray tab is Completed/history), with + and ••• (settings menu) on the right.
- **Today tile** (132pt square, `#1C1C1E`, 16pt radius): date in green caps, large count of open to-dos (48 Bold), "left to do", and a white-on-`#3A3A3C` progress bar like a media scrubber.
- **List:** 30pt rows at 13 Semibold white; 16pt ring checkbox `#545458`; done rows get a green `#5BBF8F` filled check (glyph `#0E2A1F`) with `#636366` strikethrough text; hover row is `#1C1C1E`.
- **Focused new row:** deep green wash `#0F2E22`, green ring and caret, placeholder `#5E8F78`.
- **Accent:** the v1 evergreen in its dark-mode tint, `#5BBF8F`, used only for the date, checks and focus. Dark only.

**Change after approval:** done to-dos auto-archive. A checked row keeps its green check for about a second, then moves to the archive (tray) tab. The tab and menu items are labelled Archive.

Screens: `screens/v2/02-list.png` · `03-empty` · `04-add-new-row-focused` · `05-enter-next-row`

**Timing (added after build):** each to-do stores `createdAt` (first save), `completedAt`, and an optional `dueDate` (day only). Row metadata uses 11pt Medium tabular figures on the right: active rows show a due chip (`#2C2C2E` capsule; red `#FF6961` when overdue, green when today) or the creation time in `#636366` (switchable with ••• → Show Times); archived rows show "took 3h 20m" in `#8E8E93`, or "on time" (green) / "Nd late" (red) when there was a due date. Due dates are set from a calendar button on hover or while typing.

**Reorder and overflow (added after build):** active rows can be dragged to any position (rows swap live while dragging) or moved with ⌥⌘↑/↓ while editing. Lists longer than 8 rows scroll inside a fixed area; the edges fade (20pt top once scrolled, 36pt bottom while rows remain) and a `#2C2C2E` capsule reading "N more ⌄" (11 Semibold) sits on the bottom edge and scrolls to the end when clicked.

