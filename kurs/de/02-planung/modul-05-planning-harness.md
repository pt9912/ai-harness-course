# Modul 5 — Planning Harness

> **Aufwand:** ca. 90 Min Lesen · 110 Min Übung. Anschluss: erster [Phasen-Checkpoint A](../grundlagen/checkpoints.md#checkpoint-a--nach-phase-01-spec-und-architektur) sollte vor diesem Modul liegen.

## Mini-Glossar für dieses Modul

Fünf Begriffe — vier neu, einer als Vorwissens-Anker aus
[Modul 2 — Harness-Bootstrap](../01-spec-und-architektur/modul-02-harness-bootstrap.md).
Volldefinitionen der vier neuen Begriffe in
[`begriffe.md`](../grundlagen/begriffe.md#kernbegriffe);
für die ersten Seiten reichen die Ein-Satz-Anker:

| Begriff | Ein-Satz-Definition | Bild im Kopf |
|---|---|---|
| **Welle** | Bündel von Slices, das gemeinsam geplant und abgeschlossen wird. | eine Welle bricht — alle ihre Slices liegen am Strand. |
| **Trigger** | Beobachtbare Bedingung, bei der ein Slice/Welle/Carveout in den nächsten Status wandert. | nicht der Tag, sondern das Ereignis. |
| **Closure** | Abschluss eines Slice oder einer Welle mit Lerneintrag in `done/`. | das Türklappen *mit* Notiz, was beim Schließen klemmte. |
| **Lifecycle-Verzeichnis** | Eines von `open/`, `next/`, `in-progress/`, `done/` — die vier Stationen eines Slice. | vier Schubladen mit Einbahnstraße — zwei Rückwege, und ein Ausgang ohne Arbeit. |
| **Bootstrap-Modus** *(Vorwissen aus Modul 2)* | Eigenschaft *pro Sub-Area*, die die Trigger-Richtung Doc↔Code festlegt (GF: Doc→Code, BF: Code→Doc, Hybrid: gemischt). Volldefinition in [Modul 2 §Kernidee](../01-spec-und-architektur/modul-02-harness-bootstrap.md#kernidee). | nicht eine Eigenschaft des Slice oder des Repos — der Slice ist *Anlass*, die Sub-Area ist *Träger*. |

## Engage

Ein Slice mit dem Titel *"Authentifizierung implementieren"* landet in
`in-progress/`. Drei Tage später ist er nicht fertig. Eine Woche später
auch nicht. Eine Welle später lebt er als Zombie zwischen drei PRs. Was
ist passiert? Er war von Anfang an zu groß. Aber *woran erkennst du das,
bevor* er drei Tage Zombie ist?

## Lernziele

Nach diesem Modul kannst du:

* Slices durch die Lifecycle-Verzeichnisse `open → next → in-progress → done` *bewegen* und Triggerbedingungen je Übergang *benennen* (Anwenden · prozedural),
* einen Slice anhand zweier Größen-Kriterien *bewerten* (in einem Agenten-Lauf abschließbar, in einer Review-Sitzung prüfbar) (Bewerten · konzeptuell),
* einen zu großen Slice schnittfrei in zwei umsetzbare *zerlegen* und die Schnittentscheidung *begründen* (Erschaffen + Bewerten · prozedural),
* Closure-Kriterien mit Lerneintrag *formulieren* (Erschaffen · prozedural),
* für die von einem Slice berührten Sub-Areas den Bootstrap-Modus gegen das Kriterien-Set *begründen* (Analysieren · konzeptuell — Transfer aus Modul 2; eine Begründung, die die vier Kriterien gegeneinander gewichtet, ist Analyse, nicht bloße Klassifikation).

## Lifecycle als State Machine

```mermaid
stateDiagram-v2
    [*] --> open: Slice angelegt
    open --> next: priorisiert/eingeplant
    next --> in_progress: Implementer beginnt
    in_progress --> done: DoD + Lerneintrag + Risiko-Ausgänge
    in_progress --> next: zu groß — zurück zur Zerlegung
    in_progress --> open: blockiert (Carveout?)
    open --> done: Gegenstand übernommen oder entfallen — §7 nennt Kennung oder Grund, Liefer-Punkte leer
    next --> done: Gegenstand übernommen oder entfallen — §7 nennt Kennung oder Grund, Liefer-Punkte leer
    done --> [*]
    note right of done
        §7 → Beobachtungs-Register
        (Modul 6)
    end note
```

**Der Zustand ist das Verzeichnis, nicht ein Kopffeld.** Ein `Status:`-Feld im
Slice-Plan wäre eine zweite Quelle für denselben Zustand und driftet gegen die
Ablage. Ein Übergang ist deshalb ein **reiner `git mv`** — Inhaltsänderungen
stehen in einem eigenen Commit
([Modul 9 §Hard Rules](../03-agenten/modul-09-implementierung.md#hard-rules-repo-spezifisch)),
bei der Closure nach `done/` in dem *davor*: DoD-Häkchen und Closure-Notiz
sind die Bedingung dafür, dass die Datei überhaupt nach `done/` darf — mit
einer Ausnahme für die Liefer-Häkchen
([§Ein Slice, dessen Gegenstand ein anderer übernimmt](#ein-slice-dessen-gegenstand-ein-anderer-übernimmt)).

**`open → next` setzt den Verantwortlichen.** Der Slice-Kopf trägt das Feld
`Verantwortlich:` — den Rolleninhaber der Implementer-Rolle, der die Arbeit
hält; bis zur Priorisierung steht dort `—`. Der **Autor** bleibt davon
getrennt: Er schrieb den Plan. Zwei Felder, zwei Fragen — und kein
Statuswert: Der Zustand bleibt das Verzeichnis, das Feld sagt *wer*, nicht
*wo*. Ein Sensor prüft das Feld nicht; es ist Deklaration.

**`next → in-progress` landet auf dem Hauptzweig, vor der Arbeit.** Reist der
`git mv` erst im PR mit, ist der Zustand **zweigelokal**: `in-progress/` ist
für alle anderen leer, bis die Arbeit fertig ist — das Verzeichnis, das
laufende Arbeit benennt, wäre genau für laufende Arbeit unzuverlässig. Der
Übergangs-Commit auf dem Hauptzweig macht den Anspruch sichtbar, **bevor**
jemand anderes dieselbe Arbeit beginnt; der Branch entsteht danach.

**Ab hier trägt `Verantwortlich:` bei einem parallelen Lauf den Zweig.** Erst
jetzt existiert er. Hält ein Mensch mehrere Implementer-Läufe parallel
(eigene Zweige, eigene Agenten-Instanzen, [Modul 8 §Typische
Fehlvorstellungen](../03-agenten/modul-08-agentenrollen.md#typische-fehlvorstellungen)),
ergänzt das Feld Person **und** Zweig — `<Person> (Zweig <branch-name>)` —,
sonst zeigen zwei Dateien in `in-progress/` denselben Namen, und die Ablage
kann die Läufe nicht mehr unterscheiden. Ohne Parallel-Lauf bleibt die
einfache Form aus dem vorigen Absatz.

**Ein WIP-Slot, ein Zweig, ein Arbeitsbaum — jeder parallele Lauf bekommt
seinen eigenen, etwa einen `git worktree`.** Das WIP-Limit zählt pro Lauf, und
ein Lauf braucht eigene Dateien: Ein Checkout trägt immer nur einen Zweig. Zwei
Läufe in derselben Arbeitskopie schreiben in dieselben Dateien, der zweite
überschreibt den ersten, und kein Merge meldet etwas — die Änderung des ersten
ist still weg (gemessen im Kurs-Lab:
[`lab/team-sim`](../../../lab/team-sim/README.md), Szenario s24d). Der
Arbeitsbaum entsteht deshalb mit dem Zweig, nach dem Anspruch, vom Hauptzweig
aus: ein `git worktree` je Lauf
(`git worktree add ../<repo>-<lauf> -b <branch-name>`) oder ein weiterer Klon.
Der `worktree` setzt die Zuordnung selbst durch: Ein Zweig, der in einem
Arbeitsbaum ausgecheckt ist, lässt sich ohne `--force` in keinem zweiten
auschecken — `git worktree add` und `git switch` brechen ab (Szenarien s34a,
s34b). Ein zweiter Klon prüft das nicht (s34d). Die Zählung bleibt dieselbe:
ein Slice in `in-progress/` je Lauf, ein Lauf je Arbeitsbaum.

**Der Arbeitsbaum liegt neben dem Repo, nicht darin.** Ein Sensor, der das
Dateisystem liest statt git, sieht einen Arbeitsbaum unter dem
Repo-Verzeichnis als zweite Kopie des Repos: doppelte Dateien, und Befunde in
der Kopie, weil die Pfad-Regeln der Konfiguration von der Repo-Wurzel aus
gelten und die Kopie nicht treffen. Ein `.gitignore`-Eintrag ändert daran
nichts (Szenarien s34e, s34f; an einer Kopie des Kurs-Beispiels mit d-check
v0.92.0 gemessen: 216 statt 108 Dateien, 71 Befunde). Neben dem Repo sieht der
Sensor nur das Repo (s34g). Legt ein Werkzeug seine Arbeitsbäume ins Repo
(etwa Claude Code unter `.claude/worktrees/`), nimmt die Gate-Konfiguration
den Pfad aus dem Scan (s34h); für git gehört er trotzdem ins `.gitignore`.

**Ein Slice gehört einem Implementer-Lauf.** Das folgt aus der
[§Kernidee](#kernidee) — ein Slice ist so klein, dass ein Agent ihn in *einem*
Lauf abschließt —, und `Verantwortlich:` nennt einen Rolleninhaber der
Implementer-Rolle, also einen Lauf und einen WIP-Slot. Einen Slice auf zwei
Arbeitsbäume zu verteilen, setzte zwei Läufe in diesen einen Slot, und die
Ablage könnte sie nicht unterscheiden. Wer seine Arbeit auf mehrere
Arbeitsbäume verteilen will, schneidet ihn wie im
[§Worked Example](#worked-example-einen-zu-großen-slice-schneiden): nach
Lieferwert, nicht nach Schicht; der Ausgangs-Slice geht mit `Gegenstand:` nach
`done/`, aus `in-progress/` zuvor zurück nach `next/`. Jeder Teil bekommt
seinen Lauf und seinen Arbeitsbaum. Trägt kein Teil einen eigenen Lieferwert,
bleibt der Slice einer und läuft in einem Arbeitsbaum. Ein Reviewer- oder
Verifier-Lauf am selben Slice ist kein zweiter Implementer-Lauf.

**Die Regel trägt die Wirkung, nicht das Mittel.** Sichtbar werden muss der
Anspruch vor der Arbeit; der Direkt-Commit ist nur der Default-Träger. Wo der
Hauptzweig push-geschützt ist, scheitert er (gemessen im Kurs-Lab:
[`lab/team-sim`](../../../lab/team-sim/README.md), Szenario s06) — dann
deklariert das Repo seinen Träger als `MR`: etwa eine Claim-Ausnahme im
Schutzregime oder ein Anspruchs-PR, der sofort gemergt wird. Still abweichen
ist keiner der beiden.

**Aussagen über die Verzeichnis-Position gelten für den gemergten Stand.**
Auf einem Zweig sieht man den eigenen — vollständiger als den Hauptzweig, aber
nur für sich. Wer eine `ls`-Antwort als team-weit liest, liest den Hauptzweig;
was in einem offenen PR liegt, ist für alle anderen noch nicht da.

**Vier Übergänge tragen eine Pflicht**, die über „Arbeit erledigt" hinausgeht.
`in_progress → done` ist der einzige Weg nach `done` für einen Slice, der
gearbeitet wurde — den vierten, `open|next → done`, beschreibt
[§Ein Slice, dessen Gegenstand ein anderer übernimmt](#ein-slice-dessen-gegenstand-ein-anderer-übernimmt) —
und verlangt *Lerneintrag* **und einen Ausgang für jedes offene Risiko**
([§Offene Risiken](#offene-risiken-werden-bei-closure-aufgelöst)), nicht nur
"Tests grün" — und ein DoD-Punkt, der sich auf einen Test beruft, ist mit
der Verlinkung allein noch nicht bestätigt: erst wenn gezeigt ist, dass der
Test ohne den Fix aus dem richtigen Grund rot liefe
([Modul 11 §Bewusstes Brechen für DoD-Testbehauptungen](../04-qualitaet/modul-11-verification.md#bewusstes-brechen-für-dod-testbehauptungen)).
Die beiden **Rückführungen** `in_progress → next` (zu groß —
zurück zur Zerlegung) und `in_progress → open` (Blocker — meist mit Carveout,
siehe [Modul 7](modul-07-carveouts.md)) tragen **zwei** Pflichten an zwei
Zeitpunkten, die nicht zusammenfallen: **Vorab** benennt §4 des Slice-Plans die
*Bedingung* — unter welcher Beobachtung dieser Slice zurückgeht. **Im
Nachhinein**, beim Übergang selbst, wird der *Grund* nachgetragen: was
tatsächlich eintrat. Ohne die Bedingung vorab ist die Rückführung eine
Ad-hoc-Entscheidung; ohne den Grund im Nachhinein ist sie nicht nachvollziehbar.

**Im Wellen-Betrieb ist `done/` auch nicht die letzte Station der Datei.**
Schließt die Welle, die diesen Slice einsammelt, wandert sein Volltext ins
Archiv, und an seiner Stelle bleibt ein gekürzter **Stub** — Identität,
Archiv-Zeiger, Zustand und die Kennungen, die den Slice überlebt haben
([Modul 6 §Die Wellen-Closure-Prozedur](modul-06-roadmap.md#die-wellen-closure-prozedur),
Schritt 4). Die Verzeichnis-Position bleibt damit der Zustand, und wer auf den
Slice zeigt, zeigt weiter auf etwas. Was der Stub nicht mehr trägt, steht
ohnehin dort, wo es gelesen wird. **Ohne Wellen tut es die Slice-Closure
selbst** — nach den Paarungen, nach `done/slice-<Kennung>-archive.zip` flach neben
dem Stub
([Modul 6 §Wann Arbeit eine Welle braucht](modul-06-roadmap.md#wann-arbeit-eine-welle-braucht--und-wann-nicht)).
Die Station ist dieselbe, nur der Träger ein anderer.

`done` ist dabei **kein Endzustand der Information**: Die Beobachtungen aus
§7 sind bei der Slice-Closure bereits ins Beobachtungs-Register eingetragen
(Notiz im Diagramm) und werden **von dort** weitergelesen — vom Lese-Schritt
(Welle-Closure; in einem Repo ohne Wellen-Betrieb löst ihn die Slice-Closure
selbst aus) und vom
Sichtungs-Schritt der Slice-Planung. Auch die Datei in `done/` bleibt Quelle:
Für wellenlos verkörperte Regeln zeigt der Herkunfts-Anker `seit slice-<Kennung>`
auf genau dieses §7 zurück. Und am anderen
Ende speist sich `Slice angelegt` aus derselben Quelle — §8 des
Slice-Plans sichtet die offenen Beobachtungen im Register, unabhängig vom
Sub-Area-Modus. Der Lifecycle ist
damit an beiden Enden an das Beobachtungs-Register gekoppelt.

### Offene Risiken werden bei Closure aufgelöst

Ein Slice-Plan notiert unter *Risiken und offene Punkte*, was schiefgehen
kann. Diese Notiz ist **Originalinformation** — sie steht nirgendwo
sonst. Ohne einen Schritt, der sie wieder aufgreift, stirbt sie mit dem
Slice: dreimal notiert, dreimal vergessen, nie als Muster erkannt.

Deshalb hat der Übergang nach `done` eine zweite Pflicht neben dem
Lerneintrag: **jedes notierte Risiko bekommt genau einen von drei
Ausgängen.** Eine Bedrohung an einer Vertrauensgrenze ist kein Risiko in diesem
Sinn: Sie bekommt ihren eigenen Ausgang, sobald sie auffällt
([Modul 4 §Bedrohung, Grenze, Ausgang](../01-spec-und-architektur/modul-04-adrs.md#bedrohung-grenze-ausgang)).

| Ausgang | Wann | Wohin |
|---|---|---|
| **eingetreten** | das Risiko hat sich realisiert | Carveout ([Modul 7](modul-07-carveouts.md)) oder Folge-Slice — mit ID in der Closure-Notiz |
| **entfallen** | kann nicht mehr eintreten | gestrichen, **mit Begründung** — ohne sie ist es stilles Vergessen |
| **weiter offen** | weder eingetreten noch entfallen | wandert ins **Beobachtungs-Register** ([Modul 6](modul-06-roadmap.md#das-beobachtungs-register)) |

Der dritte Ausgang ist der, der die Klasse rettet: Er hängt das Risiko an
den **Zähler**, statt einen zweiten Mechanismus zu erfinden. Ein Risiko,
das drei Slices lang offen bleibt, erreicht damit die Schwelle und wird
zur Lücke — statt dreimal unabhängig notiert und dreimal vergessen zu
werden.

Ein Slice geht nicht nach `done`, während ein Risiko ohne Ausgang
dasteht. Das ist dieselbe Disziplin wie beim Lerneintrag: *abgelegt* ist
nicht *abgeschlossen*.

**Was Maschine hier kann.** Die Regel hat zwei Hälften, und nur eine
braucht ein Urteil. **Urteilsfrei** ist, *dass* zu jedem notierten Risiko
ein Ausgang dasteht und *welcher der drei* es ist: Die drei sind eine
geschlossene Menge, kein Freitext — ein Risiko ohne Ausgang und ein
Ausgang, der keiner der drei ist, sind an der **Form** erkennbar, nicht
am Inhalt. **Urteil** bleibt, ob der eingetragene Ausgang *trägt*: ob das
Risiko wirklich nicht mehr eintreten kann, ob die genannte Folge-Slice-ID
die Realisierung tatsächlich auffängt. Das ist dieselbe Arbeitsteilung wie
beim Beobachtungs-Register
([Modul 6 §Das Beobachtungs-Register](modul-06-roadmap.md#das-beobachtungs-register)) —
Mensch urteilt, Maschine prüft Deckung —, und sie bindet an denselben
Punkt: den Übergang nach `done`. *Welches* Werkzeug die urteilsfreie
Hälfte prüft, ist Repo-Entscheidung; dass sie eine hat, ist es nicht.

Ohne diese Trennung liest sich die Regel als reine Disziplin. Disziplin
ist aber das, was unter Druck zuerst nachlässt — und was dann ausfällt,
fällt still aus: Ein offener Punkt, der als Fließtext stehen bleibt statt
als einer der drei Ausgänge, sieht aus wie erledigte Arbeit.

Dieselbe Route nehmen die **Finding-Klassen aus dem Review** dieses
Slice: Der Review-Report ist ein Lauf-Beleg, der über Läufe hinweg nicht
gelesen wird ([Modul 10](../04-qualitaet/modul-10-review-harness.md)) —
seine Klassen-Bezeichnungen wandern über §7 in denselben Zähler. Der
Slice-Closure-Eintrag hat damit drei Quellen: eigene Beobachtung, offenes
Risiko, wiederkehrende Finding-Klasse.

**Wer schreibt, wer liest?** Lerneintrag und offene Risiken werden **bei der
Slice-Closure ins Beobachtungs-Register eingetragen**
([Modul 6 §Das Beobachtungs-Register](modul-06-roadmap.md#das-beobachtungs-register))
— dort steht der Zähler, unabhängig von jeder Welle; die Welle-Closure
liest ihn nur noch. Jede Beobachtung liegt dort unter ihrem Pfad
`BEO-<KUERZEL>/<slug>`. Die
Bezeichnung ist trotzdem stabil zu halten — die Zuordnung zur Kennung
passiert beim Schreiben, und wer den Namen umformuliert, findet die Zeile
nicht wieder.

### Ein Slice, dessen Gegenstand ein anderer übernimmt

Nicht jeder Slice in `open/` oder `next/` wird gearbeitet. Wer mehrere zu
einem zusammenfasst, einen zu großen zerlegt — wie `slice-authentifizierung`
im Worked Example unten — oder feststellt, dass ein späterer Slice denselben
Gegenstand ohnehin liefert, hat eine Datei, für die die State Machine keinen
Zug kennt: Sie ist nicht `done`, weil nichts geliefert wurde, und sie ist
keine Arbeit mehr. Liegen lassen macht sie zum Zombie eine Station vor dem
aus §Engage — `make plan-status` zählt sie als geplant, die Roadmap führt sie
als kommend. Löschen macht ihre Kennung ununterscheidbar von einer, die es
nie gab ([Modul 6 §Das Beobachtungs-Register](modul-06-roadmap.md#das-beobachtungs-register)),
und die Kennung ist Adresse: für `Folge-Slice:`-Felder, Risiko-Ausgänge
*eingetreten*, Register-Ausgänge *geplant* und die Abgrenzungen anderer
Slices.

**Der Ausgang ist ein `git mv` nach `done/` — ohne Lieferung, mit Closure.**
Das ist die einzige Ausnahme davon, dass DoD-Häkchen Bedingung für `done/`
sind — und sie gilt nur für die **Liefer-Punkte** der DoD: Die bleiben leer,
denn geliefert hat dieser Slice nichts, und ein Haken behauptete es. Die
Closure-Pflichten unter *Abnahme und Closure* (Notiz, Register, Risiko-Ausgänge, Paarungen)
werden abgehakt wie bei jeder Closure. §7 trägt dafür **eine Zeile mit
geschlossenem Paar**, `Gegenstand:` — *übernommen von* `slice-<Kennung>`
oder *entfallen:* Grund —, und gibt jedem Risiko aus §6 seinen Ausgang; das
alles im Commit *vor* dem `git mv`, wie immer. `done/` heißt damit *keine
Arbeit mehr*, nicht *geliefert* — dieselbe Lesart, unter der ein aufgelöster
Carveout in seinem eigenen `done/` liegt ([Modul 7](modul-07-carveouts.md))
und die Welle-Closure in diesem; was mit dem Gegenstand geschah, sagt die
Zeile. Aus `in-progress/` führt der Weg zuerst zurück (die Rückführungen
oben): Wer begonnene Arbeit abgibt, hat einen Grund, und der gehört dorthin.
`Verantwortlich:` bleibt stehen — das Feld sagt, wer die Arbeit hielt; der
Nehmer bekommt seinen Inhaber bei seinem eigenen `open → next`.

**Drei Bedingungen, keine davon Freitext:**

1. **Die Adresse nimmt an.** Der Nehmer ist ein Slice, der noch nicht
   geschlossen ist, und nennt in §1 unter `Übernimmt:` die Kennungen, die er
   übernimmt — sonst ist er keine Adresse, aus demselben Grund wie beim
   Folge-Slice-Ausschluss
   ([§Worked Example](#worked-example-einen-zu-großen-slice-schneiden),
   Klasse 1): Ein Zeiger auf einen Slice, der den Gegenstand nicht führt,
   zeigt ins Leere. Ein geschlossener Slice nimmt nichts mehr an; hat er den
   Gegenstand schon geliefert, ist das die Wegfall-Hälfte unten, mit ihm als
   Grund. Die Übernahme ändert die Größenregel nicht — wer drei Slices in
   einen zieht und danach vier Liefer-Punkte hat, hat den Ausgangs-Slice des
   Worked Example unter neuem Namen.
2. **Jedes Risiko aus §6 hat einen Ausgang** — *eingetreten* mit der Kennung
   des Nehmers, *entfallen* mit Grund, *weiter offen* ins Register
   ([§Offene Risiken](#offene-risiken-werden-bei-closure-aufgelöst)). Die
   Notiz ist Originalinformation; mit dem Slice stürbe sie.
3. **Die Wellen-Zugehörigkeit wandert mit dem Gegenstand.** Trägt der Geber
   eine `Welle:`, verlässt er §4 ihres Welle-Plans, und der Nehmer steht in
   der Welle, die ihn führt; sonst zählt Schritt 1 der Wellen-Closure
   ([Modul 6 §Die Wellen-Closure-Prozedur](modul-06-roadmap.md#die-wellen-closure-prozedur))
   einen Slice als geliefert, der nichts geliefert hat. Diese Umplanung steht
   im Drift-Log der Roadmap — dort als *in einem anderen aufgegangen*, mit
   Datum und Grund. Wellenlose Arbeit erscheint in der Roadmap nicht; für sie
   trägt §7 allein.

**Entfällt der Gegenstand ganz** — die Anforderung ist gestrichen, der Befund
hat sich erledigt, ein geschlossener Slice hat ihn schon geliefert —, trägt
die Zeile statt einer Kennung den Grund. Das ist dieselbe
Zweiteilung wie beim Risiko-Ausgang (*eingetreten* mit Kennung, *entfallen*
mit Grund) und im Register (*geplant* mit Kennung, *gestrichen* mit Grund):
Eine Übernahme hat eine Adresse, ein Wegfall einen Grund, und welches von
beiden vorliegt, ist an der Form erkennbar.

**Die Kennung bleibt Adresse — einen Hop länger.** Wer auf den Geber zeigt,
zeigt weiter auf etwas: Seine Datei liegt in `done/`, ihre `Gegenstand:`-Zeile
nennt den Nehmer, und umgeschrieben wird kein Zeiger. Archiviert eine Welle
den Geber später, nennt sein Stub den Nehmer unter `Hervorgegangen:`.

**Und der Lerneintrag?** §7 trägt ihn in der gewohnten Form, Register-Zeile
eingeschlossen. Dass ein Slice geplant wurde, den keiner gearbeitet hat, ist
eine Beobachtung wie jede andere — und drei davon sind das Muster *tote
Slices* aus [§Typische Fehlvorstellungen](#typische-fehlvorstellungen):
geplant, bevor die erste Implementation den Schnitt geprüft hat.

**Was Maschine hier kann.** Urteilsfrei ist, *dass* die `Gegenstand:`-Zeile
eine Kennung oder einen Grund trägt und dass jedes Risiko einen Ausgang hat —
dieselbe Deckung, die die Closure ohnehin prüft. Ob die Kennung im Repo
auflöst, ist ebenfalls urteilsfrei, aber nicht umsonst: Als Token prüft sie
kein Link-Sensor — das bleibt Urteil oder ein eigener Sensor; als Link löste
sie auf, bräche aber beim nächsten `git mv` des Nehmers, und die Zeile friert
mit dem Slice ein (Kennung, nicht Adresse, wie im Archiv-Stub). Gemessen im
Kurs-Lab: [`lab/team-sim`](../../../lab/team-sim/README.md), Gruppe s25 —
der Closure-Sensor trägt die Closure ohne Liefer-Haken und meldet die
fehlende oder zu dünne Notiz. **Urteil** bleibt, ob der Nehmer den Gegenstand
wirklich führt.

## Lab-Bezug

* `docs/plan/planning/{open,next,in-progress,done}/`
* `make plan-status`

## Themen

* Slice-Planung
* Wellen
* Trigger
* Closure
* Was ein Plan enthalten muss, damit ein Agent ihn umsetzen kann
* Bootstrap-Modus pro Sub-Area als Wahl-Entscheidung im Slice-Plan

## Kernidee

Ein Slice ist klein, wenn ein Agent ihn in *einem* Lauf abschließen kann
und ein Reviewer den Diff *in einer Sitzung* prüfen kann. Größer ist
falsch.

## Typische Fehlvorstellungen

- **"Slice = Ticket = Feature."** — Drei verschiedene Granularitäten. Feature ist Spec-Ebene, Slice ist Implementations-Einheit, Ticket ist Projektmanagement. Slice ist die kleinste *agentisch abschließbare* Einheit.
- **"Erst plan ich alle Slices, dann fange ich an."** — Wer alle Slices vor der ersten Implementation plant, plant tote Slices. Plan und Implementation alternieren — Welle für Welle.
- **"Wenn ein Slice in `done/` ist, ist er fertig."** — Ohne Lerneintrag ist er nur *abgelegt*. Closure ist eine bewusste Reflexionsleistung: was hat funktioniert, was war Friktion, was geht in den Steering Loop?
- **"Ein Slice hat einen Bootstrap-Modus."** — Nein. Der Modus ist Eigenschaft *pro Sub-Area* (Modul 2 §Kernidee). Ein Slice berührt mehrere Sub-Areas und kann GF, BF und Hybrid gleichzeitig involvieren. Die Verwechslung entsteht typisch nach der Klassifikations-Übung in Modul 2 (Anwenden · prozedural, Ist-Zustand pro Sub-Area): Wer Modi zuvor Sub-Areas zugeordnet hat, überträgt das Schema unbewusst auf den Slice, sobald dieser hier als Aufhänger ins Spiel kommt — und mischt damit *Anlass* (Slice) mit *Träger der Modus-Entscheidung* (Sub-Area).
- **"Wenn der Slice klein ist, ist die berührte Sub-Area GF."** — Nein, transitive Vereinfachung. Slice-Größe und Sub-Area-Modus sind orthogonale Achsen: Slice-Größe misst, ob der Schnitt in einer Review-Sitzung prüfbar ist; Sub-Area-Modus misst den Reifegrad der berührten Doku-/Code-Sektion. Ein kleiner Slice kann eine BF-Sub-Area berühren (Beispiel: Login-Endpoint ist klein, aber das Test-Layout für die Auth-Schicht ist nicht in `harness/conventions.md` verankert).

Erweiterte Sammlung mit Conceptual-Change-Anker in
[`../grundlagen/lernervorstellungen.md` §Über Planung (Modul 5–7)](../grundlagen/lernervorstellungen.md#über-planung-modul-57).

## Worked Example: einen zu großen Slice schneiden

> **Wenn du Slices schon routinemäßig nach Vertikal-Schnitt schneidest und einen Lifecycle mit `open/next/in-progress/done/` einsetzt, springe zu [§Übungen](#übungen).** (Expertise-Reversal-Schutz: das Beispiel zeigt elementar, was du dann bereits internalisiert hast.)

**Ausgangs-Slice:** `slice-authentifizierung — Authentifizierung implementieren`. DoD:
"Login funktioniert, JWT wird ausgegeben, Refresh-Token-Flow läuft,
Token-Revocation per Admin-Endpoint, Audit-Log auf Login-Versuche."

> **ID-Hinweis:** `slice-authentifizierung` (und die Sub-Slices `slice-authentifizierung-a/b/c`) sind ein
> kurs-interner Anker für dieses Worked Example und Modul 9 §Worked
> Example. Der ID-Raum *im Kurs* ist eigenständig — das DocSearch-
> Lab-Beispiel in `lab/example/` führt den entsprechenden Slice unter
> `slice-ann-suche.md`: ein ganz anderer, eigenständig benannter Slice
> (ANN-Suche), kein gemeinsamer.

**Diagnose:** zu groß. Anzeichen:
1. Mehr als drei **Liefer-Punkte** (Faustregel). Gezählt wird nur, was mit dem
   Umfang *wächst*: die Artefakte und Akzeptanzkriterien, die dieser Slice
   herstellt. **Nicht** gezählt werden die Punkte, die jede Closure gleich oft
   trägt — Gate-Läufe (`make gates` grün), Review-Report, Closure-Notiz,
   Beobachtungs-Register, Risiko-Ausgänge, die drei Paarungen. Sie sind pro
   Slice konstant und sagen über die Größe nichts; wer sie mitzählt, hält jeden
   Slice für zu groß und die Faustregel für unbrauchbar.
2. Mehr als zwei Schichten betroffen (Adapter + Service + UI + DB-Schema).
3. Kann nicht in einer Review-Sitzung geprüft werden.

**Schnitt nach Schichten oder nach Lieferwert?** Lieferwert. Schnitte
nach Schichten führen oft zu Zombie-Slices, die "fast fertig" sind.

**Schnitt-Vorschlag (drei Slices):**

| ID | DoD | Liefert |
|---|---|---|
| `slice-authentifizierung-a` | Login-Endpoint akzeptiert User/Passwort, gibt JWT zurück, Audit-Log-Eintrag entsteht. | Funktion |
| `slice-authentifizierung-b` | Refresh-Token-Flow gegen JWT, mit Ablauf-Tests. | Sicherheit |
| `slice-authentifizierung-c` | Admin-Endpoint zur Token-Revocation, mit Architekturtest gegen Direkt-DB-Zugriff. | Operativität |

**Begründung:** Jeder Schnitt-Slice ist einzeln lieferbar (kein Slice
wartet auf den nächsten). Jeder hat ≤3 *Liefer-Punkte*. Jeder berührt
höchstens zwei Schichten.

**Und die Ausgangsdatei?** `slice-authentifizierung.md` geht nach `done/`, ihre
`Gegenstand:`-Zeile nennt `-a`, `-b` und `-c`, die Liefer-Punkte bleiben leer —
die drei nennen sie in §1 unter `Übernimmt:`
([§Ein Slice, dessen Gegenstand ein anderer übernimmt](#ein-slice-dessen-gegenstand-ein-anderer-übernimmt)).

**Was *nicht* geht:** "Schicht-Slice" wie `slice-authentifizierung-db`, `slice-authentifizierung-service`,
`slice-authentifizierung-ui` — diese sind voneinander abhängig und einzeln nutzlos. Sie
landen mit hoher Wahrscheinlichkeit als Zombie in `in-progress/`.

**Der Kopf nennt die berührten Spec-Stellen.** Die Matrix weist dem Slice eine
normative Kante nach Technik und Sicht zu
([§Referenz-Richtung (SDP)](../grundlagen/referenz-richtung.md#referenz-richtung-sdp-wer-darf-wen-referenzieren));
damit sie auffindbar ist, statt im Fließtext zu verschwinden, trägt der Kopf
ein Feld dafür — die Kennung, wo das Zielelement eine trägt, sonst der
`§`-Anker, und `—`, wenn der Slice keine Spec-Stelle berührt. Daneben trägt
der Kopf `Verantwortlich:` (§Lifecycle als State Machine) und `Autor:`. Das ist die
Gegenprobe zum Schnitt: Ein Slice, der drei Spec-Stellen aus zwei Straten
nennt, ist meist zu groß geschnitten.

**§2 trennt zwei Listen.** Unter *Liefer-Punkte* steht, was mit dem Umfang
wächst und die Größen-Regel zählt; unter *Abnahme und Closure* steht, was die
Liefer-Punkte absichert und die Closure abschließt — namentlich Gate-Läufe,
Review, Closure-Notiz, Register, Risiko-Ausgänge und die drei Paarungen — und
nicht mitzählt. Bei einer Gegenstandsübernahme bleiben die Liefer-Punkte leer;
welche Pflichten dann gelten, steht in
[§Ein Slice, dessen Gegenstand ein anderer übernimmt](#ein-slice-dessen-gegenstand-ein-anderer-übernimmt).

**§1 nennt Ziel *und* Abgrenzung.** Was ein Slice ausdrücklich *nicht* tut,
gehört neben sein Ziel — das ist die **Out-of-Scope**-Disziplin des Lastenhefts
([Modul 3](../01-spec-und-architektur/modul-03-spec.md)) auf den Slice-Plan
angewandt, und aus demselben Grund: Was nicht ausdrücklich ausgeschlossen ist,
wandert im Zweifel hinein. **Je Punkt eine Begründung** — ein Ausschluss ohne
Grund ist eine Behauptung, keine Grenze. Vier Klassen tragen den Abschnitt:

1. **Ein Folge-Slice übernimmt es** — mit Kennung. Das macht aus „später" eine
   Adresse. Die Adresse muss die Sendung annehmen: Ein Folge-Slice, der den
   verwiesenen Punkt selbst ausschließt oder vor dem verweisenden schließt, ist
   keine.
2. **Bestand bleibt bewusst stehen** — mit Begründung. Sonst meldet ein Sensor
   später gegen Altbestand, den niemand entschieden hat.
3. **Es wäre ein anderer Vorgang** — trennt Arbeit am Gegenstand von Arbeit am
   Werkzeug.
4. **Schicht-Abgrenzung** — hält den Slice in seiner Schicht. Sie sagt nicht,
   *wann* etwas kommt, sondern dass es *woanders* hingehört; für einen Slice,
   der Doku ändert, ist „kein Produkt-Code" die wirksamste Selbstbindung, weil
   sie beim Review sofort prüfbar ist.

**Keine Mindestzahl, und kein Sensor darauf.** Ein Slice mit *einem* echten
Ausschluss ist besser als einer mit vier erfundenen; ob ein Ausschluss trägt,
ist ein Urteil, und ein Pflichtfeld erzeugt Pflichterfüllung. **Die Reichweite,
beide Hälften:** Der Abschnitt hat bei einem Adopter dreimal nachweisbar
getragen — jedes Mal als Adresse für Wachstum, das sonst stillschweigend
mitgenommen worden wäre. Er hat aber nicht verhindert, dass ein Slice wächst;
derselbe Bestand führt einen, der *mit* vollständigem Abschnitt von 3 auf 23
Träger wuchs. Er macht Wachstum **benennbar**, nicht unmöglich: Wer später
mitnimmt, was hier ausgeschlossen war, hat den Plan geändert, nicht nur
ergänzt.

## Worked Mini-Example: Bootstrap-Modus pro Sub-Area für einen Slice begründen

> **Wenn du Bootstrap-Modi schon routinemäßig pro Sub-Area gegen Kriterien wählst, springe zu [§Übungen](#übungen).** (Expertise-Reversal-Schutz analog zum Slice-Schnitt-Beispiel oben — wer das Modus-Konzept aus [Modul 2](../01-spec-und-architektur/modul-02-harness-bootstrap.md) bereits in der Slice-Planung einsetzt, zahlt sonst extraneous Load fürs Nochmal-Durchgehen.)

**Voraussetzung:** Du kennst das Modus-Konzept aus
[Modul 2 §Kernidee](../01-spec-und-architektur/modul-02-harness-bootstrap.md#kernidee).
Hier wird keine neue Modus-Theorie eingeführt — das Konzept wandert von
der *Diagnose* (Klassifikation des Ist-Zustands, Modul 2 §Übung 1) in die
*Wahl* (Begründung pro Sub-Area für einen kommenden Slice).

**Beispiel-Slice:** `slice-authentifizierung-a` aus dem Worked Example oben. Spec-Anker
und ADR werden in [Modul 9 §Worked Example](../03-agenten/modul-09-implementierung.md#worked-example-ein-slice-durch-den-8-schritt-workflow)
mit `LH-FA-AUTH-001` und `ADR-0007` (Service-Adapter-Layer)
konkretisiert; wir nutzen dieselben IDs hier konsistent.

**Berührte Sub-Areas (Schritt 0 der Übung — Vorbedingung):** vier
Sub-Areas — *Konventionen* (API-Pattern), *Test-Infrastruktur*,
*Audit-Logging* und *Spec-Schreibung* (Authentifizierungs-Anforderung).
Die DoD verlangt jede einzelne (Login-Endpoint → API-Pattern;
Login-Tests → Test-Infrastruktur; Audit-Log-Eintrag → Audit-Logging;
`LH-FA-AUTH-001`/`ADR-0007` → Spec-Schreibung). Identifikation ist
Klassifikations-Vorarbeit (Anwenden auf Modul-2-Vorwissen), nicht
Bewertungsleistung — Letztere folgt in Schritt 1.

**Pflichtkriterien** (vier, nicht erweitern):

1. **Konventionen-Dichte** — wieviel der berührten Doku-/Code-Sektion ist
   durch `harness/conventions.md` (oder ein gleichwertiges Artefakt) als
   Strukturregel verankert?
2. **Phase-Reife der berührten Artefakt-Sektionen** — Phase 0–5 aus der
   Phase × Modus-Matrix in [Modul 2](../01-spec-und-architektur/modul-02-harness-bootstrap.md#phasen--modus--die-zweidimensionale-reife-matrix).
3. **Evidenz- und Diskrepanz-Risiko** — wie groß ist die Gefahr, dass
   Inventur den Code-Bestand und die Doku-Aussage als divergent
   ausweist? Bei GF meist niedrig (Doc führt — Inventur prüft nur
   Code-Konformität); bei BF/Hybrid das Hauptrisiko und der Grund, warum
   das Kriterium dort die Reconciliation-Schätzung trägt.
   **Beleg-Quelle sind auch die *offenen Beobachtungen* zu dieser
   Sub-Area** — das [Beobachtungs-Register](modul-06-roadmap.md#das-beobachtungs-register).
   Ein Eintrag, der diese Sub-Area schon zweimal getroffen hat, ist genau
   das Diskrepanz-Risiko, nach dem dieses Kriterium fragt — und wird
   durch diesen Slice zum dritten Mal berührt, ist er keine Notiz mehr,
   sondern eine Lücke. Steht die Sub-Area in keiner offenen Beobachtung,
   ist *das* die Antwort und gehört genauso hin.
4. **Reconciliation-Aufwand inklusive Graduation-/Folge-Slice-Trigger** —
   wieviel Slice-Aufwand bringt BF/Hybrid mit sich, und welcher Trigger
   (eine der vier Klassen aus
   [`bootstrap.md` §Vier Trigger-Klassen](../grundlagen/bootstrap.md#vier-trigger-klassen)
   — Sync, Promotion, Cross-Reference, Acceptance — oder eine
   Folge-Slice-ID) schaltet die Sub-Area Richtung GF?

### Zwei Schritte vor der Modus-Begründung

Bevor der erste Block geschrieben wird, laufen zwei Prüfungen. Sie hängen
weder am Modus noch am Slice-Typ und stehen deshalb in **jedem** Slice-Plan —
auch bei reinem Refactor, auch wenn am Ende „alles GF" dasteht.

**Der Begründungsblock dagegen ist bedingt**, und das ist der Unterschied, den
die Gliederung tragen muss: Pflicht, sobald mindestens eine berührte Sub-Area
BF oder Hybrid ist — einer pro Sub-Area; bei reinem GF genügt der Hinweis
*„alle berührten Sub-Areas GF"*; bei reinem Refactor ohne neue
Sub-Area-Berührung entfällt **er** — nicht der Abschnitt, der ihn enthält. Ein
Abschnitt, dessen Titel nur die bedingte Hälfte nennt, lädt dazu ein, die
unbedingte mit ihr fallen zu lassen; deshalb nennt der Titel beide.

Die zwei Prüfungen:

1. **Sub-Area-Wahl prüfen.** Jede Sub-Area, die der Slice als berührt führt,
   muss das Inklusionskriterium erfüllen — drei Achsen, Schwelle ≥ 2
   ([`bootstrap.md` §Was ist eine Sub-Area?](../grundlagen/bootstrap.md#was-ist-eine-sub-area)).
   Zu grobe Sub-Areas (*„Backend"*) werden **vorher** ausdifferenziert, sonst
   trägt der Begründungsblock mehrere Modi vermischt und keiner davon ist
   prüfbar.
2. **Offene Beobachtungen sichten.** Das
   [Beobachtungs-Register](modul-06-roadmap.md#das-beobachtungs-register)
   durchgehen: Steht eine der berührten Sub-Areas dort? Dann gehört der
   Zähler-Stand ins Kriterium *Evidenz-/Diskrepanz-Risiko* — und erreicht der
   Eintrag mit diesem Slice 3×, ist er keine Notiz mehr, sondern eine Lücke und
   braucht einen eigenen Folge-Slice. **Keine Treffer sind ebenfalls eine
   Antwort** und werden notiert; sonst ist ein ungeprüfter Slice nicht von
   einem geprüften ohne Fund zu unterscheiden. Gelesen wird der **gemergte**
   Stand: Das Register ist beim Lesen so alt wie der letzte Merge —
   Erhöhungen reisen im PR mit.

Der zweite Schritt ist nicht nur Zuarbeit fürs dritte Kriterium. In einem Repo
**ohne Wellen-Betrieb** ist er der *einzige* Leser für alles, was unter der
Schwelle steht — dort gibt es keine Wellen-Eröffnung, die sichtet
([Modul 6 §Das Beobachtungs-Register](modul-06-roadmap.md#das-beobachtungs-register)).
Fällt er weg, zählt das Register weiter und niemand schaut hin.

**Sub-Area 1 — Konventionen (vollständig ausformuliert, GF):**

- *Konventionen-Dichte:* hoch. `harness/conventions.md` führt `MR-014`
  *REST-Endpunkt-Pattern* mit URL-Struktur, Status-Code-Regeln und einer
  Negativ-Bedingung gegen Direkt-DB-Zugriffe aus dem Adapter.
- *Phase-Reife:* Phase 4. Konvention steht, Code wird daran gemessen,
  Reviews zitieren `MR-014`.
- *Evidenz-/Diskrepanz-Risiko:* niedrig. Das `make lint-conventions`-
  Target prüft die Pattern-Konformität automatisch und ist als Sensor
  in `harness/README.md` §Sensors gelistet (Sensor-Zeile zitiert
  `MR-014`).
- *Reconciliation-Aufwand:* keiner. Kein Folge-Slice.
- **Modus: GF.**

**Sub-Area 2 — Test-Infrastruktur (vollständig ausformuliert, BF):**

- *Konventionen-Dichte:* niedrig. `tests/auth/` zeigt zwei abweichende
  Pfadnaming-Schemata (`test_*.py` vs. `*_test.py`); keines steht in
  `harness/conventions.md`.
- *Phase-Reife:* Phase 1 BF — Skelett-Sektion *Test-Layout* in
  `harness/conventions.md` ist mit Inventur-Auftrag kopiert (leere
  Pflicht-Felder), der Code-Bestand in `tests/auth/` füllt sie noch
  nicht (Matrix: *"Template kopiert, Inventur-Auftrag an Code"*).
- *Evidenz-/Diskrepanz-Risiko:* mittel. Inventur kann sichtbar machen,
  dass die bestehenden Tests an die Authentifizierungs-Schicht andere
  Annahmen tragen als die noch zu schreibenden — z. B. ob Mocking auf
  Adapter- oder Service-Ebene zulässig ist.
- *Reconciliation-Aufwand:* 1 Slice (`slice-RC-014t` Inventur + `MR-002`
  *Test-Layout pro Sub-Schicht* in `harness/conventions.md` ergänzen).
  Graduation-Trigger: **Sync-Trigger** setzt `MR-002` in
  `harness/README.md` und `AGENTS.md` als Quelle für künftige
  Test-Konventionen.
- **Modus: BF.**

**Sub-Area 3 — Audit-Logging (faded scaffolding, Hybrid — du
ergänzt die letzten zwei Kriterien):**

- *Konventionen-Dichte:* mittel. `harness/conventions.md` führt im
  Adaptions-Block `MR-008` *Audit-Log-Pflicht für Auth-Endpunkte* als
  abstrakte Pflicht-Adaption ("jeder Login-Versuch muss ein
  Audit-Event erzeugen"), aber kein konkretes Event-Schema. Code in
  `services/audit/` zeigt zwei unterschiedliche Event-Formate aus
  früheren Slices.
- *Phase-Reife:* Phase 3 (GF-Lesart aus der Matrix: *"Sektionen
  versprochen, Code folgt"* — die Doku verspricht eine Audit-Pflicht,
  der Code folgt erst teilweise). Die Hybrid-Diagnose entsteht **nicht
  aus der Phase**, sondern beim Modus: die Doku führt für die
  Pflicht-Aussage (GF-Richtung), aber für den Format-Standard zeigt
  der Code-Bestand Divergenz ohne Doku-Korrespondenz (BF-Symptom).
  Phase und Modus sind orthogonal — eine Sub-Area sitzt in genau
  einer Phase-Zelle, der Modus ergibt sich aus der Trigger-Richtung
  pro Kriterium.
- *Evidenz-/Diskrepanz-Risiko:* **du**.
- *Reconciliation-Aufwand:* **du**.
- **Modus: Hybrid (GF in der Pflicht-Adaption `MR-008`, BF im
  fehlenden Format-Standard).**

**Sub-Area 4 — Spec-Schreibung (knapp, GF — kein voller Block):**
`spec/lastenheft.md` §`LH-FA-AUTH-001` trägt drei Akzeptanzkriterien;
`ADR-0007` *Service-Adapter-Layer* bindet die Architektur; in Modul 9
§Worked Example werden Tests gegen `LH-FA-AUTH-001` annotiert. Damit
sind Konventionen-Dichte hoch, Phase 4, Risiko niedrig, kein
Reconciliation — **Modus: GF.** Hier reicht ein Verweis; die volle
Begründungs-Tiefe demonstrieren Sub-Areas 1–3.

**Template für den Begründungsblock** — kanonisch in
[§8 Sub-Area-Prüfungen und Modus-Begründung](../../../lab/templates/docs/plan/planning/slice.template.md)
des Slice-Plan-Templates; hier zum Lesen abgedruckt, **byte-identisch
mit dem dortigen Format**, damit Kopieren von hier oder vom Template
denselben Block ergibt:

```markdown
### Sub-Area: <Name>

- **Modus:** GF | BF | Hybrid
- **Konventionen-Dichte:** <Beleg aus `harness/conventions.md`,
  Adaptions-Block oder Code>
- **Phase-Reife:** Phase 0–5 <Begründung gegen die Phase × Modus-Matrix>
- **Evidenz-/Diskrepanz-Risiko:** <bei BF/Hybrid: was kann die
  Inventur sichtbar machen? bei GF: meist niedrig>
- **Reconciliation-Aufwand:** <Slice-Schätzung;
  Graduation-/Folge-Slice-Trigger>
```

Pro berührter Sub-Area einen Block in §8 des Slice-Plans. So läuft die
Modus-Entscheidung im Planning-Harness-Slice mit und wird in der
Closure-Notiz prüfbar.

## Übungen

* Planung eines Features über mehrere Wellen
* Bewege einen Slice durch alle vier Verzeichnisse
* **(Erschaffen — aktiviert LZ 4)** *Closure-Kriterien mit Lerneintrag formulieren.* Nimm den Slice, den du gerade nach `done/` bewegst, und schreibe seinen Closure-Block: (a) *zwei bis drei beobachtbare* Closure-Kriterien (z. B. "Replay gegen Golden Set grün", "alle DoD-Punkte als Test verlinkt") — kein "fühlt sich fertig an"; (b) *einen Lerneintrag*, der benennt, **was der Harness aus diesem Slice gelernt hat** (eine geschärfte Regel, ein neuer Sensor, eine Spec-Lücke), nicht nur "Tests grün". Pointe: Ein `done/`-Slice ohne Lerneintrag macht das Versagensmuster unsichtbar — und derselbe Fehler wird dreimal gemacht. Vorlage: §Closure im [`slice.template.md`](../../../lab/templates/docs/plan/planning/slice.template.md).
* Schneide einen zu großen Slice in zwei umsetzbare Slices
* **Bestimme und begründe Bootstrap-Modus für die vom nächsten Slice berührten Sub-Areas** — nimm einen kommenden Slice aus deinem eigenen Repo (Transferform) *oder* arbeite am Beispiel-Slice `slice-authentifizierung-a` weiter (Fallback). Schritt 0: berührte Sub-Areas identifizieren. Schritt 1: pro Sub-Area Modus bestimmen und gegen alle vier Pflichtkriterien begründen. Schritt 2: für die Hybrid-Sub-Area `Audit-Logging` aus dem Worked Mini-Example die zwei offenen Kriterien-Zeilen (*Evidenz-/Diskrepanz-Risiko*, *Reconciliation-Aufwand*) ergänzen. Output: Begründungsblock je Sub-Area aus dem Template oben, in §8 des Slice-Plans (siehe [`slice.template.md`](../../../lab/templates/docs/plan/planning/slice.template.md)). Lösungshinweise in [`../loesungen/modul-05-loesung.md`](../loesungen/modul-05-loesung.md#bestimme-und-begründe-bootstrap-modus-pro-sub-area).

## Reflexion

Vier Standardfragen aus [`reflexion-vorlage.md`](../grundlagen/reflexion-vorlage.md)
nach dem Slice-Schnitt-Versuch, der Lifecycle-Bewegung und der
Sub-Area-Modus-Begründungs-Übung. Modul-spezifische Trigger:

- **Beobachtung:** Wie groß war dein erster Schnitt? Welche Schicht hat den Zombie-Slice erzeugt? Welcher Trigger war unscharf? **Welche Sub-Area war beim Modus-Begründungsblock am schwersten zu bewerten — und woran lag das (Konventionen-Dichte unklar? Phase-Reife strittig? Trigger ohne Heimat?)?**
- **2×2-Quadrant:** Größen-Diagnose ist meist *inferential* (Planner-Skill), DoD-Pflichtfeld könnte aber *computational feedforward* sein. Modus-Begründung pro Sub-Area ist klar *inferential* — die Pflichtkriterien strukturieren die Beobachtung, ersetzen sie nicht.
- **Steering-Loop:** DoD-Punkte-Maximum als Skill? Lifecycle-Verzeichnis-Pflicht als CI-Check? **§8-Pflicht-Sektion bei BF/Hybrid als Closure-Sensor (PR-Check: "wenn berührte Sub-Area BF/Hybrid und §8 leer, blockieren")?**
- **Conceptual Change:** Kandidaten in [`lernervorstellungen.md`](../grundlagen/lernervorstellungen.md) (z. B. "Slice = Ticket = Feature", "Wenn ein Slice in done/ ist, ist er fertig", "Ein Slice hat einen Bootstrap-Modus", "Wenn der Slice klein ist, ist die berührte Sub-Area GF").

## Selbstcheck

* **(Erinnern)** Nenne die vier Lifecycle-Verzeichnisse in der Reihenfolge eines normalen Slice-Durchlaufs.
* **(Anwenden — aktiviert LZ 1)** Benenne die Triggerbedingung für *jeden* Lifecycle-Übergang: die drei Vorwärts-Übergänge (`open→next`, `next→in-progress`, `in-progress→done`) *und* die zwei Rückführungen (`in-progress→next` zu groß, `in-progress→open` Blocker) *und* den Ausgang ohne Arbeit (`open|next→done`, Gegenstand übernommen oder entfallen). Welcher der sechs ist am leichtesten zu übersehen — und warum?
* Wann darf ein Slice in `done/` landen, obwohl ein Gate rot ist?
* **(Erschaffen — aktiviert LZ 4)** Formuliere für einen Slice, den du nach `done/` bewegst, *zwei* beobachtbare Closure-Kriterien *und* einen Lerneintrag. Woran erkennst du, dass dein Lerneintrag mehr ist als "Tests grün" — welche der drei Formen (geschärfte Regel · neuer Sensor · benannte Spec-Lücke) trägt er?
* **(Analysieren — Transfer aus Modul 2)** Welche Sub-Areas berührt der nächste anstehende Slice — und welcher Modus passt für jede dieser Sub-Areas? Begründe je gegen mindestens zwei der vier Pflichtkriterien (Konventionen-Dichte · Phase-Reife · Evidenz-/Diskrepanz-Risiko · Reconciliation-Aufwand) — eine Begründung wägt die Kriterien gegeneinander, eine reine "Modus, weil Doku fehlt"-Zuordnung ist Klassifikation, kein Bewerten.
* **(Erschaffen + Bewerten — aktiviert LZ 3)** Gegeben `slice-bestell-checkout — Bestell-Checkout` mit DoD aus fünf Punkten (Warenkorb-API · Zahlungs-Integration · Bestätigungs-Mail · Lager-Abbuchung · Audit-Log): (a) Bewerte gegen die zwei Größen-Kriterien — *in einem Agenten-Lauf abschließbar* und *in einer Review-Sitzung prüfbar* — ob er zu groß ist. (b) Schlage *einen* konkreten Schnitt in zwei (oder mehr) lieferbare Slices vor und begründe den Schnitt-Typ (nach Schichten vs. nach Lieferwert).

* **(Bewerten)** Ein Slice-Plan führt vier Ausschlüsse in §1, alle ohne
  Begründung, und einer davon lautet „keine Migration auf eine andere
  Datenbank" — etwas, das ohnehin niemand erwogen hat. Welche der vier Klassen
  trägt er, welche nicht, und warum ist *ein* begründeter Ausschluss hier mehr
  wert als diese vier? Prüfe zusätzlich, ob eine Weiterleitung *„das übernimmt
  slice-<Kennung>"* eine Adresse ist: Was muss bei `slice-<Kennung>` gelten, damit sie eine
  ist?

### Selbstcheck-Rubrik

| Frage | rudimentär | solide | exzellent |
|---|---|---|---|
| Vier Lifecycle-Verzeichnisse in Reihenfolge? | zwei oder drei genannt | `open/` → `next/` → `in-progress/` → `done/`. Plus Rückführungen: `in-progress/ → next/` (zu groß), `in-progress/ → open/` (Blocker). | + Hinweis: WIP-Limit pro **Rolleninhaber** ([Modul 8](../03-agenten/modul-08-agentenrollen.md#typische-fehlvorstellungen)) auf 1 — wer mehrere Slices gleichzeitig in `in-progress/` hat, hat keine Lifecycle, sondern ein Buffet. |
| Trigger je Lifecycle-Übergang benannt? | nur ein oder zwei Übergänge, Rest "wenn jemand anfängt". | Alle sechs benannt: `open→next` (priorisiert/eingeplant, `Verantwortlich:` gesetzt) · `next→in-progress` (Implementer übernimmt, Abhängigkeiten gelöst, WIP-Limit frei; der `git mv` landet auf dem Hauptzweig, vor der Arbeit) · `in-progress→done` (Closure-Kriterien erfüllt, Lerneintrag geschrieben, jedes Risiko mit Ausgang) · `in-progress→next` (Slice zu groß, zurück zum Schneiden) · `in-progress→open` (Blocker, Priorität offen) · `open|next→done` (Gegenstand von einem anderen Slice übernommen oder entfallen — §7 nennt Kennung oder Grund, jedes Risiko hat einen Ausgang, die Liefer-Punkte bleiben leer). | + Pointe: am leichtesten übersehen werden die *Rückführungen* — `in-progress→next` und `in-progress→open` —, weil sie wie "Scheitern" aussehen, in Wahrheit aber die Lifecycle-Disziplin tragen: ein Slice, der zu groß war, gehört sichtbar zurück, nicht still weitergeschoben. WIP-Limit pro Rolleninhaber = 1 ist eine harte Größe, kein Vorschlag — pro Lauf, nicht pro Rolle: mehrere Läufe derselben Person zählen einzeln, wenn `Verantwortlich:` sie per Zweig unterscheidet und jeder in seinem eigenen Arbeitsbaum läuft (`git worktree` oder Klon, [§Lifecycle als State Machine](#lifecycle-als-state-machine); [Modul 8](../03-agenten/modul-08-agentenrollen.md#typische-fehlvorstellungen)). |
| Slice in `done/` bei rotem Gate — wann? | "Gar nicht." | Nur mit dokumentiertem Carveout (Modul 7), der den roten Gate-Status auf Trigger schaltet. | + Unterscheidung Carveout (Ausnahme, mit Folge-Slice) vs. bootstrap-aware Gate (Stufung, mit Hochschalt-Trigger, Modul 13). Die volle Werkzeug-Triade inkl. *BF-Sub-Area-Markierung* (Sub-Area-Kontext, kein Closure-Werkzeug) wird in [Modul 7 §Worked Example A Schritt 6](../02-planung/modul-07-carveouts.md#worked-example-a-einen-carveout-dokumentieren) disambiguiert. |
| Closure-Kriterien + Lerneintrag formuliert? | "Tests grün, fertig." — kein beobachtbares Kriterium, kein Lerneintrag. | Zwei beobachtbare Closure-Kriterien (z. B. Replay grün, DoD-Punkte als Test verlinkt) *und* ein Lerneintrag in einer der drei Formen (geschärfte Regel · neuer Sensor · benannte Spec-Lücke). | + Pointe: der Lerneintrag schließt den Steering Loop — ohne ihn bleibt das Versagensmuster unsichtbar und wiederholt sich. Exzellent benennt, *welche* künftige Wiederholung der Eintrag verhindert (Vorhersage), nicht nur, was passiert ist. |
| `slice-bestell-checkout` (5-Punkte-DoD) bewerten und schneiden? | "Zu groß, irgendwie aufteilen." — kein Kriterien-Bezug, kein benannter Schnitt-Typ. | Gegen beide Größen-Kriterien begründet zu groß (>3 DoD-Punkte, nicht in einem Lauf abschließbar/einer Sitzung prüfbar) + konkreter Schnitt in einzeln lieferbare Slices mit benanntem Schnitt-Typ (Lieferwert: z. B. „Warenkorb→Zahlung→Bestätigung“ je eigenständig). | + Begründung, *warum* Lieferwert statt Schichten: jeder Schnitt-Slice liefert allein Wert und wartet nicht auf den nächsten; Gegenbeispiel, wann ein Schichtschnitt Zombie-Slices erzeugt (Lager-Abbuchung ohne Checkout liefert nichts Prüfbares). |
| Modus pro Sub-Area für den nächsten Slice? | berührte Sub-Areas nur teilweise identifiziert; Modus genannt ohne Kriterien-Bezug ("BF, weil Doku fehlt"). | berührte Sub-Areas vollständig identifiziert *und in passender Granularität* (Sub-Area-Wahl gegen die drei Inklusions-Achsen aus [`bootstrap.md` §Was ist eine Sub-Area?](../grundlagen/bootstrap.md#was-ist-eine-sub-area) prüfbar — vorgelagertes Granularitäts-Gate, *nicht* zu verwechseln mit den vier Modus-Kriterien); Modus je Sub-Area bestimmt; Begründung nutzt mindestens zwei der vier Pflichtkriterien (Konventionen-Dichte, Phase-Reife, Evidenz-/Diskrepanz-Risiko, Reconciliation-Aufwand). | + Begründung nutzt *alle vier* Pflichtkriterien · BF/Hybrid benennt expliziten Reconciliation- oder Graduation-Trigger (Trigger-Klasse nach [`bootstrap.md` §Vier Trigger-Klassen](../grundlagen/bootstrap.md#vier-trigger-klassen) — Sync/Promotion/Cross-Reference/Acceptance — oder Folge-Slice-ID) · Evidenz aus Code, Doku oder `harness/conventions.md` namentlich genannt. |

## Weiterlesen

* Welle-Self-Close-Konvention als Hard Rule: `pt9912/grid-gym` in [`../grundlagen/fallstudien.md`](../grundlagen/fallstudien.md)
* Nächstes Modul: [Modul 6 — Roadmap Engineering](modul-06-roadmap.md)
