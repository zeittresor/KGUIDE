# KGUIDE

Minimaler GUI-Viewer für KolibriOS.

KGUIDE zeigt einfache AmigaGuide-Dateien (`.guide`), Markdown-Dateien (`.md`) und normale Textdateien an.

## Build

```text
fasm KGUIDE.ASM KGUIDE
```

## Start

```text
KGUIDE
KGUIDE /rd/1/README.GUIDE
KGUIDE /rd/1/SAMPLE.md
KGUIDE /hd0/1/docs/text.guide
```

## Mausbedienung

- Dateifeld anklicken: Pfad bearbeiten
- Load: aktuellen Pfad laden
- Guide: `/rd/1/README.GUIDE` laden
- MD: `/rd/1/SAMPLE.md` laden
- Up / Dn: zeilenweise scrollen
- PgU / PgD: seitenweise scrollen
- Hom / End: Anfang oder Ende
- Close: beenden

## Tastatur

```text
Enter   Pfad laden, wenn Dateifeld aktiv ist
Esc     Bearbeitung beenden oder App schließen
Backsp  Zeichen im Dateifeld löschen
k / j   hoch / runter
b / Space Seite hoch / runter
g / G   Anfang / Ende
q       Beenden
```

## Dateien

```text
KGUIDE.ASM       Source
README.GUIDE     AmigaGuide-Beispiel
SAMPLE.md        Markdown-Beispiel
build_windows.bat
build_linux.sh
```
