# International Kumite

Spielbarer Windows-Prototyp mit Godot 4.5.1. Starte `build/International-Kumite-0.9.5.exe`. F11 wechselt zwischen Vollbild und Fenster.

Über **Spielen** öffnest du das Modusmenü mit Turnier, Training und Spielerprofilen. Unter **Einstellungen** auf dem Titelbildschirm kannst du Lautstärke, Sound, Fenstermodus und Sprache ändern oder die Übersicht **Steuerung** öffnen. Beim ersten Start ist Englisch voreingestellt. Das Spiel speichert die gewählte Sprache sofort.

## Spielerprofile

Unter **Spielen → Spielerprofile** legst du mit einem Namen ein lokales Profil an. Der erste Spielplatz verwendet dieses Profil auch im Training. In der Kämpferwahl kannst du für jeden menschlichen Spielplatz ein eigenes Profil anlegen oder auswählen. Links und rechts blättern durch die Namen. Mit **Gast** kannst du sofort mitspielen.

Ein Profil speichert den gewählten Kampfstil und die persönlichen Bestzeiten der vier Zeitdisziplinen. Vorhandene Bestzeiten aus früheren Versionen findest du bei der ersten Übernahme unter **Frühere Bestzeiten**. Gastspiele schreiben keine persönlichen Rekorde.

**Profil exportieren** sichert das ausgewählte Profil als JSON-Datei. Mit **Profil importieren** kannst du es auf einem anderen Gerät oder in der Windows-Version übernehmen. Beim erneuten Import desselben Profils zählt für jede Disziplin die bessere Zeit. Im Browser liegt das Profil im lokalen Websitespeicher. Sichere es vor dem Löschen der Browserdaten als Datei.

## Turnier

Die Turnierroute beginnt im Küstendojo in Japan und führt über den Kasbah-Hof in Marokko an die Praia Vermelha in Rio de Janeiro. Nach dem Kampf auf dem Holzsteg gegenüber dem Wat Arun in Bangkok folgt der verschneite Gyeongbokgung-Palasthof in Seoul. Die sechste Station ist die Cour Napoléon vor der Glaspyramide des Louvre in Paris. Von dort geht es zur siebten Station auf Java, dem Tempel von Borobudur. Das Finale in China findet auf der Großen Mauer bei Jinshanling statt. Beim Einblenden eines neuen Kampforts ruft der Ringansager einmal den englischen Ländernamen. Danach erscheint „Kämpfen!“ und die erste Runde beginnt.

Alle drei Kämpfer bestreiten drei Runden. Jeder getroffene Gegner zählt einen Trefferpunkt. Trifft ein Doppelkick beide Gegner, bringt er zwei Trefferpunkte. Für die Platzierung zählen zuerst die Rundensiege, bei Gleichstand die Trefferpunkte aus allen drei Runden. Sind auch diese gleich, entscheidet der nächste eindeutige Treffer im Stechen. Bei einem Dreiergleichstand verlässt der Erstplatzierte die Matte. Die beiden übrigen kämpfen um Platz zwei, wenn mindestens einer von ihnen ein Mensch ist. Bei Gleichstand zwischen zwei Computergegnern entscheidet die ursprüngliche Platzreihenfolge.

Platz drei scheidet aus. Ein menschlicher Zweitplatzierter darf in den **Hof der drei Tore**. Spring über die Pfähle, rolle am Pendelbalken vorbei und ducke dich unter dem Arm der Holzpuppe hindurch. Du hast beliebig viel Zeit. Der erste Fehler schickt dich zum Eingang zurück, der zweite beendet deinen Turnierlauf.

Ein Seitentritt gegen den Gong eröffnet das **Rematch** gegen den Erstplatzierten. Beide starten bei null. Bei sechs Trefferpunkten oder nach Ablauf der Kampfzeit entscheidet die Rundenwertung. Bei vollständigem Gleichstand gewinnt der nächste eindeutige Treffer. Wer das Duell gewinnt, reist ins nächste Land. Ohne Rematch gewinnt der Erstplatzierte direkt. Dieselben Regeln entscheiden in China über den Turniertitel.

Die lokale Besetzung wählst du vor dem Start. Eine Tastatur kann genau einen Platz übernehmen. Mit zwei Gamepads und Tastatur können drei Personen spielen. Bis zu drei Gamepads ohne Tastatur sind ebenfalls möglich. Freie Plätze übernimmt die CPU.

In der Kämpferwahl blätterst du mit Links/Rechts oder einem Klick durch die acht Stile in Turnierreihenfolge. Zur Wahl stehen Karate aus Japan, Kickboxen aus Marokko, Capoeira aus Brasilien, Muay Thai aus Thailand, Taekwondo aus Südkorea, Savate aus Frankreich, Pencak Silat aus Indonesien und Wushu (Changquan) aus China. Jeder menschliche Spieler wählt seinen Stil und behält ihn beim Weiterkommen. Die Plätze tragen Weiß, Rot und Blau. Die CPU-Gegner treten im Stil der jeweiligen Arena an. Die Wahl im Hauptmenü gilt auch für das Training.

| Gamepad | Aktion |
| --- | --- |
| Linker Stick oder Steuerkreuz | Gehen und ducken |
| A oder RB | Schlag |
| B oder RT | Tritt |
| X oder LT | Sprung oder Rolle |
| LB | Auf der Stelle umdrehen |
| Start | Pause |
| Y | Sonderaktion des Kampfstils |

Unter **Einstellungen → Steuerung → Tasten ändern** wählst du oben den Spielerplatz. Wähle eine Aktion und drücke die gewünschte Taste am Gamepad. Auch Schultertasten, Trigger und die Sticktasten L3 und R3 lassen sich belegen. Eine bereits belegte Taste tauscht mit der bisherigen Taste der gewählten Aktion. Die Belegung wird für diesen Spielerplatz gespeichert und gilt auch im Stechen und Rematch. Im Einzeltraining gilt die Belegung von Spieler 1. Start oder Esc bricht die Eingabe ab. Im Menü bestätigen weiterhin A und Enter, mit B oder Esc gehst du zurück.

Vorne und hinten beziehen sich auf die Blickrichtung. Wähle die Richtung und tippe eine Aktionstaste an. Eine angenommene Bewegung läuft auch nach dem Loslassen zu Ende. Gehaltene Tasten wiederholen keine Attacke. In der Stick-Neutralstellung lösen A, B und X sowie ihre Schulter-/Trigger-Alternativen keine Bewegung aus.

| Stickrichtung | A / RB | B / RT | X / LT |
| --- | --- | --- | --- |
| Neutral | keine Aktion | keine Aktion | keine Aktion |
| Oben | Kopfstoß | hoher Tritt | Sprung auf der Stelle |
| Vorne oben | Schlag zum Kopf | hoher Tritt | Split / Doppelkick |
| Vorne | Fauststoß | Bauchtritt | Sprungtritt nach vorne |
| Vorne unten | geduckter Fauststoß | Schienbeintritt | Vorwärtsrolle |
| Unten | geduckter Fauststoß | Fußfeger | Sprung auf der Stelle |
| Hinten unten | geduckter Fauststoß mit Drehung | Rückwärtsfeger mit Drehung | Rückwärtsrolle |
| Hinten | Fauststoß mit Drehung | Tritt mit Drehung | Rückwärtssalto |
| Hinten oben | Fauststoß mit Drehung | Tritt mit Drehung | Split / Doppelkick |

Die Bodenrollen bewegen die Figur geduckt über den Boden. Hohe Fauststöße gehen darüber hinweg, Fußfeger können treffen. LT und RT lösen ab 55 Prozent aus und werden unter 35 Prozent erneut scharf. Ein kurzer Folgebefehl in den letzten 100 ms einer Bewegung wird gespeichert.

Die Standardtasten sind WASD für die Richtungen, F für die zweite Kampfbelegung, E zum Umdrehen und H für die Hilfe. Unter **Einstellungen → Steuerung → Tastatur → Tasten ändern** wählst du eine Aktion und drückst die neue Taste. Ist sie bereits belegt, tauschen die beiden Aktionen ihre Tasten. Das Spiel speichert die Änderung sofort. Mit **Standardbelegung** stellst du die ursprünglichen Tasten wieder her. Y ist für Spezialaktionen reserviert.

## Training

Vier einzeln anwählbare Zeitdisziplinen steigern Tempo und Wurffrequenz. Die längste Überlebenszeit jeder Disziplin wird lokal gespeichert und im Trainingsmenü angezeigt. Der Zweikampf verwendet die normalen Kampfregeln.

1. **Fässer** rollen von links in die Arena. Oben + X/LT springt darüber, unten + B/RT löst einen Fußfeger aus.
2. **Pfeile** kommen vom Bogenschützen links. Duck dich mit dem Stick nach unten unter hohen Pfeilen und überspringe tiefe mit oben + X/LT.
3. **Teller** fliegen in drei Höhen. Oben + A/RB schlägt hoch, vorne + B/RT trifft die Mitte und unten + B/RT die tiefe Bahn. Der Kämpfer beginnt nach links gewandt.
4. **Granaten** rollen mit brennender Zündschnur heran. Tritt sie mit unten oder vorne + B/RT aus der Nähe weg, bevor sie explodieren.
5. **Zweikampf** ist ein klassischer Einzelkampf gegen die CPU.
6. **Bälle abwehren** trainiert sechs Anflugbahnen. Richte den Schild mit deinen Richtungstasten, den freien Pfeiltasten oder dem Gamepad aus.
7. **Glockenparcours** führt direkt in den Hof der drei Tore. Übe die Pfahlsprünge, die Rolle am Pendelbalken und den Seitentritt gegen den Gong. Am Ende kannst du den Parcours wiederholen oder zum Training zurückkehren.

## Godot-Projekt

Für neue Arenen gelten die [Gestaltungsregeln für HD-Hintergründe](docs/hd-arenahintergruende.md).

```powershell
godot --headless --path . --import
godot --headless --path . --script res://tests/smoke.gd
godot --headless --path . --script res://tests/gamepad.gd
godot --path . --script res://tests/ball_render.gd
godot --headless --path . --export-release "Windows x64"
```

Der Spielbereich hat 640 × 360 logische Einheiten. Japan und Marokko verwenden Hintergründe mit 640 × 360 Pixeln. Japan nutzt einen Wasserloop aus 24 Bildern. Der Kasbah-Hof wurde mit ImageGen erzeugt. Die Arenen in Rio, Bangkok, Seoul, Paris, auf Java und an der Großen Mauer verwenden Hintergründe mit 1920 × 1080 Pixeln. In Rio läuft eine kleine Welle über den nassen Sand und zieht sich wieder zurück. In Bangkok bewegt sich die goldene Spiegelung des Wat Arun auf dem Chao Phraya. In Seoul trägt jedes der beiden roten Turnierbanner die Aufschrift 서울 (Seoul). Die Tücher schwingen leicht im Wind. Das rechte folgt dem linken mit einer halben Sekunde Verzögerung. In Paris zieht eine Wolkenspiegelung über die linke Glasfläche der Pyramide. In einer Pfütze auf dem Hof kräuselt sich gelegentlich das Spiegelbild der Fassade. In Borobudur zieht der Morgennebel zwischen den bewaldeten Hügeln hinter den Stupas hindurch.

Das Titelbild stammt von ImageGen. Die Karate-Sprites stammen von Runway. Die sieben weiteren Stile wurden mit ImageGen anhand der freigegebenen Figurenentwürfe und der vorhandenen Posen gestaltet. Die beiliegenden OFL-Dateien gehören zu Barlow Condensed und IBM Plex. Für 서울 enthält Kumite Hangul die beiden Silben aus IBM Plex Sans KR Medium. Dafür gilt dieselbe [OFL-Lizenz](assets/IBMPlexMono-OFL.txt) wie für IBM Plex Mono.
