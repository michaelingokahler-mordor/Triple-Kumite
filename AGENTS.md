# Spieltexte

- Pflege jeden neuen oder geänderten Spieltext auf Deutsch und Englisch in `localization/game.csv` (UTF-8). Verwende im Code einen stabilen Übersetzungsschlüssel und löse ihn bei der Anzeige mit `tr()` auf. Importiere nach Textänderungen den Katalog neu und nimm die erzeugten `.translation`-Dateien in dieselbe Änderung auf.
- Hinterlege vollständige Sätze für Hinweise und Meldungen. Halte Platzhalter und ihre Typen in allen Übersetzungen konsistent. Interne Kennungen für Länder, Kampfstile und Spielzustände bleiben sprachunabhängig.
- Ergänze für eine weitere Sprache eine Spalte mit dem Godot-Sprachcode und trage bei `LANGUAGE_NAME` den Namen in dieser Sprache ein. Importiere den Katalog in Godot und registriere die erzeugte `.translation`-Datei unter **Project Settings → Localization → Translations**. Die registrierte Sprache erscheint automatisch im Sprachmenü.
- Prüfe die geänderten Ansichten in beiden Sprachen und führe `godot --headless --path . --script res://tests/smoke.gd` aus.
