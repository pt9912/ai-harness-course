# Modul 10 — Review Harness

> **Aufwand:** ca. 75 Min Lesen · 90 Min Übung. Anschluss: [Phasen-Checkpoint C](../grundlagen/checkpoints.md#checkpoint-c--nach-phase-03-agenten) (erster nach Phase 03) sollte vor diesem Modul liegen.

## Mini-Glossar für dieses Modul

Sechs neue Begriffe — Volldefinitionen in
[`begriffe.md`](../grundlagen/begriffe.md#kernbegriffe).

| Begriff | Ein-Satz-Definition | Bild im Kopf |
|---|---|---|
| **Reviewer** | LLM-Agent, der einen Diff in *kategorisierte Findings* übersetzt — kein Implementer. | TÜV-Prüfer mit Checkliste, nicht der Mechaniker. |
| **Verifier** | Prüft, ob *Plan und DoD* eingehalten sind (Modul 11). Eingang Plan + Diff, nicht ADR-Tiefe. | Bauabnahme gegen Bauplan, nicht gegen Bauverordnung. |
| **Validator** | Prüft, ob das *Ergebnis dem Nutzen* entspricht (semantische End-zu-End-Prüfung; selten im Code-Pfad). | Endkunde, der das Produkt einmal benutzt. |
| **Finding** | Eine Reviewer-Beobachtung mit *Pflicht-Kategorie* (HIGH/MEDIUM/LOW/INFO) und Quellen-Anker. | Notizzettel mit Farbe — ohne Farbe kein gültiger Befund. |
| **Skill-Datei** | Markdown unter `.harness/skills/reviewer.md`: HIGH-Liste, Negativbefund-Pflicht, Repo-Anker. | Werkstatt-Handbuch für genau dieses Modell. |
| **Negativbefund** | Bewusster Satz "*hier* habe ich gesucht und *nichts* gefunden" — Vertrauens-Signal. | TÜV-Stempel "Bremsanlage geprüft, ohne Befund". |

## Engage

Reviewer-Agent meldet *17 Findings*. Implementer fängt mit dem ersten an
und steckt zwei Stunden im trivialen Tippfehler fest. Vier HIGH-Findings
weiter unten gehen unter. *Was war die eigentliche Frage?* Nicht "wie viele",
sondern *welche Kategorie zuerst*. Ohne Kategorisierung ist eine
Findings-Liste eine Mängelliste — mit Kategorisierung wird sie zur
Entscheidungsvorlage.

## Lernziele

Nach diesem Modul kannst du:

* Findings nach HIGH/MEDIUM/LOW/INFO *klassifizieren*, Plan-/Design-/Code-Reviews voneinander *unterscheiden* und Grenzfälle (LOW↔HIGH-Wanderung) *bewerten* (Analysieren + Bewerten · konzeptuell),
* einen Reviewer-Lauf so *einrichten*, dass er reproduzierbar wird (gleiche Eingabe → ähnliche Findings) (Anwenden · prozedural),
* einen Konflikt zwischen zwei Reviewer-Läufen (selbes Finding, unterschiedliche Kategorie) *diagnostizieren* (Analysieren · prozedural),
* einen Reviewer-Skill für ein konkretes Repo *schreiben*, der die Klassifikation HIGH/MEDIUM/LOW/INFO mit repo-spezifischen Anker-Regeln durchsetzt (Erschaffen · prozedural).

## Lab-Bezug

* [`../../../lab/example/Makefile`](../../../lab/example/Makefile), Target `make agent-review`
* fingierter "kaputter" Slice in
  [`../../../lab/example/exercises/09-review-fixture/`](../../../lab/example/exercises/09-review-fixture/)
* Report-Vorlage:
  [`../../../lab/templates/docs/reviews/review-report.template.md`](../../../lab/templates/docs/reviews/review-report.template.md)
  (Ablage: `docs/reviews/`, ein Report pro Lauf)

## Themen

* Plan Reviews
* Design Reviews
* Code Reviews
* Findings und ihre Kategorien

## Drei Review-Arten — wogegen wird geprüft

Die drei Review-Arten unterscheiden sich nicht im *Wie* (alle liefern
kategorisierte Findings), sondern im *Wogegen* und im *Wann*:

* **Plan-Review** prüft den Plan eines Slices gegen Spec und
  Accepted-ADRs — *bevor* implementiert wird. Es gibt noch keinen
  Diff; Eingabe ist der Plan selbst (Modul 9, Schritt 2).
* **Design-Review** prüft den Lösungs-Schnitt gegen die Architektur:
  Layer-Grenzen, Schnittstellen, ADR-Verträglichkeit einer neuen
  Komponente — bevor die Details festgezurrt sind.
* **Code-Review** prüft den fertigen Diff gegen Plan und Konventionen
  (AGENTS.md, Hard Rules) — die Findings-Kategorien dieses Moduls.

**Eine Prüffrage für Plan- und Design-Review: Berührt der Schnitt eine
Vertrauensgrenze?** Berührt er eine Schnittstelle, an der Daten oder Steuerung
von außen kommen (ihre `ARC-*` in der Sicht), hat jede Bedrohung dort einen
Ausgang — eine `LH-*` mit Prüfung, eine ADR oder einen Slice in `open/`
([Modul 4 §Bedrohung, Grenze, Ausgang](../01-spec-und-architektur/modul-04-adrs.md#bedrohung-grenze-ausgang)).
Fehlt er, ist das ein MEDIUM: eine offene Frage, kein Verstoß. Die Frage ist
ein Urteil im Review, kein Sensor.

Merkregel: je früher die Review-Art, desto billiger das Finding —
ein Plan-Review-HIGH kostet eine Plan-Korrektur, dasselbe Finding im
Code-Review kostet den ganzen Implementierungs-Lauf.

## Finding-Kategorien

| Kategorie | Bedeutung |
|---|---|
| HIGH | blockiert Merge: Sicherheits-, Korrektheits- oder ADR-Verstoß |
| MEDIUM | sollte vor Merge geklärt werden |
| LOW | nice-to-fix, blockiert nicht |
| INFO | Hinweis, keine Aktion erwartet |

**Ein akzeptierter Ausgang ist kein Verstoß.** Was eine aktive ADR an einer
Grenze akzeptiert und in ihrem Kontext beim Namen nennt, meldet der Reviewer in
keiner Review-Art als Sicherheits-Anti-Pattern; er findet die ADR über ihr
`Schärft:` auf die `ARC-*`. Eine ADR, die die Bedrohung nicht nennt, ist kein
Freibrief. Jeder Sicherheits-Verstoß bleibt HIGH.

## Harness-Einordnung

Review = *inferential feedback* (siehe
[`../grundlagen/klassifikation.md`](../grundlagen/klassifikation.md)).
Teurer als ein Linter, billiger als Verifikation. Adressiert primär die
Maintainability-Kategorie.

Die *Kategorisierung* eines Findings bleibt inferential — kein Gate
entscheidet, ob ein Verstoß wirklich HIGH ist. Die *Deckung* dagegen ist
mechanisierbar: trägt ein `done/`-Slice mit Review-Zusage tatsächlich
einen Report? Das ist *computational feedback* und prüfbar, ohne die
Kategorisierung selbst zu bewerten — Werkzeug-Beispiel: das d-check-Modul
`reviews` (Review-Report-Deckung für `done/`-Slices).

**Ein Deckungs-Sensor prüft nur, was er als Zusage erkennt.** Trifft sein
Muster die Review-Zeile der eigenen Slice-Vorlage nicht, findet er keine
Zusage, und ohne Zusage gibt es nichts zu decken: Er läuft grün über einer
leeren Menge, und ein fehlender Report fällt nie auf. Vorlage und Sensor sind
dabei zwei Orte für dieselbe Formulierung — ändert sich eine, läuft er wieder
leer. Er meldet deshalb auch den Leerlauf: vorhandene Slices, unter denen keine
einzige Zusage erkannt wird. Und er ordnet einen Report dem Slice über dieselbe
Kennung zu, die der Slice trägt — ein Slug im Dateinamen ist keine Nummer. Ein
archivierter Slice ist kein Kandidat mehr: Volltext und Report liegen im
Archiv, geprüft wird vor dem Archivieren. Sind alle archiviert, ist die leere
Menge der Ruhezustand, kein Leerlauf.

## Kernidee

Ein Review ohne Kategorisierung ist eine Mängelliste. Ein Review mit
Kategorisierung ist eine Entscheidungsvorlage.

## Worked Example: eine Reviewer-Skill-Datei schreiben

> **Wenn du Reviewer-Skills bereits versioniert pflegst und HIGH/MEDIUM/LOW/INFO repo-spezifisch verankerst, springe zu [§Übungen](#übungen).** Die sechs Schritte unten sind die Schablone für den ersten oder zweiten Skill; ab dem dritten kostet sie eher Last als sie gibt (Expertise-Reversal).

Ein Reviewer-Agent ohne Skill-Datei driftet zwischen Sessions — und zwischen
**Rolleninhabern** ([Modul 8](../03-agenten/modul-08-agentenrollen.md#typische-fehlvorstellungen)):
Füllen mehrere Menschen die Rolle, ist dieselbe Abweichung kein
Nicht-Determinismus, sondern ein **Dissens** — auch dann wird der Skill
geschärft, nicht die mildere Lesart gewählt. Dieselbe
Eingabe → unterschiedliche Findings, unterschiedliche Kategorien.
Skill-Dateien leben in `.harness/` und sind das Repo-spezifische
"worauf achtest du" eines Agenten.

**Schritt 1 — Pfad und Kopf:**

```
.harness/skills/reviewer.md
```

```markdown
# Reviewer-Skill — DocSearch

* Status: Accepted
* Bezug: ADR-0007, AGENTS.md §"Review-Regeln"
* Gilt für: `agent-review`-Make-Target
```

**Schritt 2 — Eingangs-Kontext explizit machen.** Was der Reviewer
*immer* mitbringt, bevor er den Diff liest:

```markdown
## Kontext-Eingang (Pflicht)

- Diff des PR
- `spec/lastenheft.md` (für referenzierte LH-IDs)
- `spec/architecture.md` (Vertrauensgrenzen, `ARC-*`)
- ADRs, deren ID im PR oder Commit-Message vorkommt, und aktive ADRs, deren `Schärft:` eine berührte `ARC-*` nennt
- Slices in `open/`, die eine berührte `ARC-*` nennen
- AGENTS.md §"Hard Rules"
- vorherige Findings am gleichen Modul (letzte 5 PRs)
```

Ohne diesen Block sieht der Reviewer den Code, aber nicht *die Verträge,
gegen die er prüft*. Genau das war der Grund für die Konsistenz-Drift in
unserem Engage-Beispiel.

**Schritt 3 — Kategorien-Regeln *für dieses Repo*.** Nicht generisch,
sondern konkret:

```markdown
## Klassifikation

**HIGH** — eines der folgenden:
- ADR-Verstoß (Layer, Tool, Hard Rule)
- Sicherheits-Anti-Pattern (Injection, fehlende Auth-Prüfung) — es sei denn, eine
  aktive ADR akzeptiert genau diese Bedrohung an der berührten `ARC-*` und nennt
  sie im Kontext
- Korrektheitsfehler im *kritischen* Pfad (Index-Schreiben, Auth)
- Suppression eines Gates (#noqa, //nolint, [SuppressMessage]) ohne ADR

**MEDIUM** — eines der folgenden:
- unklare Fehlerbehandlung am Rand des Spec-Bereichs
- fehlende Negativtests bei neuem öffentlichen Vertrag
- Wiederholung eines Musters, das schon zweimal LOW war
- im Plan- oder Design-Review: Schnitt berührt eine Vertrauensgrenze (`ARC-*`), und eine Bedrohung dort hat keinen Ausgang

**LOW** — *mit Konventions-Anker* (ADR, Hard Rule, Linter-Regel, Eintrag im
Reviewer-Skill): stilistisch unschön ohne semantische Auswirkung, einmalige
Tippfehler, unbenutzte Imports.

**INFO** — Hinweis ohne erwartete Aktion (z. B. "diese Stelle hat
ein passendes ArchUnit-Pendant, das du nicht kennst").
```

Beachte: drei Kategorien-Anker (HIGH/MEDIUM/LOW) haben *jeweils* eine
konkrete Liste. INFO ist bewusst kurz — INFO ist Ergänzungs-Kanal, nicht
Hauptkanal.

**Schritt 4 — Anti-Pattern und "Was bist du nicht".** Verhindert, dass
der Reviewer zum zweiten Implementer wird:

```markdown
## Was dieser Skill NICHT macht

- Keine Lösungsvorschläge ("schreib das so") — Reviewer kategorisiert,
  Implementer entscheidet.
- Kein Refactoring-Vorschlag, der über den Diff hinausgeht.
- Keine Verifikation gegen DoD — das ist Verifier-Aufgabe (Modul 11).
- Keine Validation gegen reale Bedürfnisse — das ist Validator-Aufgabe.
- **Kein Stil-Polizist:** Formatierung oder Benennung ohne Konventions-Anker ist
  kein Finding.
- **Kein HIGH- oder MEDIUM-Finding ohne Failure-Szenario:** was sich nicht als
  konkretes Versagen erzählen lässt, wird nicht als HIGH oder MEDIUM gemeldet.

Wenn etwas auffällt, das in diese Kategorien gehört, ein INFO-Finding
mit Verweis auf die zuständige Rolle.
```

**Schritt 5 — Output-Schema fixieren.** Findings sind strukturiert, nicht
Fließtext:

```markdown
## Output-Schema

Jedes Finding:

- `kategorie`: HIGH | MEDIUM | LOW | INFO
- `quelle`: ADR-ID, LH-ID, Hard-Rule-Name oder "Maintainability"
- `pfad`: Datei · wörtliches, in der Datei eindeutig auffindbares Kurzzitat
  der Stelle als Anker; die Zeile darf als Lesehilfe dazu, ist aber nicht der Anker
- `befund`: 1–2 Sätze, beobachtbar, ohne Lösungsvorschlag
- `verifizierbar`: ja/nein — gibt es einen Gate-Lauf, der es bestätigen würde?
- `klasse`: stabile Kurz-Bezeichnung des Fehlermusters, z. B. "Tie-Break in
  sortierender Operation nicht dokumentiert" — speist den
  Steering-Loop-Zähler (siehe §Pflege)

Zusätzlich am Ende: eine Zeile "geprüft, ohne Befund" pro betrachtetem
Verzeichnis (Negativbefund-Zeile — siehe Modul 10 §"Reviewer berichtet
auch, was er nicht gefunden hat").
```

**Schritt 6 — Steering-Loop-Eintrag.** Skills sind nicht statisch. Das
„dreimal" unten **zählt der Skill nicht selbst** — er kann es nicht, weil
jeder Lauf für sich steht. Gezählt wird über die Finding-Klassen in der
Report-Summary und den Eintrag ins Beobachtungs-Register bei der
Slice-Closure §7. Der Skill formuliert nur, *was bei Erreichen der Schwelle
zu tun ist*:

```markdown
## Pflege

Bei dreimaligem Auftreten desselben Findings:
- ist die Kategorie noch richtig? → Klassifikation schärfen
- gibt es einen ADR/AGENTS.md-Eintrag, der das verhindert hätte?
  → Folge-ADR oder AGENTS.md-Update
- gibt es eine Fitness Function, die das prüfen würde?
  → Modul 13, Gate hinzufügen

Skill-Datei selbst wird **nicht** überschrieben, sondern versioniert
(siehe ADR-Hard-Rule, Modul 4). Ein **neuer** HIGH-Eintrag trägt ab Einführung
einen Auflösungs-Trigger oder *permanent* — dieselbe Disziplin wie bei Hard
Rules ([Modul 13 §Hard Rule](modul-13-quality-gates.md#hard-rule-doku-disziplin));
der Altbestand bleibt ohne. Ein HIGH-Eintrag, der aus dem Steering
Loop kam, trägt den Herkunfts-Anker `(seit wave-<Kennung>)` — ohne Welle `(seit slice-<Kennung>)` — siehe
[`traceability.md` §Herkunfts-Anker](../grundlagen/traceability.md#herkunfts-anker-für-steering-loop-regeln).
```

Sechs Schritte, eine reproduzierbare Reviewer-Rolle. Vergleichbares
Skill-Pattern für *Verifier* und *Validator* in Modul 11 bzw. in
[Modul 8 §"Konfliktfall"](../03-agenten/modul-08-agentenrollen.md).

## Reviewer berichtet auch, was er nicht gefunden hat

Ein Report, der nur Findings listet, ist nicht auditierbar: „keine
Findings in `internal/auth/`" und „`internal/auth/` nicht angesehen"
sehen identisch aus — eine leere Liste. Deshalb verlangt das
Output-Schema pro betrachtetem Bereich eine **Negativbefund-Zeile**
(„geprüft, ohne Befund"). Sie macht die Abdeckung des Laufs sichtbar,
ist die Grundlage für Vertrauen in ein grünes Review — und sie ist
der Teil des Reports, den ein Reviewer-Agent am ehesten weglässt,
weil ihn niemand einfordert.

Das Dokument-Gerüst für den **ganzen Report** — Kopf-Metadaten
(Review-Art, Gegenstand, Skill-Version, Modell, Eingangs-Kontext),
Findings nach Output-Schema, Negativbefunde, Kategorie-Summary,
Verdikt — liefert
[`review-report.template.md`](../../../lab/templates/docs/reviews/review-report.template.md);
abgelegt wird ein Report pro Lauf unter `docs/reviews/`,
die volle Slice-Kennung im Dateinamen, Folgeläufe
als neue Datei statt Überschreibung.

**Und daraus folgt, wohin er am Ende geht.** Mit der Closure der Welle, die
seinen Slice einsammelt, wandert der Report vollständig ins Archiv
([Modul 6 §Die Wellen-Closure-Prozedur](../02-planung/modul-06-roadmap.md#die-wellen-closure-prozedur),
Schritt 4). Einen **Stub** am bisherigen Pfad bekommt er nur, wenn danach noch
ein Verweis auf seine Datei bleibt; sonst genügt das Archiv. Er hat keine
Identität jenseits seines Slice: Wer ihn sucht, sucht ihn unter dem Slice, den er
geprüft hat. **In einem Repo ohne Wellen archiviert ihn die Slice-Closure
selbst** — dieselbe, die seinen Slice
schließt, nach den Paarungen, nach `done/slice-<Kennung>-archive.zip`
([Modul 6 §Wann Arbeit eine Welle braucht](../02-planung/modul-06-roadmap.md#wann-arbeit-eine-welle-braucht--und-wann-nicht)).
Er wartet also nicht auf ein Ereignis, das es dort nie gibt. Ein Rang-Dokument,
das einen einzelnen Report als Beleg *verlinkt*, hat damit ein Problem, das
älter ist als das Archiv — es macht ein Zeitdokument zur Quelle. Die Aussage
gehört an den zitierenden Ort, die Report-Kennung bleibt im Text. Der Stub ist
der Rest für Verweise, die der Archivierung vorausgingen, kein Freibrief, neue
zu setzen.

**Der Report ist ein Lauf-Beleg, kein Wissensspeicher.** Er belegt
*diesen Diff, mit diesem Skill, diesem Modell, diesem Verdikt* — sein
Konsument ist der Implementer im selben Zyklus (Rückkante Review →
Implementer) und später der Audit. Über Läufe hinweg wird er **nicht
wieder gelesen**, und er muss es nicht: Das steuerungsrelevante Signal
ist nicht der Report, sondern die **Finding-Klasse**. Sie wird in der
Summary-Zeile benannt und bei der Slice-Closure (§7) ins
Beobachtungs-Register eingetragen und dort gezählt
([Modul 6](../02-planung/modul-06-roadmap.md#das-beobachtungs-register)).

Daraus folgt eine harte Bedingung: **die Klassen-Bezeichnung muss über
Läufe hinweg stabil sein.** Zwei Namen für dasselbe Muster werden
getrennt gezählt und erreichen die Schwelle nie. Niemand muss dafür alte
Reports durchsuchen — die Häufung steht im Register, nicht in einem
Archiv-Scan. Der Report selbst kennt das Register nicht (er ist Lauf-Beleg);
die Zuordnung zur Beobachtung passiert erst bei der Slice-Closure — genau
dafür braucht sie den wiedererkennbaren Namen.

## Typische Fehlvorstellungen

- **"Reviewer ist ein zweiter Implementer."** — Reviewer kategorisiert. Vorschläge "wie ich es geschrieben hätte" sind nett, aber kein Reviewer-Ergebnis.
- **"Findings ohne Prioritätssortierung."** — Implementer arbeitet sequentiell ab und bleibt am LOW hängen. HIGH zuerst, immer.
- **"Reviewer-Agent läuft ohne Skill-Datei."** — Verhalten driftet zwischen Sessions und zwischen Rolleninhabern. Jeder Reviewer-Agent braucht eine Skill-Datei in `.harness/` mit "worauf achtest du in diesem Repo".
- **"Wenn der Reviewer-Agent dasselbe zweimal anders kategorisiert, nehmen wir die mildere."** — Genau das belohnt Inkonsistenz. Stattdessen: Skill schärfen, bis die Klassifikation reproduzierbar ist.

## Übungen

* **(Anwenden — aktiviert LZ 2)** *Reviewer-Lauf reproduzierbar einrichten.* Lass den Reviewer-Agenten auf demselben realen Diff im Begleit-Repo *zweimal* laufen. Sind Anzahl und Kategorien der Findings ähnlich? Wenn nicht: benenne die fehlende Reproduzierbarkeits-Voraussetzung (keine Skill-Datei in `.harness/`, unfixierter Eingangs-Kontext, ungepinntes Modell/Seed), stelle *eine* davon her und lass erneut zweimal laufen. Erfolgskriterium: gleiche Eingabe → *ähnliche* Findings (nicht identische — der inferential-feedback-Quadrant ist nie deterministisch, aber die Kategorien-Verteilung muss stabil werden).
* Reviewe den fingierten kaputten Slice — finde die drei eingebauten Fehler
* **(Analysieren — aktiviert LZ 3)** *Reviewer-Konflikt diagnostizieren.* Lass
  den Reviewer-Lauf auf demselben Slice *zweimal* laufen (oder vergleiche zwei
  vorhandene Läufe) und nimm einen Fall, in dem dasselbe Finding unterschiedlich
  kategorisiert wird. Diagnostiziere die *Ursache* der Divergenz — Kategorie-Drift
  (unscharfe HIGH/MEDIUM-Grenze), unterschiedlicher Eingangs-Kontext oder
  nicht-deterministisches Modellverhalten — und benenne, welche der drei Ursachen
  vorliegt und woran du sie erkennst. Erst die Diagnose, dann die Gegenmaßnahme
  (Skill schärfen, Kontext fixieren, Seed pinnen).
* **(Erschaffen — aktiviert LZ 4)** *Reviewer-Skill für ein konkretes Repo schreiben.* Wähle eines der vier Fallstudien-Repos (oder dein eigenes). Schreibe eine Skill-Datei nach dem Muster des Worked Example (die sechs Schritte oben: Pfad/Kopf · Eingangs-Kontext · Kategorien-Regeln · Anti-Pattern/"Was bist du nicht" · Output-Schema · Steering-Loop-Eintrag — die HIGH/MEDIUM/LOW/INFO-Liste und die Negativbefund-Pflicht sitzen in den Kategorien-Regeln bzw. im Output-Schema). Pflicht: die HIGH-Liste muss mindestens *zwei* Repo-spezifische Regeln nennen, die ein generischer Skill nicht abdeckt (z. B. *"git mv + Inhalt = zwei Commits"* für `grid-gym`; *"Accepted-ADRs immutable"* für `bess-ems`). Lege die Datei unter `.harness/skills/reviewer.md` (im gewählten Repo) ab und führe einen Lauf auf einem realen Diff durch — kommt eines deiner zwei Repo-spezifischen HIGHs zur Anwendung? Wenn nein, ist der Skill noch nicht scharf genug.

## Reflexion

Vier Standardfragen aus [`../grundlagen/reflexion-vorlage.md`](../grundlagen/reflexion-vorlage.md)
nach dem Review-Lauf gegen den kaputten Slice und der Reviewer-Skill-
Schreibübung. Modul-spezifische Trigger:

- **Beobachtung:** Welche Kategorie hat der Reviewer-Agent vergeben? Welches Finding hast du erwartet, aber nicht bekommen? Welches Finding kam, das du nicht erwartet hast?
- **2×2-Quadrant:** Reviewer ist *inferential feedback*; Klassifikations-Drift ist meist Lücke in der Skill-Datei.
- **Steering-Loop:** Skill-Anker schärfen (HIGH-Liste konkreter)? Eingangs-Kontext-Pflicht erweitern? Negativbefund-Zeile erzwingen?
- **Conceptual Change:** Kandidaten in [`../grundlagen/lernervorstellungen.md`](../grundlagen/lernervorstellungen.md) (z. B. "Reviewer ist ein zweiter Implementer", "Wenn der Reviewer-Agent zweimal anders kategorisiert, nehmen wir die mildere").

## Selbstcheck

* **(Erinnern)** Welche vier Finding-Kategorien gibt es, und welche zwei davon blockieren typischerweise den Merge?
* Wann wird aus einem LOW-Finding ein HIGH-Finding?
* **(Bewerten — aktiviert LZ 1)** Zwei Findings auf demselben PR: (A) ein unbenutzter Import im Auth-Modul; (B) eine fehlende Auth-Prüfung an einem neuen, noch nicht produktiven Endpoint. Ordne jedes in HIGH/MEDIUM/LOW ein und begründe die Grenzfall-Entscheidung — was kippt B nach HIGH bzw. hält A bei LOW?
* **(Analysieren — aktiviert LZ 1)** Drei Prüf-Situationen — ordne jede der richtigen Review-Art (Plan- · Design- · Code-Review) zu und nenne pro Fall, *wogegen* geprüft wird: (A) Ein Slice-Plan sieht vor, den Index synchron im Request-Pfad zu schreiben — ADR-0012 verlangt Temp-File + Atomic Rename. (B) Ein Diff führt in `service/` einen direkten `requests`-Import ein, obwohl der Plan den Adapter-Weg nennt. (C) Eine neue Komponente "Export-Worker" soll direkt auf den Index-Store zugreifen statt über die Adapter-Schicht — Code existiert noch nicht, der Schnitt steht zur Diskussion.
* **(Analysieren — aktiviert LZ 3)** Der Reviewer-Agent meldet dasselbe Finding zweimal mit unterschiedlicher Kategorie. Diagnostiziere zuerst die *Ursache* (Kategorie-Drift · Kontext-Unterschied · Nicht-Determinismus) — woran erkennst du, welche vorliegt? — und leite *dann* die passende Gegenmaßnahme ab. Warum ist "die mildere Kategorie nehmen" die falsche Antwort?
* **(Anwenden)** Du erhältst 17 Findings auf einen PR. Beschreibe deine ersten drei Aktionen — in dieser Reihenfolge.

### Selbstcheck-Rubrik

| Frage | rudimentär | solide | exzellent |
|---|---|---|---|
| Vier Finding-Kategorien + welche blockieren? | drei genannt, ohne Blocker-Trennung | HIGH (blockiert Merge: Sicherheit, Korrektheit, ADR-Verstoß) · MEDIUM (sollte vor Merge geklärt sein, blockiert formal nicht immer) · LOW (nice-to-fix) · INFO (Hinweis, keine Aktion). HIGH ist der harte Blocker; MEDIUM ist Soll-Blocker. | + Trennlinie LOW/MEDIUM ist im Reviewer-Skill *repo-spezifisch* zu fixieren; ohne wandert dieselbe Beobachtung zwischen Läufen — das ist der Hauptgrund, warum Reviewer-Konsistenz ohne Skill-Datei bricht. |
| Wann LOW → HIGH? | "Wenn es wichtig wird." | Vier Trigger: Geltungsbereich erweitert (z. B. Sicherheits-Check-Pfad), Wiederholungs-Muster (3×), externe Wirkung (Compliance), Slice geht in Produktion. | + Hinweis: Wenn Reviewer/Implementer über die Kategorie streiten, ist die Klassifikations-Regel im Reviewer-Skill zu vage — das ist ein Steering-Loop-Signal, kein Reviewer-Fehler. |
| Drei Prüf-Situationen der Review-Art zuordnen? | Zuordnung geraten, ohne "wogegen"-Begründung | A = Plan-Review (Plan gegen Spec/ADR, *vor* Implementierung — der ADR-Verstoß steht schon im Vorhaben) · B = Code-Review (Diff gegen Plan + Konventionen) · C = Design-Review (Komponenten-Schnitt gegen Architektur/Layer-Grenzen, bevor Code existiert). | + Pro Fall das Prüf-Artefakt benannt (A: Plan + ADR-0012; B: Diff + Plan + AGENTS.md; C: Schnitt + Layer-Regel) und die Kosten-Pointe: A im Code-Review erst zu fangen kostet den ganzen Implementierungs-Lauf — je früher die Review-Art, desto billiger das Finding. |
| Zwei konkurrierende Findings einordnen + Grenzfall begründen? | beide irgendwie kategorisiert, ohne Begründung | A (unbenutzter Import) = LOW: stilistisch, keine semantische Wirkung; Anker ist der Skill-Eintrag. B (fehlende Auth-Prüfung) = HIGH: Sicherheits-Anti-Pattern im kritischen Pfad — "noch nicht produktiv" mildert nicht, weil der Endpoint mit dem Merge erreichbar wird. | + Grenzfall sauber benannt: B kippt nicht durch "Wichtigkeit", sondern durch den Anker *Sicherheit/Korrektheit kritischer Pfad*; A bleibt LOW, würde aber nach MEDIUM wandern bei 3×-Wiederholung — die Trennlinie gehört repo-spezifisch in den Reviewer-Skill. |
| Reviewer meldet dasselbe Finding zweimal anders kategorisiert? | "Die strengere nehmen." | Beide ernstnehmen → Differenz erklären (Kontext-Unterschied?) → Reviewer-Skill schärfen, nicht mildere/strengere Antwort auswählen. | + Anti-Antwort "Agent hat sich selbst korrigiert" — das belohnt Inkonsistenz; mildere Antwort als Wahrheit zu akzeptieren ist *Reward Hacking* der Klassifikations-Disziplin. |
| 17 Findings — erste drei Aktionen? | sequentiell abarbeiten | (1) Nach Kategorie sortieren, HIGH zuerst lesen · (2) HIGH-Findings prüfen: ADR-Verstoß / Sicherheit / Korrektheit? gegen Plan oder gegen Spec? · (3) MEDIUM clustern, LOW/INFO erstmal überspringen — Reviewer-Skill anpassen, falls Cluster auf vage Regel hinweist. | + Falle: wer am ersten LOW-Finding hängenbleibt (typischer Fehler aus dem Engage), arbeitet HIGH-Findings nicht ab — und genau dadurch wird die Findings-Liste zur Mängelliste statt Entscheidungsvorlage. |

## Weiterlesen

* Nächstes Modul: [Modul 11 — Verification Harness](modul-11-verification.md)
