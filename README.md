# NEXUS für Windows

Dieses Paket gibt Windows 11 das Aussehen von
[NEXUS OS](https://github.com/Davidgelmann/nexus-os). Farben, Logo und
Hintergrundbilder stammen von dort. Kein Original wurde verändert.

![Der dunkle Modus im Test auf Windows Server 2025](screenshot.png)

![Mauszeiger und Icons auf dunklem und hellem Grund](vorschau.png)

## Installieren

1. Das Paket herunterladen und ganz entpacken, zum Beispiel nach `Downloads`.
2. `Installieren.cmd` doppelklicken und **D** (dunkel) oder **H** (hell) wählen.
   Warnt Windows vor einer Datei aus dem Internet: **Weitere Informationen**,
   dann **Trotzdem ausführen**.
3. Einmal abmelden und wieder anmelden. Erst dann stimmen Schrift, Icons und
   Titelzeilen überall.

Zum Wechseln zwischen hell und dunkel `Installieren.cmd` noch einmal starten.

Einzelne Bereiche lassen sich auslassen, hier Schrift und Icons:

```bat
powershell -ExecutionPolicy Bypass -File scripts\nexus-reskin.ps1 -Mode Dark -Skip Fonts,Icons
```

Möglich sind `Colors`, `Wallpaper`, `LockScreen`, `Cursors`, `Icons`, `Fonts`,
`Taskbar` und `Terminal`.

## Rückgängig machen

1. Falls die Glas-Erweiterung benutzt wird: zuerst in Windhawk die Mods abschalten.
2. `Rueckgaengig.cmd` doppelklicken. Die Datei liegt auch in
   `%LOCALAPPDATA%\NexusReskin`, falls der Download schon gelöscht ist.
3. Einmal abmelden und wieder anmelden.

Das Skript stellt den Stand **vor der ersten Installation** wieder her. Was du
danach an denselben Einstellungen geändert hast, geht dabei verloren. Fehlt das
frühere Hintergrundbild, legt es eine Kopie davon in den Ordner Bilder.

## Was sich ändert

| Bereich | Mit `Installieren.cmd` | Grenze von Windows |
| --- | --- | --- |
| Hintergrund, Sperrbildschirm | Bilder von NEXUS OS, beim Sperrbildschirm mit Schriftzug | Uhr und Aufbau des Sperrbildschirms sind fest |
| Startmenü, Taskleiste | Modus, Akzent, zentriert | Glas, Rundung und Dock nur mit Windhawk |
| Titelzeilen | Hintergrundfarbe von NEXUS OS | Form der Knöpfe ist fest. Programme mit eigener Titelzeile, etwa Browser, bleiben, wie sie sind |
| Explorer | Modus, Akzent, Schrift in Listen | Aufbau und Symbole der Befehlsleiste sind fest |
| Dialoge | Schrift und Farben der klassischen Dialoge | Moderne Dialoge behalten Segoe UI |
| Benachrichtigungen | Modus und Akzent | Glas nur mit Windhawk |
| Icons | Dieser PC, Benutzer, Netzwerk, Papierkorb | Ordner, Laufwerke und Programme behalten ihre Icons, siehe unten |
| Mauszeiger | Alle 17 Rollen, scharf bis 400 % | |
| Windows Terminal | Farbschemata „NEXUS Dark“ und „NEXUS Light“ zur Auswahl | |
| Sounds | Nicht umgesetzt | NEXUS OS enthält keine |

### Ordner-Icon

Das gelbe Standard-Icon aller Ordner lässt sich ohne Administratorrechte nicht
ändern. Drei Wege über Benutzereinstellungen blieben im Test wirkungslos.
Einzelne Ordner bekommen das Nexus-Icon so: Rechtsklick > **Eigenschaften** >
**Anpassen** > **Anderes Symbol** und dann
`%LOCALAPPDATA%\NexusReskin\assets\icons\folder.ico` wählen. Vor dem Entfernen des
Reskins dort **Wiederherstellen** wählen.

## Glas-Erweiterung mit Windhawk (freiwillig)

Windows selbst kann Taskleiste, Startmenü und Benachrichtigungen nicht frei
gestalten. [Windhawk](https://windhawk.net) kann es. Das ist ein quelloffenes
Programm eines anderen Anbieters, das Code in laufende Programme lädt.

- Nach einem Windows-Update kann ein Mod ausfallen oder den Explorer stören. Dann
  den Mod in Windhawk abschalten.
- Anti-Cheat-Systeme können sich daran stören. Viele Spiele nimmt Windhawk von
  selbst aus. Weitere kommen unter **Settings > Advanced settings > More advanced
  settings** in die **Process exclusion list**.

So geht es:

1. Zuerst `Installieren.cmd` ausführen. Es legt drei fertige Dateien in
   `%LOCALAPPDATA%\NexusReskin\windhawk` ab.
2. Windhawk von [windhawk.net](https://windhawk.net) installieren.
3. In Windhawk diese Mods suchen und installieren. Bei jedem den Reiter
   **Settings** öffnen, **Textual mode** wählen, den ganzen Text durch den Inhalt
   der Datei ersetzen und speichern:

   | Mod | Datei |
   | --- | --- |
   | Windows 11 Taskbar Styler | `1-taskleiste.yaml` |
   | Windows 11 Start Menu Styler | `2-startmenue.yaml` |
   | Windows 11 Notification Center Styler | `3-benachrichtigungen.yaml` |

4. Für den Abstand des Docks zum Rand zusätzlich den Mod **Taskbar height and icon
   size** installieren und die Höhe der Taskleiste auf 52 stellen.
5. Nach einem Wechsel zwischen hell und dunkel die Texte neu einfügen.

## Sicherheit

- Alles gilt nur für den angemeldeten Benutzer: `HKEY_CURRENT_USER` und
  `%LOCALAPPDATA%`. Es braucht keine Administratorrechte.
- Systemdateien, Windows Update und die Anmeldung bleiben unberührt.
- Es wird nichts heruntergeladen.
- Jeder Wert wird vor der ersten Änderung in
  `%LOCALAPPDATA%\NexusReskin\backup\state.json` gesichert.
- `ExecutionPolicy Bypass` in den `.cmd`-Dateien gilt nur für den einen Aufruf.

## Bekannte Einschränkungen

- Getestet ist Installieren, Wechseln und Entfernen auf Windows Server 2025, das
  auf Windows 11 24H2 aufbaut. Die Glas-Erweiterung ist nur gegen den Quelltext
  der Mods geprüft und noch auf keinem Windows 11 gelaufen.
- War vorher eine Diashow oder Windows-Blickpunkt aktiv, kann es nach dem Entfernen
  nötig sein, sie in den Einstellungen neu auszuwählen.
- Wählst du in den Einstellungen ein anderes Design oder eine Akzentfarbe,
  überschreibt Windows Teile des Reskins. Dann neu installieren.
- Bei einem aktiven Kontrastdesign bricht die Installation ab, ohne etwas zu ändern.
- Auf verwalteten Geräten kann eine Richtlinie Sperrbild oder Hintergrund festlegen.

## Dateien neu erzeugen

`python3 source/build_assets.py` erzeugt Bilder, Icons und Mauszeiger
neu. Es braucht `cairosvg` und `pillow`.

## Urheber und Lizenzen

| Dateien | Urheber | Lizenz |
| --- | --- | --- |
| `screenshot.png`, `assets/wallpapers`, `assets/icons`, `assets/cursors`, `assets/start`, `source/icons`, `source/nexus-os`, `vorschau.png` | NEXUS OS contributors | CC-BY-SA-4.0 |
| Skripte und Vorlagen | NEXUS OS contributors | GPL-3.0-or-later |
| `assets/fonts/Inter-*.otf` | The Inter Project Authors | OFL-1.1, siehe `assets/fonts/LICENSE.txt` |
