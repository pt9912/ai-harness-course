# Team-Sim — Replay für Nebenläufigkeits-Szenarien

**Was das ist.** Ein Replay-Harness nach der Bauform von Modul 12, dessen
„Fälle" keine Modell-Läufe sind, sondern **Nebenläufigkeits-Szenarien**: Je
Szenario eine frische Team-Topologie (bare `origin.git` + zwei Clones), Aktionen
als `alice`/`bob`, und eine **vorab notierte Erwartung als Verhalten** — laut,
still oder Gate-Befund. Auch die stillen Ausgänge sind Erwartungen: s02/s03
*sollen* still verlaufen, sonst hätte die Lehre die Falle falsch beschrieben.

**Drei Gegenstände, sauber getrennt.** s01–s11 proben den **gelehrten**
Korpus. **s19 probt eine Operation und ihren Sensor** — die ersten Szenarien
hier, die *keine* Nebenläufigkeit prüfen; die Topologie bleibt trotzdem, sie
kostet nichts und hält die Bauform gleich (Entwurf:
`docs/zeitdokument-archiv.md`). s12–s18 proben einen **Entwurf**: die Verzeichnisform des
Beobachtungs-Registers aus `docs/steering-loop-team.md` (Diskussionsstand,
nicht normativ) gegen die sieben Fälle, die dort unter §Nächster belastbarer
Schritt stehen. Der Seed trägt weiter die flache `observations.md` aus
Modul 6; die Verzeichnisform legen die Szenarien selbst an.

**Konsument:** wer die SOLL-Stufe *geprobt* der Team-Frage herstellt oder
wiederholt (`docs/team.md` §SOLL). **Kein Gate:** läuft auf Anlass
(`bash run.sh`), steht nicht in `make check` und wird nirgends als Sensor
behauptet.

**Abbruch-Grenze:** Alle Verdikte einer Gruppe liegen in einer Funktion; ein
gescheiterter `schritt` beendet sie. Die folgenden Verdikte laufen dann nicht
und stehen weder in der Konsole noch in `ergebnis.tsv` — sichtbar ist eine
`KAPUTT`-Zeile mit der Gruppen-Kennung, nicht mit dem Verdikt. Nichts prüft die
Soll-Zahl je Gruppe gegen `manifest.yaml`; wer einen Lauf beurteilt, liest
deshalb die Gesamtzahl mit.

**Standort-Grenze:** `run.sh` liest den d-check-Digest aus dem Repo-Makefile
(eine Quelle, kein zweiter Pin) und bricht außerhalb des Kurs-Repos
fail-closed ab — eine Kopie ohne Repo liefe sonst halb: Git-Szenarien grün,
Docker-Szenarien kryptisch rot.

**Aufruf.** `bash run.sh` läuft alle Gruppen, `bash run.sh s04 s06` nur
diese (Gruppen-Kennung = Präfix der Verdikte, siehe `manifest.yaml`).
`SIM_WORK=<dir>` setzt das Arbeitsverzeichnis (sonst `mktemp`, bleibt
liegen), `SIM_CLEAN=1` räumt es nach dem Lauf weg. Jeder Lauf schreibt
`$WORK/ergebnis.tsv`: ein Kopf mit Datum, Image-Digest, Repo-Stand und
Seed-Hash, dann je Verdikt Szenario · erwartet · beobachtet · `PASS`/`FAIL`/
`KAPUTT` — `KAPUTT` heißt: ein Vorbedingungs-Schritt (Commit, Push, `git mv`)
ist gescheitert, das Verdikt wurde nie gefällt; das ist kein `FAIL`, sondern
ein kaputter Lauf. Befund-Erwartungen prüfen Code **und** Ziel
(`wave-drift` auf `wave-5`, nicht irgendwo) — ein Code allein wäre auch bei
falscher Ursache „bestanden".

**Warum Clones statt Worktrees:** Worktrees teilen ein `.git` und verbieten
denselben Branch zweimal — sie modellieren *einen* Entwickler. Die
Team-Topologie ist geteilter Remote plus lokale Sichten; erst damit ist „was in
einem offenen PR liegt, ist für andere nicht da" real. Die Ausnahme ist s34: Dort
ist der eine Entwickler mit mehreren Läufen der Gegenstand, und die Worktrees
entstehen auf alices Klon.

## Die Szenarien und ihre Läufe

| Datum | d-check | Ergebnis (`ergebnis`-Feld aus `manifest.yaml`) | Was |
|---|---|---|---|
| 2026-08-16 | `v0.59.0` | 9 PASS, 0 FAIL | erster Lauf |
| 2026-08-21 | `v0.59.0` | 11 PASS, 0 FAIL | erweitert um s04c–d |
| 2026-08-22 | `v0.62.0` | 16 PASS, 0 FAIL | erweitert um s04e–i |
| 2026-08-22 | `v0.62.0` | 16 PASS, 0 FAIL, 0 KAPUTT | Form Welle 87 — Auswahl, `ergebnis.tsv`, Schritt-Wächter, Befund gezielt |
| 2026-08-22 | `v0.62.0` | 23 PASS, 0 FAIL, 0 KAPUTT | erweitert Welle 88 um s08–s11 |
| 2026-08-23 | `v0.63.0` | 23 PASS, 0 FAIL, 0 KAPUTT | nachgeprüft |
| 2026-08-31 | `v0.67.0` | 36 PASS, 0 FAIL, 0 KAPUTT | erweitert um s12–s18 |
| 2026-08-31 | `v0.71.1` | 36 PASS, 0 FAIL, 0 KAPUTT | nachgefahren, gedrehte Erwartungen s15b/s16c |
| 2026-08-31 | `v0.71.1` | 46 PASS, 0 FAIL, 0 KAPUTT | erweitert um s19 |
| 2026-09-06 | `v0.74.1` | 52 PASS, 0 FAIL, 0 KAPUTT | erweitert um s20 |
| 2026-09-06 | `v0.74.1` | 54 PASS, 0 FAIL, 0 KAPUTT | erweitert um s21 |
| 2026-09-06 | `v0.74.1` | 58 PASS, 0 FAIL, 0 KAPUTT | erweitert um s22 |
| 2026-09-08 | `v0.74.1` | 63 PASS, 0 FAIL, 0 KAPUTT | erweitert um s23 |
| 2026-09-08 | `v0.74.1` | 72 PASS, 0 FAIL, 0 KAPUTT | erweitert um s24 |
| 2026-09-16 | `v0.74.1` | 76 PASS, 0 FAIL, 0 KAPUTT | erweitert um s25 |
| 2026-09-24 | `v0.74.1` | 80 PASS, 0 FAIL, 0 KAPUTT | erweitert um s26 |
| 2026-09-24 | `v0.77.0` | 80 PASS, 0 FAIL, 0 KAPUTT | nachgefahren, Pin-Bump v0.74.1 → v0.77.0 |
| 2026-09-25 | `v0.77.0` | 84 PASS, 0 FAIL, 0 KAPUTT | erweitert um s27 |
| 2026-09-27 | `v0.78.0` | 89 PASS, 0 FAIL, 0 KAPUTT | erweitert um s28 |
| 2026-09-27 | `v0.78.0` | 91 PASS, 0 FAIL, 0 KAPUTT | erweitert um s29 — nachgetragen mit Welle 159 aus dem CHANGELOG-Eintrag von Welle 148, kein archiviertes `ergebnis.tsv` |
| 2026-10-06 | `v0.82.0` | 91 PASS, 0 FAIL, 0 KAPUTT | nachgefahren, Pin-Bump v0.78.0 → v0.82.0 |
| 2026-10-06 | `v0.82.0` | 96 PASS, 0 FAIL, 0 KAPUTT | erweitert um s30 |
| 2026-10-07 | `v0.83.0` | 96 PASS, 0 FAIL, 0 KAPUTT | nachgefahren, Pin-Bump v0.82.0 → v0.83.0 |
| 2026-10-07 | `v0.83.0` | 97 PASS, 0 FAIL, 0 KAPUTT | erweitert um s30f |
| 2026-10-09 | `v0.85.0` | 97 PASS, 0 FAIL, 0 KAPUTT | nachgefahren, Pin-Bump v0.83.0 → v0.85.0 |
| 2026-10-10 | `v0.86.1` | 97 PASS, 0 FAIL, 0 KAPUTT | nachgefahren, Pin-Bump v0.85.0 → v0.86.1 |
| 2026-10-10 | `v0.86.1` | 109 PASS, 0 FAIL, 0 KAPUTT | erweitert um s31 |
| 2026-11-19 | `v0.91.0` | 109 PASS, 0 FAIL, 0 KAPUTT | nachgefahren, Pin-Bump v0.86.1 → v0.91.0 |
| 2026-11-22 | `v0.91.0` | 109 PASS, 0 FAIL, 0 KAPUTT | nachgefahren, Umbenennung `welle-` → `wave-` (Welle 165); Verdikte gleich, nach Namensersetzung identisch |
| 2026-11-22 | `v0.91.0` | 111 PASS, 0 FAIL, 0 KAPUTT | erweitert um s32 |
| 2026-11-22 | `v0.91.0` | 112 PASS, 0 FAIL, 0 KAPUTT | erweitert um s32c (Review zu Welle 165) |
| 2026-11-22 | `v0.91.0` | 116 PASS, 0 FAIL, 0 KAPUTT | erweitert um s33 (Welle 166) |
| 2026-11-23 | `v0.91.0` | 118 PASS, 0 FAIL, 0 KAPUTT | erweitert um s33e, s33f; s33d mit Vorbedingung und lauter Kontrolle (Review zu Welle 166) |
| 2026-11-23 | `v0.92.0` | 118 PASS, 0 FAIL, 0 KAPUTT | nachgefahren, Pin-Bump v0.91.0 → v0.92.0; alle Verdikte unverändert |
| 2026-11-23 | `v0.92.0` | 122 PASS, 0 FAIL, 0 KAPUTT | erweitert um s34 (Welle 167) |
| 2026-11-23 | `v0.92.0` | 126 PASS, 0 FAIL, 0 KAPUTT | erweitert um s34e–h, Lage des Arbeitsbaums (Welle 167) |
| 2026-12-15 | `v0.92.0` | 130 PASS, 0 FAIL, 0 KAPUTT | erweitert um s35a–d, Report-Stub bei bleibendem Verweis (Welle 172); s19 unverändert grün |

Kennungen sind stabil — Kursmodule zitieren sie —, die Reihenfolge ist die des
Runners, nach Aussage gruppiert: Singleton gegen Bijektion (s04a b e f i), der
Handbuch-Fall (s04g h), die Marker-Hälfte (s04c d).

| # | Szenario | Erwartung | beobachtet |
|---|---|---|---|
| s01 | Doppel-Anspruch: beide `git mv` denselben Slice auf `main` | zweiter Push non-fast-forward **abgelehnt** | ✓ laut, vor der Arbeit |
| s01b | nach dem Pull: Anspruch sichtbar oder Konflikt | sichtbar/Konflikt | ✓ add/add-Konflikt, laut |
| s02 | gleiche Slice-Nummer, zwei Titel, zwei Branches | Merge **still**, beide Dateien | ✓ exakt wie §Vergabe lehrt |
| s03 | Register: A erhöht Zeile, B legt neue fürs selbe Phänomen an | Merge **still**, Beobachtung halbiert | ✓ — **mit Befund, siehe unten** |
| s04a | zwei offene Wellen, flach + Liste | `planning` grün | ✓ Offene-Wellen-Modell trägt |
| s04b | dazu `waves.dir` aktiviert | **`wave-drift`** | ✓ Singleton-Semantik gemessen |
| s04e | wie s04b, aber `waves.mode: many` (d-check v0.62.0) | `planning` grün | ✓ Bijektion statt Singleton — der CR dieses Repos, geliefert |
| s04f | dazu eine dritte Welle flach **ohne** Zeiger | **`wave-drift`** | ✓ die Bijektion beißt; `many` ist kein stilles Grün |
| s04i | stattdessen ein Zeiger **ohne** Datei | **`wave-drift`** | ✓ die Bijektion beißt in beide Richtungen |
| s04g | **eine** Welle eröffnet (Zeiger) und nichts beansprucht (Marker), `waves` im Default `one` | **`wave-drift`** | ✓ der Handbuch-Fall: Singleton hält den Block gegen genau eine Datei |
| s04h | derselbe Zustand, `mode: many` | `planning` grün | ✓ der Marker geht in die Bijektion nicht ein |
| s04c | Wellen offen **und** nichts beansprucht: Ruhe-Marker *neben* der Liste | `planning` grün | ✓ der Leer-Anspruch-Fall ist legitim |
| s04d | Gegenprobe: Marker weg, `in-progress/` weiter leer | **`planning-drift`** | ✓ die Äquivalenz hält in beide Richtungen |
| s05 | zwei `MR`s parallel | Dateien still, Index-Zeile **laut** | ✓ Hybrid-These bestätigt |
| s06 | `pre-receive`-Hook schützt `main` | TA-7-Anspruch **scheitert** | ✓ Branch-Protection-Reibung real |
| s07 | Sichtung, während Erhöhung im offenen PR liegt | liest den **gemergten** Stand | ✓ „so alt wie der letzte Merge" |
| s08a | Welle auf `main` geschlossen — Register-Zeile, aber keine Ergebnisnotiz (`waves`, `many`) | **`wave-results-missing`** | ✓ die schlampige Closure ist laut |
| s08b | dieselbe Closure sauber (Notiz liegt) — der Slice der Welle ist weiter beansprucht, in `in-progress/` und in bobs offenem PR | **still** (0 Befunde) | ✓ Closure-Prozedur Schritt 1 ist Prozedur, kein Sensor |
| s09 | `slice-002` im Wellen-Plan vorvergeben ohne Datei; bob vergibt die Nummer im PR anders | **still** | ✓ „den PR-Rest fängt das Schema nicht" — gemessen |
| s10a | beide setzen `Verantwortlich:` desselben Slice in zwei PRs | Merge-Konflikt, **laut** | ✓ das Feld streitet, wenn beide es anfassen |
| s10b | bob setzt sich als Inhaber, alice ändert nur den Rumpf | **still**, Inhaber = bob | ✓ Übernahme ohne Gegenwehr bleibt unbemerkt |
| s11a | Geschichte-Zeile einer Accepted-ADR per PR gelandet, `vcs` auf der Range | 0 Befunde | ✓ `exclude-sections` trägt |
| s11b | Entscheidung derselben ADR per PR gelandet | **`core-drift-vcs`** | ✓ `doc-immutable` sieht den Kern auch durch den Merge |
| s12 | zwei Belege derselben BEO aus zwei PRs (Verzeichnisform) | Merge glatt, abgeleiteter Zähler 3 | ✓ getrennte Dateien addieren sich ohne Zutun |
| s13 | derselbe Namespace/Slug in zwei PRs neu angelegt | add/add-Konflikt auf `observation.md` | ✓ der Pfad **ist** die Kennung, und er streitet |
| s14a | 1× auf `main`, beide Branches legen je einen Beleg nach | beide lokal 2× | ✓ die Schwelle ist auf keinem Branch sichtbar |
| s14b | ihr Merge-Stand: 3 Belege, `Zustand: offen` ohne Ausgang | **still** | ✓ kein Sensor hält die Schwelle — der Anlass des CR, gemessen |
| s15a | Slug-Verzeichnis umbenannt, Inhalt unverändert, `--staged` | **`core-drift-vcs`** (alter Pfad) | ✓ der lokale Hook sieht den Rename |
| s15b | **derselbe** Rename, committet, `--range` | **`core-drift-vcs`** (alter Pfad) | ✓ seit dem Fix in v0.71.1; unter v0.67.0 war hier **still** — siehe unten |
| s15c | Namespace umbenannt **und** umformuliert, `--range` | **`core-drift-vcs`** (alter Pfad) | ✓ ohne Rename-Ähnlichkeit greift die Delete-Hälfte |
| s16a | bestehenden Beleg geändert | **`core-drift-vcs`** | ✓ append-only hält, solange der Pfad bleibt |
| s16b | bestehenden Beleg gelöscht | **`core-drift-vcs`** | ✓ dieselbe Hälfte, andere Richtung |
| s16c | Beleg auf eine **andere Slice-Kennung** umbenannt, `--range` | **`core-drift-vcs`**, Zähler bleibt 2 | ✓ die schärfste Deckung: der Beleg kann den Slice nicht mehr still wechseln |
| s17 | dasselbe Phänomen unter zwei Slugs | **still** | ✓ die bewusst menschliche Grenze, gemessen statt behauptet |
| s18a | Alias-Gruppe: Beleg unterm Alias, Slice-Kennung doppelt, eine Invalidierung | **still** | ✓ alle Eingaben der Ableitung liegen vor, niemand liest sie |
| s18b | Alias-Zyklus A → B → A | **still** | ✓ die Kette hat keinen Leser |
| s19a | Archivierungs-Lauf über eine geschlossene Welle | 6 Volltexte im Zip, 4 Stubs | ✓ Reviews ohne bleibenden Verweis bekommen keinen Stub (mit Verweis: s35); die Probe prüft zusätzlich, dass in `docs/reviews/` nichts liegen bleibt |
| s19b | Trefferzeilen vorher/nachher **und** die vier Stubs stehen | fallen, Stubs da | ✓ 17 → 5; die zweite Hälfte kam aus einer Mutationsprobe |
| s19c | Slice **ohne** Wellen-Zugehörigkeit | `Welle:` bleibt `ohne Welle`, `Archiviert mit:` nennt die einsammelnde | ✓ zwei Tatsachen, zwei Felder |
| s19d | beide Verweis-Formen nach dem Umzug | 0 Befunde | ✓ — **erst nach einer Reparatur, siehe unten** |
| s19e | Gegenprobe: ohne Verweis-Nachzug | **`target-missing`** | ✓ die Zusage ist belegt, nicht behauptet |
| s19f | nicht gekürzter Slice im Wellen-Verzeichnis | **`section-pattern-missing`** | ✓ der Deckungs-Sensor beißt, mit `structure` allein |
| s19g | Slice der **offenen** Welle | nicht eingesammelt, liegt flach, 0 Meldungen | ✓ prüft die **Auswahl** der Operation — rot, sobald sie zu viel greift |
| s19i | Welle-Stub trägt seine **eigene** Form | Zeiger auf die Ergebnisnotiz + Vorgangszahl | ✓ nachgetragen: die Probe schrieb erst beide Stub-Formen gleich |
| s19j | Marker da, aber **nicht gekürzt** | **`section-forbidden`** | ✓ die zweite Sensor-Bedingung: ein Stub trägt keine H2 |
| s19h | Rückgriff im `--depth 1`-Klon | Archiv liefert, `git show` scheitert | ✓ die Grenze des Entwurfs, gemessen |
| s20a | Sensor-Datei entfernt, Index-Zeile bleibt | **`target-missing`** | ✓ die Zusage der Regel, gemessen statt behauptet |
| s20b | Sensor-Datei ohne Index-Zeile (Waise) | **still** | ✓ erstes benanntes Loch — wäre es laut, wäre die Grenz-Aussage falsch |
| s20c | Index-Zeile auf die falsche, aber existierende Datei | **still** | ✓ zweites benanntes Loch |
| s20d | Retirierung sauber: Zeile **und** Datei weg | grün | ✓ „ein retiriertes Gate ist weg" kostet nichts |
| s20e | Zeitdokument nennt `make <target>` als Token, Gate retiriert | **still** | ✓ der Report bleibt grün |
| s20f | lebendes Artefakt verlinkt den Pfad, Gate retiriert | **`target-missing`** | ✓ das Paar zu s20e: der Bruch ist das gewollte Signal |
| s21a | Report **verlinkt** eine Baseline-Stelle, Tag springt | **`target-missing`** | ✓ im eingefrorenen Artefakt, das niemand mehr anfassen darf |
| s21b | Token-Form still, **während die Link-Form im selben Lauf laut ist** | **still** | ✓ die Link-Hälfte der Regel, gemessen; die Tag-Hälfte prüft kein Sensor — ein Token bleibt ein Token |
| s22a | Anforderung ohne jeden Verweis, `--require-complete` | **Exit 1**, Status-Zelle WAISE | ✓ die zweite Richtung beißt |
| s22b | **nur** eine ADR nennt sie | **Exit 1** — ADR in der Zeile, Status bleibt WAISE | ✓ die Setzung des Kurses, gemessen am Konventions-Default: eine ADR begründet, sie verpflichtet nicht |
| s22c | ein **Slice** nennt sie | Exit 0, keine WAISE-Zelle | ✓ erst die als entlastend deklarierte Quelle zählt |
| s22d | Bericht **ohne** Schalter, dieselbe Waise | Exit 0 trotz WAISE-Zelle | ✓ urteilsfrei — der Bericht listet, er gatet nicht |
| s23a | Phantom-Target **im Gate-Index** (`harness/README.md`) | **`gate-phantom`** auf genau dieser Datei | ✓ Datei, Ziel und Code in einer Zeile gepinnt — ein Phantom anderswo trägt das Verdikt nicht |
| s23b | Target in einer Briefing-Tabelle, nicht im Index | **`gate-undocumented`** | ✓ unterscheidend: derselbe Lauf urteilt unter Briefing-Autorität über andere Targets und über dieses nicht |
| s23c | Aufruf-Argument in der **Code-Span** (`make verify-slice SLICE=<id>`) | **`gate-undocumented`** | ✓ die Zeile zählt als nicht vorhanden; der Befund zeigt aufs `Makefile`, nicht auf die Zelle |
| s23e | **verlinkte** Code-Span im selben Lauf | **still** | ✓ das Paar zu s23c: der Link schadet nicht, das Argument schon — der laute Gegenpol ist am Ziel festgemacht |
| s23d | Ziel-Zustand: nackte Namen, Nicht-Gate in der zweiten Tabelle | **still** | ✓ Stille bei **nachweislich scharfem** Sensor; die Vorbedingungen binden die Tabellen-Zugehörigkeit und die reale Regel, nicht die Textpräsenz |
| s24a | dieselbe Slice-Nummer, beide in §4 **derselben** Welle-Datei, benachbart | Merge-Konflikt, **laut** | ✓ der Rückfall der Zuteilungs-Form greift, wenn jemand daneben vergibt |
| s24b | dieselbe Nummer als **je eigene** Slice-Datei | **still**, beide Dateien | ✓ der Gegenpol: ohne Vorabvergabe gibt es keinen lauten Ausgang |
| s24c | dieselbe Nummer, dieselbe Datei, **weit auseinander** | **still**, Nummer steht zweimal | ✓ die Grenze des Rückfalls: git streitet über benachbarte Zeilen, nicht über Dateien — deshalb ist die Zuteilung die Zusage, nicht der Rückfall |
| s24d | zwei Schreiber in **derselben Arbeitskopie**, kein Zweig | **still**, und ein Anspruch ist **weg** | ✓ die andere Topologie: ohne Zusammenführen gibt es keinen lauten Ausgang; der Verlust liest sich als gewöhnliche Änderung |
| s24e | zwei **verschiedene** Wellen, verschiedene Nummern, eigene Zweige | Konflikt auf `roadmap.md`, **keiner** auf den Welle-Dateien | ✓ der zweite Hebel, sauber getrennt: die Kollision sitzt auf der gemeinsamen Liste, nicht auf der Kennung |
| s24f | zwei Planner ziehen **dieselbe** Welle-Nummer, ohne Listen-Eintrag | **still**, zwei Dateien unter `wave-2` | ✓ das Gegenstück zu s24e: ohne Liste ist der Ausgang still — die Welle-Nummer liegt in derselben stillen Klasse wie der Slice |
| s24g | **Namens-Identität** statt Nummer, verschiedene Vorhaben | **sauber**, beide unterscheidbar | ✓ ohne Zähler gibt es nichts abzuleiten, also auch nichts doppelt zu ziehen |
| s24h | Namens-Identität, **dasselbe** Vorhaben | add/add-**Konflikt** | ✓ das Gegenstück zu s24g: laut genau dann, wenn zwei dasselbe beanspruchen — die Richtung, die der Nummer fehlt |
| s24i | zwei Planner, je **eigene** Welle (Namens-Identität), teilen **darin** dieselbe Slice-Nummer zu | **still**, `slice-002` in zwei Wellen | ✓ Zuteilung verschiebt das Ableitungsproblem, sie löst es nicht — sie trägt nur unter einer singulären zuteilenden Instanz |
| s25a | Übernahme-Closure: Liefer-Punkte leer, §7 nennt den Nehmer, `git mv` aus `open/` nach `done/` | **still**, während s25b im selben Lauf laut ist | ✓ der Ausgang ohne Arbeit kostet keine Sensor-Ausnahme |
| s25b | dieselbe Form, §7 ein Satz ohne Satzende | **`closure-note-thin`** | ✓ das Paar zu s25a: die Notiz ist die Bedingung, nicht der `git mv` |
| s25c | nur `git mv`, keine Closure-Notiz | **`closure-note-missing`** | ✓ verschieben allein ist kein Ausgang |
| s25d | §7 nennt einen Nehmer, den es nicht gibt (Token) | **still**, während die leere Vergleichsdatei laut ist | ✓ benanntes Loch: „die Kennung löst auf" prüft hier kein Sensor — Urteil oder eigener Sensor |
| s26a | `spec/specification.md` nennt `wave-1-basis` im Text | **`matrix-forbidden`** spec → welle | ✓ die Spalte Welle hat eine Klasse; ohne sie wäre die Kante verboten und ungeprüft |
| s26b | eine ADR nennt `CO-001` im Text | **`matrix-forbidden`** adr → carveout | ✓ dasselbe für Carveout — die Kennung ist ein Token, kein Link |
| s26c | eine ADR **verlinkt** die Roadmap | **`matrix-forbidden`** adr → roadmap | ✓ die Roadmap trägt kein Token, sie wird nur über Links erreicht |
| s26d | dieselbe ADR nennt die Welle mit `<!-- d-check:status-provenance -->` in der Zeile | **still**, während s26a–c im selben Lauf laut sind | ✓ der Marker am Ort ist der vorgesehene Ausweg; die Stille zählt nur neben dem lauten Lauf |
| s27a | `spec/lastenheft.md` nennt `ADR-0001` blank im Text, die `adr`-Klasse trägt kein `token` | **`id-unlinked`** | ✓ `ids` trägt die nackte Kennung allein; das `token` wäre redundant |
| s27b | `spec/specification.md` nennt `ADR-IDX-0004` blank | **`id-unlinked`** | ✓ das Muster nimmt das Bereichssegment; ohne es bliebe die Kennung unbeanstandet |
| s27c | `spec/architecture.md` nennt `ADR-0001` in Inline-Code | **`id-unlinked`** | ✓ `link-policy: always`; ohne sie ist Inline-Code frei |
| s27d | eine Notiz **verlinkt** `ADR-0001` und nennt das Wort `ADR-` ohne Nummer | **still**, während s27a–c im selben Lauf laut sind | ✓ der Link ist der Ausweg; das Wort ohne Nummer ist ein hingenommenes Negativ |
| s28a | `below.md` hat genau 200 Zeilen, Budget 200 | **still** | ✓ Grenzwert inklusiv |
| s28b | `above.md` hat 201 Zeilen, Budget 200 | **`file-lines-exceeded`** | ✓ eine Zeile drüber ist schon zu viel |
| s28e | eine Regel trifft mit ihrem Glob keine Datei | **`file-no-match`** | ✓ fail-closed, im selben Lauf wie s28a-b — die Behauptung stand vorher nur an einem Scratch-Fixture (Review-Nachtrag) |
| s28c | Budget für `below.md` auf 190 gesenkt, Datei bleibt bei 200 | **`file-lines-exceeded`**, sofort | ✓ kein Gnadenfrist-Verhalten — die Zusage von d-check selbst |
| s28d | `below.md` auf 190 Zeilen gekürzt, Budget bleibt 190 | **still** wieder | ✓ Kürzen stellt Grün wieder her |
| s29a | eine ADR nennt einen Slice-Token, `matrix` verbietet adr → slice | **`matrix-forbidden`** | ✓ das Modul erkennt Slice-Tokens überhaupt |
| s29b | derselbe Slice nennt sich im `Verantwortlich:`-Feld per Zweig-Kennzeichen selbst | **still**, während s29a im selben Lauf laut ist | ✓ das Zweig-Kennzeichen schlägt nichts an |
| s30a | Fragment unter `harness/mk/`, seine Targets in `harness/mk/werkzeug.md`, `authority` als Liste beider Teile | **still**, während die Phantom-Proben in beiden Teilen im selben Aufbau laut sind | ✓ die Vereinigung trägt |
| s30c | derselbe Aufbau, `authority` nur der Teil des Repos | **`gate-undocumented`** auf dem Fragment-Target | ✓ Kontrolle: s30a ist eine Aussage über den zweiten Teil |
| s30b | das Fragment bekommt ein Target, das in keinem Teil steht | **`gate-undocumented`**, Fundort im Fragment | ✓ ein Fragment-Target ohne Zeile in einem Teil fällt auf. Schreibt das Werkzeug die Zeile im selben Lauf mit, ist es deklariert und **still** — sichtbar nur im Diff |
| s30e | Phantom-Zeile im Teil des Werkzeugs | **`gate-phantom`** auf `harness/mk/werkzeug.md` | ✓ auch dieser Teil wird in beiden Richtungen gelesen |
| s30d | dasselbe Target in beiden Teilen, `authority-disjoint: false` ausdrücklich gesetzt | **still** | ✓ die Vereinigung zählt es einmal — ohne Schalter prüft der Sensor die Disjunktheit nicht |
| s30f | dieselbe Doppelung, `authority-disjoint: true` (d-check v0.83.0) | **`gate-declared-twice`** an der Zeile in `harness/mk/werkzeug.md`, der späteren Autoritäts-Datei — und nicht im Repo-Teil | ✓ die Stille von s30d hängt am Schalter, nicht an der Doppelung |
| s31a | Slug-Slice mit der Vorlagen-Zeile „Review durchgeführt", Report vorhanden, `match: name`, `require-promises` | **still** | ✓ gedeckt |
| s31b | derselbe Aufbau, Report entfernt | **`review-missing`** auf dem Slice | ✓ die Zusage wird gehalten |
| s31c | DoD-Zeile in eigener Formulierung, die das Muster nicht trifft | **`review-missing`** auf `done/` | ✓ der Leerlauf wird gemeldet |
| s31d | derselbe Aufbau ohne `require-promises` | **still** | ✓ der Leerlauf selbst: kein Slice geprüft, Gate grün — der Grund für den Schalter |
| s31e | Vorlagen-Zeile, Slug, Report vorhanden, aber ohne `match: name` | **`review-missing`** trotz Report | ✓ ein Slug ist keine `slice-<NNN>` |
| s31f | alles archiviert mit Wellen (Stub unter `done/wave-1/`, Ergebnisnotiz), Konfiguration der Vorlage | **still** | ✓ der Ruhezustand ist kein Befund (d-check v0.86.0) |
| s31g | derselbe Aufbau ohne `skip-allows-empty` | **`review-missing`** auf `done/` | ✓ Kontrolle: s31f hängt am Schlüssel |
| s31h | alles archiviert ohne Wellen (flacher Stub `done/slice-<Kennung>.md`) | **still** | ✓ der Stub fällt per `skip-pattern` heraus |
| s31j | derselbe Aufbau ohne `skip-pattern` | **`review-missing`** auf `done/`, der Stub als Kandidat gezählt | ✓ Kontrolle: der Stub wäre sonst ein Kandidat ohne Zusage — anders als die leere Menge in s31g |
| s31i | `slice-cache` und `slice-cache-warmup`, Report nur zum längeren | **`review-missing`** auf `slice-cache.md`, nicht auf dem längeren | ✓ der längste passende Name deckt (d-check v0.86.0) |
| s31k | ungehakter Punkt `- [ ] Review durchgeführt`, wie die Vorlage ihn ausliefert, kein Report | **`review-missing`** | ✓ auch ungehakt ist eine Zusage |
| s31l | lebender Slice (kein Stub) unter `done/wave-1/` mit Zusage, kein Report | **`review-missing`** auf ihm | ✓ `recursive` sieht Unterverzeichnisse |
| s32a | `waves` mit `mode: many` und den Globs `wave-*.md` / `wave-*-results.md`, flache Welle `wave-3-x.md` ohne Zeiger | **`wave-drift`** (target `wave-3`) | ✓ Vorbedingung: `waves` liest die `wave-`-Dateien |
| s32b | derselbe Aufbau ohne die beiden Glob-Zeilen | **still** | ✓ der Werkzeug-Default `welle-*` sieht keine `wave-`-Datei — deshalb setzt die Vorlage die Globs (Welle 165); belegt für Kennungen mit Ziffernfolge, Namen liest `waves` gar nicht (Vorlage §GRENZE) |
| s32c | derselbe Aufbau mit Default-Globs, dazu `welle-3-x.md` ohne Zeiger | **`wave-drift`** (target `welle-3`) | ✓ Positivkontrolle für s32b: `waves` ist ohne die Globs aktiv, nicht inert |
| s33a | `pinsync`-Block **aus der Vorlage gezogen**, aktiviert, Pin `go` in `Dockerfile` und `go.mod` gleich | **still**, Zeile `pinsync: 1 Pin(s) geprüft` | ✓ positive Vorbedingung: das Modul lief |
| s33b | `go.mod` weicht ab | **`pinsync-mismatch`** auf `go.mod:3` (target `go`) | ✓ der Stellen-Abgleich beißt an der abweichenden Quelle |
| s33c | Ausdruck trifft im `Dockerfile` keine Zeile (`golang:latest`) | **`pinsync-no-match`** auf `Dockerfile` | ✓ eine Quelle ohne Treffer ist laut, nicht still |
| s33d | Block steht, `pinsync` fehlt in `modules`, Abweichung | **still**, ohne `pinsync:`-Zeile | ✓ die zwei Schritte der Vorlage gelten auch hier — die fehlende Zeile ist das Zeichen; Vorbedingung `go 1.24` per `schritt`, laute Kontrolle `--enable pinsync` am selben Baum |
| s33e | aktiviert, `go.mod` nennt `go 1.23.0`, Ausdruck der Vorlage (Major.Minor) | **still**, Zeile `pinsync: 1 Pin(s) geprüft` | ✓ die Fanggruppe legt fest, wie fein verglichen wird |
| s33f | derselbe Baum, die Fanggruppe in `go.mod` fängt die ganze Version | **`pinsync-mismatch`** auf `go.mod:3` (target `go`) | ✓ byte-genau: `1.23` ist nicht `1.23.0` |
| s34a | alice hält Lauf-Zweig `lauf/kern` in einem `git worktree`, legt einen zweiten Arbeitsbaum auf denselben Zweig an | **abgebrochen**, kein zweiter Arbeitsbaum | ✓ ein Zweig, ein Arbeitsbaum — git setzt es selbst durch |
| s34b | im Lauf-Arbeitsbaum `git switch main`, während der Haupt-Arbeitsbaum `main` hält | **abgebrochen**, Arbeitsbaum bleibt auf `lauf/kern` | ✓ auch der Wechsel ist gesperrt, nicht nur das Anlegen |
| s34c | zwei Läufe in zwei Arbeitsbäumen schreiben dieselbe Datei (die Schreibvorgänge aus s24d) | **beide Stände erhalten**, je einer auf seinem Zweig | ✓ das Gegenstück zu s24d: getrennte Arbeitsbäume verlieren keinen Anspruch |
| s34d | ein zweiter Klon checkt `lauf/kern` aus, während der Arbeitsbaum ihn hält | **still**, keine Sperre | ✓ der Klon trägt die Trennung, setzt sie aber nicht durch |
| s34e | `ids` aktiv, ADR nennt ihre Kennung im Ziel-Verzeichnis nackt (ohne Arbeitsbaum still); Arbeitsbaum unter `.claude/worktrees/lauf-x` | **doppelte Dateizahl** und **`id-unlinked`** in der Kopie | ✓ für einen Sensor, der das Dateisystem liest, ist er eine zweite Kopie, und die Pfad-Regeln treffen sie nicht |
| s34f | derselbe Aufbau, git ignoriert den Pfad (`git check-ignore`) | **weiter doppelt**, `id-unlinked` in der Kopie | ✓ d-check liest kein `.gitignore` |
| s34g | Arbeitsbaum neben dem Repo, ohne Eintrag | **still**, Basis-Dateizahl | ✓ neben dem Repo sieht der Sensor nur das Repo — per Bauform: der Lauf hängt nur das Repo-Verzeichnis ein |
| s34h | Arbeitsbaum im Repo, `scan.ignore` nennt den Pfad | **still**, Basis-Dateizahl | ✓ der Ausschluss gehört in die Gate-Konfiguration; Gegenprobe mit falschem Pfad: FAIL |
| s35a | Archivierungs-Lauf: drei Reports, zwei mit bleibendem Verweis (aus einer Datei, aus einem Report der offenen Welle), einer ohne | Stub am alten Pfad für die zwei, **kein Stub** für den dritten | ✓ die Stille ist eine Aussage: ohne Verweis genügt das Archiv |
| s35b | der Report-Stub | Archiv-Zeiger, keine H2; der Volltext liegt im Zip | ✓ gekürzt, nicht markiert |
| s35c | `links` nach dem Lauf | **still**, beide Verweise lösen auf | ✓ die Zusage des Stubs |
| s35d | Gegenprobe: Stub entfernt | **`target-missing`** auf dem Verweis | ✓ ohne den Stub bricht genau der Verweis |

**Befund aus s03 — die Stille braucht Abstand.** Mit einem *einzeiligen*
Register kollidierten Zeilen-Änderung und Anhang **laut** (benachbarte
Edit-Regionen); erst ab mehreren Zeilen Abstand mergt die Doppel-Zeile still.
Die stille Doppel-Zählung ist also eine Eigenschaft **großer** Register — genau
dort, wo auch das Wiedererkennen am teuersten ist. Das verfeinert die Lehre,
widerlegt sie nicht.

**Befund aus s04c/s04d — der Marker-Wächter prüft die Marker-Hälfte; die
Liste hat seit v0.62.0 ihr eigenes Prädikat.** Der Abschnitt *Offene Wellen*
trägt zwei unabhängige Aussagen: Die
Liste folgt den **Dateien**, der Ruhe-Marker folgt dem **Anspruch**. Beides
zugleich (Wellen gelistet, nichts beansprucht) ist der Normalfall direkt nach
der Wellen-Eröffnung — und `planning` bleibt dabei grün (s04c); fehlt der
Marker bei leerem `in-progress/`, meldet derselbe Sensor `planning-drift`
(s04d). Damit ist die Äquivalenz *Marker ⟺ kein Slice in `in-progress/`* in
**beiden** Richtungen gemessen statt behauptet. Die Liste gegen die
Welle-Dateien ist das **andere** Prädikat — eine Bijektion —, und seit d-check
v0.62.0 hat sie eins: `waves.mode: many` (der CR dieses Repos, geliefert;
s04e/s04f/s04i). Unter dem Default `one` bleibt s04b rot — derselbe Zustand,
ein anderes Kardinalitäts-Modell; der Ruhe-Marker geht in die Bijektion nicht
ein (s04g/s04h). Eine Nuance aus dem Bau: Mit **zwei** flachen Wellen und
stehendem Marker ist `one` zufällig grün — der Bool-Vergleich prüft bei
stehendem Marker nur „ungleich eins" —, deshalb misst s04g den Ein-Wellen-Fall
auf frischer Topologie statt den s04c-Zustand.

**Befund aus s08b, s09, s10b — drei stille Ausgänge, alle drei Lehre.** Die
Sensoren des Planning-Harness halten Form gegen Form: Marker gegen
Verzeichnis, Zeiger gegen Dateien, Register-Zeile gegen Notiz, ADR-Kern gegen
Range. Drei Aussagen des Korpus liegen daneben und haben heute keinen
Wächter — und jetzt ist das gemessen, nicht gelesen: **(1)** Eine Welle lässt
sich sauber schließen, während ein Slice mit ihrem `Welle:`-Feld beansprucht
ist (Modul 6 §Wellen-Closure-Prozedur, Schritt 1 „Alle Slices der Welle liegen
in `done/`" — Prozedur, kein Sensor; `waves` hält Zeiger und Notiz, nicht das
Feld des Slice). **(2)** Eine im offenen Wellen-Plan vorvergebene Nummer kann
im PR anderweitig gezogen werden; source-precedence §Vergabe sagt genau das
(„den PR-Rest fängt das Schema nicht"), s09 zeigt, dass auch der Wellen-Plan-
Rest nicht gefangen wird. **(3)** Das Rolleninhaber-Feld (TA-1) streitet nur,
wenn beide es anfassen; eine Übernahme gegen einen, der gerade den Rumpf
ändert, mergt still — das Feld ist Zustand ohne Wächter, wie der Kurs es
deklariert. Konsequenz: keine neuen Sensoren behaupten; die drei Stellen sind
als Grenze benannt, und wer einen Wächter will, weiß jetzt, was er messen muss.

**Zwei Werkzeug-Lehren aus dem Bau** (beide kosteten je einen Fehllauf):
`git init --bare` ohne `-b main` lässt Clones leer auschecken — drei Szenarien
„bestanden" gegen leere Verzeichnisse, die Wachsamkeits-Zeile in `topo()`
verhindert das jetzt; und ein Merge-Commit braucht eine Git-Identität — der
erste Merge (fast-forward) läuft ohne, der zweite bricht mit rc=128.

**Befund aus s15 — dieselbe Umbenennung, zwei Modi, gegenteilige Antwort;
gemeldet, bestätigt, behoben.** Der Entwurf stützte die Unveränderlichkeit von
Namespace und Slug auf `vcs`:
[`DC-FA-VCS-001`](https://github.com/pt9912/d-check/blob/main/spec/lastenheft.md#dc-fa-vcs-001--git-diff-immutabilität-des-core-über-eine-commit-range-modul-vcs-opt-in)
nennt die **umbenannte** immutable Datei ausdrücklich als `core-drift-vcs`.
Unter `v0.67.0` hing die Zusage am Eingabe-Modus: Über `--staged` meldete der
Rename (s15a), über `--range` — den CI-Pfad — blieb derselbe Rename still.
Erst wenn die Ähnlichkeit unter die Schwelle fiel, entstand die Delete-Hälfte
(s15c). Reproduziert auch an d-checks eigener Dogfood-Klasse, als
**Werkzeug-Befund** gemeldet und dort bestätigt und in **`v0.71.1`** behoben
(Range-Diff ohne Rename-Erkennung, kein Lastenheft-Bump: die Anforderung war
nicht falsch, sie war nicht eingelöst). Seit dem Pin-Bump messen s15b und s16c
den Fix — beide Modi antworten gleich. Die schärfste Folge misst s16c: Weil
der Dateiname eines Belegs **die** Slice-Kennung ist, hätte ein reiner Rename
den Zähler richtig gelassen und den Beleg falsch gemacht; heute meldet es.

**Befund aus s19 — was jedes Verdikt absichert, und was nicht.** Ein Review
hat acht Mutationen gegen die Archivierungs-Operation gefahren. Zwei Ergebnisse
gehören benannt. Das erste war **s19g**: Es wurde unter *keiner* Mutation des
Werkzeugs rot. Der Grund war nicht das Verdikt, sondern die **Grenze der
Probe** — das Szenario übergab der Operation eine fertige Dateiliste, also
konnte sie gar nicht falsch auswählen. Die **Auswahl** steht jetzt in der
Operation (`waehle()`), wo der Entwurf sie verlangt: Slices der geschlossenen
Welle *und* wellenlose, aber nicht die einer offenen. Damit beißt s19g —
gegengeprüft mit zwei Auswahl-Mutationen: *sammelt alles ein* macht s19g rot,
*vergisst den wellenlosen Slice* macht s19c rot. Das zweite: **der
Deckungs-Sensor prüft die Marke, nicht die Kürzung**: Ein Stub mit `Archiviert mit:`, der den vollen Text behalten hat,
kommt durch — nur die Trefferzahl von s19b fällt darauf.

**Befund aus s19 — ein Verdikt maß die falsche Größe.** `s19b` prüfte nur, dass
die Trefferzahl *fällt*. Eine Mutationsprobe — die Kürzung fällt aus, es
entstehen gar keine Stubs — ließ es **grün**: Löschen senkt die Zahl genauso
wie Kürzen. Das Verdikt hängt jetzt zusätzlich an den vier Stubs, und dieselbe
Mutation macht es rot. Genau die Klasse, die ein Konsumenten-Register als
*„ein Test, dessen Umkehrung grün bleibt"* führt — hier an der eigenen Suite
gefunden, nicht am Gegenstand.

**Befund aus s19 — der Verweis-Nachzug braucht zwei Formen, nicht eine.** Der
erste Lauf war rot: Der Nachzug traf nur Verweise mit `done/`-Präfix, wie das
Register sie schreibt. Die **Ergebnisnotiz** schreibt aber
geschwister-relativ — sie liegt selbst in `done/` und **bleibt** dort, während
ihre Slices ins Wellen-Verzeichnis wandern. Das ist kein Sonderfall, sondern
der garantierte Fall dieses Entwurfs, und es ist dieselbe Blindstelle, die der
Skriptkopf von `slice-mv.sh` im Nachbar-Repo für sich benennt. Mit beiden
Formen ist s19d grün; s19e zeigt per Gegenprobe, dass die Zusage ohne Nachzug
wirklich bricht.

**Befund aus s12–s18 — was die Form ohne Werkzeug gewinnt, und was sie ihm
schuldet.** Drei der sieben Fälle entscheidet **git** allein: getrennte
Belege addieren sich beim Merge (s12), derselbe Pfad streitet laut (s13), ein
geänderter oder gelöschter Beleg meldet sich (s16a/b) — keiner davon braucht
eine CI-Zusage über den Merge-Stand. Ein vierter ist **bewusst** still (s17):
semantische Gleichheit bleibt menschlich. Zwei sind der Gegenstand des CR und
haben heute keinen Leser: die Schwelle im Merge-Stand (s14b) und die
Alias-/Invalidierungs-Ableitung samt Zyklus (s18). Der siebte galt als gelöst,
war es nicht — und ist es seit `v0.71.1` (s15b). Damit ist die Aussage des Entwurfs — *die
deterministische Hälfte braucht einen CR* — auf ihre belastbare Fassung
gebracht: Sie braucht ihn für **zwei** Aussagen, und für eine dritte braucht
sie eine Reparatur am vorhandenen Modul.

**Befund aus s25 — der Ausgang ohne Arbeit braucht keine Sensor-Ausnahme,
aber er hat ein Loch.** Die Übernahme-Closure aus Modul 5 (§Ein Slice, dessen
Gegenstand ein anderer übernimmt) ist für `planning.closure` eine Closure wie
jede andere: Genug Satzende-Zeichen in §7 (≥ 2) tragen sie (s25a), null nicht
(s25b), keine Notiz nicht (s25c) — die DoD-Haken liest der Sensor nicht, und
das ist hier richtig, denn die Regel lässt die Liefer-Punkte bewusst leer. Was
der Sensor **nicht** liest, ist die Kennung des Nehmers: Als Token in §7 löst
sie nichts aus, auch wenn es den Slice nicht gibt (s25d). Als Link schlösse
der `links`-Sensor das Loch — und bräche beim nächsten `git mv` des Nehmers,
weshalb die Regel die Token-Form vorschreibt. Die urteilsfreie Hälfte „die
Kennung löst im Repo auf" ist damit prüfbar, aber ungeprüft — dieselbe Grenze
wie bei s21b, und sie steht im Modul als Grenze, nicht als Zusage.

## Grenzen — ausdrücklich

Das hier hebt die Team-Frage von *entworfen* auf **geprobt**, nicht auf
*belegt*: Geprüft ist die **Nebenläufigkeits-Mechanik** mit kooperativen
Akteuren, die die Regeln kennen. Nicht prüfbar sind echter **Dissens**
(TA-6-Terminal), **Lesarten-Divergenz** zwischen Menschen und echte
**Einarbeitung** — und es bleibt Eigenprüfung. Squash-Merges einer Forge
verändern die Historie anders als die lokalen Merges hier; für diese Szenarien
ohne Belang, aber benannt.
