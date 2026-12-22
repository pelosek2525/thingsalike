# ThingsAlike

A native macOS Swift & SwiftUI task manager crafted closely in the design, interaction quality, and workflow of [Cultured Code's Things 3](https://culturedcode.com/things/).

Built and packaged automatically as a **Universal macOS app (Apple Silicon + Intel)** via **GitHub Actions**.

## Features

- **Things 3 Aesthetic & Adaptive Themes**: Clean crisp paper canvas, soft sidebar (`#F4F5F7`), subtle hairlines, elevated white paper card editor, SF Pro typography, and full Light & Dark Mode support.
- **Smart Lists**: `Inbox`, `Today` (with Calendar Events box + `This Evening` section + red deadline badge count), `Upcoming` (7-day drop zones + future months + virtual repeating tasks + deadlines), `Anytime`, `Someday`, `Logbook`, and `Trash`.
- **Areas, Projects & Progress Pies**: Wireframe cube Areas, crisp Progress Pie icons reflecting live completion progress, Markdown-enabled project notes, Tag Filter Bar (`All`, tags, `...`), blue **Headings** (drag-and-drop reorderable), and logged items toggle.
- **Delightful Interactions**:
  - **Magic Plus**: Click `+` to create a to-do, or drag `+` directly onto a heading, Upcoming day, or sidebar list.
  - **Jump Start ("When")**: Hover any row or press `⌘S` with natural language date & time parsing (`"tom"`, `"wed 8pm"`, `"in four days"`, `"nov 13"`, `"13.11."`, Czech keywords supported).
  - **Type Travel & Quick Find**: Just start typing anywhere (or press `⌘F`) for instant fuzzy navigation across lists, areas, projects, headings, tags, and to-dos.
  - **Slim Mode** (`⌘/`), **Multiple Windows** (`⌘⌥W`), **Quick Entry** (`⌘⇧E`), **Checklists** (with multi-line bullet paste conversion), **Recurring To-Dos**, **Reminders** (`UserNotifications`), **EventKit Calendar Integration**, **Undo/Redo** (`⌘Z` / `⌘⇧Z`), and **JSON Export/Import**.

## Download & Install

1. Open the **Releases** tab (or the latest green **Actions** workflow run → Artifacts).
2. Download **`ThingsAlike-macOS-Universal.dmg`** (macOS 14.0+ Sonoma or later, Apple Silicon & Intel).
3. Open the `.dmg` and drag **ThingsAlike** into **Applications**.
4. Because the app is ad-hoc signed without an Apple Developer ID certificate, on first launch **right-click ThingsAlike → Open** (or run `xattr -dr com.apple.quarantine /Applications/ThingsAlike.app`).

## Keyboard Shortcuts

| Action | Shortcut |
| --- | --- |
| New To-Do | `⌘N` |
| New Heading | `⌘⇧N` |
| New Project | `⌘⌥N` |
| Quick Entry | `⌘⇧E` |
| New Window | `⌘⌥W` |
| Quick Find / Type Travel | `⌘F` or just start typing |
| Complete / Reopen | `⌘.` |
| Cancel | `⌘⌥.` |
| When (Jump Start) | `⌘S` |
| Today / This Evening / Anytime / Someday | `⌘T` / `⌘E` / `⌘R` / `⌘O` |
| Deadline / Tags / Move | `⌘⇧D` / `⌘⇧T` / `⌘⇧M` |
| Log Completed | `⌘L` |
| Inbox … Logbook | `⌘1` – `⌘6` |
| Toggle Slim Mode | `⌘/` |
| Undo / Redo | `⌘Z` / `⌘⇧Z` |

## Development

Requires macOS 14+ and Xcode 15+ / Swift 5.9+:

```bash
swift test
bash scripts/package_macos.sh
```