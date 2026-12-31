<img src="assets/icon.svg" width="64" height="64" alt="">

# Menubar Todo

A headless macOS menu-bar to-do list: no Dock icon, no main window. Click the
checkmark icon in the menu bar and a black panel drops down with your to-dos.

![List](design/screens/v2/02-list.png)

## Use it

| Do this | To |
|---|---|
| Click the menu-bar icon | Open or close the panel |
| **⌃⌥T** from any app | Open or close the panel (change it in ••• → Change Shortcut…, or turn it off) |
| **+** or **⌘N** | Add a to-do (a new row opens with the cursor in it) |
| Type, then **Return** | Save it and drop straight into a new row below |
| **Return** on an empty row, or **Esc** | Stop adding |
| Click the circle | Mark done. It shows the check for a moment, then moves to the archive |
| Tray tab | See archived to-dos. Uncheck one to bring it back, or **Clear** to empty the archive |
| Click a to-do's text | Edit it |
| Drag an active to-do | Move it anywhere in the list (dropping it in another app pastes its text) |
| **⌥⌘↑** / **⌥⌘↓** while typing in a row | Move that row up or down |
| Hover a row, click **×** | Delete it |
| Hover a row, click the **calendar** | Give it a due date (Today, Tomorrow, Next Week, or any day). Click the date chip to change or remove it |
| **Esc** (not typing), **⌘W**, or click anywhere else | Close the panel |
| **•••** menu | Show Times, Launch at Login, Clear Archive, the open-from-anywhere shortcut, Quit |

### Timing

Every to-do records when it was created (the moment it's first saved) and
when it was completed.

- **Active to-dos** show their due date if they have one: red when overdue,
  green when due today. Otherwise they show when they were created ("4:18 PM"
  today, then "Yesterday", "Mon", "Dec 20"). Turn creation times off with
  **••• → Show Times**.
- **Archived to-dos** show how long they took ("took 5h 20m") if they had no
  due date, or "on time" / "2d late" if they did.
- Hover a to-do's text to see the full times.

When there are more than 8 rows, the list scrolls: the edge fades and a
"N more" pill shows how many are below. Click it to jump to the bottom.

To-dos are saved as JSON at `~/Library/Application Support/MenubarTodo/todos.json`.

## Build and run

Needs macOS 15 or later and Xcode (or the Swift toolchain).

```sh
make run        # build build/Menubar Todo.app and launch it
```

## Install to /Applications

```sh
make install    # build, copy to /Applications/Menubar Todo.app, launch
```

Then turn on **Launch at Login** from the panel's ••• menu, so it starts
whenever you log in. Do this after installing, so login launches the copy in
/Applications. To remove it: `make uninstall`.

## Other commands

```sh
make test       # unit tests for the to-do store
make icon       # re-render Resources/AppIcon.icns from assets/icon.svg
make clean
```

## How it's built

- Swift Package: `TodoCore` (model, editing rules, JSON persistence, unit
  tested) and `MenubarTodo` (the app).
- `NSStatusItem` plus a borderless, transparent `NSPanel` hosting SwiftUI. The
  standard `MenuBarExtra(.window)` draws its own system background and corner
  radius, which can't produce the approved black panel with 22pt corners.
- `LSUIElement = true` and `.accessory` activation policy keep it out of the
  Dock and the app switcher.
- Launch at Login uses `SMAppService.mainApp`.
- The open-from-anywhere shortcut is a Carbon `RegisterEventHotKey` hotkey, so it
  needs no Accessibility permission. If another app already owns the combo, the
  ••• menu says so; pick a different one.
- `scripts/build-app.sh` assembles and ad-hoc signs the `.app` bundle.
- Design: [design/BRIEF.md](design/BRIEF.md). The Paper file is "Menubar Todo".

Testing hooks (environment variables): `MENUBAR_TODO_DATA=<file>` uses another
JSON file, `MENUBAR_TODO_OPEN=1` opens the panel at launch, and
`MENUBAR_TODO_DEBUG_STATE=<file>` writes `key`/`idle` so UI scripts can confirm
focus before typing.
