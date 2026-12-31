# Design

Menubar Todo was designed in Paper before it was built. The full brief, with
palette, type and spacing for both rounds plus the changes made after the
build, is in [BRIEF.md](BRIEF.md).

## v2: black widget style (shipped)

Inspired by notch and widget apps: a solid black panel, a "today" tile with a
big count and a progress bar, and one accent colour, the v1 evergreen in its
dark tint `#5BBF8F`, used only for the date, checks and focus.

<table>
  <tr>
    <td width="50%"><img src="screens/v2/02-list.png" alt="v2 list"><br><sub>List</sub></td>
    <td width="50%"><img src="screens/v2/03-empty.png" alt="v2 empty"><br><sub>Empty</sub></td>
  </tr>
  <tr>
    <td><img src="screens/v2/04-add-new-row-focused.png" alt="v2 adding"><br><sub>+ pressed: new row focused</sub></td>
    <td><img src="screens/v2/05-enter-next-row.png" alt="v2 return to next row"><br><sub>Return saves and opens the next row</sub></td>
  </tr>
</table>

What changed between this mockup and the shipped app: done to-dos archive
themselves instead of staying in the list, rows show timing and due dates,
active to-dos can be reordered, and long lists get a "N more" indicator.
Screenshots of the shipped app are in [../docs](../docs).

## v1: native popover (explored)

A quiet, native-feeling light/dark popover with an evergreen accent and a
collapsible "Completed" group. It was replaced by v2, but its green carried
over.

<table>
  <tr>
    <td width="50%"><img src="screens/02-list-light.png" alt="v1 list, light"><br><sub>List, light</sub></td>
    <td width="50%"><img src="screens/06-list-dark.png" alt="v1 list, dark"><br><sub>List, dark</sub></td>
  </tr>
  <tr>
    <td><img src="screens/04-add-new-row-focused.png" alt="v1 adding"><br><sub>+ pressed</sub></td>
    <td><img src="screens/05-enter-next-row.png" alt="v1 return to next row"><br><sub>Return → next row</sub></td>
  </tr>
  <tr>
    <td><img src="screens/03-empty-light.png" alt="v1 empty"><br><sub>Empty</sub></td>
    <td><img src="screens/01-menu-bar-item.png" alt="v1 menu bar item"><br><sub>Menu bar item and ••• menu</sub></td>
  </tr>
</table>
