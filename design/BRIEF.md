# Menubar Todo: design brief

Paper file: **Menubar Todo** (https://app.paper.design/file/01MB50BD5SFF1VM0JPC06FHN6T)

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
