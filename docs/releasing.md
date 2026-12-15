# Ein Release machen

Der Ablauf, nach dem ein Release-Tag gesetzt wird. **Die Regeln stehen nicht
hier**, sondern in [`AGENTS.md` §6](../AGENTS.md#6-release) — Reihenfolge,
Versionsstufen, Unwiderruflichkeit des Tags — und [§5](../AGENTS.md#5-commits)
— Commit, Push und Tag sind drei getrennte Freigaben. Diese Datei führt nur die
Schritte und was dabei zu prüfen ist; ändert sich eine Regel, ändert sie sich
dort.

Was ausgeliefert wird: ein Bundle, `lab-regelwerk.zip` (`regelwerk/` und
`templates/` parallel), mit dem Prüfsummen-Asset `SHA256SUMS`. Der Workflow
[`templates-release.yml`](../.github/workflows/templates-release.yml) baut es bei
jedem Tag `vX.Y.Z`.

## 1. Vor dem Tag

- [ ] Alle Änderungen sind committet **und gepusht**; `git status` ist sauber und
      `main` gleicht `origin/main`.
- [ ] `make check` ist grün (`docs-check` 0 ERROR, `alignment-check` 0 WARN).
- [ ] `make bundle-check` ist grün — das Bundle wird so gebaut und geprüft, wie
      der Workflow es tut.
- [ ] Die CI auf dem Stand, der getaggt wird, ist grün (`gh run list --branch main`).
- [ ] Jede Welle seit dem letzten Tag hat ihren Eintrag in
      [`CHANGELOG.md`](../CHANGELOG.md), und die `Stand:`-Zeile in
      [`lab/regelwerk/README.md`](../lab/regelwerk/README.md) nennt die letzte
      Welle, die `lab/regelwerk/` berührt hat.

## 2. Version bestimmen

Den letzten Tag nennt `git describe --tags --abbrev=0`. Die Wellen seit diesem
Tag stehen im CHANGELOG. Die Stufe folgt aus der **höchsten** Änderung unter
ihnen, nach [`AGENTS.md` §6](../AGENTS.md#6-release): MAJOR bei Asset-Entfernung
oder Layout-Bruch, MINOR bei jeder Regel-Änderung, PATCH nur bei Korrekturen ohne
Regel-Änderung.

## 3. Tag setzen

Der Tag ist der einzige Schritt der Kette, den keiner zurücknehmen kann. Er
braucht deshalb eine **eigene, ausdrückliche Freigabe** — auch wenn Commit und
Push schon freigegeben waren.

```bash
git tag vX.Y.Z <commit>
git push origin vX.Y.Z
```

## 4. Workflow abwarten

Der Push des Tags startet `templates-release`.

```bash
gh run list --workflow templates-release --limit 1
gh run watch <lauf-id>
```

Die Lauf-ID wird für die Roadmap-Zeile gebraucht. Wird der Lauf rot, wird der Tag
**nicht** bewegt und nicht gelöscht: Der Fehler wird behoben und im **nächsten**
Release ausgeliefert (§6).

## 5. Stichprobe im veröffentlichten Bundle

Der Meilenstein gilt erst nach dieser Stichprobe, nicht schon bei grünem Workflow.

- [ ] `gh release view vX.Y.Z` zeigt `lab-regelwerk.zip` und `SHA256SUMS`.
- [ ] `releases/latest` zeigt auf den neuen Tag.
- [ ] Beide Assets in ein **neues, leeres** Verzeichnis laden, nicht ins Repo,
      und dort prüfen: `sha256sum -c SHA256SUMS`.
- [ ] Das ZIP entpacken und stichprobenartig öffnen: ein Modul unter
      `regelwerk/`, eine Vorlage unter `templates/`, ein Verweis von der einen
      auf die andere (`../templates/…` löst netzlos auf).

## 6. Roadmap-Zeile

Die Zeile in [`roadmap.md` §Meilensteine](roadmap.md#meilensteine) kommt **nach**
dem Lauf, weil sie seine ID braucht: `| vX.Y.Z | <Wellen> | erfüllt | erreicht
<Datum> (Lauf <ID>) |`, oben in der Tabelle. Commit-Form: `docs(roadmap): …`.
