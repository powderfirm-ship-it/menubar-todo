<p align="center">
  <img src="assets/icon.svg" width="96" height="96" alt="Menubar Todo icon">
</p>

<h1 align="center">Menubar Todo</h1>

<p align="center">
  A to-do list that lives in the macOS menu bar.<br>
  No Dock icon, no window: one click or <b>⌃⌥T</b>, type, press Return, keep going.
</p>

<p align="center">
  <img src="docs/demo.gif" width="760" alt="Adding two to-dos with the keyboard, then checking one off so it archives">
</p>

## Features

- **Type a list without the mouse.** Press **+** or **⌘N**, type, and press **Return**. The to-do saves and the cursor drops into a new row below. Return on an empty row, or Esc, stops.
- **Open it from anywhere** with **⌃⌥T**. Change the shortcut, or turn it off, from the ••• menu.
- **Done to-dos archive themselves.** Check one off, see the check for a moment, and it moves to the archive tab.
- **Timing built in.** Every to-do records when it was created and completed. The archive shows how long each one took, or whether it was done on time if it had a due date.
- **Optional due dates** with overdue (red) and due-today (green) chips.
- **Reorder freely** by dragging, or with ⌥⌘↑ / ⌥⌘↓ while typing.
- **Today at a glance:** a tile shows how many to-dos are left, with a progress bar for the day.
- **Stays out of the way.** It's headless (`LSUIElement`), launches at login if you want, and keeps everything in a local JSON file.

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/list.png" alt="Active to-dos with due dates and creation times"><br><sub><b>Active list.</b> Due-date chips, or when each to-do was created.</sub></td>
    <td width="50%"><img src="docs/enter-next-row.png" alt="A new row focused after pressing Return"><br><sub><b>Return → next row.</b> Saved, and straight into the next one.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/archive.png" alt="Archive tab with completion timing"><br><sub><b>Archive.</b> How long each took, or on time / days late.</sub></td>
    <td><img src="docs/scrolling.png" alt="Long list with a 4 more indicator"><br><sub><b>Long lists</b> scroll, with a "N more" pill.</sub></td>
  </tr>
  <tr>
    <td><img src="docs/empty.png" alt="Empty state"><br><sub><b>Empty.</b></sub></td>
    <td><img src="docs/change-shortcut.png" alt="Recording a new global shortcut"><br><sub><b>Change Shortcut…</b> Press the new combo.</sub></td>
  </tr>
</table>

<p align="center">
  <img src="docs/due-date.png" width="300" alt="Due date picker"><br>
  <sub><b>Due dates:</b> hover a row and click the calendar.</sub>
</p>

## Install

Menubar Todo builds from source. You need **macOS 15 or later** and **Xcode** (or the Swift toolchain).

```sh
git clone https://github.com/powderfirm-ship-it/menubar-todo.git
cd menubar-todo
make install     # builds, copies to /Applications/Menubar Todo.app, and launches it
```

Look for the checkmark in your menu bar. To start it at login, choose **••• → Launch at Login** in the panel. To remove it, run `make uninstall`.

To try it without installing: `make run` builds into `./build` and launches it from there.

## Keyboard and mouse

| Do this | To |
|---|---|
| Click the menu-bar icon, or press **⌃⌥T** anywhere | Open or close the panel |
| **+** or **⌘N** | Add a to-do |
| Type, then **Return** | Save it and open a new row below |
| **Return** on an empty row, or **Esc** | Stop adding |
| Click the circle | Mark done (it archives itself a moment later) |
| Click a to-do's text | Edit it |
| Drag a to-do, or **⌥⌘↑ / ⌥⌘↓** while typing | Reorder |
| Hover a row → **calendar** | Set or change a due date |
| Hover a row → **×** | Delete |
| Tray tab | Archive. Uncheck to restore, or **Clear** |
| **Esc**, **⌘W**, or click elsewhere | Close the panel |
| **•••** | Show Times, Launch at Login, Clear Archive, shortcut settings, Quit |

Hover any to-do's text to see its full created, due and completed times.

## Your data

To-dos are stored locally at `~/Library/Application Support/MenubarTodo/todos.json`, one object per to-do:

```json
{
  "id": "…",
  "title": "Send Q4 invoices",
  "isDone": true,
  "createdAt": "2026-12-30T17:02:11Z",
  "completedAt": "2026-12-30T20:41:09Z",
  "dueDate": "2026-12-31T08:00:00Z"
}
```

Nothing is sent anywhere.

## How it's built

```
Sources/
  TodoCore/            model, editing rules, timing, JSON persistence (unit tested)
  MenubarTodo/
    AppDelegate.swift    status item, hidden Edit menu (so ⌘C/⌘V work)
    PanelController.swift borderless NSPanel: placement, focus, keyboard
    PanelView.swift      the SwiftUI panel
    GlobalShortcut.swift ⌃⌥T via Carbon RegisterEventHotKey
    Snapshots.swift      renders the images in docs/
Tests/TodoCoreTests/   editing flow, reordering, timing, persistence
design/                design brief and the Paper explorations
```

- **Panel:** an `NSStatusItem` opens a borderless, transparent `NSPanel` hosting SwiftUI, so the panel can draw its own black slab with 22pt corners. `MenuBarExtra(.window)` always draws a system background, so it couldn't produce this design.
- **Headless:** `LSUIElement` and the `.accessory` activation policy keep it out of the Dock and the app switcher.
- **No extra permissions:** the global shortcut is a Carbon hotkey, so it needs no Accessibility permission. Launch at Login uses `SMAppService`.

## Development

```sh
make test          # unit tests
make run           # build and launch from ./build
make screenshots   # re-render docs/*.png and docs/demo.gif from sample data
make icon          # rebuild Resources/AppIcon.icns from assets/icon.svg
make clean
```

`make screenshots` runs the real panel off-screen with sample to-dos and draws it at 2x, so the images always match the code and never show anyone's real list.

Testing hooks (environment variables):

- `MENUBAR_TODO_DATA=<file>`: use a different JSON file.
- `MENUBAR_TODO_OPEN=1`: open the panel at launch.
- `MENUBAR_TODO_DEBUG_STATE=<file>`: write `key`/`idle` so UI scripts can confirm focus before typing.

## Design

The UI was designed in [Paper](https://paper.design) before any code was written. It started as a native light/dark popover (v1) and moved to the black widget style (v2) that shipped. See [design/](design/) for the brief, both rounds, and the palette.

## License

[MIT](LICENSE) © 2026 Malik Townsend
