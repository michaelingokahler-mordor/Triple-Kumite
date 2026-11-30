# HD-Hintergründe für International Kumite

Für eine neue HD-Arena ist **1920 × 1080 Pixel (16:9) als PNG** das Zielformat. Die Spiellogik verwendet 640 × 360 Einheiten. Das Hintergrundbild behält beim Einbau seine volle Auflösung. So können Fels, Laub, Mauerwerk und Wasser feiner gezeichnet sein als die Kämpfer. Die freigegebene [Strandarena in Rio](../assets/arena-rio.png) ist die HD-Referenz.

## Schauplatz und Bildstil

- **Ortsvorlage wählen.** Bei einem realen Schauplatz gibt ein Hauptfoto den Blickwinkel, die Silhouette des Wahrzeichens und den Verlauf des Horizonts vor. Weitere Fotos helfen bei Material, Licht und Farbe. In Rio machen die steile rechte Flanke des Zuckerhuts und der bewaldete Hang, der in die offene Bucht ausläuft, den Ort erkennbar.
- **Stilvorlagen gezielt einsetzen.** [Japan](../assets/arena.png) zeigt, wie ein klares Hauptmotiv und gestaffelte Landschaftsebenen Tiefe erzeugen. [Marokko](../assets/arena-morocco.png) zeigt, wie sich Materialien durch kleine, scharf begrenzte Pixelflächen unterscheiden. Beim Generieren ausdrücklich angeben, welches Bild das Motiv und welches die Pixelzeichnung vorgibt. So landen keine Kasbah-Bögen an einem brasilianischen Strand.
- **Details verteilen.** Am Wahrzeichen dürfen Lichtkanten, Risse und Schatten deutlich sein. Entfernte Hügel erhalten weniger Kontrast. Für große freie Himmelsflächen einen feinen Farbverlauf anlegen und in voller Größe auf horizontale Streifen oder sichtbare Schachbrettmuster prüfen.

## Ausschnitt und Kampffläche

Die Kamera blickt seitlich auf den Kampf. Der Boden trägt die Kämpfer über die gesamte Bildbreite. Seine Textur bleibt ruhig genug, dass Füße, Bodenrollen und die Konturen aller drei Gi-Farben lesbar sind. In Rio reicht dafür trockener Sand bis zum unteren Bildrand. Zuschauer, Schirme und Boote aus dem Ortsfoto entfallen. Kämpfer, Punkteanzeige und Beschriftung zeichnet das Spiel separat.

Die folgenden Maße beziehen sich auf die obere Bildkante.

| Element im Spiel | Logische Y-Koordinate | Y-Koordinate in Full HD |
| --- | ---: | ---: |
| Punktekarten und Uhr | Oberkante 13, Unterkante 56 | Oberkante 39, Unterkante 168 px |
| Standlinie der Kämpfer | 310 | 930 px |
| Beginn der unteren Steuerungsleiste | 339 | 1017 px |

Das Wahrzeichen so platzieren, dass seine charakteristische Kontur unter den Punktekarten frei sichtbar ist. Im freigegebenen Rio-Ausschnitt liegen rund **123 Pixel Himmel** zwischen Anzeige und Gipfel. Dieser Abstand ist ein Beispiel für die Bildwirkung. Die aktuellen Spielmaße stehen in [arena_view.gd](../scripts/arena_view.gd).

## Vom Entwurf zur spielbaren Arena

1. **Standbild beurteilen.** Zuerst das reine Hintergrundbild und eine Full-HD-Aufnahme aus Godot mit echter Punkteanzeige und allen drei Kämpfern zeigen. Die Standlinie links, in der Mitte und rechts prüfen. Den Bildausschnitt bei Bedarf jetzt korrigieren.
2. **Freigegebenes Bild einbauen.** Das freigegebene PNG unter `assets/` übernehmen und der Station in [campaign.gd](../scripts/campaign.gd) zuordnen.
3. **Bewegung bei Bedarf ergänzen.** Den betroffenen Bildbereich aus dem fertigen Standbild ableiten. In Rio läuft nur der schmale Schaumsaum zeitlich leicht versetzt über den nassen Sand und zieht sich zurück. Der [Brandungs-Shader](../assets/rio_surf.gdshader) wiederholt die Bewegung nach sechs Sekunden. Japan nutzt für seine Wasserreflexionen einen [Bildatlas](../assets/arena-ripples.png).
4. **Animation im Spiel ansehen.** Einen vollständigen Umlauf einschließlich Übergang zum Anfang und einen kurzen Ausschnitt aus dem laufenden Kampf prüfen. An der Uferlinie soll die Bewegung sichtbar sein, während Himmel, Wahrzeichen und die Standfläche der Kämpfer ruhig bleiben.
