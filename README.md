# NEXUS for Windows

This package styles Windows 11 after
[NEXUS OS](https://github.com/Davidgelmann/nexus-os). It is not a copy: the logo,
colors and wallpapers come from there, while the icons and cursors were made for this
project. See [What comes from NEXUS OS and what is new](#what-comes-from-nexus-os-and-what-is-new)
for the details.

![Dark mode, tested on Windows Server 2025](screenshot.png)

![Light mode in the same test](screenshot-light.png)

![The app icons](app-icons.png)

![The Explorer icons in dark and light mode](explorer-icons.png)

![The cursors on dark and light backgrounds](cursors.png)

The two screenshots show an earlier version. Some icons and the border of the taskbar
look different now.

## What comes from NEXUS OS and what is new

NEXUS OS does not have its own icon set or cursors yet. Everything of that kind was
drawn for this project and only picks up the colors and the logo.

| Part | Origin |
| --- | --- |
| Logo, wordmark, wallpapers | Unchanged from NEXUS OS, originals in `source/nexus-os` |
| Colors for dark and light mode | From NEXUS OS. The lighter blue of the Explorer icons is new and derived from the wallpaper |
| Lock screen, Start icon | Assembled here from the wallpaper, wordmark and logo |
| Explorer icons: folders, drives, file types, This PC, Recycle Bin | Newly drawn, with motifs modeled on Windows. Some folders carry Lucide symbols |
| App icons | Newly assembled: a tile in the style of the NEXUS logo with symbols from Lucide and Simple Icons |
| Cursors | Newly drawn |
| Floating dock and glass | Idea from NEXUS OS, rebuilt and adapted for Windows with Windhawk |
| Animations of windows, Start menu and lists | Chosen for Windows, using mods by other developers and three extensions of our own |
| Inter typeface | From the Inter project, also used by NEXUS OS |

## Install

1. Download `nexus-windows-reskin.zip` from the
   [latest release](https://github.com/Davidgelmann/nexus-windows-reskin/releases/latest)
   and extract all of it, for example to `Downloads`.
2. Double-click `Install.cmd`. Choose **D** for dark or **L** for light, then **Y** (yes)
   or **N** (no) for the glass look. **C** cancels. If you choose yes, Windows asks for
   administrator rights once.
   If Windows warns about a file from the internet, choose **More info** and then
   **Run anyway**.
3. Sign out and back in once. Only then are the font, icons and title bars right
   everywhere.

To switch between dark and light, run `Install.cmd` again.

To update from an earlier version, including the German one with `Installieren.cmd`, run
the new `Install.cmd`. The backup of your original settings is kept, and so is
everything you chose or skipped.

## Customize

![The settings app](settings-app.png)

Open **NEXUS Settings** in the Start menu, or double-click `Customize.cmd`. That also
works instead of `Install.cmd` for the first installation. Nothing changes until you
click **Apply**. Then only the parts you changed are set up again, and parts you turned
off get their previous settings back.

| Page | What you can choose |
| --- | --- |
| Look | Dark or light, accent color, own pictures for wallpaper and lock screen, cursors, font, Windows Terminal |
| Icons | File Explorer with Windows motifs, with the earlier NEXUS icons or with the original Windows icons, app icons, Start button, desktop icons |
| Dock | Position, floating dock or normal taskbar, height, icon size, growing icons, the same effects next to the clock |
| Glass | Tint, blur, rounded corners, and which windows are glass |
| Motion | Each animation on or off, its speed, effects for opening and closing windows |
| Setup | Windhawk on or off, apply everything again, log, uninstall |

The picture at the top of the app is a sketch, not a screenshot. The accent color does
not change the drawn icons and cursors.

From the command line, you can skip parts. Parts that were never set up then stay off
until you turn them on in the app:

```bat
powershell -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode Dark -Skip Fonts,Icons
```

The available parts are `Colors`, `Wallpaper`, `LockScreen`, `Cursors`, `Icons`,
`Fonts`, `Taskbar`, `Terminal`, `Animations` and `Glass`.

## Uninstall

1. Double-click `Uninstall.cmd`. If you already deleted the download, you
   will also find the file in `%LOCALAPPDATA%\NexusReskin`.
   With the glass look, Windows asks for administrator rights.
2. Sign out and back in once.

The script restores the state from **before the first installation**. Anything you
changed in the same settings afterwards is lost. If the previous wallpaper file is
missing, the script puts a copy of it into your Pictures folder. Windhawk is removed
too, unless you already had it or use your own mods in it.

## What changes

| Area | With `Install.cmd` | Limits set by Windows |
| --- | --- | --- |
| Wallpaper, lock screen | Pictures from NEXUS OS, with the wordmark on the lock screen | The clock and layout of the lock screen are fixed |
| Start menu, taskbar | With the glass look: floating dock, NEXUS logo as the Start icon, glass and rounded corners. Without it: mode, accent color, centered | The Start menu keeps the Windows layout |
| Title bars | Background color from NEXUS OS | The shape of the buttons is fixed. Programs with their own title bar, such as browsers, stay as they are |
| File Explorer, Settings, Task Manager | Mode, accent color, font in lists. With the glass look: glass windows | The layout and symbols of the command bar are fixed |
| Dialogs | Font and colors of classic dialogs | Modern dialogs keep Segoe UI |
| Notifications | Mode and accent color, with the glass look also glass and rounded corners | The layout is fixed |
| Icons | This PC, user folder, Network, Recycle Bin. With the glass look also folders, drives, common file types, the Explorer sidebar and 73 apps, plus Task View in the taskbar | Title bars, the notification area and apps not listed keep their icons |
| Animations | Smooth fades, submenus that open faster. With the glass look: dock icons and the icons next to the clock grow under the pointer, folders glide in, lists scroll smoothly, and windows and the Start menu open more calmly | Closing a window looks the same as in Windows, unless you choose an effect in the app. Settings, Store apps and games open as before |
| Cursors | All 17 roles, sharp up to 400%, the two animated ones up to 200% | |
| Windows Terminal | Color schemes "NEXUS Dark" and "NEXUS Light" to choose from, glass background | |
| Sounds | Not included | NEXUS OS has none |

### Folder icon without the glass look

Without Windhawk, the yellow default icon of all folders cannot be changed. You can
give the NEXUS icon to individual folders: right-click > **Properties** >
**Customize** > **Change Icon**, then choose
`%LOCALAPPDATA%\NexusReskin\assets\icons\folder.ico`. Before you uninstall the reskin,
choose **Restore Defaults** there.

## Glass look with Windhawk

Windows itself does not allow free styling of the taskbar, Start menu and
notifications. [Windhawk](https://windhawk.net) does. It is an open-source program by
another developer that loads small extensions, called mods, into running programs. The
installer sets it up for you:

| Download | Version | Source |
| --- | --- | --- |
| Windhawk | 1.7.3 | github.com/ramensoftware/windhawk |
| Windows 11 Taskbar Styler | 1.11.2 | mods.windhawk.net |
| Windows 11 Start Menu Styler | 1.8 | mods.windhawk.net |
| Windows 11 Notification Center Styler | 1.8 | mods.windhawk.net |
| Taskbar height and icon size | 1.3.11 | mods.windhawk.net |
| Resource Redirect (icons) | 1.3 | mods.windhawk.net |
| Taskbar Dock Animation | 1.9.3 | mods.windhawk.net |
| Smooth Scroll for Win32 | 1.0.6 | mods.windhawk.net |
| File Explorer Content Animation | 1.0.4 | mods.windhawk.net |
| Windows Animations | 1.3.7 | mods.windhawk.net |
| Windows 11 File Explorer Styler | 1.7.2 | mods.windhawk.net |
| Windows 11 Settings Styler | 1.2.1 | mods.windhawk.net |
| Translucent Task Manager | 1.1 | mods.windhawk.net |

The package adds three small extensions of its own. `nexus-start-animation` only changes
the length of the Start menu animations. `nexus-tray-effects` lets the icons next to the
clock grow like the dock icons and draws the same outline around them. If it does not
recognize a new version of the taskbar, it changes nothing. `nexus-start-guard` checks
whether the Start menu got its style. After a start of Windows it sometimes does not, and
then the closed Start menu is loaded again, at most four times. The source code is next to
the compiled files in `windhawk/own`.

On first start, Windhawk also downloads symbol files from Microsoft. Until they
arrive, the dock height and some animations may be missing for a moment.

- **Verified downloads:** The checksum (SHA-256) of every file is in
  `windhawk/mods.json`. If one does not match, the setup stops.
- **Administrator rights:** Windhawk runs as a service. That is why Windows asks when
  you install, switch modes or uninstall.
- **Games:** A newly installed Windhawk may only load into programs listed in
  `windhawk/mods.json`: the Windows interface and well-known everyday programs such as
  browsers, Office and Discord. Games, game launchers, Easy Anti-Cheat, Riot Vanguard
  and FACEIT are not on the list. This is no guarantee for every anti-cheat system,
  because some may notice the service itself.
- **Only what you use:** Mods for parts that are turned off in the settings app are not
  downloaded, or are switched off if they are already there.
- **More mods:** If they need other programs, allow those in Windhawk under
  **Settings > Advanced settings > More advanced settings**.
- **Windhawk already installed:** Your settings and mods stay. If you already use one
  of these mods, it gets the NEXUS values. Uninstalling brings yours back.

At the end, the installer checks whether Explorer has loaded the mods and restarts it.
Open Explorer windows close when that happens. If Explorer crashes repeatedly, the
installer turns the mods off again. Anything that did not work is shown in yellow at
the end of the window and in `%LOCALAPPDATA%\NexusReskin\backup\installation.log`.

After a Windows update, a mod may stop working or disturb Explorer. In that case, turn
the mod off in Windhawk or run `Uninstall.cmd`. If the taskbar does not respond,
`Ctrl`+`Shift`+`Esc` opens Task Manager. Use **Run new task** there to start
`%LOCALAPPDATA%\NexusReskin\Uninstall.cmd`.

### App icons

The icons do not come from NEXUS OS. They show familiar symbols on a tile in the style
of the NEXUS logo. Dark tiles mostly stand for system and office, blue ones for internet and
messaging, teal ones for media and games. The programs themselves are not changed.

`windhawk/apps.json` assigns programs to each icon. To add another app, put `name.ico`
and `name.png` (128 pixels) into `assets/apps`, add a line with `icon`, `exe` and
`appId` to `apps.json` and run `Install.cmd`. The PowerShell command
`Get-StartApps` shows the `appId`. `source/build_assets.py` can draw both pictures if the
line also has `glyph`, `tile` and `accent`. If you add `name`, the name in the Start menu, the
installer finds the ID itself. `installation.log` lists the programs in your taskbar
that do not have a NEXUS icon yet.

### Less motion

Turn off individual animations or change their speed in the settings app under
**Motion** and **Dock**. The developer of the dock animation still calls that mod a test
version. Changes you make directly in Windhawk are replaced the next time you apply the
glass look.

## Safety

- Without the glass look, everything applies only to the signed-in user:
  `HKEY_CURRENT_USER`, `%LOCALAPPDATA%` and an entry in the Start menu. It needs neither administrator rights nor
  downloads.
- The glass look also installs Windhawk for the whole PC, see above. The icons for
  folders, blank files and drives then apply to all users as well.
- System files, Windows Update and sign-in are not touched. Windhawk changes programs
  only in memory.
- The `.dll` files in `assets/icons` and `assets/icons-classic` contain only icons and no
  program code. `source/build_assets.py` rebuilds those in `assets/icons`.
- The settings app is a PowerShell script (`scripts/nexus-settings.ps1`) that uses the
  window components of Windows. It downloads nothing itself and runs without
  administrator rights.
- Every value is backed up to `%LOCALAPPDATA%\NexusReskin\backup` before it is first
  changed.
- `ExecutionPolicy Bypass` in the `.cmd` files applies only to that one call.

## Known limitations

- Installing, switching and uninstalling are tested on Windows Server 2025, which is
  based on Windows 11 24H2, including the glass look. Newer versions have a different
  Start menu, where the glass may look different.
- Browsers, Discord, Spotify, Office and Store apps draw their own windows. They cannot
  be turned into glass reliably and keep their look.
- The test machine has no graphics card and shows a plain surface instead of glass, so
  the blur of the windows is only visible on real PCs. Windows also shows background
  windows without blur, and all windows when battery saver is on.
- The glass look needs Windows 11 22H2 or later and an Intel or AMD processor.
- On Windows 11 26H2 (build 26300), problems with several mods have been reported. A
  known crash of the dock theme is fixed here. The dock, Start menu and notifications
  load on that build. Glass windows and window animations have not been tested on it yet.
- Wallpaper Engine and similar programs cover the wallpaper.
- If you used a slideshow or Windows Spotlight before, you may have to select it again
  in Settings after uninstalling.
- If you choose another theme or accent color in Settings, Windows overwrites parts of
  the reskin. Install it again in that case.
- If a contrast theme is active, the installation stops without changing anything.
- On managed devices, a policy may set the lock screen or wallpaper.

## Rebuilding the files

`python3 source/build_assets.py` rebuilds the pictures, icons and cursors. It needs
`cairosvg`, `pillow` and LLVM (`llvm-rc`, `lld-link`). The earlier NEXUS icons in
`assets/icons-classic` are kept as they were and are not rebuilt.

## Authors and licenses

| Files | Author | License |
| --- | --- | --- |
| `source/nexus-os`, `assets/wallpapers/nexus-dark.png` and `nexus-light.png` | NEXUS OS contributors | CC-BY-SA-4.0 |
| `assets/wallpapers/nexus-lockscreen-*.png`, `assets/start`, `assets/icons`, `assets/icons-classic`, `assets/cursors`, `source/icons` | Designed for this project, partly with the logo and pictures of the NEXUS OS contributors. Symbols on folders: Lucide | CC-BY-SA-4.0, symbols ISC |
| `assets/apps` | Tiles designed for this project, based on the logo of the NEXUS OS contributors. Symbols: Lucide, Simple Icons | CC-BY-SA-4.0, symbols ISC and CC0, see `source/glyphs`. The trademarks belong to their owners |
| `screenshot*.png`, `settings-app.png`, `app-icons.png`, `explorer-icons.png`, `cursors.png` | Made for this project | CC-BY-SA-4.0 |
| Scripts, templates and `windhawk/own` | Written for this project | GPL-3.0-or-later |
| `assets/fonts/Inter-*.otf` | The Inter Project Authors | OFL-1.1, see `assets/fonts/LICENSE.txt` |
