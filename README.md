# NEXUS für Windows

Dieses Paket gestaltet Windows 11 nach dem Vorbild von
[NEXUS OS](https://github.com/Davidgelmann/nexus-os). Es ist keine Kopie: Logo,
Farben und Hintergrundbilder stammen von dort, Icons und Mauszeiger sind für dieses
Projekt neu entstanden. Was woher kommt, steht unter
[Was aus NEXUS OS stammt und was neu ist](#was-aus-nexus-os-stammt-und-was-neu-ist).

![Der dunkle Modus im Test auf Windows Server 2025](screenshot.png)

![Der helle Modus im selben Test](screenshot-hell.png)

![Die App-Icons](app-icons.png)

![Die Explorer-Icons, dunkel und hell](explorer-icons.png)

![Die Mauszeiger auf dunklem und hellem Grund](mauszeiger.png)

Die beiden Bildschirmfotos zeigen eine frühere Fassung. Einzelne Icons und der Rand
der Taskleiste sehen inzwischen anders aus.

## Was aus NEXUS OS stammt und was neu ist

NEXUS OS hat bisher kein eigenes Icon-Set und keine eigenen Mauszeiger. Alles in
dieser Richtung wurde hier neu gezeichnet und greift nur Farben und Logo auf.

| Teil | Herkunft |
| --- | --- |
| Logo, Schriftzug, Hintergrundbilder | Unverändert aus NEXUS OS, Originale in `source/nexus-os` |
| Farben für hell und dunkel | Aus NEXUS OS. Das hellere Blau der Explorer-Icons ist neu und vom Hintergrundbild abgeleitet |
| Sperrbildschirm, Startsymbol | Hier aus Hintergrundbild, Schriftzug und Logo zusammengesetzt |
| Explorer-Icons: Ordner, Laufwerke, Dateitypen, Dieser PC, Papierkorb | Neu gezeichnet, Motive nach dem Vorbild von Windows. Einige Ordner tragen Zeichen von Lucide |
| App-Icons | Neu zusammengestellt: Kachel im Stil des NEXUS-Logos, Zeichen von Lucide und Simple Icons |
| Mauszeiger | Neu gezeichnet |
| Schwebendes Dock und Glas | Idee aus NEXUS OS, für Windows mit Windhawk nachgebaut und angepasst |
| Animationen von Fenstern, Startmenü und Listen | Eigene Auswahl für Windows, mit Mods anderer Entwickler und einer eigenen Erweiterung |
| Schrift Inter | Aus dem Inter-Projekt, NEXUS OS nutzt sie ebenfalls |

## Installieren

1. Das Paket herunterladen und ganz entpacken, zum Beispiel nach `Downloads`.
2. `Installieren.cmd` doppelklicken, **D** (dunkel) oder **H** (hell) wählen und
   beim Glas-Look **J** (ja) oder **N** (nein). Bei Ja fragt Windows einmal nach
   Administratorrechten.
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
`Taskbar`, `Terminal`, `Animations` und `Glass`.

## Rückgängig machen

1. `Rueckgaengig.cmd` doppelklicken. Die Datei liegt auch in
   `%LOCALAPPDATA%\NexusReskin`, falls der Download schon gelöscht ist.
   Mit Glas-Look fragt Windows nach Administratorrechten.
2. Einmal abmelden und wieder anmelden.

Das Skript stellt den Stand **vor der ersten Installation** wieder her. Was du
danach an denselben Einstellungen geändert hast, geht dabei verloren. Fehlt das
frühere Hintergrundbild, legt es eine Kopie davon in den Ordner Bilder. Windhawk wird mit entfernt, außer du
hattest es schon vorher oder nutzt darin eigene Mods.

## Was sich ändert

| Bereich | Mit `Installieren.cmd` | Grenze von Windows |
| --- | --- | --- |
| Hintergrund, Sperrbildschirm | Bilder von NEXUS OS, beim Sperrbildschirm mit Schriftzug | Uhr und Aufbau des Sperrbildschirms sind fest |
| Startmenü, Taskleiste | Mit Glas-Look: schwebendes Dock, Nexus-Logo als Startsymbol, Glas und runde Ecken. Ohne: Modus, Akzent, zentriert | Die Anordnung im Startmenü bleibt die von Windows |
| Titelzeilen | Hintergrundfarbe von NEXUS OS | Form der Knöpfe ist fest. Programme mit eigener Titelzeile, etwa Browser, bleiben, wie sie sind |
| Explorer, Einstellungen, Task-Manager | Modus, Akzent, Schrift in Listen. Mit Glas-Look: Fenster aus Glas | Aufbau und Symbole der Befehlsleiste sind fest |
| Dialoge | Schrift und Farben der klassischen Dialoge | Moderne Dialoge behalten Segoe UI |
| Benachrichtigungen | Modus und Akzent, mit Glas-Look auch Glas und runde Ecken | Aufbau ist fest |
| Icons | Dieser PC, Benutzer, Netzwerk, Papierkorb. Mit Glas-Look auch Ordner, Laufwerke, häufige Dateitypen, die Leiste links im Explorer und 73 Apps, dazu „Aktive Anwendungen“ in der Taskleiste | Titelzeilen, Infobereich und nicht aufgeführte Apps behalten ihre Icons |
| Animationen | Weiche Einblendungen, schneller öffnende Untermenüs. Mit Glas-Look: Icons im Dock wachsen unter der Maus, Ordner im Explorer gleiten herein, Listen scrollen weich, Fenster und Startmenü öffnen ruhiger | Schließen läuft wie bei Windows. Einstellungen, Store-Apps und Spiele öffnen wie bisher |
| Mauszeiger | Alle 17 Rollen, scharf bis 400 % | |
| Windows Terminal | Farbschemata „NEXUS Dark“ und „NEXUS Light“ zur Auswahl, Hintergrund aus Glas | |
| Sounds | Nicht umgesetzt | NEXUS OS enthält keine |

### Ordner-Icon ohne Glas-Look

Ohne Windhawk lässt sich das gelbe Standard-Icon aller Ordner nicht ändern.
Einzelne Ordner bekommen das Nexus-Icon so: Rechtsklick > **Eigenschaften** >
**Anpassen** > **Anderes Symbol** und dann
`%LOCALAPPDATA%\NexusReskin\assets\icons\folder.ico` wählen. Vor dem Entfernen des
Reskins dort **Wiederherstellen** wählen.

## Glas-Look mit Windhawk

Windows selbst kann Taskleiste, Startmenü und Benachrichtigungen nicht frei
gestalten. [Windhawk](https://windhawk.net) kann es. Das ist ein quelloffenes
Programm eines anderen Anbieters, das kleine Erweiterungen, sogenannte Mods, in
laufende Programme lädt. Der Installer richtet es fertig ein:

| Download | Version | Quelle |
| --- | --- | --- |
| Windhawk | 1.7.3 | github.com/ramensoftware/windhawk |
| Windows 11 Taskbar Styler | 1.11.2 | mods.windhawk.net |
| Windows 11 Start Menu Styler | 1.8 | mods.windhawk.net |
| Windows 11 Notification Center Styler | 1.8 | mods.windhawk.net |
| Taskbar height and icon size | 1.3.11 | mods.windhawk.net |
| Resource Redirect (Icons) | 1.3 | mods.windhawk.net |
| Taskbar Dock Animation | 1.9.3 | mods.windhawk.net |
| Smooth Scroll for Win32 | 1.0.6 | mods.windhawk.net |
| File Explorer Content Animation | 1.0.4 | mods.windhawk.net |
| Windows Animations | 1.3.7 | mods.windhawk.net |
| Windows 11 File Explorer Styler | 1.7.2 | mods.windhawk.net |
| Windows 11 Settings Styler | 1.2.1 | mods.windhawk.net |
| Translucent Task Manager | 1.1 | mods.windhawk.net |

Dazu kommt `nexus-start-animation` aus diesem Paket. Diese kleine Erweiterung
verlängert nur die Animationen des Startmenüs. Ihr Quelltext liegt neben der
fertigen Datei in `windhawk/eigene`.

Windhawk lädt beim ersten Start außerdem Symboldateien von Microsoft. Bis dahin
können Dockhöhe und Animationen kurz fehlen.

- **Geprüfte Downloads:** Für jede Datei steht die Prüfsumme (SHA-256) in
  `windhawk/mods.json`. Weicht eine ab, bricht die Einrichtung ab.
- **Administratorrechte:** Windhawk läuft als Dienst. Windows fragt deshalb beim
  Installieren, beim Wechseln des Modus und beim Entfernen nach.
- **Spiele:** Ein neu installiertes Windhawk darf nur in Programme, die in
  `windhawk/mods.json` stehen: die Windows-Oberfläche und bekannte Alltagsprogramme
  wie Browser, Office und Discord. Spiele, Spiele-Launcher, Easy Anti-Cheat,
  Riot Vanguard und FACEIT stehen nicht darin. Eine Garantie für jedes
  Anti-Cheat-System ist das nicht, weil manche schon den Dienst bemerken können.
- **Weitere Mods:** Brauchen sie andere Programme, gib diese in Windhawk unter
  **Settings > Advanced settings > More advanced settings** frei.
- **Windhawk schon vorhanden:** Deine Einstellungen und Mods bleiben. Nutzt du
  einen der Mods bereits, bekommt er die Nexus-Werte. Beim Entfernen kommen
  deine zurück.

Am Ende prüft der Installer, ob der Explorer die Mods geladen hat, und startet ihn
neu. Offene Explorer-Fenster schließen sich dabei. Stürzt der Explorer dabei mehrmals ab, schaltet der Installer
die Mods wieder ab. Was nicht geklappt hat, steht gelb am Ende des Fensters und in
`%LOCALAPPDATA%\NexusReskin\backup\installation.log`.

Nach einem Windows-Update kann ein Mod ausfallen oder den Explorer stören. Dann den
Mod in Windhawk abschalten oder `Rueckgaengig.cmd` starten. Reagiert die Taskleiste
nicht, öffnet `Strg`+`Umschalt`+`Esc` den Task-Manager. Dort startet **Neuen Task
ausführen** die Datei `%LOCALAPPDATA%\NexusReskin\Rueckgaengig.cmd`.

### App-Icons

Die Icons stammen nicht aus NEXUS OS. Sie zeigen vertraute Zeichen auf einer Kachel im
Stil des NEXUS-Logos. Dunkle Kacheln
stehen für System und Büro, blaue für Internet und Nachrichten, petrolfarbene für
Medien und Spiele. Die Programme selbst werden nicht verändert.

`windhawk/apps.json` ordnet jedem Icon seine Programme zu. Eine weitere App kommt so
dazu: `name.ico` und `name.png` (128 Pixel) in `assets/apps` legen, in `apps.json`
eine Zeile mit `icon`, `exe` und `appId` ergänzen und `Installieren.cmd` starten. Die
`appId` zeigt der Befehl `Get-StartApps` in PowerShell. Mit `name`, dem Namen im
Startmenü, sucht der Installer sie selbst. Welche Programme in der Taskleiste noch
ohne Nexus-Icon sind, steht am Ende in `installation.log`.

### Weniger Bewegung

Einzelne Animationen lassen sich in Windhawk abschalten: **Windows Animations**,
**Taskbar Dock Animation**, **Smooth Scroll for Win32**, **File Explorer Content
Animation** oder `nexus-start-animation`. Die Dauer steht in deren Einstellungen. Der Entwickler
der Dock-Animation nennt seinen Mod noch eine Testversion.

## Sicherheit

- Ohne Glas-Look gilt alles nur für den angemeldeten Benutzer:
  `HKEY_CURRENT_USER` und `%LOCALAPPDATA%`. Es braucht dann weder
  Administratorrechte noch Downloads.
- Der Glas-Look installiert zusätzlich Windhawk für den ganzen PC, siehe oben. Auch die
  Icons für Ordner, leere Dateien und Laufwerke gelten dann für alle Benutzer.
- Systemdateien, Windows Update und die Anmeldung bleiben unberührt. Windhawk
  ändert Programme nur im Arbeitsspeicher.
- `nexus-symbole.dll` und `nexus-shell.dll` in `assets/icons` enthalten nur Icons und
  keinen Programmcode. `source/build_assets.py` baut sie aus den Quellen neu.
- Jeder Wert wird vor der ersten Änderung in
  `%LOCALAPPDATA%\NexusReskin\backup` gesichert.
- `ExecutionPolicy Bypass` in den `.cmd`-Dateien gilt nur für den einen Aufruf.

## Bekannte Einschränkungen

- Getestet ist Installieren, Wechseln und Entfernen auf Windows Server 2025, das
  auf Windows 11 24H2 aufbaut, auch mit Glas-Look. Neuere Versionen haben ein
  anderes Startmenü, dort kann das Glas abweichen.
- Browser, Discord, Spotify, Office und Store-Apps zeichnen ihre Fenster selbst.
  Sie lassen sich nicht zuverlässig in Glas verwandeln und behalten ihr Aussehen.
- Der Testrechner hat keine Grafikkarte und zeigt statt Glas eine glatte Fläche.
  Die Unschärfe der Fenster ist deshalb nur auf echten PCs zu sehen. Windows zeigt
  Fenster im Hintergrund und im Energiesparmodus ebenfalls ohne Unschärfe.
- Der Glas-Look braucht Windows 11 22H2 oder neuer und einen Intel- oder
  AMD-Prozessor.
- Auf Windows 11 26H2 (Build 26300) sind Probleme mit mehreren Mods gemeldet. Ein
  bekannter Absturz der Dock-Vorlage ist hier korrigiert. Dock, Startmenü und
  Benachrichtigungen laden dort. Glas in Fenstern und die Fensteranimationen sind auf
  diesem Build noch nicht getestet.
- Wallpaper Engine und ähnliche Programme verdecken das Hintergrundbild.
- War vorher eine Diashow oder Windows-Blickpunkt aktiv, kann es nach dem Entfernen
  nötig sein, sie in den Einstellungen neu auszuwählen.
- Wählst du in den Einstellungen ein anderes Design oder eine Akzentfarbe,
  überschreibt Windows Teile des Reskins. Dann neu installieren.
- Bei einem aktiven Kontrastdesign bricht die Installation ab, ohne etwas zu ändern.
- Auf verwalteten Geräten kann eine Richtlinie Sperrbild oder Hintergrund festlegen.

## Dateien neu erzeugen

`python3 source/build_assets.py` erzeugt Bilder, Icons und Mauszeiger
neu. Es braucht `cairosvg`, `pillow` und LLVM (`llvm-rc`, `lld-link`).

## Urheber und Lizenzen

| Dateien | Urheber | Lizenz |
| --- | --- | --- |
| `source/nexus-os`, `assets/wallpapers/nexus-dark.png` und `nexus-light.png` | NEXUS OS contributors | CC-BY-SA-4.0 |
| `assets/wallpapers/nexus-lockscreen-*.png`, `assets/start`, `assets/icons`, `assets/cursors`, `source/icons` | Für dieses Projekt gestaltet, teils mit Logo und Bildern der NEXUS OS contributors. Zeichen auf Ordnern: Lucide | CC-BY-SA-4.0, Zeichen ISC |
| `assets/apps` | Kacheln für dieses Projekt gestaltet, nach dem Logo der NEXUS OS contributors. Zeichen: Lucide, Simple Icons | CC-BY-SA-4.0, Zeichen ISC und CC0, siehe `source/glyphs`. Die Marken gehören ihren Inhabern |
| `screenshot*.png`, `app-icons.png`, `explorer-icons.png`, `mauszeiger.png` | Für dieses Projekt erstellt | CC-BY-SA-4.0 |
| Skripte, Vorlagen und `windhawk/eigene` | Für dieses Projekt geschrieben | GPL-3.0-or-later |
| `assets/fonts/Inter-*.otf` | The Inter Project Authors | OFL-1.1, siehe `assets/fonts/LICENSE.txt` |
