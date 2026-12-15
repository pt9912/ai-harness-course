#!/usr/bin/env bash
# Team-Sim — Replay fuer Nebenlaeufigkeits-Szenarien (Modul-12-Bauform).
# KEIN Gate: laeuft auf Anlass, nicht in make check. Topologie je Lauf frisch:
# bare origin.git + zwei Clones (alice, bob) — die Team-Topologie, nicht
# Worktrees (die teilen ein .git und modellieren EINEN Entwickler — genau das
# probt s34, dort auf alices Klon).
# Erwartungen sind VORAB notiert (manifest.yaml, README-Tabelle); auch stille
# Ausgaenge sind Erwartungen.
#
# Aufruf:  bash run.sh              alle Gruppen
#          bash run.sh s04 s06      nur diese Gruppen (Kennung = Praefix der Verdikte)
# Umgebung: SIM_WORK=<dir>  Arbeitsverzeichnis (sonst mktemp; bleibt liegen)
#           SIM_CLEAN=1     Arbeitsverzeichnis nach dem Lauf entfernen
# Ergebnis: $WORK/ergebnis.tsv — je Verdikt eine Zeile (Szenario, erwartet,
#           beobachtet, PASS|FAIL|KAPUTT) unter einem Kopf mit Datum, Image,
#           Repo-Stand und Seed-Hash; der Lauf ist damit belegbar, nicht nur
#           notiert.
set -u
HIER="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$HIER/../.." && pwd)"
DIGEST="$(grep -m1 '^DCHECK_DIGEST' "$REPO_ROOT/Makefile" 2>/dev/null | sed 's/.*= *//')"
# Fail-closed: ohne Digest liefen die Git-Szenarien "gruen" und die
# Docker-Szenarien scheiterten kryptisch — ein halb-bestehender kaputter
# Lauf. Der Harness lebt im Kurs-Repo; die Kopie-Grenze steht im README.
[ -n "$DIGEST" ] || { echo "FEHLER: DCHECK_DIGEST nicht gefunden — run.sh braucht das Kurs-Repo (../../Makefile)."; exit 2; }
IMG="ghcr.io/pt9912/d-check@${DIGEST}"
WORK="${SIM_WORK:-$(mktemp -d)}"
TSV="$WORK/ergebnis.tsv"
PASS=0; FAIL=0; KAPUTT=0
SELECT="$*"

# ---- Ergebnisdatei: Kopf traegt, was den Lauf bestimmt --------------------
mkdir -p "$WORK"
{
  echo "# team-sim ergebnis"
  echo "# datum: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "# image: $IMG"
  echo "# repo: $(git -C "$REPO_ROOT" rev-parse --short HEAD 2>/dev/null || echo unbekannt)"
  echo "# seed: $(cd "$HIER/seed" && find . -type f | sort | xargs sha256sum | sha256sum | cut -c1-12)"
  printf 'szenario\terwartet\tbeobachtet\tverdikt\n'
} > "$TSV"

topo() {  # frische Topologie
  rm -rf "$WORK/sim"; mkdir -p "$WORK/sim"; cd "$WORK/sim"
  git init -q --bare -b main origin.git
  git clone -q origin.git seedclone 2>/dev/null && cd seedclone
  cp -r "$HIER/seed/." . && git add -A && git -c user.name=seed -c user.email=s@s commit -qm "seed" && git push -q origin main
  cd "$WORK/sim"
  git clone -q origin.git alice 2>/dev/null && git clone -q origin.git bob 2>/dev/null
  # Wachsamkeit gegen den Leer-Checkout-Fehler des ersten Laufs:
  [ -f alice/.d-check.yml ] || { echo "TOPO-DEFEKT: alice leer"; exit 9; }
  for w in alice bob seedclone; do git -C $w config user.name $w; git -C $w config user.email $w@sim; done
}
# Volle Ausgabe, kein tail: ein zweiter Befund schoebe den erwarteten Code
# sonst aus dem Fenster; die Verdikte zeigen selbst nur die letzte Zeile.
dcheck() { docker run --rm --network none -v "$1:/repo:ro" "$IMG" 2>&1; }
# Wie dcheck, aber mit eigenen Argumenten. Den Exit-Code traegt die
# Kommando-Substitution selbst: out=$(dcheck_args "$d" --trace); rc=$?
dcheck_args() { docker run --rm --network none -v "$1:/repo:ro" "$IMG" "${@:2}" 2>&1; }
# Befund-Zeile gezielt: <datei>:<zeile> TAB <target> TAB <code>. Ein Code
# irgendwo in der Ausgabe reichte nicht — wave-drift auf dem falschen Ziel
# waere sonst auch "bestanden".
befund() { printf '%s' "$1" | grep -q "$(printf '\t%s\t%s' "$2" "$3")"; }
# Wie befund(), pinnt zusaetzlich den FUNDORT: Datei, Ziel und Code muessen in
# DERSELBEN Zeile stehen. Zwei Bedingungen, die verschiedene Zeilen erfuellen,
# sind kein Nachweis — der Verdikt-Text nennt die Datei, also gehoert sie in
# die Pruefung.
befund_in() { # $1 out  $2 datei  $3 target  $4 code
  printf '%s' "$1" | grep -q "^$2:[0-9]*$(printf '\t%s\t%s' "$3" "$4")"
}
# Wie befund_in(), mit fester Zeile: $2 ist <datei>:<zeile>.
befund_an() { # $1 out  $2 datei:zeile  $3 target  $4 code
  printf '%s' "$1" | grep -q "^$2$(printf '\t%s\t%s' "$3" "$4")"
}
# Stille: die Summenzeile nennt NULL Befunde. Ein blosses "0 Befund" traefe
# auch "10 Befund(e)" und meldete Stille ueber einem lauten Lauf; das Komma
# davor macht die Ziffer eindeutig. Ueber die ganze Ausgabe statt `tail -1`,
# weil die Zeilenreihenfolge von d-check nicht festgelegt ist.
still() { printf '%s' "$1" | grep -qE ', 0 Befund'; }
verdikt() { # $1 name  $2 erwartet  $3 beobachtet  $4 ok(0/1)
  if [ "$4" = 0 ]; then echo "  PASS  $1"; PASS=$((PASS+1)); v=PASS;
  else echo "  FAIL  $1"; echo "        erwartet:  $2"; echo "        beobachtet: $3"; FAIL=$((FAIL+1)); v=FAIL; fi
  printf '%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$v" >> "$TSV"
}
# Vorbedingungs-Schritt: scheitert er, ist das Szenario KAPUTT, nicht FAIL —
# ein Verdikt ueber einen Zustand, der nie hergestellt wurde, waere keines.
schritt() { "$@" || { echo "  KAPUTT ($CUR): Schritt fehlgeschlagen: $*"; printf '%s\t%s\t%s\t%s\n' "$CUR" "Vorbedingung" "Schritt fehlgeschlagen: $*" "KAPUTT" >> "$TSV"; KAPUTT=$((KAPUTT+1)); return 1; }; }
lauf() { # $1 gruppen-kennung  $2 funktion
  if [ -n "$SELECT" ]; then case " $SELECT " in *" $1 "*) ;; *) return 0;; esac; fi
  CUR="$1"; "$2" || true
}

s01_doppel_anspruch() {
  topo
  # alice beansprucht slice-003 auf main (Datei anlegen + mv-Aequivalent: neu in in-progress)
  cd "$WORK/sim/alice"; printf '# Slice slice-003\n\n**Welle:** wave-2-ausbau\n\n**Verantwortlich:** alice.\n' > docs/plan/planning/in-progress/slice-003-ausbau.md
  schritt git add -A && schritt git commit -qm "claim slice-003 (alice)" && schritt git push -q origin main || return 1
  # bob, OHNE zu pullen, beansprucht denselben Slice auf seinem main
  cd "$WORK/sim/bob"; printf '# Slice slice-003\n\n**Welle:** wave-2-ausbau\n\n**Verantwortlich:** bob.\n' > docs/plan/planning/in-progress/slice-003-ausbau.md
  schritt git add -A && schritt git commit -qm "claim slice-003 (bob)" || return 1
  out=$(git push origin main 2>&1); rc=$?
  [ $rc -ne 0 ] && echo "$out" | grep -q "rejected\|fetch first\|fast-forward" && ok=0 || ok=1
  verdikt "s01 Doppel-Anspruch: zweiter Push laut abgelehnt" "push rejected (non-fast-forward)" "rc=$rc" $ok
  # und nach dem Pull SIEHT bob den Anspruch samt Inhaber
  git pull -q --no-rebase origin main 2>/dev/null
  # Merge-Konflikt in der Datei selbst ist auch "laut" — beides akzeptabel:
  if git ls-files -u | grep -q slice-003; then ok=0; beob="Merge-Konflikt in der Slice-Datei (laut)"; else grep -q "alice" docs/plan/planning/in-progress/slice-003-ausbau.md && ok=0 && beob="alice als Inhaber sichtbar" || { ok=1; beob="weder Konflikt noch Inhaber sichtbar"; }; fi
  verdikt "s01b Anspruch nach Pull sichtbar oder Konflikt laut" "sichtbar/Konflikt" "$beob" $ok
}

s02_stille_nummer() {
  topo
  cd "$WORK/sim/alice"; schritt git switch -qc a/cache || return 1; printf '# Slice slice-003: Cache\n' > docs/plan/planning/open/slice-003-cache.md
  schritt git add -A && schritt git commit -qm "slice-003-cache" && schritt git push -q origin a/cache || return 1
  cd "$WORK/sim/bob"; schritt git switch -qc b/index || return 1; printf '# Slice slice-003: Index\n' > docs/plan/planning/open/slice-003-index.md
  schritt git add -A && schritt git commit -qm "slice-003-index" && schritt git push -q origin b/index || return 1
  # beide "PRs" mergen
  cd "$WORK/sim/seedclone" && git fetch -q origin && git merge -q --no-edit origin/a/cache >/dev/null 2>&1 && git merge -q --no-edit origin/b/index >/dev/null 2>&1; rc=$?
  n=$(ls docs/plan/planning/open/slice-003-*.md 2>/dev/null | wc -l)
  [ $rc -eq 0 ] && [ "$n" = 2 ] && ok=0 || ok=1
  verdikt "s02 stille Nummern-Kollision: Merge glatt, zwei slice-003" "rc=0, 2 Dateien" "rc=$rc, $n Dateien" $ok
}

s03_register_doppelzeile() {
  topo
  cd "$WORK/sim/alice"; schritt git switch -qc a/beo || return 1
  sed -i 's/| 1× | slice-001 |/| 2× | slice-001, slice-003 |/' docs/plan/planning/observations.md
  schritt git add -A && schritt git commit -qm "BEO-001 erhoeht" && schritt git push -q origin a/beo || return 1
  cd "$WORK/sim/bob"; schritt git switch -qc b/beo || return 1
  printf '| BEO-005 | Fixture-Pfade driften (neu benannt) | Kern | 1× | slice-004 | offen |\n' >> docs/plan/planning/observations.md
  schritt git add -A && schritt git commit -qm "neue Zeile fuers selbe Phaenomen" && schritt git push -q origin b/beo || return 1
  cd "$WORK/sim/seedclone" && git fetch -q && git merge -q --no-edit origin/a/beo >/dev/null 2>&1 && git merge -q --no-edit origin/b/beo >/dev/null 2>&1; rc=$?
  zeilen=$(grep -c "Fixture-Pfade driften" docs/plan/planning/observations.md)
  [ $rc -eq 0 ] && [ "$zeilen" = 2 ] && ok=0 || ok=1
  verdikt "s03 Register (mit Abstand): Doppel-Zeile mergt STILL" "rc=0, 2 Zeilen fuers selbe Phaenomen" "rc=$rc, $zeilen Zeilen" $ok
}

# s04 — Offene Wellen: Singleton (mode one) gegen Bijektion (mode many),
# beide Richtungen der Bijektion. Reihenfolge der Verdikte: a b e f i.
s04_zwei_wellen_und_waves() {
  topo
  cd "$WORK/sim/alice"
  printf '# Welle wave-2-ausbau: Ausbau\n\n**Verantwortlich:** bob. **Datum:** 2026-08-16.\n' > docs/plan/planning/wave-2-ausbau.md
  sed -i 's|- \[wave-1-basis\](../wave-1-basis.md)|- [wave-1-basis](../wave-1-basis.md)\n- [wave-2-ausbau](../wave-2-ausbau.md)|' docs/plan/planning/in-progress/roadmap.md
  sed -i '/wave-2-ausbau | wave-1 done/d' docs/plan/planning/in-progress/roadmap.md
  schritt git add -A && schritt git commit -qm "zweite offene Welle" && schritt git push -q origin main || return 1
  out=$(dcheck "$WORK/sim/alice"); still "$out" && ok=0 || ok=1
  verdikt "s04a zwei offene Wellen: planning ohne waves GRUEN" "0 Befunde" "$(echo "$out"|tail -1)" $ok
  # waves einschalten -> Singleton-Semantik (Default mode: one) muss beissen
  printf '  waves:\n    dir: docs/plan/planning\n    glob: "wave-*.md"\n    results-glob: "wave-*-results.md"\n' >> .d-check.yml
  out=$(dcheck "$WORK/sim/alice"); befund "$out" "docs/plan/planning" "wave-drift" && ok=0 || ok=1
  verdikt "s04b waves.dir an: Singleton meldet wave-drift" "wave-drift (target: Verzeichnis)" "$(echo "$out"|tail -1)" $ok
  # Bijektion statt Singleton (d-check v0.62.0, der CR dieses Repos): derselbe
  # Zustand unter mode: many — Kennungs-Mengen in beide Richtungen, Marker aussen vor.
  printf '    mode: many\n' >> .d-check.yml
  out=$(dcheck "$WORK/sim/alice"); still "$out" && ok=0 || ok=1
  verdikt "s04e waves.dir + mode: many: zwei offene Wellen GRUEN" "0 Befunde" "$(echo "$out"|tail -1)" $ok
  # Gegenprobe: die Bijektion muss beissen — dritte Welle flach OHNE Zeiger.
  # Ohne diesen Lauf waere "many prueft die Liste" nur behauptet (gruen ist
  # auch ein Sensor, der nichts liest).
  printf '# Welle wave-3-x: X\n\n**Verantwortlich:** alice. **Datum:** 2026-08-22.\n' > docs/plan/planning/wave-3-x.md
  out=$(dcheck "$WORK/sim/alice"); befund "$out" "wave-3" "wave-drift" && ok=0 || ok=1
  verdikt "s04f many: Datei ohne Zeiger meldet wave-drift (Bijektion beisst)" "wave-drift (target: wave-3)" "$(echo "$out"|tail -1)" $ok
  # Die andere Richtung: Zeiger ohne Datei. Bare Kennung statt Link, damit
  # allein die Bijektion spricht und nicht zusaetzlich `links` (target-missing).
  rm docs/plan/planning/wave-3-x.md
  sed -i 's|^- \[wave-2-ausbau\](../wave-2-ausbau.md)$|- [wave-2-ausbau](../wave-2-ausbau.md)\n- wave-5-x (Zeiger ohne Datei)|' docs/plan/planning/in-progress/roadmap.md
  out=$(dcheck "$WORK/sim/alice"); befund "$out" "wave-5" "wave-drift" && ok=0 || ok=1
  verdikt "s04i many: Zeiger ohne Datei meldet wave-drift (beide Richtungen)" "wave-drift (target: wave-5)" "$(echo "$out"|tail -1)" $ok
}

s04g_eroeffnet_unter_waves() {
  # Der Handbuch-Fall: EINE Welle eroeffnet (Zeiger steht), nichts beansprucht
  # (Marker steht, in-progress/ leer). Unter mode: one absichtlich rot — der
  # Block wird gegen genau eine Datei gehalten —, unter many gruen. Bewusst
  # NICHT der s04c-Zustand mit zwei flachen Wellen: dort ist one zufaellig
  # gruen, weil der Bool-Vergleich bei stehendem Marker nur "ungleich 1" prueft.
  topo
  cd "$WORK/sim/alice"
  schritt git mv docs/plan/planning/in-progress/slice-001-kern.md docs/plan/planning/open/ || return 1
  sed -i 's|^- \[wave-1-basis\](../wave-1-basis.md)$|- [wave-1-basis](../wave-1-basis.md)\n\nNichts in Arbeit.|' docs/plan/planning/in-progress/roadmap.md
  printf '  waves:\n    dir: docs/plan/planning\n    glob: "wave-*.md"\n    results-glob: "wave-*-results.md"\n' >> .d-check.yml
  schritt git add -A && schritt git commit -qm "Welle eroeffnet, nichts beansprucht, waves im Default" && schritt git push -q origin main || return 1
  out=$(dcheck "$WORK/sim/alice"); befund "$out" "docs/plan/planning" "wave-drift" && ok=0 || ok=1
  verdikt "s04g eine Welle eroeffnet + Marker, mode one: wave-drift (Singleton)" "wave-drift (target: Verzeichnis)" "$(echo "$out"|tail -1)" $ok
  printf '    mode: many\n' >> .d-check.yml
  out=$(dcheck "$WORK/sim/alice"); still "$out" && ok=0 || ok=1
  verdikt "s04h dito unter mode many: GRUEN (Marker geht nicht ein)" "0 Befunde" "$(echo "$out"|tail -1)" $ok
}

s04c_leerer_anspruch() {
  # Spiegelrichtung zur bekannten Negativ-Probe (Marker BEI beanspruchtem Slice
  # meldet rot): offene Wellen in der Liste UND nichts beansprucht — der
  # baseline-legitime Zustand nach der Wellen-Eroeffnung. Misst, dass der
  # Waechter die MARKER-Haelfte prueft und die Liste ihn nicht stoert.
  topo
  cd "$WORK/sim/alice"
  printf '# Welle wave-2-ausbau: Ausbau\n\n**Verantwortlich:** bob. **Datum:** 2026-08-16.\n' > docs/plan/planning/wave-2-ausbau.md
  sed -i 's|- \[wave-1-basis\](../wave-1-basis.md)|- [wave-1-basis](../wave-1-basis.md)\n- [wave-2-ausbau](../wave-2-ausbau.md)|' docs/plan/planning/in-progress/roadmap.md
  sed -i '/wave-2-ausbau | wave-1 done/d' docs/plan/planning/in-progress/roadmap.md
  # Anspruch zuruecknehmen: in-progress/ traegt keinen Slice mehr ...
  schritt git mv docs/plan/planning/in-progress/slice-001-kern.md docs/plan/planning/open/ || return 1
  # ... und der Ruhe-Marker tritt NEBEN die Liste, nicht an ihre Stelle.
  sed -i 's|- \[wave-2-ausbau\](../wave-2-ausbau.md)|- [wave-2-ausbau](../wave-2-ausbau.md)\n\nNichts in Arbeit.|' docs/plan/planning/in-progress/roadmap.md
  schritt git add -A && schritt git commit -qm "Anspruch zurueck, Ruhe-Marker neben der Liste" && schritt git push -q origin main || return 1
  out=$(dcheck "$WORK/sim/alice"); still "$out" && ok=0 || ok=1
  verdikt "s04c Marker NEBEN Liste (Wellen offen, nichts beansprucht): planning GRUEN" "0 Befunde" "$(echo "$out"|tail -1)" $ok
  # Gegenprobe, zweite Richtung derselben Aequivalenz: Marker weg, in-progress/
  # weiter leer. Ohne diesen Lauf waere "haelt in BEIDE Richtungen" behauptet.
  sed -i '/^Nichts in Arbeit\.$/d' docs/plan/planning/in-progress/roadmap.md
  schritt git add -A && schritt git commit -qm "Marker entfernt (Gegenprobe)" && schritt git push -q origin main || return 1
  out=$(dcheck "$WORK/sim/alice"); echo "$out" | grep -q "planning-drift" && ok=0 || ok=1
  verdikt "s04d Marker FEHLT bei leerem in-progress/: planning ROT" "planning-drift (Ruhe-Marker fehlt)" "$(echo "$out"|tail -1)" $ok
}

s05_mr_hybrid() {
  topo
  cd "$WORK/sim/alice"; schritt git switch -qc a/mr || return 1
  mkdir -p harness/conventions && printf '# MR-001: Alpha\n' > harness/conventions/MR-001-alpha.md
  sed -i 's/| MR-000 | 2026-08-16 | Baseline-Aussage |/| MR-000 | 2026-08-16 | Baseline-Aussage |\n| MR-001 | 2026-08-16 | Alpha |/' harness/conventions.md
  schritt git add -A && schritt git commit -qm "MR-001 alpha" && schritt git push -q origin a/mr || return 1
  cd "$WORK/sim/bob"; schritt git switch -qc b/mr || return 1
  mkdir -p harness/conventions && printf '# MR-001: Beta\n' > harness/conventions/MR-001-beta.md
  sed -i 's/| MR-000 | 2026-08-16 | Baseline-Aussage |/| MR-000 | 2026-08-16 | Baseline-Aussage |\n| MR-001 | 2026-08-16 | Beta |/' harness/conventions.md
  schritt git add -A && schritt git commit -qm "MR-001 beta" && schritt git push -q origin b/mr || return 1
  cd "$WORK/sim/seedclone" && git fetch -q && git merge -q --no-edit origin/a/mr >/dev/null 2>&1
  git merge --no-edit origin/b/mr >/dev/null 2>&1; rc=$?
  dateien=$(ls harness/conventions/MR-001-*.md 2>/dev/null | wc -l)
  konflikt=$([ $rc -ne 0 ] && git ls-files -u | grep -q conventions.md && echo ja || echo nein)
  [ "$dateien" = 2 ] && [ "$konflikt" = ja ] && ok=0 || ok=1
  verdikt "s05 MR-Hybrid: Dateien still (2x MR-001), Index-Zeile LAUT" "2 Dateien + Index-Konflikt" "$dateien Dateien, Konflikt=$konflikt" $ok
}

s06_branch_protection() {
  topo
  cat > "$WORK/sim/origin.git/hooks/pre-receive" <<'HOOK'
#!/bin/sh
while read old new ref; do
  [ "$ref" = "refs/heads/main" ] && echo "main ist geschuetzt (Branch-Protection-Simulation)" && exit 1
done
exit 0
HOOK
  chmod +x "$WORK/sim/origin.git/hooks/pre-receive"
  cd "$WORK/sim/alice"; printf '# Slice slice-003\n\n**Verantwortlich:** alice.\n' > docs/plan/planning/in-progress/slice-003-ausbau.md
  schritt git add -A && schritt git commit -qm "claim auf main" || return 1
  out=$(git push origin main 2>&1); rc=$?
  [ $rc -ne 0 ] && echo "$out" | grep -q "geschuetzt" && ok=0 || ok=1
  verdikt "s06 Branch-Protection: TA-7-Anspruch scheitert am Hook" "push abgelehnt (Hook-Meldung)" "rc=$rc" $ok
}

s07_sichtung_liest_alt() {
  topo
  cd "$WORK/sim/alice"; schritt git switch -qc a/closure || return 1
  sed -i 's/| 1× | slice-001 |/| 3× | slice-001, slice-005, slice-006 |/' docs/plan/planning/observations.md
  schritt git add -A && schritt git commit -qm "BEO-001 auf 3x (im PR)" && schritt git push -q origin a/closure || return 1
  cd "$WORK/sim/bob" && git pull -q origin main
  stand=$(grep -o "| [0-9]×" docs/plan/planning/observations.md | head -1)
  [ "$stand" = "| 1×" ] && ok=0 || ok=1
  verdikt "s07 Sichtung liest gemergten Stand: 1x trotz 3x im offenen PR" "1×" "$stand" $ok
}

# s08 — Closure-Seite unter Nebenlaeufigkeit (Modul 6 §Wellen-Closure-Prozedur,
# Schritt 1 "Alle Slices der Welle liegen in done/" ist Prozedur, kein Sensor).
s08_closure_unter_anspruch() {
  topo
  cd "$WORK/sim/bob"; schritt git switch -qc b/arbeit || return 1
  sed -i 's/^Offen\.$/In Arbeit: Kern-Modul, erster Schnitt./' docs/plan/planning/in-progress/slice-001-kern.md
  schritt git add -A && schritt git commit -qm "slice-001: Arbeit im PR" && schritt git push -q origin b/arbeit || return 1
  # alice schliesst wave-1-basis auf main — schlampig: Zeile im Register, keine Ergebnisnotiz
  cd "$WORK/sim/alice"
  printf '  waves:\n    dir: docs/plan/planning\n    glob: "wave-*.md"\n    results-glob: "wave-*-results.md"\n    mode: many\n' >> .d-check.yml
  schritt git mv docs/plan/planning/wave-1-basis.md docs/plan/planning/done/ || return 1
  sed -i '/^- \[wave-1-basis\](..\/wave-1-basis.md)$/d' docs/plan/planning/in-progress/roadmap.md
  printf '| wave-1-basis | 2026-08-22 | done/wave-1-results.md |\n' >> docs/plan/planning/in-progress/roadmap.md
  schritt git add -A && schritt git commit -qm "wave-1-basis geschlossen (ohne Notiz)" && schritt git push -q origin main || return 1
  out=$(dcheck "$WORK/sim/alice"); befund "$out" "wave-1" "wave-results-missing" && ok=0 || ok=1
  verdikt "s08a Welle geschlossen ohne Ergebnisnotiz: wave-results-missing" "wave-results-missing (target: wave-1)" "$(echo "$out"|tail -1)" $ok
  # sauber nachgezogen: Ergebnisnotiz liegt — der Slice der Welle ist weiter
  # beansprucht (in-progress/, und in bobs offenem PR): sieht das ein Sensor?
  printf '# Welle 1 — Basis — Closure-Notiz\n\n**Welle:** wave-1-basis\n\nGeliefert: Kern-Schnittstelle. Offen geblieben: slice-001.\n' > docs/plan/planning/done/wave-1-results.md
  schritt git add -A && schritt git commit -qm "wave-1-results" && schritt git push -q origin main || return 1
  out=$(dcheck "$WORK/sim/alice"); still "$out" && ok=0 || ok=1
  verdikt "s08b Welle sauber geschlossen, Slice der Welle weiter beansprucht: STILL" "0 Befunde (kein Sensor sieht den Widerspruch)" "$(echo "$out"|tail -1)" $ok
}

# s09 — Vorvergabe (source-precedence §Vergabe: "lokal ableitbar hat eine
# Grenze — den PR-Rest faengt das Schema nicht"; TB-010).
s09_vorvergabe() {
  topo
  # wave-1-basis §4 vergibt slice-002 (Rand) — ohne Datei. bob zieht dieselbe
  # Nummer fuer etwas anderes, im PR.
  cd "$WORK/sim/bob"; schritt git switch -qc b/cache || return 1
  printf '# Slice slice-002: Cache\n\n**Welle:** ohne Welle\n\n**Verantwortlich:** bob.\n' > docs/plan/planning/open/slice-002-cache.md
  schritt git add -A && schritt git commit -qm "slice-002-cache" && schritt git push -q origin b/cache || return 1
  cd "$WORK/sim/seedclone" && git fetch -q && git merge -q --no-edit origin/b/cache >/dev/null 2>&1; rc=$?
  plan=$(grep -c "slice-002 (Rand)" docs/plan/planning/wave-1-basis.md)
  out=$(dcheck "$WORK/sim/seedclone"); still "$out" && d=0 || d=1
  [ $rc -eq 0 ] && [ "$plan" = 1 ] && [ $d = 0 ] && ok=0 || ok=1
  verdikt "s09 Vorvergabe: slice-002 im Wellen-Plan, anderswo vergeben — STILL" "Merge rc=0, beide Bedeutungen, 0 Befunde" "rc=$rc, Plan-Nennung=$plan, $(echo "$out"|tail -1)" $ok
}

# s10 — Rolleninhaber-Feld (TA-1; Modul 5 §Lifecycle: Verantwortlich wird
# beim Uebergang gesetzt). Laut nur, wenn beide dieselbe Zeile anfassen.
s10_inhaber_feld() {
  topo
  cd "$WORK/sim/alice"; schritt git switch -qc a/own || return 1
  sed -i 's/^\*\*Verantwortlich:\*\* alice\.$/**Verantwortlich:** alice (bestaetigt 2026-08-22)./' docs/plan/planning/in-progress/slice-001-kern.md
  schritt git add -A && schritt git commit -qm "Inhaber bestaetigt (alice)" && schritt git push -q origin a/own || return 1
  cd "$WORK/sim/bob"; schritt git switch -qc b/own || return 1
  sed -i 's/^\*\*Verantwortlich:\*\* alice\.$/**Verantwortlich:** bob./' docs/plan/planning/in-progress/slice-001-kern.md
  schritt git add -A && schritt git commit -qm "Inhaber uebernommen (bob)" && schritt git push -q origin b/own || return 1
  cd "$WORK/sim/seedclone" && git fetch -q && git merge -q --no-edit origin/a/own >/dev/null 2>&1
  git merge --no-edit origin/b/own >/dev/null 2>&1; rc=$?
  konflikt=$([ $rc -ne 0 ] && git ls-files -u | grep -q slice-001 && echo ja || echo nein)
  [ "$konflikt" = ja ] && ok=0 || ok=1
  verdikt "s10a beide setzen das Inhaber-Feld: Konflikt (LAUT)" "Merge-Konflikt in der Slice-Datei" "rc=$rc, Konflikt=$konflikt" $ok
  git merge --abort 2>/dev/null || true
  # zweite Probe vom Seed-Stand aus, nicht vom halb gemergten
  schritt git reset -q --hard origin/main || return 1
  # Uebernahme ohne Gegenwehr: bob setzt das Feld, alice aendert nur den Rumpf
  cd "$WORK/sim/alice"; schritt git switch -q main || return 1; git pull -q origin main 2>/dev/null; schritt git switch -qc a/body || return 1
  sed -i 's/^Offen\.$/In Arbeit: Kern-Modul./' docs/plan/planning/in-progress/slice-001-kern.md
  schritt git add -A && schritt git commit -qm "Rumpf (alice)" && schritt git push -q origin a/body || return 1
  cd "$WORK/sim/seedclone" && git fetch -q && git merge -q --no-edit origin/a/body >/dev/null 2>&1 && git merge -q --no-edit origin/b/own >/dev/null 2>&1; rc=$?
  inhaber=$(grep -o "Verantwortlich:\*\* [a-z]*" docs/plan/planning/in-progress/slice-001-kern.md | head -1)
  [ $rc -eq 0 ] && [ "$inhaber" = "Verantwortlich:** bob" ] && ok=0 || ok=1
  verdikt "s10b Uebernahme des Feldes, alice aendert nur den Rumpf: STILL" "rc=0, Inhaber=bob" "rc=$rc, $inhaber" $ok
}

# s11 — doc-immutable im Team (Modul 4: Accepted-ADR ist immutabel; Modul vcs
# braucht eine Commit-Range — der PR-Job). Geschichte-Zeile erlaubt, Kern nicht.
s11_adr_immutabel_im_team() {
  topo
  base=$(git -C "$WORK/sim/seedclone" rev-parse HEAD)
  cd "$WORK/sim/bob"; schritt git switch -qc b/geschichte || return 1
  printf -- '- 2026-08-22: im Team gesichtet.\n' >> docs/plan/adr/0001-kern.md
  schritt git add -A && schritt git commit -qm "ADR-0001 Geschichte" && schritt git push -q origin b/geschichte || return 1
  cd "$WORK/sim/alice"; schritt git switch -qc a/kern || return 1
  sed -i 's/^Der Kern ist ein eigenes Modul mit eigener Schnittstelle;/Der Kern ist ein Paket ohne eigene Schnittstelle;/' docs/plan/adr/0001-kern.md
  schritt git add -A && schritt git commit -qm "ADR-0001 Entscheidung geaendert" && schritt git push -q origin a/kern || return 1
  vcs() { docker run --rm --network none -v "$1:/repo:ro" "$IMG" --enable vcs --disable links --disable anchors --disable planning --range "$2" 2>&1; }
  cd "$WORK/sim/seedclone" && git fetch -q && git merge -q --no-edit origin/b/geschichte >/dev/null 2>&1
  out=$(vcs "$WORK/sim/seedclone" "$base..HEAD"); still "$out" && ok=0 || ok=1
  verdikt "s11a Geschichte-Zeile per PR gelandet: kein Befund" "0 Befunde (Geschichte ist ausgenommen)" "$(echo "$out"|tail -1)" $ok
  git merge -q --no-edit origin/a/kern >/dev/null 2>&1
  out=$(vcs "$WORK/sim/seedclone" "$base..HEAD"); befund "$out" "docs/plan/adr/0001-kern.md" "core-drift-vcs" && ok=0 || ok=1
  verdikt "s11b Entscheidung einer Accepted-ADR per PR gelandet: core-drift-vcs" "core-drift-vcs auf der Range" "$(echo "$out"|tail -1)" $ok
}

# ---------------------------------------------------------------------------
# s12-s18 — die Verzeichnisform des Beobachtungs-Registers (ENTWURF).
# Gegenstand ist NICHT die gelehrte Form: Der Seed traegt weiter die flache
# observations.md aus Modul 6 (s03/s07 messen sie). Die Verzeichnisform steht
# in docs/steering-loop-team.md als Diskussionsstand; ihr §Naechster
# belastbarer Schritt nennt genau die sieben Faelle, die hier laufen. Sie
# gehoert darum in die Szenarien, nicht in den Seed.
#
# Die drei Dateiklassen der Zielstruktur:
#   observation.md      Kennung + Herkunfts-Sub-Area   (immutabel)
#   state.md            Zustand, Ausgang               (veraenderlich)
#   evidence/<slice>.md genau ein belegtes Auftreten   (immutabel)
# `**Kennung:**` steht in beiden immutablen Klassen und in state.md nicht —
# damit traegt EIN `vcs.immutable-when` genau die Klassen, die es soll.
BEOWURZEL="docs/plan/planning/observations"

beleg() { # $1 clone  $2 kennung(NS/slug)  $3 slice-kennung
  printf '# Beleg %s\n\n**Kennung:** %s\n\n**Slice:** %s\n' "$3" "$2" "$3" \
    > "$1/$BEOWURZEL/$2/evidence/$3.md"
}
beo() { # $1 clone  $2 kennung(NS/slug)  $3.. slice-kennungen
  local w="$1" k="$2" s; shift 2
  mkdir -p "$w/$BEOWURZEL/$k/evidence"
  printf '# Beobachtung %s\n\n**Kennung:** %s\n\n**Herkunfts-Sub-Area:** %s\n' "$k" "$k" "${k%%/*}" \
    > "$w/$BEOWURZEL/$k/observation.md"
  printf '# Stand\n\n**Zustand:** offen\n' > "$w/$BEOWURZEL/$k/state.md"
  for s in "$@"; do beleg "$w" "$k" "$s"; done
}
belege() { ls "$1/$BEOWURZEL/$2/evidence" 2>/dev/null | wc -l; }   # abgeleiteter Zaehler
# vcs fokussiert wie in s11: nur das Modul, das die Aussage traegt.
vcslauf() { docker run --rm --network none -v "$1:/repo:ro" "$IMG" \
  --enable vcs --disable links --disable anchors --disable planning --range "$2" 2>&1; }
# derselbe Lauf ueber den zweiten dokumentierten Eingabe-Modus: HEAD gegen Index.
vcsstaged() { docker run --rm --network none -v "$1:/repo:ro" "$IMG" \
  --enable vcs --disable links --disable anchors --disable planning --staged 2>&1; }
# Config-Variante fuer die Pfadidentitaet: dieselbe vcs-Mechanik wie beim
# ADR-Kern (s11), nur auf die Beobachtungs-Klasse gerichtet.
beo_vcs_config() { cat > "$1/.d-check.yml" <<'YML'
scan:
  roots: ["."]
modules: [links, anchors, planning]
vcs:
  paths: ["docs/plan/planning/observations/**/*.md"]
  immutable-when: '^\*\*Kennung:\*\*'
planning:
  roadmap: docs/plan/planning/in-progress/roadmap.md
  heading: '## Offene Wellen'
  marker: 'Nichts in Arbeit'
YML
}

# s12 — Fall 1: zwei Evidence-Dateien fuer dieselbe BEO mergen und korrekt
# zaehlen. Die Gegenprobe zu s03: dort kollidiert oder verdoppelt sich die
# gemeinsame Zeile, hier addieren sich getrennte Dateien ohne Zutun.
s12_belege_mergen() {
  topo
  beo "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary" slice-001
  cd "$WORK/sim/alice"
  schritt git add -A && schritt git commit -qm "BEO-REPLAY/golden-set-ohne-boundary (1 Beleg)" && schritt git push -q origin main || return 1
  schritt git switch -qc a/beleg || return 1
  beleg "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary" slice-003
  schritt git add -A && schritt git commit -qm "Beleg slice-003" && schritt git push -q origin a/beleg || return 1
  cd "$WORK/sim/bob"; schritt git pull -q origin main || return 1; schritt git switch -qc b/beleg || return 1
  beleg "$WORK/sim/bob" "BEO-REPLAY/golden-set-ohne-boundary" slice-004
  schritt git add -A && schritt git commit -qm "Beleg slice-004" && schritt git push -q origin b/beleg || return 1
  cd "$WORK/sim/seedclone"; schritt git pull -q --no-rebase origin main || return 1
  git fetch -q origin && git merge -q --no-edit origin/a/beleg >/dev/null 2>&1 && git merge -q --no-edit origin/b/beleg >/dev/null 2>&1; rc=$?
  n=$(belege "$WORK/sim/seedclone" "BEO-REPLAY/golden-set-ohne-boundary")
  [ $rc -eq 0 ] && [ "$n" = 3 ] && ok=0 || ok=1
  verdikt "s12 zwei Belege aus zwei PRs: Merge glatt, abgeleiteter Zaehler 3" "rc=0, 3 Evidence-Dateien" "rc=$rc, $n Dateien" $ok
}

# s13 — Fall 2: gleichzeitige Neuanlage desselben Namespace/Slug-Pfads wird
# laut. Der Pfad IST die Kennung; zwei Formulierungen desselben Phaenomens
# treffen sich in derselben Datei. (Wortgleich angelegt bliebe es still —
# deshalb formulieren beide eigenstaendig, wie im echten Fall.)
s13_gleicher_pfad_laut() {
  topo
  cd "$WORK/sim/alice"; schritt git switch -qc a/neu || return 1
  beo "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary" slice-003
  printf '\nGolden Set nimmt keinen Boundary-Fall auf (alice).\n' >> "$WORK/sim/alice/$BEOWURZEL/BEO-REPLAY/golden-set-ohne-boundary/observation.md"
  schritt git add -A && schritt git commit -qm "BEO angelegt (alice)" && schritt git push -q origin a/neu || return 1
  cd "$WORK/sim/bob"; schritt git switch -qc b/neu || return 1
  beo "$WORK/sim/bob" "BEO-REPLAY/golden-set-ohne-boundary" slice-004
  printf '\nDer Grenzfall fehlt im Golden Set (bob).\n' >> "$WORK/sim/bob/$BEOWURZEL/BEO-REPLAY/golden-set-ohne-boundary/observation.md"
  schritt git add -A && schritt git commit -qm "BEO angelegt (bob)" && schritt git push -q origin b/neu || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin && git merge -q --no-edit origin/a/neu >/dev/null 2>&1
  git merge --no-edit origin/b/neu >/dev/null 2>&1; rc=$?
  konflikt=$([ $rc -ne 0 ] && git ls-files -u | grep -q "BEO-REPLAY/golden-set-ohne-boundary/observation.md" && echo ja || echo nein)
  [ "$konflikt" = ja ] && ok=0 || ok=1
  verdikt "s13 derselbe Namespace/Slug in zwei PRs: add/add-Konflikt auf observation.md" "Konflikt auf observation.md (laut)" "rc=$rc, Konflikt=$konflikt" $ok
}

# s14 — Fall 3: paralleler Uebergang von 1x auf zusammen 3x. Der Zaehler ist
# nach dem Merge richtig (das leistet die Form); dass der Uebertritt einen
# Ausgang verlangt, leistet heute niemand — genau dafuer liegt der CR.
s14_schwelle_im_merge() {
  topo
  beo "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary" slice-001
  cd "$WORK/sim/alice"
  schritt git add -A && schritt git commit -qm "BEO mit einem Beleg" && schritt git push -q origin main || return 1
  schritt git switch -qc a/zwei || return 1
  beleg "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary" slice-003
  schritt git add -A && schritt git commit -qm "zweiter Beleg (alice)" && schritt git push -q origin a/zwei || return 1
  cd "$WORK/sim/bob"; schritt git pull -q origin main || return 1; schritt git switch -qc b/zwei || return 1
  beleg "$WORK/sim/bob" "BEO-REPLAY/golden-set-ohne-boundary" slice-004
  schritt git add -A && schritt git commit -qm "zweiter Beleg (bob)" && schritt git push -q origin b/zwei || return 1
  na=$(belege "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary")
  nb=$(belege "$WORK/sim/bob" "BEO-REPLAY/golden-set-ohne-boundary")
  [ "$na" = 2 ] && [ "$nb" = 2 ] && ok=0 || ok=1
  verdikt "s14a beide Branches zaehlen lokal 2 (unter der Schwelle)" "alice=2, bob=2" "alice=$na, bob=$nb" $ok
  cd "$WORK/sim/seedclone"; schritt git pull -q --no-rebase origin main || return 1
  git fetch -q origin && git merge -q --no-edit origin/a/zwei >/dev/null 2>&1 && git merge -q --no-edit origin/b/zwei >/dev/null 2>&1; rc=$?
  n=$(belege "$WORK/sim/seedclone" "BEO-REPLAY/golden-set-ohne-boundary")
  zustand=$(grep -o "Zustand:\*\* [a-z]*" "$BEOWURZEL/BEO-REPLAY/golden-set-ohne-boundary/state.md")
  out=$(dcheck "$WORK/sim/seedclone")
  [ $rc -eq 0 ] && [ "$n" = 3 ] && still "$out" && ok=0 || ok=1
  verdikt "s14b Merge-Stand 3x mit Zustand offen ohne Ausgang: STILL" "3 Belege, kein Befund (kein Sensor haelt die Schwelle)" "$n Belege, $zustand, $(echo "$out"|tail -1)" $ok
}

# s15 — Fall 4: Rename von Namespace oder Slug. Der Antrag stuetzte die
# Pfadidentitaet auf DC-FA-VCS-001 ("geloeschte oder umbenannte immutable
# Datei"). Unter v0.67.0 hielt die Zusage nur ueber `--staged`; ueber `--range`
# — den CI-Pfad — blieb derselbe Rename still, weil go-gits Tree-Diff ihn als
# Rename erkannte und d-check ihn auf dem NEUEN Pfad buchte, wo BASE nichts
# hat. Das war ein WERKZEUG-Befund dieses Repos; d-check hat ihn bestaetigt
# und in v0.71.1 behoben (Range-Diff ohne Rename-Erkennung). Seit dem
# Pin-Bump misst s15b den FIX: beide Eingabe-Modi antworten gleich.
# PIN-GEBUNDEN bleibt es trotzdem — wer auf < v0.71.1 zurueckgeht, dreht
# s15b und s16c wieder auf "still".
s15_pfadidentitaet() {
  topo
  beo_vcs_config "$WORK/sim/alice"
  beo "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary" slice-001 slice-003
  cd "$WORK/sim/alice"
  schritt git add -A && schritt git commit -qm "BEO angelegt (vcs auf die Beobachtungs-Klasse)" || return 1
  base=$(git rev-parse HEAD)
  alt="$BEOWURZEL/BEO-REPLAY/golden-set-ohne-boundary/observation.md"
  # Ein und derselbe Rename, zweimal gemessen: erst gestaged, dann committet.
  schritt git mv "$BEOWURZEL/BEO-REPLAY/golden-set-ohne-boundary" "$BEOWURZEL/BEO-REPLAY/golden-set-luecke" || return 1
  out=$(vcsstaged "$WORK/sim/alice"); befund "$out" "$alt" "core-drift-vcs" && ok=0 || ok=1
  verdikt "s15a Slug umbenannt, --staged: core-drift-vcs" "core-drift-vcs (target: alter Pfad)" "$(echo "$out"|tail -1)" $ok
  schritt git commit -qm "Slug umbenannt, Inhalt unveraendert" || return 1
  out=$(vcslauf "$WORK/sim/alice" "$base..HEAD"); befund "$out" "$alt" "core-drift-vcs" && ok=0 || ok=1
  verdikt "s15b derselbe Rename, --range: core-drift-vcs (Fix in v0.71.1)" "core-drift-vcs (target: alter Pfad) — beide Eingabe-Modi antworten gleich" "$(echo "$out"|tail -1)" $ok
  # Die Grenze des stillen Falls: faellt die Aehnlichkeit, greift die Delete-Haelfte.
  schritt git reset -q --hard "$base" || return 1
  schritt git mv "$BEOWURZEL/BEO-REPLAY" "$BEOWURZEL/BEO-TEST" || return 1
  printf '# Beobachtung\n\n**Kennung:** BEO-TEST/golden-set-ohne-boundary\n\n**Herkunfts-Sub-Area:** BEO-TEST\n\nVollstaendig neu formuliert, kein Satz des alten Textes bleibt stehen.\n' \
    > "$BEOWURZEL/BEO-TEST/golden-set-ohne-boundary/observation.md"
  schritt git add -A && schritt git commit -qm "Namespace umbenannt und neu formuliert" || return 1
  out=$(vcslauf "$WORK/sim/alice" "$base..HEAD"); befund "$out" "$alt" "core-drift-vcs" && ok=0 || ok=1
  verdikt "s15c Namespace umbenannt UND umformuliert, --range: core-drift-vcs" "core-drift-vcs (target: alter Pfad) — ohne Rename-Aehnlichkeit greift die Delete-Haelfte" "$(echo "$out"|tail -1)" $ok
}

# s16 — Fall 5: Aenderung oder Loeschung eines bestehenden Belegs wird
# gemeldet. Das ist die append-only-Zusage des Entwurfs: Ein falscher Beleg
# wird invalidiert (s18), nicht editiert und nicht geloescht.
s16_beleg_immutabel() {
  topo
  beo_vcs_config "$WORK/sim/alice"
  beo "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary" slice-001 slice-003
  cd "$WORK/sim/alice"
  schritt git add -A && schritt git commit -qm "BEO mit zwei Belegen" || return 1
  base=$(git rev-parse HEAD)
  bel="$BEOWURZEL/BEO-REPLAY/golden-set-ohne-boundary/evidence/slice-001.md"
  printf '\nNachtraeglich umformuliert.\n' >> "$bel"
  schritt git add -A && schritt git commit -qm "Beleg nachtraeglich geaendert" || return 1
  out=$(vcslauf "$WORK/sim/alice" "$base..HEAD"); befund "$out" "$bel" "core-drift-vcs" && ok=0 || ok=1
  verdikt "s16a bestehenden Beleg geaendert: core-drift-vcs" "core-drift-vcs (target: Evidence-Datei)" "$(echo "$out"|tail -1)" $ok
  schritt git reset -q --hard "$base" || return 1
  schritt git rm -q "$bel" || return 1
  schritt git commit -qm "Beleg geloescht" || return 1
  out=$(vcslauf "$WORK/sim/alice" "$base..HEAD"); befund "$out" "$bel" "core-drift-vcs" && ok=0 || ok=1
  verdikt "s16b bestehenden Beleg geloescht: core-drift-vcs" "core-drift-vcs (target: Evidence-Datei)" "$(echo "$out"|tail -1)" $ok
  # Die schaerfste Folge des s15-Befunds, jetzt die schaerfste Deckung: Der
  # Dateiname IST die Slice-Kennung. Vor v0.71.1 liess ein reiner Rename den
  # Zaehler richtig und machte den Beleg falsch — dieselbe Datei behauptete
  # danach einen anderen Slice, ohne Befund. Seit dem Fix meldet es.
  schritt git reset -q --hard "$base" || return 1
  schritt git mv "$bel" "$BEOWURZEL/BEO-REPLAY/golden-set-ohne-boundary/evidence/slice-009.md" || return 1
  schritt git commit -qm "Beleg auf eine andere Slice-Kennung umbenannt" || return 1
  n=$(belege "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary")
  out=$(vcslauf "$WORK/sim/alice" "$base..HEAD")
  [ "$n" = 2 ] && befund "$out" "$bel" "core-drift-vcs" && ok=0 || ok=1
  verdikt "s16c Beleg auf andere Slice-Kennung umbenannt, --range: core-drift-vcs" "Zaehler bleibt 2, core-drift-vcs (target: alter Beleg-Pfad)" "$n Belege, $(echo "$out"|tail -1)" $ok
}

# s17 — Fall 6: zwei verschiedene Slugs fuer dasselbe Phaenomen bleiben als
# bewusst erwartete Grenze sichtbar. Das Beispielpaar stammt aus dem Entwurf
# selbst. Still ist hier die ERWARTUNG, nicht das Versaeumnis: semantische
# Gleichheit entscheidet ein Mensch, und das ist der Punkt.
s17_zwei_slugs_still() {
  topo
  cd "$WORK/sim/alice"; schritt git switch -qc a/replay || return 1
  beo "$WORK/sim/alice" "BEO-REPLAY/golden-set-ohne-boundary" slice-003
  schritt git add -A && schritt git commit -qm "BEO-REPLAY/golden-set-ohne-boundary" && schritt git push -q origin a/replay || return 1
  cd "$WORK/sim/bob"; schritt git switch -qc b/test || return 1
  beo "$WORK/sim/bob" "BEO-TEST/grenzfall-fehlt-im-golden-set" slice-004
  schritt git add -A && schritt git commit -qm "BEO-TEST/grenzfall-fehlt-im-golden-set" && schritt git push -q origin b/test || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin && git merge -q --no-edit origin/a/replay >/dev/null 2>&1 && git merge -q --no-edit origin/b/test >/dev/null 2>&1; rc=$?
  n=$(ls -d "$BEOWURZEL"/*/*/ 2>/dev/null | wc -l)
  out=$(dcheck "$WORK/sim/seedclone")
  [ $rc -eq 0 ] && [ "$n" = 2 ] && still "$out" && ok=0 || ok=1
  verdikt "s17 dasselbe Phaenomen unter zwei Slugs: STILL (bewusste Grenze)" "rc=0, 2 BEO-Verzeichnisse, 0 Befunde" "rc=$rc, $n Verzeichnisse, $(echo "$out"|tail -1)" $ok
}

# s18 — Fall 7: Invalidierung und Alias-Aufloesung. Der Merge legt alle
# Eingaben der Ableitung vor — Alias-Ziel, doppelte Slice-Kennung ueber die
# Gruppe, Invalidierung, Zyklus. Gelesen wird davon heute nichts. Die
# Ableitung ist genau das, was der CR beantragt; hier steht, was ohne ihn
# uebrig bleibt.
s18_alias_und_invalidierung() {
  topo
  kan="BEO-REPLAY/golden-set-ohne-boundary"; ali="BEO-TEST/grenzfall-fehlt-im-golden-set"
  beo "$WORK/sim/alice" "$kan" slice-001 slice-003
  beo "$WORK/sim/alice" "$ali" slice-003 slice-004
  cd "$WORK/sim/alice"
  printf '# Stand\n\n**Zustand:** alias\n\n**Alias-von:** %s\n' "$kan" > "$BEOWURZEL/$ali/state.md"
  mkdir -p "$BEOWURZEL/$kan/invalidations"
  printf '# Invalidierung slice-001\n\n**Nimmt zurueck:** slice-001\n\n**Grund:** falsch zugeordnet.\n' > "$BEOWURZEL/$kan/invalidations/slice-001.md"
  schritt git add -A && schritt git commit -qm "Alias-Gruppe mit Invalidierung" && schritt git push -q origin main || return 1
  dat=$( { ls "$BEOWURZEL/$kan/evidence"; ls "$BEOWURZEL/$ali/evidence"; } | wc -l )
  eind=$( { ls "$BEOWURZEL/$kan/evidence"; ls "$BEOWURZEL/$ali/evidence"; } | sort -u | wc -l )
  inv=$(ls "$BEOWURZEL/$kan/invalidations" | wc -l)
  out=$(dcheck "$WORK/sim/alice")
  [ "$dat" = 4 ] && [ "$eind" = 3 ] && [ "$inv" = 1 ] && still "$out" && ok=0 || ok=1
  verdikt "s18a Alias-Gruppe: Beleg unter dem Alias, Kennung doppelt, eine Invalidierung: STILL" "4 Dateien / 3 eindeutige Kennungen, 1 Invalidierung, 0 Befunde" "$dat/$eind Dateien, $inv Invalidierung, $(echo "$out"|tail -1)" $ok
  printf '# Stand\n\n**Zustand:** alias\n\n**Alias-von:** %s\n' "$ali" > "$BEOWURZEL/$kan/state.md"
  schritt git add -A && schritt git commit -qm "Alias-Zyklus A -> B -> A" && schritt git push -q origin main || return 1
  out=$(dcheck "$WORK/sim/alice"); still "$out" && ok=0 || ok=1
  verdikt "s18b Alias-Zyklus A -> B -> A: STILL" "0 Befunde (kein Sensor folgt der Kette)" "$(echo "$out"|tail -1)" $ok
}

# ---------------------------------------------------------------------------
# s19 — Zeitdokumente archivieren (ENTWURF, docs/zeitdokument-archiv.md).
# ERSTE Szenarien dieses Harness, die KEINE Nebenlaeufigkeit pruefen: Gegenstand
# ist eine Operation und ihr Sensor. Die Topologie bleibt trotzdem die des
# Harness — sie kostet nichts und haelt die Bauform gleich.
#
# Zielform nach Probe 2 (die den Entwurf geaendert hat): Der Geltungsbereich
# steht im PFAD, weil require-pattern ihn nicht ausdruecken kann.
#
#   done/<wave-id>/archive.zip + die Stubs der Welle
#   done/<wave-id>-results.md   bleibt vollstaendig, bleibt flach
#   done/slice-*.md              Slices der noch OFFENEN Welle, unberuehrt
# Zwei Bedingungen, weil die Marke allein die Kuerzung nicht belegt: Ein Stub
# traegt `Archiviert mit:` UND keine H2 — ein ungekuerzter Plan hat seine
# Abschnitte noch. Das (?m) ist noetig: RE2 ankert `^` sonst am Textanfang.
ARCHIVSENSOR='structure:
  - files: "docs/plan/planning/done/wave-*/slice-*.md"
    section-pattern: "^# slice-"
    require-pattern: "\\*\\*Archiviert mit:\\*\\*"
    forbid-pattern: "(?m)^## "
'
# Der Volltext eines Vorgangs: lang genug, dass die Kuerzung messbar ist.
volltext() { # $1 datei  $2 titel  $3 welle-feld
  printf '# %s\n\n**Welle:** %s\n\n## 7. Lerneintrag\n\nBeobachtung: die Zusage traegt den Sensor nicht, das Gate blieb still.\nDas Regelwerk nennt den Anker, der Beleg fehlt.\n\n## 8. Abnahme\n\nDoD erfuellt, Gate gruen, Zusage belegt.\n' "$2" "$3" > "$1"
}
stub() { # $1 datei  $2 titel  $3 welle-feld  $4 archiviert-mit  $5 innen-pfad
  printf '# %s\n\n> **ARCHIVIERT** — Volltext:\n> `unzip -p done/%s/archive.zip %s`\n\n**Welle:** %s\n**Archiviert mit:** %s · **Geschlossen:** 2026-08-31\n**Hervorgegangen:** BEO-001\n' \
    "$2" "$4" "$5" "$3" "$4" > "$1"
}
# Die AUSWAHL — der Teil, an dem die Operation falsch liegen kann. Der Entwurf
# verlangt hier zweierlei: Slices der geschlossenen Welle UND wellenlose Slices,
# die diese Closure einsammelt; NICHT die Slices einer anderen, offenen Welle.
# Sie steht bewusst in der Operation und nicht im Szenario: Waehlt das Szenario
# aus, kann kein Verdikt je eine Auswahl-Luecke finden.
waehle() { # $1 clone  $2 welle  ->  Zeilen: Pfade relativ zur Repo-Wurzel
  local w="$1" welle="$2" f b
  for f in "$w"/docs/plan/planning/done/slice-*.md; do
    [ -e "$f" ] || continue
    if grep -q "^\*\*Welle:\*\* $welle\$" "$f" || grep -q '^\*\*Welle:\*\* ohne Welle$' "$f"; then
      echo "docs/plan/planning/done/$(basename "$f")"
    fi
  done
  [ -e "$w/docs/plan/planning/done/$welle.md" ] && echo "docs/plan/planning/done/$welle.md"
  # Reviews reisen mit dem Slice, den sie pruefen.
  for f in "$w"/docs/reviews/*.md; do
    [ -e "$f" ] || continue
    b=$(basename "$f")
    case "$b" in *slice-*) local sl; sl=$(echo "$b" | grep -o 'slice-[0-9]*')
      ls "$w"/docs/plan/planning/done/"$sl"-*.md >/dev/null 2>&1 && \
        grep -q "^\*\*Welle:\*\* $welle\$\|^\*\*Welle:\*\* ohne Welle\$" "$w"/docs/plan/planning/done/"$sl"-*.md 2>/dev/null && \
        echo "docs/reviews/$b" ;;
    esac
  done
}
# Die Operation selbst: auswaehlen, zippen, kuerzen, Verweise nachziehen. Sie
# gehoert laut Entwurf in ein Werkzeug — hier ist sie die Probe dieses Werkzeugs.
archiviere() { # $1 clone  $2 welle   (die Auswahl trifft die Operation, nicht der Aufrufer)
  local w="$1" welle="$2"; shift 2
  set -- $(waehle "$w" "$welle")
  [ $# -gt 0 ] || return 1
  ARCHIVZAHL="$(printf '%s\n' "$@" | grep -c '/slice-') Slices, $(printf '%s\n' "$@" | grep -c '/2026-') Reviews"
  local P="$w/docs/plan/planning" d="$w/docs/plan/planning/done/$welle"
  mkdir -p "$d"
  ( cd "$w" && zip -qrX "docs/plan/planning/done/$welle/archive.zip" "$@" ) || return 1
  local f
  for f in "$@"; do
    local base keep=0; base="$(basename "$f")"
    case "$base" in
      slice-*) local wf="$welle"; grep -q '^\*\*Welle:\*\* ohne Welle' "$w/$f" && wf="ohne Welle"
               stub "$d/$base" "${base%.md}" "$wf" "$welle" "$f" ;;
      wave-*) # eigene Form: Zeiger auf die Ergebnisnotiz + Zahl der Vorgaenge
               printf '# %s\n\n> **ARCHIVIERT** — Volltext:\n> `unzip -p done/%s/archive.zip %s`\n\n**Geschlossen:** 2026-08-31 · **Ergebnisnotiz:** %s-results.md\n**Archivierte Vorgaenge:** %s\n' \
                 "${base%.md}" "$welle" "$f" "$welle" "$ARCHIVZAHL" > "$d/$base" ;;
      *)       # Ein Report bekommt einen Stub NUR, wenn nach dem Lauf noch ein Verweis
               # auf seine Datei bleibt — aus einer Datei, die selbst nicht archiviert
               # wird. Sonst genuegt die Ablage im Archiv.
               local rest
               rest=$( cd "$w" && grep -rlF --include='*.md' -e "$base" . 2>/dev/null | sed 's|^\./||' \
                         | grep -vxF -f <(printf '%s\n' "$@") | grep -v "^docs/plan/planning/done/$welle/" || true )
               if [ -n "$rest" ]; then
                 printf '%s\n\n> **ARCHIVIERT** — Volltext:\n> `unzip -p done/%s/archive.zip %s`\n\n**Slice:** %s\n**Archiviert mit:** %s · **Geschlossen:** 2026-08-31\n' \
                   "$(head -1 "$w/$f")" "$welle" "$f" "$(echo "$base" | grep -o 'slice-[0-9]*')" "$welle" > "$w/$f.stub" \
                   && mv "$w/$f.stub" "$w/$f" && keep=1
               fi ;;
    esac
    [ "$keep" = 1 ] || rm -f "$w/$f"
  done
  # Verweis-Nachzug — und er braucht ZWEI Formen, nicht eine:
  #  (a) mit done/-Praefix, wie das Register sie schreibt,
  #  (b) geschwister-relativ, wie die Ergebnisnotiz sie schreibt, die selbst in
  #      done/ liegt und dort BLEIBT, waehrend ihre Slices wegwandern.
  # Form (b) ist der garantierte Fall dieses Entwurfs, nicht der Sonderfall.
  ( cd "$w" && grep -rl "done/slice-" --include=*.md . 2>/dev/null | while read -r t; do
      sed -i "s|done/\(slice-[0-9A-Za-z._-]*\.md\)|done/$welle/\1|g" "$t"; done ) || true
  local b2
  for f in "$@"; do
    b2="$(basename "$f")"
    case "$b2" in slice-*|wave-*) ;; *) continue;; esac
    ( cd "$w/docs/plan/planning/done" && grep -rl "]($b2)" --include=*.md . 2>/dev/null | while read -r t; do
        sed -i "s|]($b2)|]($welle/$b2)|g" "$t"; done ) || true
  done
}

s19_archivierung() {
  topo
  cd "$WORK/sim/alice"
  P=docs/plan/planning
  mkdir -p docs/reviews
  volltext "$P/done/slice-003-cache.md"   "slice-003 — Cache"        "wave-2-ausbau"
  volltext "$P/done/slice-004-fixture.md" "slice-004 — Fixture"      "wave-2-ausbau"
  volltext "$P/done/slice-005-wartung.md" "slice-005 — Wartung"      "ohne Welle"
  volltext "$P/done/slice-051-laufend.md" "slice-051 — Laufend"      "wave-3-offen"
  volltext "$P/done/wave-2-ausbau.md"    "wave-2-ausbau — Ausbau"  "wave-2-ausbau"
  printf '# Review slice-003\n\nHIGH-1: die Zusage traegt den Sensor nicht.\n' > docs/reviews/2026-08-30-slice-003-review.md
  printf '# Review slice-004\n\nMEDIUM-2: das Gate blieb still.\n' > docs/reviews/2026-08-30-slice-004-review.md
  # Zwei ECHTE Verweis-Formen auf die Slices: aus dem Register (mit done/-Praefix)
  # und aus der Ergebnisnotiz, die selbst in done/ liegt (geschwister-relativ).
  printf '# Welle 2 — Ergebnisnotiz\n\nGeliefert: Cache und Fixture.\nSlices: [slice-003](slice-003-cache.md), [slice-004](slice-004-fixture.md).\n' > "$P/done/wave-2-results.md"
  printf '| BEO-009 | Zusage ohne Sensor | Kern | 1× | [slice-003](done/slice-003-cache.md) | offen |\n' >> "$P/observations.md"
  printf '%s' "$ARCHIVSENSOR" >> .d-check.yml
  sed -i 's/^modules: \[links, anchors, planning\]$/modules: [links, anchors, planning, structure]/' .d-check.yml
  schritt git add -A && schritt git commit -qm "wave-2 geschlossen, Volltexte liegen" || return 1
  base=$(git rev-parse HEAD)
  vorher=$(grep -rc "Zusage\|Gate\|Anker" $P/done docs/reviews 2>/dev/null | awk -F: '{s+=$2} END{print s+0}')

  archiviere "$WORK/sim/alice" wave-2-ausbau || { echo "  KAPUTT ($CUR): archiviere fehlgeschlagen"; return 1; }
  schritt git add -A && schritt git commit -qm "wave-2 archiviert" && schritt git push -q origin main || return 1

  imzip=$(unzip -Z1 "$P/done/wave-2-ausbau/archive.zip" | grep -c '\.md$')
  stubs=$(ls "$P/done/wave-2-ausbau"/*.md 2>/dev/null | wc -l)
  repstub=$(ls docs/reviews/*.md 2>/dev/null | wc -l)   # ohne bleibenden Verweis: kein Report-Stub (mit Verweis: s35)
  [ "$imzip" = 6 ] && [ "$stubs" = 4 ] && [ "$repstub" = 0 ] && ok=0 || ok=1
  verdikt "s19a Archivierungs-Lauf: 6 Volltexte im Zip, 4 Stubs (Reviews ohne bleibenden Verweis: kein Stub)" "Zip 6, Stubs 4, Report-Stubs 0" "Zip $imzip, Stubs $stubs, Report-Stubs $repstub" $ok

  # Die Zahl allein traegt die Aussage NICHT: Loeschen senkt sie genauso wie
  # Kuerzen. Gemessen an einer Mutation (Stubs faellt aus) blieb dieses Verdikt
  # gruen — deshalb haengt es jetzt zusaetzlich an den vier Stubs.
  nachher=$(grep -rc "Zusage\|Gate\|Anker" $P/done docs/reviews 2>/dev/null | awk -F: '{s+=$2} END{print s+0}')
  n_stubs=$(ls "$P/done/wave-2-ausbau"/*.md 2>/dev/null | wc -l)
  [ "$vorher" -gt 0 ] && [ "$nachher" -lt "$vorher" ] && [ "$n_stubs" = 4 ] && ok=0 || ok=1
  verdikt "s19b Trefferzeilen fallen, UND die vier Stubs stehen (gekuerzt, nicht geloescht)" "nachher < vorher > 0, 4 Stubs" "vorher=$vorher, nachher=$nachher, Stubs=$n_stubs" $ok

  wf=$(grep -m1 '^\*\*Welle:\*\*' "$P/done/wave-2-ausbau/slice-005-wartung.md" | sed 's/\*\*//g')
  am=$(grep -m1 -o 'Archiviert mit:\*\* [a-z0-9-]*' "$P/done/wave-2-ausbau/slice-005-wartung.md" | sed 's/\*\*//')
  [ "$wf" = "Welle: ohne Welle" ] && [ "$am" = "Archiviert mit: wave-2-ausbau" ] && ok=0 || ok=1
  verdikt "s19c wellenloser Slice: Welle bleibt 'ohne Welle', Archiviert mit nennt die einsammelnde" "beide Felder getrennt" "$wf / $am" $ok

  ez=$(grep -c 'Ergebnisnotiz:\*\* wave-2-ausbau-results.md' "$P/done/wave-2-ausbau/wave-2-ausbau.md")
  vz=$(grep -o 'Archivierte Vorgaenge:\*\* [0-9]* Slices, [0-9]* Reviews' "$P/done/wave-2-ausbau/wave-2-ausbau.md" | sed 's/.*\*\* //')
  [ "$ez" = 1 ] && [ "$vz" = "3 Slices, 2 Reviews" ] && ok=0 || ok=1
  verdikt "s19i Welle-Stub traegt seine EIGENE Form (Ergebnisnotiz + Vorgangszahl)" "Zeiger auf results.md, '3 Slices, 2 Reviews'" "Zeiger=$ez, Zahl='$vz'" $ok

  out=$(dcheck "$WORK/sim/alice"); still "$out" && ok=0 || ok=1
  verdikt "s19d beide Verweis-Formen loesen nach dem Umzug auf" "0 Befunde" "$(echo "$out"|tail -1)" $ok

  sed -i 's|(wave-2-ausbau/slice-003-cache.md)|(slice-003-cache.md)|' "$P/done/wave-2-results.md"
  # Vorbedingung: der injizierte Defekt muss wirklich drinstehen — sonst pruefte
  # die Gegenprobe ein No-op und bliebe aus dem falschen Grund gruen.
  grep -q '](slice-003-cache.md)' "$P/done/wave-2-results.md" || { echo "  KAPUTT ($CUR): Defekt-Injektion griff nicht"; return 1; }
  out=$(dcheck "$WORK/sim/alice"); befund "$out" "slice-003-cache.md" "target-missing" && ok=0 || ok=1
  verdikt "s19e Gegenprobe: ohne Verweis-Nachzug meldet links target-missing" "target-missing auf dem alten Pfad" "$(echo "$out"|tail -1)" $ok
  sed -i 's|(slice-003-cache.md)|(wave-2-ausbau/slice-003-cache.md)|' "$P/done/wave-2-results.md"

  volltext "$P/done/wave-2-ausbau/slice-006-vergessen.md" "slice-006 — Vergessen" "wave-2-ausbau"
  out=$(dcheck "$WORK/sim/alice")
  printf '%s' "$out" | grep -qF "slice-006-vergessen.md:1" && printf '%s' "$out" | grep -qF "section-pattern-missing" && ok=0 || ok=1
  verdikt "s19f Deckungs-Sensor: nicht gekuerzter Slice im Wellen-Verzeichnis wird gemeldet" "section-pattern-missing auf slice-006" "$(echo "$out"|tail -1)" $ok
  # s19g prueft die AUSWAHL: Der Slice der offenen Welle darf weder im Archiv
  # landen noch aus done/ verschwinden — und der Sensor darf ihn nicht melden.
  imarchiv=$(unzip -Z1 "$P/done/wave-2-ausbau/archive.zip" | grep -c 'slice-051' || true)
  flach=$([ -f "$P/done/slice-051-laufend.md" ] && echo ja || echo nein)
  gemeldet=$(printf '%s' "$out" | grep -cF 'slice-051')
  [ "$imarchiv" = 0 ] && [ "$flach" = ja ] && [ "$gemeldet" = 0 ] && ok=0 || ok=1
  verdikt "s19g Slice der offenen Welle: nicht eingesammelt, nicht gemeldet" "nicht im Archiv, liegt flach, 0 Meldungen" "Archiv=$imarchiv, flach=$flach, gemeldet=$gemeldet" $ok
  rm -f "$P/done/wave-2-ausbau/slice-006-vergessen.md"

  # Die schaerfere Haelfte: Marke da, Kuerzung NICHT. Genau der Fall, den der
  # Sensor vorher durchliess — er sah die Marke, nicht den Volltext.
  volltext "$P/done/wave-2-ausbau/slice-007-luege.md" "slice-007 — Marke ohne Kuerzung" "wave-2-ausbau"
  printf '**Archiviert mit:** wave-2-ausbau\n' >> "$P/done/wave-2-ausbau/slice-007-luege.md"
  out=$(dcheck "$WORK/sim/alice")
  printf '%s' "$out" | grep -qF "slice-007-luege.md:1" && printf '%s' "$out" | grep -qF "section-forbidden" && ok=0 || ok=1
  verdikt "s19j Marke da, aber nicht gekuerzt: section-forbidden (der Plan hat noch H2)" "section-forbidden auf slice-007" "$(echo "$out"|tail -1)" $ok
  rm -f "$P/done/wave-2-ausbau/slice-007-luege.md"

  rm -rf "$WORK/sim/flach"
  git clone -q --depth 1 "file://$WORK/sim/origin.git" "$WORK/sim/flach" 2>/dev/null
  aus=$(cd "$WORK/sim/flach" && unzip -p "$P/done/wave-2-ausbau/archive.zip" docs/plan/planning/done/slice-003-cache.md 2>/dev/null | head -1)
  hist=$(cd "$WORK/sim/flach" && git show "$base:docs/plan/planning/done/slice-003-cache.md" 2>&1 | head -1)
  echo "$aus" | grep -q "slice-003" && echo "$hist" | grep -qi "objektname\|object name\|fatal" && ok=0 || ok=1
  verdikt "s19h flacher Klon: Archiv liefert den Volltext, die git-Historie nicht" "unzip ok, git show scheitert" "unzip='${aus:0:22}' git='${hist:0:34}'" $ok
}

# ---------------------------------------------------------------------------
# s20: ENTWURFS-Gegenstand — die Sensor-Datei (Welle 120,
# grundlagen/harness-dateien.md §harness/README.md als Einstiegspunkt).
# Wie s19 ohne Nebenlaeufigkeits-Gegenstand: eine Regel und ihr Sensor. Die
# Topologie bleibt, sie kostet nichts und haelt die Bauform gleich. Der Seed
# ist unveraendert; die Form legen die Szenarien selbst an.
# Geprobt werden die drei Aussagen der Regel ueber den Link-Sensor: was er
# faengt (s20a), die zwei Loecher, die sie seit dem Review selbst benennt
# (s20b/s20c), die Retirierung (s20d) und das Paar Token/Pfad (s20e/s20f).
sensorbaum() { # $1 = Clone-Verzeichnis; legt Index-Zeile + Sensor-Datei an
  mkdir -p "$1/harness/sensors"
  cat > "$1/harness/README.md" <<'EOF'
# Harness

## Sensors (Feedback-Gates)

| Target | Vertrag | Bindung |
|---|---|---|
| [`make doc-check`](sensors/doc-check.md) | Doku-Referenzen gruen | — |
| `make lint` | Stil | — |
EOF
  cat > "$1/harness/sensors/doc-check.md" <<'EOF'
# `make doc-check` — Doku-Referenzen

## Vertrag

Rot, wenn ein Verweis nicht aufloest.

## Grenze — was das Gruen nicht abdeckt

1. Die inhaltliche Richtigkeit eines aufgeloesten Verweises. Permanent.
EOF
}

s20_sensor_datei() {
  # --- s20a: Datei weg, Index-Zeile bleibt -> der Sensor beisst
  topo; cd "$WORK/sim/alice" || return 1
  sensorbaum .
  schritt git add -A && schritt git commit -qm "sensors-Form angelegt" || return 1
  rm harness/sensors/doc-check.md
  schritt git add -A && schritt git commit -qm "Sensor-Datei entfernt, Zeile bleibt" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund "$out" "sensors/doc-check.md" "target-missing" && ok=0 || ok=1
  verdikt "s20a Sensor-Datei weg, Index-Zeile bleibt: LAUT" "target-missing auf sensors/doc-check.md" "$(echo "$out"|tail -1)" $ok

  # --- s20b: Waise (Datei ohne Index-Zeile) -> STILL. Erwartete Stille: die
  # Regel nennt dieses Loch seit dem Review selbst; waere es laut, waere die
  # Grenz-Aussage falsch.
  topo; cd "$WORK/sim/alice" || return 1
  sensorbaum .
  cat > harness/sensors/verwaist.md <<'EOF'
# `make verwaist` — auf diese Datei zeigt keine Index-Zeile

## Vertrag

Existiert, wird von niemandem genannt.
EOF
  schritt git add -A && schritt git commit -qm "Waise angelegt" || return 1
  # Stille traegt nur, wenn der Zustand wirklich steht: Datei da, von niemandem
  # genannt. Sonst bestuende dieses Verdikt auch ueber einem leeren Baum.
  schritt test -f harness/sensors/verwaist.md || return 1
  verlinkt=$(grep -rc 'verwaist' harness/README.md || true)
  schritt test "$verlinkt" = 0 || return 1
  out=$(dcheck "$WORK/sim/alice")
  n=$(printf '%s' "$out" | grep -c 'verwaist' || true)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s20b Sensor-Datei ohne Index-Zeile (Waise): STILL" "0 Befunde zur Waise" "$n Treffer / $(echo "$out"|tail -1)" $ok

  # --- s20c: Index-Zeile zeigt auf die FALSCHE, aber existierende Datei
  # -> STILL. Zweites benanntes Loch.
  topo; cd "$WORK/sim/alice" || return 1
  sensorbaum .
  sed -i 's#| `make lint` | Stil | — |#| [`make lint`](sensors/doc-check.md) | Stil | — |#' harness/README.md
  schritt git add -A && schritt git commit -qm "lint-Zeile auf die falsche Datei" || return 1
  # Ohne diese Probe bestuende s20c auch, wenn das sed nicht gegriffen haette
  # und die Zeile gar kein Link waere — dieselbe Falle wie bei s19b.
  schritt grep -q '\[`make lint`\](sensors/doc-check.md)' harness/README.md || return 1
  schritt test -f harness/sensors/doc-check.md || return 1
  out=$(dcheck "$WORK/sim/alice")
  n=$(printf '%s' "$out" | grep -c 'harness/README.md' || true)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s20c Index-Zeile auf falsche, existierende Sensor-Datei: STILL" "0 Befunde auf harness/README.md" "$n Treffer / $(echo "$out"|tail -1)" $ok

  # --- s20d: saubere Retirierung (Zeile UND Datei weg) -> gruen
  topo; cd "$WORK/sim/alice" || return 1
  sensorbaum .
  schritt git add -A && schritt git commit -qm "sensors-Form angelegt" || return 1
  rm harness/sensors/doc-check.md
  sed -i '/sensors\/doc-check.md/d' harness/README.md
  schritt git add -A && schritt git commit -qm "Gate retiriert: Zeile und Datei weg" || return 1
  out=$(dcheck "$WORK/sim/alice")
  still "$out" && ok=0 || ok=1
  verdikt "s20d Retirierung sauber (Zeile UND Datei weg): GRUEN" "0 Befunde" "$(echo "$out"|tail -1)" $ok

  # --- s20e/s20f: dieselbe Retirierung, zwei Verweis-Formen daneben.
  # Zeitdokument nennt das Token, lebendes Artefakt verlinkt den Pfad.
  topo; cd "$WORK/sim/alice" || return 1
  sensorbaum .
  mkdir -p docs/reviews
  printf '# Review slice-001\n\nGate-Lauf: `make doc-check` gruen (Stand des Laufs).\n' > docs/reviews/2026-09-06-slice-001.md
  printf '\nGrenze des Doku-Gates: [`sensors/doc-check.md`](sensors/doc-check.md).\n' >> harness/conventions.md
  schritt git add -A && schritt git commit -qm "Zeitdokument nennt Token, conventions.md verlinkt Pfad" || return 1
  rm harness/sensors/doc-check.md
  sed -i '/sensors\/doc-check.md/d' harness/README.md
  schritt git add -A && schritt git commit -qm "Gate retiriert" || return 1
  schritt grep -q 'make doc-check' docs/reviews/2026-09-06-slice-001.md || return 1
  out=$(dcheck "$WORK/sim/alice")
  # Die Stille des Zeitdokuments zaehlt nur, weil derselbe Lauf LAUT ist (s20f).
  # Ein rundum stiller Lauf bewiese nichts ueber die Token-Form.
  laut=$(printf '%s' "$out" | grep -c 'target-missing' || true)
  schritt test "$laut" -gt 0 || return 1
  printf '%s' "$out" | grep -q 'docs/reviews/' && ok=1 || ok=0
  verdikt "s20e Zeitdokument nennt make <target> als Token, Gate retiriert: STILL" "kein Befund auf docs/reviews/" "$(printf '%s' "$out" | grep -c 'docs/reviews/' || true) Treffer" $ok
  befund "$out" "sensors/doc-check.md" "target-missing" && ok=0 || ok=1
  verdikt "s20f lebendes Artefakt verlinkt den Pfad, Gate retiriert: LAUT" "target-missing aus harness/conventions.md" "$(echo "$out"|tail -1)" $ok
}

# ---------------------------------------------------------------------------
# s21: ENTWURFS-Gegenstand — Zitier-Form im einfrierenden Artefakt (Welle 125,
# grundlagen/harness-dateien.md). Kein Nebenlaeufigkeits-Gegenstand, wie s19/s20.
# Der Report zitiert eine Baseline-Stelle einmal als LINK und einmal als
# Tag+Pfad-Token; danach springt der vendored Tag. Akzeptanzkriterium des CR:
# Link-Form -> target-missing, Token-Form -> gruen.
s21_zitierform() {
  # --- s21a: Link-Form, Tag springt -> LAUT
  topo; cd "$WORK/sim/alice" || return 1
  mkdir -p .harness/baseline/v1.0.0/regelwerk docs/reviews
  printf '# Modul 10 — Review-Harness\n\n## Ziel-Form: Reviewer-Skill\n\nRegeln.\n' \
    > .harness/baseline/v1.0.0/regelwerk/modul-10-review-harness.md
  printf '# Review-Report slice-001 — 2026-09-06\n\nBefund gegen [Modul 10 §Ziel-Form](../../.harness/baseline/v1.0.0/regelwerk/modul-10-review-harness.md).\n' \
    > docs/reviews/2026-09-06-slice-001.md
  schritt git add -A && schritt git commit -qm "Baseline v1.0.0 vendored, Report mit Link-Form" || return 1
  schritt grep -qF '](../../.harness/baseline/v1.0.0/' docs/reviews/2026-09-06-slice-001.md || return 1
  schritt git mv .harness/baseline/v1.0.0 .harness/baseline/v2.0.0 || return 1
  schritt git commit -qm "Baseline-Bump v1.0.0 -> v2.0.0" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund "$out" "../../.harness/baseline/v1.0.0/regelwerk/modul-10-review-harness.md" "target-missing" && ok=0 || ok=1
  verdikt "s21a Report verlinkt die Baseline, Tag springt: LAUT" "target-missing auf dem v1.0.0-Pfad im Report" "$(echo "$out"|tail -1)" $ok

  # --- s21b: Token-Form (Tag + Pfad in Inline-Code), Tag springt -> STILL.
  # Erwartete Stille: genau das sagt die Regel zu. Waere sie laut, truege sie nicht.
  topo; cd "$WORK/sim/alice" || return 1
  mkdir -p .harness/baseline/v1.0.0/regelwerk docs/reviews
  printf '# Modul 10 — Review-Harness\n\n## Ziel-Form: Reviewer-Skill\n\nRegeln.\n' \
    > .harness/baseline/v1.0.0/regelwerk/modul-10-review-harness.md
  printf '# Review-Report slice-001 — 2026-09-06\n\nBefund gegen `v1.0.0` `regelwerk/modul-10-review-harness.md` §Ziel-Form: Reviewer-Skill.\n' \
    > docs/reviews/2026-09-06-slice-001.md
  schritt git add -A && schritt git commit -qm "Baseline v1.0.0 vendored, Report mit Token-Form" || return 1
  # Ohne diese Probe bestuende s21b auch ueber einem Report ohne jede Zitation.
  schritt grep -qF '`v1.0.0` `regelwerk/modul-10-review-harness.md`' docs/reviews/2026-09-06-slice-001.md || return 1
  # Kontroll-Report im SELBEN Baum: er verlinkt und MUSS laut werden. Ohne ihn
  # bestuende s21b auch dort, wo d-check docs/reviews/ gar nicht sieht (Ignore,
  # Scan-Root, Pin) — die Stille bewiese dann nichts. Dieselbe Absicherung wie
  # bei s20e.
  printf '# Review-Report slice-002 — 2026-09-06\n\nBefund gegen [Modul 10](../../.harness/baseline/v1.0.0/regelwerk/modul-10-review-harness.md).\n' \
    > docs/reviews/2026-09-06-slice-002.md
  schritt git add -A && schritt git commit -qm "Kontroll-Report mit Link-Form" || return 1
  schritt git mv .harness/baseline/v1.0.0 .harness/baseline/v2.0.0 || return 1
  schritt git commit -qm "Baseline-Bump v1.0.0 -> v2.0.0" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund "$out" "../../.harness/baseline/v1.0.0/regelwerk/modul-10-review-harness.md" "target-missing" \
    || { echo "  KAPUTT ($CUR): der Kontroll-Report ist nicht laut — der Lauf sieht docs/reviews/ nicht"; \
         printf '%s\t%s\t%s\t%s\n' "$CUR" "Vorbedingung" "Kontroll-Report still" "KAPUTT" >> "$TSV"; KAPUTT=$((KAPUTT+1)); return 1; }
  n=$(printf '%s' "$out" | grep -c 'slice-001' || true)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s21b Token-Form still, waehrend die Link-Form im selben Lauf laut ist" "0 Befunde auf dem Token-Report" "$n Treffer / $(echo "$out"|tail -1)" $ok
}

# ---------------------------------------------------------------------------
# s22: ENTWURFS-Gegenstand — die zweite Traceability-Richtung (Welle 127,
# grundlagen/traceability.md §Die zweite Richtung). Der Commit-Hook prueft
# Aenderung -> ID; hier die Gegenrichtung Anforderung -> Beleg. Bericht und
# Gate sind derselbe Lauf: --trace listet, --trace --require-complete urteilt.
s22_rtm_vollstaendigkeit() {
  # Die Kennung traegt bewusst NICHT das Wort WAISE: sonst faende ein grep auf
  # den Status seinen eigenen Abdruck in der Kennungs-Spalte (Befund im Review
  # zu Welle 127). Geprueft wird die Status-Zelle '| WAISE |'.
  REQ=LH-FA-OFFEN-001
  # --- s22a: Anforderung ohne jeden Verweis -> das Gate faellt
  topo; cd "$WORK/sim/alice" || return 1
  mkdir -p spec
  printf '# Lastenheft\n\n## %s — Der Punkt MUSS gedeckt sein\n\nText.\n' "$REQ" > spec/lastenheft.md
  schritt git add -A && schritt git commit -qm "Lastenheft mit einer unbelegten Anforderung" || return 1
  belegt=$(grep -rc "$REQ" docs/plan/ | awk -F: '{s+=$2} END{print s+0}')
  schritt test "$belegt" = 0 || return 1
  out=$(dcheck_args "$WORK/sim/alice" --trace --require-complete); rc=$?
  st=$(printf '%s' "$out" | grep -c '| WAISE |' || true)
  [ "$rc" = 1 ] && [ "$st" = 1 ] && ok=0 || ok=1
  verdikt "s22a Anforderung ohne Verweis: --require-complete faellt" "Exit 1, Status-Zelle WAISE" "rc=$rc, WAISE-Zellen=$st" $ok

  # --- s22b: NUR eine ADR nennt sie -> bleibt Waise. Die Setzung, die ueberrascht.
  printf '\n**Deckt:** %s — Entscheidung traegt die Anforderung.\n' "$REQ" >> docs/plan/adr/0001-kern.md
  schritt git add -A && schritt git commit -qm "ADR nennt die Anforderung" || return 1
  schritt grep -qF "$REQ" docs/plan/adr/0001-kern.md || return 1
  out=$(dcheck_args "$WORK/sim/alice" --trace --require-complete); rc=$?
  # Gezielt: die ADR steht in der Zeile UND der Status ist weiter WAISE.
  zeile=$(printf '%s' "$out" | grep "^| $REQ " || true)
  printf '%s' "$zeile" | grep -q 'ADR-0001' && printf '%s' "$zeile" | grep -q '| WAISE |' && [ "$rc" = 1 ] && ok=0 || ok=1
  verdikt "s22b nur eine ADR nennt sie: ADR in der Zeile, Status bleibt WAISE" "Exit 1, ADR-0001 und WAISE in derselben Zeile" "rc=$rc | $(printf '%s' "$zeile" | cut -c1-60)" $ok

  # --- s22c: ein Slice nennt sie -> gruen. Erst die als entlastend deklarierte Quelle zaehlt.
  printf '\n**Deckt:** %s — Nachweis im Slice-Plan.\n' "$REQ" >> docs/plan/planning/in-progress/slice-001-kern.md
  schritt git add -A && schritt git commit -qm "Slice nennt die Anforderung" || return 1
  schritt grep -qF "$REQ" docs/plan/planning/in-progress/slice-001-kern.md || return 1
  out=$(dcheck_args "$WORK/sim/alice" --trace --require-complete); rc=$?
  st=$(printf '%s' "$out" | grep -c '| WAISE |' || true)
  [ "$rc" = 0 ] && [ "$st" = 0 ] && ok=0 || ok=1
  verdikt "s22c Slice nennt sie: GRUEN, keine WAISE-Zelle mehr" "Exit 0, 0 WAISE-Zellen" "rc=$rc, WAISE-Zellen=$st" $ok

  # --- s22d: derselbe Befund, aber ohne Schalter -> der Bericht urteilt nicht.
  topo; cd "$WORK/sim/alice" || return 1
  mkdir -p spec
  printf '# Lastenheft\n\n## %s — Der Punkt MUSS gedeckt sein\n\nText.\n' "$REQ" > spec/lastenheft.md
  schritt git add -A && schritt git commit -qm "Lastenheft mit einer unbelegten Anforderung" || return 1
  out=$(dcheck_args "$WORK/sim/alice" --trace); rc=$?
  st=$(printf '%s' "$out" | grep -c '| WAISE |' || true)
  # Ohne diese Probe bestuende s22d auch ueber einem Lauf ohne jede Anforderung.
  schritt test "$st" = 1 || return 1
  [ "$rc" = 0 ] && ok=0 || ok=1
  verdikt "s22d Bericht ohne Schalter: nennt die Waise, urteilt nicht" "Exit 0 trotz WAISE-Zelle" "rc=$rc, WAISE-Zellen=$st" $ok
}

# s23: ENTWURFS-Gegenstand — der EINE Gate-Index (Welle 129,
# grundlagen/harness-dateien.md §harness/README.md als Einstiegspunkt).
# Wie s19-s22 ohne Nebenlaeufigkeits-Gegenstand: eine Regel und ihr Sensor.
# Autoritaet ist der Index; das Briefing traegt Regel und Zeiger. Geprobt wird
# die Phantom-Richtung im Index (s23a), dass eine Nennung im Briefing nicht
# entlastet (s23b), das Paar Aufruf-Argument/Link in der Code-Span der
# Target-Zelle (s23c/s23e) und der Ziel-Zustand (s23d).
gateindex() { # $1 = Clone-Verzeichnis; Makefile + Index + Briefing + targets-Modul
  mkdir -p "$1/harness"
  cat > "$1/Makefile" <<'EOF'
.PHONY: lint test verify-slice mover
lint: ## Linter
	@true
test: ## Tests
	@true
verify-slice: ## DoD eines Slice
	@true
mover: ## bewegt einen Slice
	@true
EOF
  cat > "$1/harness/README.md" <<'EOF'
# Harness

## Sensors (Feedback-Gates)

| Target | Vertrag | Bindung |
|---|---|---|
| `make lint` | Stil | — |
| `make test` | Unit-Tests | — |
| `make verify-slice` | DoD eines Slice; Aufruf mit `SLICE=<id>` | — |

**Werkzeuge — genannt, weil der Lauf sie braucht, aber kein Gate:**

| Target | Tut was | Bindung |
|---|---|---|
| `make mover` | bewegt einen Slice, prueft nichts | kein Gate |
EOF
  cat > "$1/AGENTS.md" <<'EOF'
# AGENTS.md

## Quality Gates

Der Gate-Index steht einmal, in `harness/README.md` §Sensors. Diese Datei
fuehrt die Liste nicht.
EOF
  # Autoritaet ist der Index: dieselbe Datei in beiden Feldern. `targets` muss
  # dafuer in `modules` stehen — ein auskommentierter Block allein greift nicht.
  sed -i 's/^modules: .*/modules: [targets]/' "$1/.d-check.yml"
  cat >> "$1/.d-check.yml" <<'EOF'
targets:
  makefiles: [Makefile]
  doc-tables: [harness/README.md]
  authority: harness/README.md
EOF
  grep -q '^modules: \[targets\]$' "$1/.d-check.yml"   # der Helfer buergt fuer sich selbst
}

# Die beiden Tabellen des Index getrennt lesbar: eine Zeile "steht in der
# Gate-Tabelle" ist etwas anderes als "kommt in der Datei vor", und genau
# darauf zielen die Verdikt-Titel.
gate_tabelle()     { awk '/^## Sensors/{f=1} /^\*\*Werkzeuge/{f=0} f' "$1/harness/README.md"; }
werkzeug_tabelle() { awk '/^\*\*Werkzeuge/{f=1} f' "$1/harness/README.md"; }

# Belegt, dass die Sensors-TABELLE gelesen wird: eine Phantom-Zeile in die
# Gate-Tabelle, Lauf muss genau darauf zeigen, Zeile wieder raus. Ein
# Stille-Verdikt ohne diese Kontrolle besteht auch bei abgeschaltetem Modul.
scharf_kontrolle() { # $1 = Clone-Verzeichnis
  local k rc
  sed -i 's#^| `make lint` | Stil | — |#| `make lint` | Stil | — |\n| `make scharf-probe` | Kontrolle | — |#' "$1/harness/README.md"
  k=$(dcheck "$1")
  befund_in "$k" "harness/README.md" "scharf-probe" "gate-phantom"; rc=$?
  sed -i '/scharf-probe/d' "$1/harness/README.md"
  return $rc
}

# s24: ENTWURFS-Gegenstand — Vorabvergabe als dritte Vergabe-Form (Welle 130,
# grundlagen/source-precedence.md §Vergabe). Nebenlaeufigkeits-Gegenstand wie
# s01-s11: zwei Schreiber ziehen dieselbe Slice-Nummer. Geprobt wird das Paar —
# als eigene Dateien still (s24b), als Zeilen derselben Welle-Datei laut (s24a).
# Die Stille von s24b zaehlt nur, weil s24a im selben Aufbau laut ist.
s24_vorabvergabe() {
  # --- s24a: beide tragen ihre Nummer in §4 DERSELBEN Welle-Datei ein -> LAUT
  topo
  cd "$WORK/sim/alice" || return 1
  schritt git switch -qc a/vorab || return 1
  printf -- '- slice-003 (Cache) — vorvergeben, noch keine Datei.\n' >> docs/plan/planning/wave-1-basis.md
  schritt git add -A && schritt git commit -qm "slice-003 vorvergeben (alice)" && schritt git push -q origin a/vorab || return 1
  cd "$WORK/sim/bob" || return 1
  schritt git switch -qc b/vorab || return 1
  printf -- '- slice-003 (Index) — vorvergeben, noch keine Datei.\n' >> docs/plan/planning/wave-1-basis.md
  schritt git add -A && schritt git commit -qm "slice-003 vorvergeben (bob)" && schritt git push -q origin b/vorab || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin
  schritt git merge -q --no-edit origin/a/vorab || return 1
  git merge -q --no-edit origin/b/vorab >/dev/null 2>&1; rc=$?
  konflikt=$(git ls-files -u | grep -c 'wave-1-basis.md' || true)
  [ $rc -ne 0 ] && [ "$konflikt" -gt 0 ] && ok=0 || ok=1
  verdikt "s24a Vorabvergabe in EINER Welle-Datei: LAUT" "Merge-Konflikt auf wave-1-basis.md" "rc=$rc, $konflikt Konflikt-Eintraege" $ok

  # --- s24b: dieselben zwei Ansprueche als je eigene Slice-Datei -> STILL.
  # Erwartete Stille an einer positiven Vorbedingung: beide Dateien liegen
  # wirklich, und die Nummer ist wirklich dieselbe.
  topo
  cd "$WORK/sim/alice" || return 1
  schritt git switch -qc a/datei || return 1
  printf '# Slice slice-003: Cache\n' > docs/plan/planning/open/slice-003-cache.md
  schritt git add -A && schritt git commit -qm "slice-003-cache" && schritt git push -q origin a/datei || return 1
  cd "$WORK/sim/bob" || return 1
  schritt git switch -qc b/datei || return 1
  printf '# Slice slice-003: Index\n' > docs/plan/planning/open/slice-003-index.md
  schritt git add -A && schritt git commit -qm "slice-003-index" && schritt git push -q origin b/datei || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin
  schritt git merge -q --no-edit origin/a/datei || return 1
  git merge -q --no-edit origin/b/datei >/dev/null 2>&1; rc=$?
  n=$(ls docs/plan/planning/open/slice-003-*.md 2>/dev/null | wc -l)
  schritt test "$n" = 2 || return 1
  konflikt=$(git ls-files -u | wc -l)
  [ $rc -eq 0 ] && [ "$konflikt" = 0 ] && ok=0 || ok=1
  verdikt "s24b dieselbe Nummer als zwei Dateien: STILL" "Merge rc=0, 0 Konflikte, 2 Dateien unter slice-003" "rc=$rc, $konflikt Konflikt-Eintraege, $n Dateien" $ok

  # --- s24c: die Grenze der dritten Form. Dieselbe Datei, aber die beiden
  # Eintraege liegen weit auseinander -> git uebernimmt beide, ohne Abbruch.
  # Deshalb heisst die Form "lauter, aber nicht garantiert laut".
  topo
  cd "$WORK/sim/seedclone" || return 1
  { printf '\n## 4. Lange Liste\n\n'; i=1; while [ $i -le 40 ]; do printf -- '- slice-%03d (Fuellung).\n' $i; i=$((i+1)); done; } >> docs/plan/planning/wave-1-basis.md
  schritt git add -A && schritt git commit -qm "lange Slice-Liste" && schritt git push -q origin main || return 1
  cd "$WORK/sim/alice" && schritt git pull -q --no-rebase origin main || return 1
  schritt git switch -qc a/weit || return 1
  sed -i '0,/^- slice-001 (Fuellung)\.$/s//- slice-001 (Fuellung).\n- slice-101 (Cache) — vorvergeben./' docs/plan/planning/wave-1-basis.md
  schritt grep -q 'slice-101 (Cache)' docs/plan/planning/wave-1-basis.md || return 1
  schritt git commit -qam "slice-101 oben (alice)" && schritt git push -q origin a/weit || return 1
  cd "$WORK/sim/bob" && schritt git pull -q --no-rebase origin main || return 1
  schritt git switch -qc b/weit || return 1
  printf -- '- slice-101 (Index) — vorvergeben.\n' >> docs/plan/planning/wave-1-basis.md
  schritt git commit -qam "slice-101 unten (bob)" && schritt git push -q origin b/weit || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin
  schritt git merge -q --no-edit origin/a/weit || return 1
  git merge -q --no-edit origin/b/weit >/dev/null 2>&1; rc=$?
  # Positive Vorbedingung: die Nummer steht wirklich zweimal, sonst bestuende
  # die Stille auch ueber einem Baum, in dem gar nichts angekommen ist.
  doppelt=$(grep -c 'slice-101' docs/plan/planning/wave-1-basis.md || true)
  schritt test "$doppelt" = 2 || return 1
  konflikt=$(git ls-files -u | wc -l)
  [ $rc -eq 0 ] && [ "$konflikt" = 0 ] && ok=0 || ok=1
  verdikt "s24c Vorabvergabe weit auseinander in DERSELBEN Datei: STILL" "Merge rc=0, 0 Konflikte, slice-101 steht zweimal" "rc=$rc, $konflikt Konflikt-Eintraege, $doppelt Nennungen" $ok

  # --- s24d: andere Topologie, anderes Fehlerbild. Zwei Schreiber in EINER
  # Arbeitskopie, kein Zweig, kein Zusammenfuehren: Beide lesen den Stand, dann
  # schreibt jeder seinen. Der zweite gewinnt, der Anspruch des ersten ist weg.
  # Im Zweig-Fall (s24c) blieben beide erhalten.
  topo
  cd "$WORK/sim/alice" || return 1
  A=$(cat docs/plan/planning/wave-1-basis.md)
  B=$(cat docs/plan/planning/wave-1-basis.md)
  printf '%s\n- slice-003 (Cache) — vorvergeben.\n' "$A" > docs/plan/planning/wave-1-basis.md
  # Positive Vorbedingung: der erste Anspruch steht wirklich, bevor der zweite
  # schreibt. Ohne sie bestuende das Verdikt auch, wenn nie einer da war.
  schritt grep -q 'slice-003 (Cache)' docs/plan/planning/wave-1-basis.md || return 1
  printf '%s\n- slice-003 (Index) — vorvergeben.\n' "$B" > docs/plan/planning/wave-1-basis.md
  cache=$(grep -c 'slice-003 (Cache)' docs/plan/planning/wave-1-basis.md || true)
  index=$(grep -c 'slice-003 (Index)' docs/plan/planning/wave-1-basis.md || true)
  konflikt=$(git ls-files -u | wc -l)
  [ "$cache" = 0 ] && [ "$index" = 1 ] && [ "$konflikt" = 0 ] && ok=0 || ok=1
  verdikt "s24d dieselbe Arbeitskopie, zwei Schreiber: ANSPRUCH VERLOREN, still" "erster Anspruch weg (0x Cache), zweiter steht (1x Index), 0 Konflikte" "Cache=$cache, Index=$index, $konflikt Konflikt-Eintraege" $ok

  # --- s24e: der zweite Hebel. Zwei Schreiber eroeffnen VERSCHIEDENE Wellen mit
  # VERSCHIEDENEN Nummern in eigenen Zweigen — und kollidieren trotzdem, weil
  # beide dieselbe Liste unter "Offene Wellen" ergaenzen. Der laute Ausgang hat
  # mit der Kennung nichts zu tun.
  topo
  cd "$WORK/sim/alice" || return 1
  schritt git switch -qc a/welle || return 1
  printf '# Welle wave-2-ausbau: Ausbau\n' > docs/plan/planning/wave-2-ausbau.md
  sed -i 's#^- \[wave-1-basis\](../wave-1-basis.md)$#- [wave-1-basis](../wave-1-basis.md)\n- [wave-2-ausbau](../wave-2-ausbau.md)#' docs/plan/planning/in-progress/roadmap.md
  schritt grep -q 'wave-2-ausbau' docs/plan/planning/in-progress/roadmap.md || return 1
  schritt git add -A && schritt git commit -qm "wave-2 eroeffnet (alice)" && schritt git push -q origin a/welle || return 1
  cd "$WORK/sim/bob" || return 1
  schritt git switch -qc b/welle || return 1
  printf '# Welle wave-3-betrieb: Betrieb\n' > docs/plan/planning/wave-3-betrieb.md
  sed -i 's#^- \[wave-1-basis\](../wave-1-basis.md)$#- [wave-1-basis](../wave-1-basis.md)\n- [wave-3-betrieb](../wave-3-betrieb.md)#' docs/plan/planning/in-progress/roadmap.md
  schritt grep -q 'wave-3-betrieb' docs/plan/planning/in-progress/roadmap.md || return 1
  schritt git add -A && schritt git commit -qm "wave-3 eroeffnet (bob)" && schritt git push -q origin b/welle || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin
  schritt git merge -q --no-edit origin/a/welle || return 1
  git merge -q --no-edit origin/b/welle >/dev/null 2>&1; rc=$?
  konflikt=$(git ls-files -u | grep -c 'roadmap.md' || true)
  wellen=$(git ls-files -u | grep -c 'wave-[23]' || true)
  [ $rc -ne 0 ] && [ "$konflikt" -gt 0 ] && [ "$wellen" = 0 ] && ok=0 || ok=1
  verdikt "s24e zwei verschiedene Wellen, eigene Zweige: LAUT auf der Liste" "Konflikt auf roadmap.md, KEINER auf den Welle-Dateien" "rc=$rc, $konflikt Roadmap-Eintraege, $wellen Welle-Datei-Eintraege" $ok

  # --- s24f: zwei Planner ziehen DIESELBE Welle-Nummer. Jeder leitet sie aus
  # seinem eigenen Checkout ab ("hoechste plus eins"), beide kommen auf wave-2.
  # Ohne Listen-Eintrag beruehren sie nur ihre eigenen Dateien — und dann ist
  # der Ausgang still. Das trennt die Nummer vom Register: s24e ist laut, weil
  # die Liste angefasst wird; hier wird sie nicht angefasst.
  topo
  cd "$WORK/sim/alice" || return 1
  schritt git switch -qc a/nummer || return 1
  # Positive Vorbedingung: wave-2 ist im eigenen Checkout wirklich frei.
  frei=$(ls docs/plan/planning/wave-2-*.md 2>/dev/null | wc -l)
  schritt test "$frei" = 0 || return 1
  printf '# Welle wave-2-cache: Cache\n' > docs/plan/planning/wave-2-cache.md
  schritt git add -A && schritt git commit -qm "wave-2 (alice)" && schritt git push -q origin a/nummer || return 1
  cd "$WORK/sim/bob" || return 1
  schritt git switch -qc b/nummer || return 1
  frei=$(ls docs/plan/planning/wave-2-*.md 2>/dev/null | wc -l)
  schritt test "$frei" = 0 || return 1
  printf '# Welle wave-2-index: Index\n' > docs/plan/planning/wave-2-index.md
  schritt git add -A && schritt git commit -qm "wave-2 (bob)" && schritt git push -q origin b/nummer || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin
  schritt git merge -q --no-edit origin/a/nummer || return 1
  git merge -q --no-edit origin/b/nummer >/dev/null 2>&1; rc=$?
  doppelt=$(ls docs/plan/planning/wave-2-*.md 2>/dev/null | wc -l)
  konflikt=$(git ls-files -u | wc -l)
  [ $rc -eq 0 ] && [ "$konflikt" = 0 ] && [ "$doppelt" = 2 ] && ok=0 || ok=1
  verdikt "s24f zwei Planner, dieselbe Welle-Nummer: STILL" "Merge rc=0, 0 Konflikte, zwei Dateien unter wave-2" "rc=$rc, $konflikt Konflikt-Eintraege, $doppelt Dateien" $ok

  # --- s24g/s24h: Namens-Identitaet statt Nummer. Ohne Zaehler gibt es nichts
  # abzuleiten. Verschiedene Vorhaben -> verschiedene Namen -> sauber (s24g);
  # dasselbe Vorhaben -> derselbe Name -> add/add-Konflikt, und der ist richtig,
  # weil zwei dieselbe Welle beanspruchen (s24h).
  topo
  cd "$WORK/sim/alice" || return 1
  schritt git switch -qc a/name || return 1
  printf '# Welle wave-cache-warmup: Cache\n' > docs/plan/planning/wave-cache-warmup.md
  schritt git add -A && schritt git commit -qm "wave-cache-warmup (alice)" && schritt git push -q origin a/name || return 1
  cd "$WORK/sim/bob" || return 1
  schritt git switch -qc b/name || return 1
  printf '# Welle wave-index-rebuild: Index\n' > docs/plan/planning/wave-index-rebuild.md
  schritt git add -A && schritt git commit -qm "wave-index-rebuild (bob)" && schritt git push -q origin b/name || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin
  schritt git merge -q --no-edit origin/a/name || return 1
  git merge -q --no-edit origin/b/name >/dev/null 2>&1; rc=$?
  konflikt=$(git ls-files -u | wc -l)
  # Positive Vorbedingung: beide Vorhaben sind wirklich angekommen und
  # unterscheidbar — sonst bestuende die Stille auch ueber einem leeren Merge.
  beide=$(ls docs/plan/planning/wave-cache-warmup.md docs/plan/planning/wave-index-rebuild.md 2>/dev/null | wc -l)
  schritt test "$beide" = 2 || return 1
  [ $rc -eq 0 ] && [ "$konflikt" = 0 ] && ok=0 || ok=1
  verdikt "s24g Namens-Identitaet, verschiedene Vorhaben: SAUBER" "Merge rc=0, 0 Konflikte, beide Wellen unterscheidbar" "rc=$rc, $konflikt Konflikt-Eintraege, $beide Dateien" $ok

  # --- s24h: dasselbe Vorhaben, derselbe Name -> LAUT, und zwar richtig.
  topo
  cd "$WORK/sim/alice" || return 1
  schritt git switch -qc a/gleich || return 1
  printf '# Welle wave-cache-warmup: Cache (alice)\n' > docs/plan/planning/wave-cache-warmup.md
  schritt git add -A && schritt git commit -qm "wave-cache-warmup (alice)" && schritt git push -q origin a/gleich || return 1
  cd "$WORK/sim/bob" || return 1
  schritt git switch -qc b/gleich || return 1
  printf '# Welle wave-cache-warmup: Cache (bob)\n' > docs/plan/planning/wave-cache-warmup.md
  schritt git add -A && schritt git commit -qm "wave-cache-warmup (bob)" && schritt git push -q origin b/gleich || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin
  schritt git merge -q --no-edit origin/a/gleich || return 1
  git merge -q --no-edit origin/b/gleich >/dev/null 2>&1; rc=$?
  konflikt=$(git ls-files -u | grep -c 'wave-cache-warmup.md' || true)
  [ $rc -ne 0 ] && [ "$konflikt" -gt 0 ] && ok=0 || ok=1
  verdikt "s24h Namens-Identitaet, dasselbe Vorhaben: LAUT (add/add)" "Konflikt auf wave-cache-warmup.md" "rc=$rc, $konflikt Konflikt-Eintraege" $ok

  # --- s24i: Zuteilung setzt EINE zuteilende Instanz voraus. Zwei Planner
  # eroeffnen je EIGENE Welle (Namens-Identitaet, kollidiert nicht) und teilen
  # DARIN Slice-Nummern zu -- aus dem je eigenen Checkout. Beide sehen nur
  # slice-001 und ziehen unabhaengig slice-002. Dieselbe Falle wie s24f, eine
  # Ebene tiefer: Zuteilung verschiebt das Ableitungsproblem, sie loest es nur,
  # wenn die zuteilende Instanz SINGULAER ist.
  topo
  cd "$WORK/sim/alice" || return 1
  schritt git switch -qc a/zuteil || return 1
  printf '# Welle wave-cache: Cache\n\n## 4. Slices\n\n- slice-002 (Cache).\n' > docs/plan/planning/wave-cache.md
  schritt grep -q 'slice-002 (Cache)' docs/plan/planning/wave-cache.md || return 1
  schritt git add -A && schritt git commit -qm "wave-cache, slice-002 zugeteilt (alice)" && schritt git push -q origin a/zuteil || return 1
  cd "$WORK/sim/bob" || return 1
  schritt git switch -qc b/zuteil || return 1
  printf '# Welle wave-index: Index\n\n## 4. Slices\n\n- slice-002 (Index).\n' > docs/plan/planning/wave-index.md
  schritt grep -q 'slice-002 (Index)' docs/plan/planning/wave-index.md || return 1
  schritt git add -A && schritt git commit -qm "wave-index, slice-002 zugeteilt (bob)" && schritt git push -q origin b/zuteil || return 1
  cd "$WORK/sim/seedclone" && git fetch -q origin
  schritt git merge -q --no-edit origin/a/zuteil || return 1
  git merge -q --no-edit origin/b/zuteil >/dev/null 2>&1; rc=$?
  konflikt=$(git ls-files -u | wc -l)
  doppelt=$(grep -c 'slice-002' docs/plan/planning/wave-cache.md docs/plan/planning/wave-index.md 2>/dev/null | awk -F: '{s+=$2} END{print s}')
  [ $rc -eq 0 ] && [ "$konflikt" = 0 ] && [ "$doppelt" = 2 ] && ok=0 || ok=1
  verdikt "s24i zwei Planner, je eigene Welle, dieselbe Slice-Nummer zugeteilt: STILL" "Merge rc=0, 0 Konflikte, slice-002 in ZWEI Wellen" "rc=$rc, $konflikt Konflikt-Eintraege, $doppelt Nennungen" $ok
}

s23_gate_index() {
  # --- s23a: Phantom-Target IM INDEX -> laut, und zwar dort.
  topo; cd "$WORK/sim/alice" || return 1
  schritt gateindex . || return 1
  sed -i 's#| `make test` | Unit-Tests | — |#| `make test` | Unit-Tests | — |\n| `make halluziniert` | gibt es nicht | — |#' harness/README.md
  ing=$(gate_tabelle . | grep -c '| `make halluziniert` |' || true)
  schritt test "$ing" = 1 || return 1
  schritt git add -A && schritt git commit -qm "Phantom-Gate im Index" || return 1
  out=$(dcheck "$WORK/sim/alice")
  # Datei, Ziel und Code in EINER Zeile — der Verdikt-Text nennt die Datei.
  befund_in "$out" "harness/README.md" "halluziniert" "gate-phantom" && ok=0 || ok=1
  verdikt "s23a Phantom-Target im Gate-Index: LAUT" "gate-phantom auf harness/README.md" "$(echo "$out"|tail -1)" $ok

  # --- s23b: Target in der ALTEN Briefing-Tabelle, nicht im Index -> laut.
  # Die Kontrolle macht das Verdikt unterscheidend: unter Briefing-Autoritaet
  # urteilt derselbe Lauf (mehrere gate-undocumented), aber nicht ueber dieses
  # Target. Nur so belegt s23b die Autoritaets-Aussage statt der Grundrichtung.
  topo; cd "$WORK/sim/alice" || return 1
  schritt gateindex . || return 1
  printf '\n.PHONY: nur-im-briefing\nnur-im-briefing: ## nur in AGENTS.md genannt\n\t@true\n' >> Makefile
  cat >> AGENTS.md <<'EOF'

| Target | Zweck |
|---|---|
| `make nur-im-briefing` | steht nur hier |
EOF
  schritt grep -q '| `make nur-im-briefing` |' AGENTS.md || return 1
  # grep -qv waere hier wertlos (invertiert zeilenweise, fast immer wahr) —
  # die Abwesenheit im Index braucht die Trefferzahl, wie bei s20b.
  im_index=$(grep -c 'nur-im-briefing' harness/README.md || true)
  schritt test "$im_index" = 0 || return 1
  schritt git add -A && schritt git commit -qm "Regel in der Briefing-Tabelle" || return 1
  sed -i 's#^  doc-tables: \[harness/README.md\]#  doc-tables: [AGENTS.md]#; s#^  authority: harness/README.md#  authority: AGENTS.md#' .d-check.yml
  kontrolle=$(dcheck "$WORK/sim/alice")
  # Positiv zuerst: der Kontroll-Lauf hat berichtet UND urteilt. Ohne das
  # bestuende die Kontrolle auch ueber einem fail-closed abgebrochenen d-check,
  # der gar keine Ausgabe macht.
  berichtet=$(printf '%s' "$kontrolle" | grep -c 'Datei(en) geprüft' || true)
  schritt test "$berichtet" -gt 0 || return 1
  urteilt=$(printf '%s' "$kontrolle" | grep -c 'gate-undocumented' || true)
  schritt test "$urteilt" -gt 0 || return 1
  entlastet=$(printf '%s' "$kontrolle" | grep -c 'nur-im-briefing' || true)
  schritt test "$entlastet" = 0 || return 1
  sed -i 's#^  doc-tables: \[AGENTS.md\]#  doc-tables: [harness/README.md]#; s#^  authority: AGENTS.md#  authority: harness/README.md#' .d-check.yml
  out=$(dcheck "$WORK/sim/alice")
  befund "$out" "nur-im-briefing" "gate-undocumented" && ok=0 || ok=1
  verdikt "s23b Briefing-Tabelle entlastet unter Index-Autoritaet nicht" "gate-undocumented, waehrend derselbe Lauf unter AGENTS.md-Autoritaet ueber andere Targets urteilt und ueber dieses nicht" "$(echo "$out"|tail -1)" $ok

  # --- s23c/s23e: zwei Formen der Code-Span im SELBEN Lauf. Aufruf-Argument
  # macht die Zeile unsichtbar (laut), der Link nicht (still).
  topo; cd "$WORK/sim/alice" || return 1
  schritt gateindex . || return 1
  sed -i 's#| `make verify-slice` | DoD eines Slice; Aufruf mit `SLICE=<id>` |#| `make verify-slice SLICE=<id>` | DoD eines Slice |#' harness/README.md
  sed -i 's#| `make test` | Unit-Tests |#| [`make test`](sensors/test.md) | Unit-Tests |#' harness/README.md
  schritt grep -q '| `make verify-slice SLICE=<id>` |' harness/README.md || return 1
  schritt grep -q '| \[`make test`\](sensors/test.md) |' harness/README.md || return 1
  schritt git add -A && schritt git commit -qm "Zellformen: Argument und Link" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "Makefile" "verify-slice" "gate-undocumented" && ok=0 || ok=1
  verdikt "s23c Aufruf-Argument in der Code-Span: LAUT (Zeile unsichtbar)" "gate-undocumented auf verify-slice" "$(echo "$out"|tail -1)" $ok
  # Der laute Gegenpol wird am ZIEL festgemacht: ein fremdes lautes Target
  # duerfte die Stille von s23e nicht tragen.
  laut=$(printf '%s' "$out" | grep -c "$(printf '\t%s\t%s' verify-slice gate-undocumented)" || true)
  schritt test "$laut" -gt 0 || return 1
  n=$(printf '%s' "$out" | grep -c "$(printf '\t%s\t' test)" || true)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s23e verlinkte Code-Span bleibt sichtbar: STILL" "kein Befund zu test, waehrend verify-slice im selben Lauf laut ist" "$n Treffer / $(echo "$out"|tail -1)" $ok

  # --- s23d: Ziel-Zustand -> STILL. Die Vorbedingungen binden den ZUSTAND,
  # den der Titel nennt: mover in der Werkzeuge-Tabelle, verify-slice in der
  # Gate-Tabelle, beide mit realer Regel — Textpraesenz allein traegt das nicht.
  topo; cd "$WORK/sim/alice" || return 1
  schritt gateindex . || return 1
  schritt git add -A && schritt git commit -qm "Ziel-Zustand" || return 1
  inw=$(werkzeug_tabelle . | grep -c '| `make mover` |' || true)
  schritt test "$inw" = 1 || return 1
  ing=$(gate_tabelle . | grep -c '| `make verify-slice` |' || true)
  schritt test "$ing" = 1 || return 1
  schritt grep -qE '^mover:' Makefile || return 1
  schritt grep -qE '^verify-slice:' Makefile || return 1
  schritt scharf_kontrolle "$WORK/sim/alice" || return 1
  out=$(dcheck "$WORK/sim/alice")
  still "$out" && ok=0 || ok=1
  verdikt "s23d Ziel-Zustand (nackte Namen, Nicht-Gate in zweiter Tabelle): STILL" "0 Befunde bei nachweislich scharfem Sensor" "$(echo "$out"|tail -1)" $ok
}

# ---------------------------------------------------------------------------
# s25: ENTWURFS-Gegenstand — ein Slice, dessen Gegenstand ein anderer
# uebernimmt (Welle 137, Modul 5). Kein Nebenlaeufigkeits-Gegenstand, wie
# s19/s20: eine Operation und ihr Sensor. Der Ausgang ist `open/|next/ ->
# done/` OHNE DoD-Haken, MIT Closure-Notiz. Gemessen: traegt der
# Closure-Sensor (planning.closure, Konfiguration wie lab/example) diese
# Closure (still), meldet er die zu duenne und die fehlende Notiz (laut), und
# loest irgendein Sensor die Kennung des Nehmers auf (das benannte Loch).
closure_sensor_an() { cat >> "$1/.d-check.yml" <<'YML'
  closure:
    dir: docs/plan/planning/done
    glob: '*.md'
    min-sentences: 2
    heading-pattern: '^#{1,3} .*Closure-Notiz'
    placeholder: true
YML
}
uebergabe_paar() { # $1 = Clone; Geber (slice-002) und Nehmer (slice-003), beide in open/
  cat > "$1/docs/plan/planning/open/slice-002-suche.md" <<'EOF'
# Slice slice-002: Suche

**Welle:** ohne Welle

**Verantwortlich:** —.

**Autor:** alice. **Datum:** 2026-09-16.

## 1. Ziel und Abgrenzung

**Ziel:** Suche ueber den Kern.

## 2. Definition of Done

- [ ] Suche liefert Treffer, Test referenziert.
- [ ] Review durchgefuehrt, Report liegt vor.

## 6. Risiken und offene Punkte

- Ranking-Drift — **Ausgang:** eingetreten: slice-003-suche-und-index.

## 7. Closure-Notiz

- **Was ging anders als geplant:** Der Gegenstand dieses Slice ist in slice-003-suche-und-index aufgegangen. Geliefert hat dieser Slice nichts, die Liefer-Punkte bleiben leer.
- **Gegenstand:** uebernommen von slice-003-suche-und-index.
- **Folge-Slices:** slice-003-suche-und-index.
EOF
  cat > "$1/docs/plan/planning/open/slice-003-suche-und-index.md" <<'EOF'
# Slice slice-003: Suche und Index

**Welle:** ohne Welle

**Verantwortlich:** —.

**Autor:** alice. **Datum:** 2026-09-16.

## 1. Ziel und Abgrenzung

**Ziel:** Suche und Index in einem Schnitt.

**Uebernimmt:** slice-002-suche — Suche ueber den Kern.

## 7. Closure-Notiz

Offen.
EOF
}

s25_gegenstand_uebernommen() {
  # --- s25a/s25b: Uebernahme-Closure (DoD leer, §7 zwei Saetze, Kennung des
  # Nehmers) neben einer zu duennen Notiz im selben Lauf. Die Stille von s25a
  # zaehlt nur, weil derselbe Lauf auf s25b LAUT ist — sonst bestuende sie
  # auch ueber einem Sensor, der gar nicht zugeschaltet ist (s20e-Muster).
  topo; cd "$WORK/sim/alice" || return 1
  closure_sensor_an .
  uebergabe_paar .
  schritt git add -A && schritt git commit -qm "Geber und Nehmer in open/" || return 1
  schritt git mv docs/plan/planning/open/slice-002-suche.md docs/plan/planning/done/ || return 1
  schritt git commit -qm "slice-002-suche: Gegenstand an slice-003 uebergegangen" || return 1
  sed 's/^- \*\*Was ging anders als geplant:\*\* .*$/- **Was ging anders als geplant:** uebernommen/; /^- \*\*Gegenstand:\*\*/d; /^- \*\*Folge-Slices:\*\*/d; s/slice-002: Suche/slice-009: Duenn/' \
    docs/plan/planning/done/slice-002-suche.md > docs/plan/planning/done/slice-009-duenn.md
  schritt git add -A && schritt git commit -qm "Vergleichsdatei mit duenner Notiz" || return 1
  # Vorbedingungen: der Zustand, den der Titel nennt, steht wirklich — Sensor
  # zugeschaltet, Datei in done/, kein DoD-Haken, §7 da, Nehmer nennt den Geber.
  schritt grep -q '^  closure:' .d-check.yml || return 1
  schritt test -f docs/plan/planning/done/slice-002-suche.md || return 1
  haken=$(grep -c '\[x\]' docs/plan/planning/done/slice-002-suche.md || true)
  schritt test "$haken" = 0 || return 1
  schritt grep -q '^## 7. Closure-Notiz' docs/plan/planning/done/slice-002-suche.md || return 1
  schritt grep -q 'Uebernimmt:.*slice-002-suche' docs/plan/planning/open/slice-003-suche-und-index.md || return 1
  out=$(dcheck "$WORK/sim/alice")
  # Die Lautheit ist am VERGLEICHSZIEL gepinnt, nicht irgendwo im Lauf.
  schritt befund_in "$out" "docs/plan/planning/done/slice-009-duenn.md" "docs/plan/planning/done" "closure-note-thin" || return 1
  n=$(printf '%s' "$out" | grep -c 'slice-002-suche' || true)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s25a Uebernahme-Closure: Liefer-Punkte leer, §7 nennt den Nehmer: STILL" "kein Befund auf slice-002-suche, waehrend slice-009 im selben Lauf laut ist" "$n Treffer / $(echo "$out"|tail -1)" $ok
  befund_in "$out" "docs/plan/planning/done/slice-009-duenn.md" "docs/plan/planning/done" "closure-note-thin" && ok=0 || ok=1
  verdikt "s25b dieselbe Form, §7 ein Satz ohne Satzende: LAUT" "closure-note-thin auf slice-009-duenn" "$(echo "$out"|tail -1)" $ok

  # --- s25c: nur verschoben, keine Closure-Notiz -> LAUT. Der git mv allein
  # ist kein Ausgang; die Notiz ist die Bedingung.
  topo; cd "$WORK/sim/alice" || return 1
  closure_sensor_an .
  uebergabe_paar .
  sed -i '/^## 7. Closure-Notiz/,$d' docs/plan/planning/open/slice-002-suche.md
  schritt git add -A && schritt git commit -qm "Geber ohne §7" || return 1
  schritt git mv docs/plan/planning/open/slice-002-suche.md docs/plan/planning/done/ || return 1
  schritt git commit -qm "nur verschoben" || return 1
  schritt test -f docs/plan/planning/done/slice-002-suche.md || return 1
  n=$(grep -c 'Closure-Notiz' docs/plan/planning/done/slice-002-suche.md || true)
  schritt test "$n" = 0 || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "docs/plan/planning/done/slice-002-suche.md" "docs/plan/planning/done" "closure-note-missing" && ok=0 || ok=1
  verdikt "s25c nur git mv, keine Closure-Notiz: LAUT" "closure-note-missing auf slice-002-suche" "$(echo "$out"|tail -1)" $ok

  # --- s25d: §7 nennt einen Nehmer, den es nicht gibt -> STILL. Das benannte
  # Loch: eine Kennung als Token loest kein Sensor auf (s21b: ein Token bleibt
  # ein Token). "Die Kennung loest auf" ist urteilsfrei pruefbar, aber hier
  # ungeprueft. Die Stille zaehlt, weil der Sensor im selben Lauf nachweislich
  # done/ liest (leere Vergleichsdatei daneben, laut).
  topo; cd "$WORK/sim/alice" || return 1
  closure_sensor_an .
  uebergabe_paar .
  rm docs/plan/planning/open/slice-003-suche-und-index.md
  sed -i 's/slice-003-suche-und-index/slice-999-nirgends/g' docs/plan/planning/open/slice-002-suche.md
  schritt git add -A && schritt git commit -qm "Geber nennt slice-999-nirgends" || return 1
  schritt git mv docs/plan/planning/open/slice-002-suche.md docs/plan/planning/done/ || return 1
  printf '# Slice slice-008: Leer\n\n**Welle:** ohne Welle\n' > docs/plan/planning/done/slice-008-leer.md
  schritt git add -A && schritt git commit -qm "verschoben; leere Vergleichsdatei" || return 1
  schritt grep -q 'slice-999-nirgends' docs/plan/planning/done/slice-002-suche.md || return 1
  gibt=$(find docs/plan/planning -name 'slice-999-nirgends*' | wc -l)
  schritt test "$gibt" = 0 || return 1
  out=$(dcheck "$WORK/sim/alice")
  schritt befund_in "$out" "docs/plan/planning/done/slice-008-leer.md" "docs/plan/planning/done" "closure-note-missing" || return 1
  n=$(printf '%s' "$out" | grep -c 'slice-002-suche' || true)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s25d §7 nennt einen Nehmer, den es nicht gibt (Token): STILL" "kein Befund auf slice-002-suche, waehrend slice-008 im selben Lauf laut ist" "$n Treffer / $(echo "$out"|tail -1)" $ok
}

s26_matrix_planungsspalten() {
  # --- s26a-d: die Planungs-Spalten der Referenzmatrix (Welle, Carveout,
  # Roadmap) sind fuer Spec und ADR verboten. Ohne eine Klasse je Spalte waere
  # die Kante verboten, aber ungeprueft — die Klassen sind der Gegenstand. Die
  # Stille von s26d (Marker am Ort) zaehlt nur, weil derselbe Lauf s26a-c laut
  # meldet: sonst bestuende sie auch ueber einem abgeschalteten Modul.
  topo; cd "$WORK/sim/alice" || return 1
  sed -i 's/^modules: \[/modules: [matrix, /' .d-check.yml
  cat >> .d-check.yml <<'EOF'
matrix:
  classes:
    - {name: spec, paths: [spec/lastenheft.md, spec/specification.md, spec/architecture.md]}
    - {name: adr, paths: ["docs/plan/adr/[0-9]*.md"], token: 'ADR-\d{4}'}
    - {name: slice, paths: ["docs/plan/planning/**/slice-*.md"], token: 'slice-[a-z0-9]+(-[a-z0-9]+)*'}
    - {name: wave, paths: ["docs/plan/planning/**/wave-*.md"], token: 'wave-[a-z0-9]+(-[a-z0-9]+)*'}
    - {name: carveout, paths: ["docs/plan/carveouts/CO-*.md"], token: 'CO-\d{3}'}
    - {name: roadmap, paths: ["docs/plan/planning/**/roadmap.md"]}
  rules:
    - {from: spec, to: wave, allow: false}
    - {from: spec, to: carveout, allow: false}
    - {from: spec, to: roadmap, allow: false}
    - {from: adr, to: wave, allow: false}
    - {from: adr, to: carveout, allow: false}
    - {from: adr, to: roadmap, allow: false}
EOF
  mkdir -p spec docs/plan/carveouts
  printf '# Spezifikation\n\nDie Basis liefert wave-1-basis.\n' > spec/specification.md
  printf '# CO-001: Schuld\n' > docs/plan/carveouts/CO-001-schuld.md
  # Drei laute Zeilen und eine mit Marker, alle im Koerper (Geschichte ist ausgenommen).
  { head -1 docs/plan/adr/0001-kern.md
    printf '\nSchuld: CO-001.\nZeitplan: [Roadmap](../planning/in-progress/roadmap.md).\nEntstanden in wave-1-basis. <!-- d-check:status-provenance -->\n'
    tail -n +2 docs/plan/adr/0001-kern.md; } > "$WORK/adr.tmp" && cp "$WORK/adr.tmp" docs/plan/adr/0001-kern.md
  schritt git add -A && schritt git commit -qm "Spalten-Verweise aus Spec und ADR" || return 1
  schritt grep -q '^modules: \[matrix' .d-check.yml || return 1
  schritt grep -q 'status-provenance' docs/plan/adr/0001-kern.md || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "spec/specification.md" "wave-1-basis" "matrix-forbidden" && ok=0 || ok=1
  verdikt "s26a spec nennt eine Welle (Token): LAUT" "matrix-forbidden spec -> welle" "$(echo "$out"|tail -1)" $ok
  befund_in "$out" "docs/plan/adr/0001-kern.md" "CO-001" "matrix-forbidden" && ok=0 || ok=1
  verdikt "s26b ADR nennt einen Carveout (Token): LAUT" "matrix-forbidden adr -> carveout" "$(echo "$out"|tail -1)" $ok
  befund_in "$out" "docs/plan/adr/0001-kern.md" "../planning/in-progress/roadmap.md" "matrix-forbidden" && ok=0 || ok=1
  verdikt "s26c ADR verlinkt die Roadmap: LAUT" "matrix-forbidden adr -> roadmap" "$(echo "$out"|tail -1)" $ok
  n=$(printf '%s' "$out" | grep "^docs/plan/adr/0001-kern.md:[0-9]*$(printf '\t')wave-1-basis" | wc -l)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s26d ADR nennt die Welle mit Marker am Ort: STILL" "kein Befund auf ADR -> welle, waehrend s26a-c im selben Lauf laut sind" "$n Treffer / $(echo "$out"|tail -1)" $ok
}

s27_adr_kennung_linkpflicht() {
  # --- s27a-d: die Vorlage-Konfiguration fuer ADR-Kennungen (Welle 139): ids mit
  # Bereichssegment und link-policy: always, die adr-Klasse OHNE token. Gegenstand
  # ist, dass `ids` die nackte Kennung allein traegt — das token waere redundant.
  # Die Stille von s27d zaehlt nur neben den lauten s27a-c im selben Lauf.
  topo; cd "$WORK/sim/alice" || return 1
  sed -i 's/^modules: \[/modules: [ids, matrix, /' .d-check.yml
  cat >> .d-check.yml <<'EOF'
ids:
  patterns:
    - {regex: 'ADR-([A-Z]+-)?\d{4}', target: docs/plan/adr/, link-policy: always}
matrix:
  classes:
    - {name: spec, paths: [spec/lastenheft.md, spec/specification.md, spec/architecture.md]}
    - {name: adr, paths: ["docs/plan/adr/[0-9]*.md", "docs/plan/adr/[A-Z]*-[0-9]*.md"]}
  rules:
    - {from: spec, to: adr, allow: false}
EOF
  mkdir -p spec
  printf '# Lastenheft\n\nDie Basis folgt ADR-0001 im Text.\n' > spec/lastenheft.md
  printf '# Spezifikation\n\nDer Bereich folgt ADR-IDX-0004 im Text.\n' > spec/specification.md
  printf '# Architektur\n\nDie Basis folgt `ADR-0001` als Code.\n' > spec/architecture.md
  printf '# ADR-IDX-0004: Bereich\n\n**Status:** Accepted\n' > docs/plan/adr/IDX-0004-bereich.md
  printf '# Notiz\n\nDas Wort ADR- ohne Nummer. Verlinkt: [ADR-0001](plan/adr/0001-kern.md).\n' > docs/notiz.md
  schritt git add -A && schritt git commit -qm "ADR-Kennungen in Spec und Notiz" || return 1
  schritt grep -q '^modules: \[ids' .d-check.yml || return 1
  # Praemisse: die adr-Klasse traegt kein token — sonst faengt matrix dieselbe Zeile mit.
  schritt test -z "$(grep "token: 'ADR" .d-check.yml)" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "spec/lastenheft.md" "ADR-0001" "id-unlinked" && ok=0 || ok=1
  verdikt "s27a nackte ADR-Kennung im Fliesstext: LAUT" "id-unlinked auf spec/lastenheft.md, obwohl die adr-Klasse kein token traegt" "$(echo "$out"|tail -1)" $ok
  befund_in "$out" "spec/specification.md" "ADR-IDX-0004" "id-unlinked" && ok=0 || ok=1
  verdikt "s27b nackte Kennung mit Bereichssegment: LAUT" "id-unlinked auf ADR-IDX-0004 (das Muster nimmt das Segment)" "$(echo "$out"|tail -1)" $ok
  befund_in "$out" "spec/architecture.md" "ADR-0001" "id-unlinked" && ok=0 || ok=1
  verdikt "s27c Kennung in Inline-Code: LAUT" "id-unlinked (link-policy: always)" "$(echo "$out"|tail -1)" $ok
  n=$(printf '%s' "$out" | grep "^docs/notiz.md:" | wc -l)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s27d verlinkte Kennung und das Wort ADR- ohne Nummer: STILL" "kein Befund auf docs/notiz.md, waehrend s27a-c im selben Lauf laut sind" "$n Treffer / $(echo "$out"|tail -1)" $ok
}

s28_guide_datei_wildwuchs() {
  # --- s28a-e: das file-Modul (d-check v0.78.0, Welle 147) als Gegenmittel
  # gegen Guide-Datei-Wildwuchs. Gegenstand ist der Ratchet-Gedanke: senken
  # wirkt sofort (kein Gnadenfrist-Verhalten, d-checks eigene Zusage), steigen
  # nicht verhindert, aber nie still — und Kuerzen stellt Gruen wieder her.
  # s28e prueft die dritte im CHANGELOG behauptete Eigenschaft (fail-closed
  # bei Null-Treffern), vorher nur an einem Scratch-Fixture gemessen, nicht
  # in Team-Sim (AGENTS.md §3: eine behauptete Sensor-Eigenschaft bekommt ihr
  # Szenario, bevor sie stehen bleibt).
  topo; cd "$WORK/sim/alice" || return 1
  sed -i 's/^modules: \[/modules: [file, /' .d-check.yml
  cat >> .d-check.yml <<'EOF'
file:
  - files: below.md
    max-lines: 200
  - files: above.md
    max-lines: 200
  - files: "nirgendwo-*.md"
    max-lines: 5
EOF
  seq 1 200 | sed 's/^/zeile /' > below.md
  seq 1 201 | sed 's/^/zeile /' > above.md
  # Vorbedingung: below.md hat wirklich 200 Zeilen — sonst bestuende s28a auch
  # ueber einer leeren/kaputten Datei (Welle 121, AGENTS.md §3).
  schritt test "$(wc -l < below.md)" = 200 || return 1
  schritt git add -A && schritt git commit -qm "zwei Dateien, eine im Budget, eine drueber" || return 1
  schritt grep -q '^modules: \[file' .d-check.yml || return 1
  out=$(dcheck "$WORK/sim/alice")
  n=$(printf '%s' "$out" | grep "^below.md:" | wc -l)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s28a Datei genau im Budget (200/200): STILL" "kein Befund auf below.md" "$n Treffer / $(echo "$out"|tail -1)" $ok
  befund_in "$out" "above.md" "above.md" "file-lines-exceeded" && ok=0 || ok=1
  verdikt "s28b Datei ueber dem Budget (201/200): LAUT" "file-lines-exceeded auf above.md, waehrend below.md im selben Lauf still ist" "$(echo "$out"|tail -1)" $ok
  befund_in "$out" "nirgendwo-\*.md" "nirgendwo-\*.md" "file-no-match" && ok=0 || ok=1
  verdikt "s28e Regel ohne Treffer: LAUT, fail-closed" "file-no-match auf dem Glob, im selben Lauf wie s28a-b" "$(echo "$out"|tail -1)" $ok

  # Budget fuer below.md senken, Datei UNVERAENDERT (bleibt 200 Zeilen) —
  # dieselbe Datei, die eben still war, wird jetzt laut. Kein Nachfrist-Effekt.
  sed -i '/files: below.md/{n;s/max-lines: 200/max-lines: 190/}' .d-check.yml
  # Vorbedingung prueft die Wirkung des sed auf der RICHTIGEN Zeile (below.mds
  # eigener max-lines-Wert), nicht nur, dass die Zahl irgendwo im Dokument
  # steht — above.md haette denselben String liefern koennen (Review-Fund).
  schritt bash -c "awk '/files: below.md/{getline; print; exit}' .d-check.yml | grep -q 'max-lines: 190'" || return 1
  schritt git add -A && schritt git commit -qm "Budget fuer below.md gesenkt, Datei nicht angefasst" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "below.md" "below.md" "file-lines-exceeded" && ok=0 || ok=1
  verdikt "s28c gesenktes Budget (200 Zeilen gegen 190): LAUT, sofort" "file-lines-exceeded auf below.md, ohne dass die Datei sich geaendert hat — kein Gnadenfrist-Verhalten" "$(echo "$out"|tail -1)" $ok

  # Jetzt tatsaechlich kuerzen (das eigentliche Pruning) — Budget bleibt 190.
  seq 1 190 | sed 's/^/zeile /' > below.md
  # Vorbedingung: die Kuerzung hat wirklich 190 Zeilen erzeugt — sonst bestuende
  # s28d auch ueber einer leeren/zu kurzen Datei (Welle 121, AGENTS.md §3).
  schritt test "$(wc -l < below.md)" = 190 || return 1
  schritt git add -A && schritt git commit -qm "below.md auf 190 Zeilen gekuerzt" || return 1
  out=$(dcheck "$WORK/sim/alice")
  n=$(printf '%s' "$out" | grep "^below.md:" | wc -l)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s28d Kuerzung auf das gesenkte Budget (190/190): STILL wieder" "kein Befund auf below.md nach dem Pruning" "$n Treffer / $(echo "$out"|tail -1)" $ok
}

s29_wip_lauf_zweig_feld() {
  # --- s29a-b: das Zweig-Kennzeichen im `Verantwortlich:`-Feld (Welle 148,
  # WIP-Limit zaehlt den Lauf, nicht den Menschen) darf keine bestehende
  # Pruefung anschlagen — der Kurs behauptet das ("Gemessen", CHANGELOG Welle
  # 148), bisher nur an einem Scratch-Fixture, nicht in Team-Sim (AGENTS.md
  # §3: erwartete Stille braucht ihr Szenario genauso). s29b zaehlt nur, weil
  # s29a im selben Lauf zeigt, dass matrix Slice-Tokens ueberhaupt erkennt und
  # meldet — sonst bestuende die Stille auch ueber einem abgeschalteten Modul.
  topo; cd "$WORK/sim/alice" || return 1
  sed -i 's/^modules: \[/modules: [matrix, /' .d-check.yml
  cat >> .d-check.yml <<'EOF'
matrix:
  classes:
    - {name: adr, paths: ["docs/plan/adr/[0-9]*.md"]}
    - {name: slice, paths: ["docs/plan/planning/**/slice-*.md"], token: 'slice-[a-z0-9]+(-[a-z0-9]+)*'}
  rules:
    - {from: adr, to: slice, allow: false}
EOF
  # ADR nennt einen Slice-Token im Koerper — beweist, dass matrix Slice-Tokens
  # erkennt und meldet, bevor s29b sich auf ihre Abwesenheit verlaesst.
  printf '\nSchuld: slice-001.\n' >> docs/plan/adr/0001-kern.md
  # Das Zweig-Kennzeichen selbst: derselbe Slice nennt seine eigene Kennung im
  # Verantwortlich-Feld (Welle 148s Kandidat-Schreibweise).
  sed -i 's/\*\*Verantwortlich:\*\* alice\./\*\*Verantwortlich:\*\* alice (Zweig `slice-001`)./' docs/plan/planning/in-progress/slice-001-kern.md
  # Vorbedingung prueft die WIRKUNG des sed am Zielsatz, nicht nur, dass die
  # Zeichenkette irgendwo im Baum steht (Welle 121, AGENTS.md §3).
  schritt grep -q 'Verantwortlich:\*\* alice (Zweig `slice-001`)\.' docs/plan/planning/in-progress/slice-001-kern.md || return 1
  schritt git add -A && schritt git commit -qm "ADR nennt Slice-Token; Slice-Kopf mit Zweig-Kennzeichen" || return 1
  schritt grep -q '^modules: \[matrix' .d-check.yml || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "docs/plan/adr/0001-kern.md" "slice-001" "matrix-forbidden" && ok=0 || ok=1
  verdikt "s29a ADR nennt einen Slice-Token: LAUT" "matrix-forbidden adr -> slice" "$(echo "$out"|tail -1)" $ok
  n=$(printf '%s' "$out" | grep "^docs/plan/planning/in-progress/slice-001-kern.md:" | wc -l)
  [ "$n" = 0 ] && ok=0 || ok=1
  verdikt "s29b Slice-Kopf mit Zweig-Kennzeichen (Selbstbezug): STILL" "kein Befund auf den eigenen Slice-Kopf, waehrend s29a im selben Lauf laut ist" "$n Treffer / $(echo "$out"|tail -1)" $ok
}

# ---------------------------------------------------------------------------
# s30: ENTWURFS-Gegenstand — der werkzeug-eigene Teil des Gate-Index (Welle 159, d-check
# v0.82.0: targets.authority als Liste). Kein Nebenlaeufigkeits-Gegenstand: eine
# Regel und ihr Sensor. Geprobt wird, was die Regel behauptet — die Vereinigung
# traegt (s30a still, s30c die Kontrolle: ohne den zweiten Teil laut), ein
# Target ohne Zeile in beiden Teilen ist laut (s30b), die Phantom-Richtung
# greift auch im Werkzeug-Teil (s30e) — und die benannte Grenze: ein Target in
# BEIDEN Teilen bleibt ohne Schalter still (s30d) und wird mit ihm laut (s30f,
# d-check v0.83.0, Welle 160). Jede Stille steht neben einem lauten Lauf
# desselben Aufbaus (scharf_kontrolle bzw. s30c).
werkzeugteil() { # $1 = Clone mit gateindex; Fragment + Werkzeug-Teil + Liste
  mkdir -p "$1/harness/mk"
  cat > "$1/harness/mk/werkzeug.mk" <<'EOF'
.PHONY: wlint wmover
wlint: ## Gate aus dem Werkzeug-Fragment
	@true
wmover: ## Werkzeug-Ziel, kein Gate
	@true
EOF
  cat > "$1/harness/mk/werkzeug.md" <<'EOF'
# Gate-Index — Teil des Werkzeugs

| Target | Vertrag | Bindung |
|---|---|---|
| `make wlint` | Stil, aus dem Fragment | — |
| `make wmover` | bewegt einen Slice, prueft nichts | kein Gate |
EOF
  printf '\nTargets der Werkzeug-Fragmente: [`mk/werkzeug.md`](mk/werkzeug.md).\n' >> "$1/harness/README.md"
  sed -i 's#^  makefiles: \[Makefile\]#  makefiles: [Makefile, "harness/mk/*.mk"]#; s#^  doc-tables: \[harness/README.md\]#  doc-tables: [harness/README.md, harness/mk/werkzeug.md]#; s#^  authority: harness/README.md#  authority: [harness/README.md, harness/mk/werkzeug.md]#' "$1/.d-check.yml"
  # Der Helfer buergt fuer alle drei Ersetzungen: Greift eine nicht, liest der
  # Sensor das Fragment oder den Teil nicht, und die Stille-Verdikte bestuenden
  # ueber einem Aufbau, der die Vereinigung gar nicht kennt (Review-Fund).
  grep -q '^  makefiles: \[Makefile, "harness/mk/\*.mk"\]$' "$1/.d-check.yml" &&
  grep -q '^  doc-tables: \[harness/README.md, harness/mk/werkzeug.md\]$' "$1/.d-check.yml" &&
  grep -q '^  authority: \[harness/README.md, harness/mk/werkzeug.md\]$' "$1/.d-check.yml"
}

# Wie scharf_kontrolle, aber am TEIL DES WERKZEUGS: Phantom-Zeile dort, Lauf
# muss genau darauf zeigen, Zeile wieder raus. Erst damit stehen die
# Stille-Verdikte s30a/s30d neben einem lauten Lauf, der beweist, dass der
# zweite Teil im selben Aufbau gelesen wird (Review-Fund).
scharf_werkzeug() { # $1 = Clone-Verzeichnis
  local k rc
  printf '| `make wscharf-probe` | Kontrolle | — |\n' >> "$1/harness/mk/werkzeug.md"
  k=$(dcheck "$1")
  befund_in "$k" "harness/mk/werkzeug.md" "wscharf-probe" "gate-phantom"; rc=$?
  sed -i '/wscharf-probe/d' "$1/harness/mk/werkzeug.md"
  return $rc
}

s30_werkzeug_teil() {
  # --- s30a: Vereinigung vollstaendig -> still, bei nachweislich scharfem Sensor.
  topo; cd "$WORK/sim/alice" || return 1
  schritt gateindex . || return 1
  schritt werkzeugteil . || return 1
  schritt git add -A && schritt git commit -qm "Werkzeug-Fragment mit eigenem Index-Teil" || return 1
  schritt scharf_kontrolle "$WORK/sim/alice" || return 1
  schritt scharf_werkzeug "$WORK/sim/alice" || return 1
  out=$(dcheck "$WORK/sim/alice")
  still "$out" && ok=0 || ok=1
  verdikt "s30a Vereinigung beider Teile vollstaendig: STILL" "0 Befunde, waehrend die Phantom-Proben in beiden Teilen im selben Aufbau laut sind" "$(echo "$out"|tail -1)" $ok

  # --- s30c: Kontrolle — derselbe Aufbau, Autoritaet nur der Repo-Teil -> laut
  # auf den Werkzeug-Targets. Erst das macht s30a zur Aussage ueber den zweiten
  # Teil statt ueber ein Modul, das das Fragment gar nicht liest.
  # Beide Felder zurueck auf den Repo-Teil — derselbe Aufbau OHNE den zweiten
  # Teil, nicht ein Teil, der Tabelle, aber keine Autoritaet ist (Review-Fund).
  sed -i 's#^  authority: \[harness/README.md, harness/mk/werkzeug.md\]#  authority: harness/README.md#; s#^  doc-tables: \[harness/README.md, harness/mk/werkzeug.md\]#  doc-tables: [harness/README.md]#' .d-check.yml
  schritt grep -q '^  authority: harness/README.md$' .d-check.yml || return 1
  schritt grep -q '^  doc-tables: \[harness/README.md\]$' .d-check.yml || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "harness/mk/werkzeug.mk" "wlint" "gate-undocumented" && ok=0 || ok=1
  verdikt "s30c Kontrolle — nur der Repo-Teil ist Autoritaet: LAUT" "gate-undocumented auf wlint in harness/mk/werkzeug.mk" "$(echo "$out"|tail -1)" $ok

  # --- s30b: Fragment-Target ohne Zeile in beiden Teilen -> laut, Fundort Fragment.
  topo; cd "$WORK/sim/alice" || return 1
  schritt gateindex . || return 1
  schritt werkzeugteil . || return 1
  printf '\n.PHONY: wneu\nwneu: ## neu im Fragment, nirgends gefuehrt\n\t@true\n' >> harness/mk/werkzeug.mk
  n=$(cat harness/README.md harness/mk/werkzeug.md | grep -c 'wneu' || true)
  schritt test "$n" = 0 || return 1
  schritt git add -A && schritt git commit -qm "Fragment waechst, Index nicht" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "harness/mk/werkzeug.mk" "wneu" "gate-undocumented" && ok=0 || ok=1
  verdikt "s30b Fragment-Target in keinem Teil: LAUT" "gate-undocumented auf wneu in harness/mk/werkzeug.mk" "$(echo "$out"|tail -1)" $ok

  # --- s30e: Phantom im Werkzeug-Teil -> laut, und zwar dort.
  topo; cd "$WORK/sim/alice" || return 1
  schritt gateindex . || return 1
  schritt werkzeugteil . || return 1
  printf '| `make wphantom` | gibt es nicht | — |\n' >> harness/mk/werkzeug.md
  schritt grep -q '| `make wphantom` |' harness/mk/werkzeug.md || return 1
  schritt git add -A && schritt git commit -qm "Phantom im Werkzeug-Teil" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "harness/mk/werkzeug.md" "wphantom" "gate-phantom" && ok=0 || ok=1
  verdikt "s30e Phantom-Target im Werkzeug-Teil: LAUT" "gate-phantom auf harness/mk/werkzeug.md" "$(echo "$out"|tail -1)" $ok

  # --- s30d: ein Target in BEIDEN Teilen, Schalter aus -> still.
  topo; cd "$WORK/sim/alice" || return 1
  schritt gateindex . || return 1
  schritt werkzeugteil . || return 1
  sed -i 's#^| `make lint` | Stil | — |#| `make lint` | Stil | — |\n| `make wlint` | Stil, zweite Zeile im Repo-Teil | — |#' harness/README.md
  # Schalter AUSDRUECKLICH aus, nicht dem Werkzeug-Default ueberlassen — sonst
  # haengt s30d an einem Default, den eine spaetere Version drehen darf.
  sed -i 's#^  authority: \[harness/README.md, harness/mk/werkzeug.md\]$#&\n  authority-disjoint: false#' .d-check.yml
  schritt bash -c "awk '/^targets:/{f=1;next} /^[^ ]/{f=0} f' .d-check.yml | grep -q '^  authority-disjoint: false$'" || return 1
  n=$(cat harness/README.md harness/mk/werkzeug.md | grep -c '| `make wlint` |' || true)
  schritt test "$n" = 2 || return 1
  schritt git add -A && schritt git commit -qm "dasselbe Target in beiden Teilen" || return 1
  schritt scharf_kontrolle "$WORK/sim/alice" || return 1
  schritt scharf_werkzeug "$WORK/sim/alice" || return 1
  out=$(dcheck "$WORK/sim/alice")
  still "$out" && ok=0 || ok=1
  verdikt "s30d Target in beiden Teilen, ohne Schalter: STILL" "0 Befunde, obwohl wlint zweimal gefuehrt ist — die Vereinigung zaehlt es einmal; die Phantom-Proben in beiden Teilen sind im selben Aufbau laut" "$(echo "$out"|tail -1)" $ok

  # --- s30f: dieselbe Doppelung wie s30d, mit Schalter (d-check v0.83.0,
  # Welle 160) -> laut, gemeldet an der Zeile in der SPAETEREN Autoritaets-
  # Datei (Reihenfolge der Liste: Repo-Teil zuerst, also im Werkzeug-Teil).
  # Erst das Paar s30d/s30f belegt, dass die Stille von s30d am Schalter
  # haengt und nicht an der Doppelung selbst.
  sed -i 's#^  authority-disjoint: false$#  authority-disjoint: true#' .d-check.yml
  # Vorbedingung: der Schalter steht IM targets-Block, nicht irgendwo im File.
  schritt bash -c "awk '/^targets:/{f=1;next} /^[^ ]/{f=0} f' .d-check.yml | grep -q '^  authority-disjoint: true$'" || return 1
  schritt git add -A && schritt git commit -qm "Disjunktheit eingeschaltet" || return 1
  out=$(dcheck "$WORK/sim/alice")
  # Gemeldet an der Zeile der SPAETEREN Datei — und nur dort: dieselbe
  # Meldung im Repo-Teil waere ein anderes Verhalten (Review-Fund).
  ok=1
  if befund_in "$out" "harness/mk/werkzeug.md" "wlint" "gate-declared-twice" &&
     ! befund_in "$out" "harness/README.md" "wlint" "gate-declared-twice"; then ok=0; fi
  verdikt "s30f Target in beiden Teilen, Disjunktheit eingeschaltet: LAUT" "gate-declared-twice auf wlint in harness/mk/werkzeug.md (der spaeteren Autoritaets-Datei)" "$(echo "$out"|tail -1)" $ok
}

# ---------------------------------------------------------------------------
# s31: ENTWURFS-Gegenstand — die Review-Deckung laeuft nicht leer (Welle 161,
# d-check >= v0.86.0: reviewbaum setzt skip-allows-empty, das es vorher nicht
# gibt). Gegenstand ist die Konfiguration der Vorlage: `reviews` mit
# `match: name` (Slug-Kennungen) und `require-promises`. Geprobt wird, was der
# Kurs behauptet: gedeckt still (s31a), fehlender Report laut (s31b), eine
# DoD-Zeile, die das Muster nicht trifft, ist mit dem Schalter laut (s31c) und
# ohne ihn STILL (s31d — der Leerlauf, den der Schalter faengt), und ohne
# `match: name` meldet die Zusage eines Slug-Slice review-missing (s31e).
# Archivierte Slices (d-check v0.86.0): alles archiviert ist mit der
# Konfiguration der Vorlage der Ruhezustand, mit Wellen (s31f, Kontrolle s31g)
# und ohne (s31h, Kontrolle s31j); der Report zum laengeren Namen deckt den Praefix-Slice
# nicht (s31i); ein ungehakter Punkt ist auch eine Zusage (s31k), und ein
# lebender Slice in einem Unterverzeichnis wird geprueft (s31l).
reviewbaum() { # $1 = Clone; Slug-Slice mit Vorlagen-Zeile + Report + reviews-Modul
  mkdir -p "$1/docs/plan/planning/done" "$1/docs/reviews"
  cat > "$1/docs/plan/planning/done/slice-tie-break.md" <<'EOF'
# slice-tie-break — Tie-Break deterministisch

## 2. Definition of Done

- [x] Review durchgeführt, Report unter `docs/reviews/` liegt vor
EOF
  printf '# Review slice-tie-break\n\nkeine HIGH-Findings.\n' > "$1/docs/reviews/2026-10-09-slice-tie-break.md"
  sed -i 's/^modules: .*/modules: [reviews]/' "$1/.d-check.yml"
  cat >> "$1/.d-check.yml" <<'EOF'
reviews:
  done-dir: docs/plan/planning/done
  reviews-dir: docs/reviews
  match: name
  require-promises: true
  recursive: true
  skip-pattern: '(?m)^> \*\*ARCHIVIERT\*\* — Volltext:'
  skip-allows-empty: true
EOF
  grep -q '^modules: \[reviews\]$' "$1/.d-check.yml" && grep -q '^  require-promises: true$' "$1/.d-check.yml" &&
  grep -q '^  skip-allows-empty: true$' "$1/.d-check.yml" &&
  grep -q '^  recursive: true$' "$1/.d-check.yml" && grep -q '^  skip-pattern: ' "$1/.d-check.yml"   # der Helfer buergt fuer sich selbst
}

s31_review_deckung() {
  # --- s31a: Vorlagen-Zeile, Slug, Report da -> still; s31b: Report weg -> laut.
  # s31a zaehlt nur neben s31b im selben Aufbau: dieselbe Zusage, einmal gedeckt.
  topo; cd "$WORK/sim/alice" || return 1
  schritt reviewbaum . || return 1
  # Positive Vorbedingungen fuer das Stille-Verdikt: die Zusage steht in der
  # Form der Vorlage im Slice, und der Report existiert (AGENTS.md §3).
  schritt grep -q '^- \[x\] Review durchgeführt, Report' docs/plan/planning/done/slice-tie-break.md || return 1
  schritt test -f docs/reviews/2026-10-09-slice-tie-break.md || return 1
  schritt git add -A && schritt git commit -qm "Slice mit Review-Zusage und Report" || return 1
  out=$(dcheck "$WORK/sim/alice")
  # still() verlangt die Summenzeile mit 0 Befunden — ein abgebrochener Lauf
  # (Konfigurationsfehler, Exit 2) hat keine und faellt hier durch, statt als
  # "kein review-missing" zu bestehen (Review-Fund, AGENTS.md §3).
  still "$out" && ok=0 || ok=1
  verdikt "s31a Vorlagen-Zeile, Slug, Report vorhanden: STILL" "0 Befunde, waehrend s31b im selben Aufbau ohne Report laut ist" "$(echo "$out"|tail -1)" $ok
  schritt git rm -q docs/reviews/2026-10-09-slice-tie-break.md && schritt git commit -qm "Report fehlt" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "docs/plan/planning/done/slice-tie-break.md" "docs/reviews" "review-missing" && ok=0 || ok=1
  verdikt "s31b Zusage ohne Report: LAUT" "review-missing auf slice-tie-break.md" "$(echo "$out"|tail -1)" $ok

  # --- s31c: DoD-Zeile in eigener Formulierung, die das Muster nicht trifft ->
  # mit require-promises laut (Leerlauf gemeldet, am done-dir).
  topo; cd "$WORK/sim/alice" || return 1
  schritt reviewbaum . || return 1
  sed -i 's/^- \[x\] Review durchgeführt, Report/- [x] Gegengelesen, Bericht/' docs/plan/planning/done/slice-tie-break.md
  schritt grep -q '^- \[x\] Gegengelesen, Bericht' docs/plan/planning/done/slice-tie-break.md || return 1
  schritt git add -A && schritt git commit -qm "eigene DoD-Formulierung" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "docs/plan/planning/done" "docs/plan/planning/done" "review-missing" && ok=0 || ok=1
  verdikt "s31c Muster trifft keine Zusage, require-promises: LAUT (Leerlauf)" "review-missing auf docs/plan/planning/done" "$(echo "$out"|tail -1)" $ok

  # --- s31d: derselbe Aufbau OHNE den Schalter -> still. Das ist der Leerlauf
  # selbst: kein Slice wird geprueft, und das Gate ist gruen.
  sed -i '/^  require-promises: true$/d' .d-check.yml
  n=$(grep -c 'require-promises' .d-check.yml || true)
  schritt test "$n" = 0 || return 1
  schritt git add -A && schritt git commit -qm "Schalter aus" || return 1
  out=$(dcheck "$WORK/sim/alice")
  still "$out" && ok=0 || ok=1
  verdikt "s31d derselbe Aufbau ohne require-promises: STILL (der Leerlauf)" "0 Befunde, waehrend s31c mit Schalter im selben Aufbau laut ist" "$(echo "$out"|tail -1)" $ok

  # --- s31e: Vorlagen-Zeile, Slug, Report da, aber OHNE match: name -> laut:
  # die Zusage wird gefunden, die Kennung nicht als slice-<NNN> gelesen.
  topo; cd "$WORK/sim/alice" || return 1
  schritt reviewbaum . || return 1
  sed -i '/^  match: name$/d' .d-check.yml
  n=$(grep -c '^  match:' .d-check.yml || true)
  schritt test "$n" = 0 || return 1
  schritt git add -A && schritt git commit -qm "ohne match: name" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "docs/plan/planning/done/slice-tie-break.md" "docs/reviews" "review-missing" && ok=0 || ok=1
  verdikt "s31e Slug-Slice ohne match: name: LAUT, obwohl der Report da ist" "review-missing auf slice-tie-break.md (Kennung nicht als slice-<NNN> lesbar)" "$(echo "$out"|tail -1)" $ok

  # --- s31f: Ruhezustand mit Wellen — nach vollstaendigem Archivieren liegen in
  # done/ nur ein Stub unter done/<wave-id>/ und die Ergebnisnotiz. Mit der
  # Konfiguration der Vorlage (recursive, skip-pattern, skip-allows-empty) ist
  # das kein Befund (d-check v0.86.0). s31g ist die Kontrolle im selben Aufbau.
  topo; cd "$WORK/sim/alice" || return 1
  schritt reviewbaum . || return 1
  mkdir -p docs/plan/planning/done/wave-1
  printf '# slice-tie-break\n\n> **ARCHIVIERT** — Volltext: `unzip -p done/wave-1/archive.zip slice-tie-break.md`\n' > docs/plan/planning/done/wave-1/slice-tie-break.md
  printf '# Welle 1 — Closure-Notiz\n\nAlles archiviert.\n' > docs/plan/planning/done/wave-1-results.md
  # Archiviert: Volltext und Report liegen im Archiv, nicht mehr flach.
  schritt rm docs/plan/planning/done/slice-tie-break.md docs/reviews/2026-10-09-slice-tie-break.md || return 1
  # Vorbedingungen: kein Volltext-Slice mehr in done/, aber der Stub existiert
  # und traegt den Marker — sonst prueft das Verdikt etwas anderes.
  n=$(find docs/plan/planning/done -maxdepth 1 -name 'slice-*.md' | wc -l)
  schritt test "$n" = 0 || return 1
  schritt grep -q '^> \*\*ARCHIVIERT\*\*' docs/plan/planning/done/wave-1/slice-tie-break.md || return 1
  schritt git add -A && schritt git commit -qm "Welle archiviert, done/ nur Stub und Ergebnisnotiz" || return 1
  out=$(dcheck "$WORK/sim/alice")
  still "$out" && ok=0 || ok=1
  verdikt "s31f alles archiviert (mit Wellen), Konfiguration der Vorlage: STILL (Ruhezustand)" "0 Befunde, waehrend s31g im selben Aufbau ohne skip-allows-empty laut ist" "$(echo "$out"|tail -1)" $ok

  # --- s31g: Kontrolle — derselbe Aufbau ohne skip-allows-empty -> laut
  # (leere Menge fail-closed). Erst das macht s31f zur Aussage ueber den
  # Schluessel statt ueber ein Modul, das gar nicht laeuft.
  sed -i '/^  skip-allows-empty: true$/d' .d-check.yml
  n=$(grep -c 'skip-allows-empty' .d-check.yml || true)
  schritt test "$n" = 0 || return 1
  schritt git add -A && schritt git commit -qm "ohne skip-allows-empty" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "docs/plan/planning/done" "docs/plan/planning/done" "review-missing" && ok=0 || ok=1
  verdikt "s31g derselbe Aufbau ohne skip-allows-empty: LAUT (leere Menge fail-closed)" "review-missing auf docs/plan/planning/done" "$(echo "$out"|tail -1)" $ok

  # --- s31h: Ruhezustand ohne Wellen — der Stub liegt flach als
  # done/slice-<Kennung>.md neben seinem Archiv. Ohne skip-pattern waere er
  # ein Kandidat ohne Zusage (require-promises laut); mit der Konfiguration
  # der Vorlage ist er ausgenommen und die leere Menge der Ruhezustand.
  topo; cd "$WORK/sim/alice" || return 1
  schritt reviewbaum . || return 1
  printf '# slice-tie-break\n\n> **ARCHIVIERT** — Volltext: `unzip -p done/slice-tie-break-archive.zip slice-tie-break.md`\n' > docs/plan/planning/done/slice-tie-break.md
  schritt rm docs/reviews/2026-10-09-slice-tie-break.md || return 1
  schritt grep -q '^> \*\*ARCHIVIERT\*\*' docs/plan/planning/done/slice-tie-break.md || return 1
  schritt git add -A && schritt git commit -qm "wellenlos archiviert, flacher Stub" || return 1
  out=$(dcheck "$WORK/sim/alice")
  still "$out" && ok=0 || ok=1
  verdikt "s31h alles archiviert (ohne Wellen, flacher Stub): STILL (Ruhezustand)" "0 Befunde, waehrend s31j im selben Aufbau ohne skip-pattern laut ist" "$(echo "$out"|tail -1)" $ok
  # --- s31j: Kontrolle zu s31h — derselbe Aufbau ohne skip-pattern (und ohne
  # skip-allows-empty, das ohne skip-pattern Exit 2 waere): der flache Stub ist
  # wieder ein Kandidat ohne Zusage, require-promises meldet ihn.
  schritt grep -q '^  skip-pattern: ' .d-check.yml || return 1
  sed -i "/^  skip-pattern: /d; /^  skip-allows-empty: true\$/d" .d-check.yml
  n=$(grep -c 'skip-' .d-check.yml || true)
  schritt test "$n" = 0 || return 1
  schritt git add -A && schritt git commit -qm "ohne skip-pattern" || return 1
  out=$(dcheck "$WORK/sim/alice")
  # Unterscheidet sich vom Fall "leere Menge" (s31g): hier ist der Stub ein
  # Kandidat — die Meldung zaehlt ihn. Der Grund-Code ist in beiden Faellen
  # derselbe, deshalb haengt das Verdikt zusaetzlich an der Kandidatenzahl
  # (Review-Fund; bewusst an der Meldung, mangels eigenem Code).
  ok=1
  if befund_in "$out" "docs/plan/planning/done" "docs/plan/planning/done" "review-missing" &&
     printf '%s' "$out" | grep -q 'unter 1 Kandidat'; then ok=0; fi
  verdikt "s31j derselbe flache Stub ohne skip-pattern: LAUT (Kandidat ohne Zusage)" "review-missing auf docs/plan/planning/done" "$(echo "$out"|tail -1)" $ok

  # --- s31i: Praefix — slice-cache und slice-cache-warmup, Report nur zum
  # laengeren Namen. Seit d-check v0.86.0 deckt er nur den laengsten
  # passenden Slice: slice-cache ist laut, slice-cache-warmup still.
  topo; cd "$WORK/sim/alice" || return 1
  schritt reviewbaum . || return 1
  for k in slice-cache slice-cache-warmup; do
    printf '# %s\n\n- [x] Review durchgeführt, Report unter `docs/reviews/` liegt vor\n' "$k" > "docs/plan/planning/done/$k.md"
  done
  printf '# Review slice-cache-warmup\n' > docs/reviews/2026-10-10-slice-cache-warmup.md
  schritt test -f docs/plan/planning/done/slice-cache.md || return 1
  schritt test -f docs/plan/planning/done/slice-cache-warmup.md || return 1
  schritt test -f docs/reviews/2026-10-10-slice-cache-warmup.md || return 1
  schritt git add -A && schritt git commit -qm "Praefix-Paar, Report nur zum laengeren" || return 1
  out=$(dcheck "$WORK/sim/alice")
  ok=1
  if befund_in "$out" "docs/plan/planning/done/slice-cache.md" "docs/reviews" "review-missing" &&
     ! befund_in "$out" "docs/plan/planning/done/slice-cache-warmup.md" "docs/reviews" "review-missing"; then ok=0; fi
  verdikt "s31i Praefix-Slice, Report nur zum laengeren Namen: LAUT auf dem kuerzeren" "review-missing auf slice-cache.md, nicht auf slice-cache-warmup.md" "$(echo "$out"|tail -1)" $ok
  # --- s31k: ungehakter Review-Punkt ist auch eine Zusage — so, wie
  # slice.template.md ihn ausliefert (`- [ ]`). Ohne Report -> laut.
  topo; cd "$WORK/sim/alice" || return 1
  schritt reviewbaum . || return 1
  sed -i 's/^- \[x\] Review durchgeführt/- [ ] Review durchgeführt/' docs/plan/planning/done/slice-tie-break.md
  schritt grep -q '^- \[ \] Review durchgeführt' docs/plan/planning/done/slice-tie-break.md || return 1
  schritt rm docs/reviews/2026-10-09-slice-tie-break.md || return 1
  schritt git add -A && schritt git commit -qm "ungehakte Zusage, kein Report" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "docs/plan/planning/done/slice-tie-break.md" "docs/reviews" "review-missing" && ok=0 || ok=1
  verdikt "s31k ungehakter Review-Punkt ohne Report: LAUT" "review-missing auf slice-tie-break.md" "$(echo "$out"|tail -1)" $ok

  # --- s31l: recursive — ein LEBENDER Slice (kein Stub) in einem
  # Unterverzeichnis von done/ mit Zusage und ohne Report ist laut. Belegt die
  # Haelfte "Unterverzeichnisse werden gesehen", die s31f nur als Stille zeigt.
  topo; cd "$WORK/sim/alice" || return 1
  schritt reviewbaum . || return 1
  mkdir -p docs/plan/planning/done/wave-1
  printf '# slice-unten\n\n- [x] Review durchgeführt, Report unter `docs/reviews/` liegt vor\n' > docs/plan/planning/done/wave-1/slice-unten.md
  schritt test -f docs/plan/planning/done/wave-1/slice-unten.md || return 1
  schritt git add -A && schritt git commit -qm "lebender Slice im Unterverzeichnis, ohne Report" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "docs/plan/planning/done/wave-1/slice-unten.md" "docs/reviews" "review-missing" && ok=0 || ok=1
  verdikt "s31l lebender Slice in done/<wave-id>/ ohne Report: LAUT (recursive)" "review-missing auf done/wave-1/slice-unten.md" "$(echo "$out"|tail -1)" $ok
}

# s32 — Wellen-Praefix `wave-` und die beiden Globs (Kurs-Welle 165). Die
# Vorlage setzt `glob`/`results-glob` ausdruecklich, weil der Werkzeug-Default
# `welle-*` ist. Behauptet ist die Stille OHNE die Zeilen; sie zaehlt nur neben
# s32a, das im selben Aufbau zeigt, dass `waves` die wave-Dateien liest.
s32_wellen_praefix_globs() {
  topo; cd "$WORK/sim/alice" || return 1
  printf '  waves:\n    dir: docs/plan/planning\n    glob: "wave-*.md"\n    results-glob: "wave-*-results.md"\n    mode: many\n' >> .d-check.yml
  printf '# Welle wave-3-x: X\n\n**Verantwortlich:** alice. **Datum:** 2026-11-22.\n' > docs/plan/planning/wave-3-x.md
  schritt git add -A && schritt git commit -qm "flache Welle ohne Zeiger, Globs auf wave-" || return 1
  out=$(dcheck "$WORK/sim/alice"); befund "$out" "wave-3" "wave-drift" && ok=0 || ok=1
  verdikt "s32a Globs auf wave-*: Datei ohne Zeiger LAUT" "wave-drift (target: wave-3)" "$(echo "$out"|tail -1)" $ok
  sed -i '/^    glob: "wave-\*\.md"$/d; /^    results-glob: "wave-\*-results\.md"$/d' .d-check.yml
  n=$(grep -c 'glob:' .d-check.yml || true)
  schritt test "$n" = 0 || return 1
  schritt test -f docs/plan/planning/wave-3-x.md || return 1
  schritt git commit -qam "Glob-Zeilen entfernt" || return 1
  out=$(dcheck "$WORK/sim/alice"); still "$out" && ok=0 || ok=1
  verdikt "s32b derselbe Aufbau ohne die Glob-Zeilen: STILL (Default welle-* sieht keine wave-Datei)" "0 Befunde, waehrend s32a mit Globs im selben Aufbau laut ist und s32c ohne Globs auf eine welle-Datei beisst" "$(echo "$out"|tail -1)" $ok
  # Positivkontrolle fuer s32b: Der Block ist ohne die Globs nicht inert — unter
  # dem Default beisst er auf eine welle-Datei ohne Zeiger. Sonst bestuende s32b
  # auch ueber einem abgeschalteten waves.
  printf '# Welle welle-3-x: X\n\n**Verantwortlich:** alice. **Datum:** 2026-11-22.\n' > docs/plan/planning/welle-3-x.md
  schritt git add -A && schritt git commit -qm "welle-Datei ohne Zeiger, Default-Globs" || return 1
  out=$(dcheck "$WORK/sim/alice"); befund "$out" "welle-3" "wave-drift" && ok=0 || ok=1
  verdikt "s32c derselbe Aufbau, Default-Globs, welle-Datei ohne Zeiger: LAUT (waves ist aktiv)" "wave-drift (target: welle-3)" "$(echo "$out"|tail -1)" $ok
}

# s33 — Stellen-Abgleich der Umgebungs-Zusage (Kurs-Welle 166, Modul 14 §Zwei
# Pruefungen derselben Zusage). Das Szenario nutzt DENSELBEN Block wie die Vorlage:
# zwischen `# pinsync:` und der naechsten leeren Kommentarzeile aus
# lab/templates/.d-check.yml gezogen und entkommentiert. Ein leerer Auszug ist
# KAPUTT — sonst bestuende die Stille ueber einem nicht gelesenen Block. Die Stille
# (s33a, s33d) haengt an einer positiven Vorbedingung bzw. an ihrem Fehlen: der
# Zeile `pinsync: 1 Pin(s) geprüft`.
hat() { printf '%s' "$1" | grep -qF "$2"; }
s33_pinsync_stellen_abgleich() {
  topo; cd "$WORK/sim/alice" || return 1
  block=$(sed -n '/^# pinsync:/,/^#$/p' "$REPO_ROOT/lab/templates/.d-check.yml" | sed 's/^# \{0,1\}//')
  schritt test -n "$block" || return 1
  schritt hat "$block" "pins:" || return 1
  printf '%s\n' "$block" >> .d-check.yml
  sed -i 's/^modules: \[links, anchors, planning\]$/modules: [links, anchors, planning, pinsync]/' .d-check.yml
  schritt grep -q '^modules: \[links, anchors, planning, pinsync\]$' .d-check.yml || return 1
  printf 'FROM golang:1.23-alpine AS deps\n' > Dockerfile
  printf 'module sim\n\ngo 1.23\n' > go.mod
  schritt git add -A && schritt git commit -qm "pinsync-Block der Vorlage, Pin go an zwei Stellen" || return 1
  # --- s33a: gleich -> still, mit positiver Vorbedingung (das Modul lief)
  out=$(dcheck "$WORK/sim/alice")
  schritt hat "$out" "pinsync: 1 Pin(s) geprüft" || return 1
  still "$out" && ok=0 || ok=1
  verdikt "s33a Pin an zwei Stellen gleich: STILL (pinsync lief)" "0 Befunde, Zeile 'pinsync: 1 Pin(s) geprüft'" "$(echo "$out"|tail -1)" $ok
  # --- s33b: Abweichung -> pinsync-mismatch an der abweichenden Quelle
  sed -i 's/^go 1.23$/go 1.24/' go.mod
  schritt git commit -qam "go.mod weicht ab" || return 1
  out=$(dcheck "$WORK/sim/alice"); befund_an "$out" "go.mod:3" "go" "pinsync-mismatch" && ok=0 || ok=1
  verdikt "s33b go.mod weicht vom Dockerfile ab: LAUT" "pinsync-mismatch auf go.mod:3 (target: go)" "$(echo "$out"|tail -1)" $ok
  # --- s33c: Ausdruck trifft keine Zeile -> pinsync-no-match
  sed -i 's/^go 1.24$/go 1.23/' go.mod
  printf 'FROM golang:latest AS deps\n' > Dockerfile
  schritt git commit -qam "Dockerfile ohne Versionsnummer" || return 1
  out=$(dcheck "$WORK/sim/alice"); befund_in "$out" "Dockerfile" "go" "pinsync-no-match" && ok=0 || ok=1
  verdikt "s33c Ausdruck trifft im Dockerfile keine Zeile: LAUT" "pinsync-no-match auf Dockerfile (target: go)" "$(echo "$out"|tail -1)" $ok
  # --- s33d: Block steht, Modul nicht in modules -> still trotz Abweichung, und
  # die Zeile fehlt: die Gate-Luege der Vorlage (zwei Schritte), geprobt.
  printf 'FROM golang:1.23-alpine AS deps\n' > Dockerfile
  sed -i 's/^go 1.23$/go 1.24/' go.mod
  sed -i 's/^modules: \[links, anchors, planning, pinsync\]$/modules: [links, anchors, planning]/' .d-check.yml
  schritt grep -q '^pinsync:' .d-check.yml || return 1
  schritt grep -q '^go 1.24$' go.mod || return 1
  schritt git commit -qam "Abweichung, Modul nicht aktiviert" || return 1
  # Laute Kontrolle am SELBEN Baum: mit --enable sieht pinsync die Abweichung.
  # Sonst bestuende s33d auch ohne Abweichung (Muster s32c).
  ctrl=$(dcheck_args "$WORK/sim/alice" --enable pinsync)
  schritt befund_an "$ctrl" "go.mod:3" "go" "pinsync-mismatch" || return 1
  out=$(dcheck "$WORK/sim/alice")
  if still "$out" && ! hat "$out" "pinsync:"; then ok=0; else ok=1; fi
  verdikt "s33d Block ohne Aktivierung, Abweichung: STILL und ohne pinsync-Zeile" "0 Befunde, keine Zeile 'pinsync:', waehrend --enable pinsync am selben Baum laut ist" "$(echo "$out"|tail -1)" $ok
  # --- s33e: die Fanggruppe legt fest, wie fein: go.mod nennt 1.23.0, der
  # Ausdruck der Vorlage faengt Major.Minor -> 1.23 gegen 1.23, still.
  sed -i 's/^modules: \[links, anchors, planning\]$/modules: [links, anchors, planning, pinsync]/' .d-check.yml
  sed -i 's/^go 1.24$/go 1.23.0/' go.mod
  schritt grep -q '^go 1.23.0$' go.mod || return 1
  schritt git commit -qam "go.mod nennt den Patch-Stand, Ausdruck der Vorlage" || return 1
  out=$(dcheck "$WORK/sim/alice")
  schritt hat "$out" "pinsync: 1 Pin(s) geprüft" || return 1
  still "$out" && ok=0 || ok=1
  verdikt "s33e go.mod 1.23.0, Fanggruppe Major.Minor: STILL (pinsync lief)" "0 Befunde, Zeile 'pinsync: 1 Pin(s) geprüft'" "$(echo "$out"|tail -1)" $ok
  # --- s33f: derselbe Baum, die Fanggruppe in go.mod faengt die ganze Version
  # -> 1.23 gegen 1.23.0, byte-genau verschieden: laut.
  sed -i "s/pattern: '^go (\[0-9\]+\\\\.\[0-9\]+)'/pattern: '^go ([0-9.]+)'/" .d-check.yml
  schritt grep -qF "pattern: '^go ([0-9.]+)'" .d-check.yml || return 1
  schritt git commit -qam "Fanggruppe in go.mod faengt die ganze Version" || return 1
  out=$(dcheck "$WORK/sim/alice"); befund_an "$out" "go.mod:3" "go" "pinsync-mismatch" && ok=0 || ok=1
  verdikt "s33f dieselben Versionen, Fanggruppe ganz: 1.23 gegen 1.23.0 LAUT (byte-genau)" "pinsync-mismatch auf go.mod:3 (target: go)" "$(echo "$out"|tail -1)" $ok
}

# ---------------------------------------------------------------------------
# s34: ein WIP-Slot, ein Zweig, ein Arbeitsbaum (Welle 167, Modul 5 §Lifecycle
# als State Machine). Hier sind Worktrees der Gegenstand, nicht die Topologie:
# EIN Entwickler (alice) haelt mehrere Laeufe. git setzt "ein Zweig, ein
# Arbeitsbaum" selbst durch (s34a, s34b); zwei Laeufe in zwei Arbeitsbaeumen
# behalten beide ihren Stand (s34c, Gegenstueck zu s24d); ein zweiter Klon
# sperrt nichts (s34d). Verdikte am Exit-Code und am Zustand, nicht am
# Meldungstext — der haengt an der Locale.
s34_worktree_lauf() {
  topo; cd "$WORK/sim/alice" || return 1
  local kern="$WORK/sim/alice-kern" index="$WORK/sim/alice-index"
  # Der Anspruch steht im Seed (slice-001 in in-progress/, alice); der Lauf
  # bekommt danach Zweig und Arbeitsbaum.
  schritt git worktree add -q "$kern" -b lauf/kern || return 1
  schritt test "$(git -C "$kern" branch --show-current)" = lauf/kern || return 1
  # --- s34a: ein zweiter Arbeitsbaum auf denselben Lauf-Zweig
  git worktree add -q "$WORK/sim/alice-kern2" lauf/kern >/dev/null 2>&1; rc=$?
  da=$([ -e "$WORK/sim/alice-kern2" ] && echo ja || echo nein)
  [ $rc -ne 0 ] && [ "$da" = nein ] && ok=0 || ok=1
  verdikt "s34a zweiter Arbeitsbaum auf denselben Lauf-Zweig: LAUT (worktree add bricht ab)" "rc!=0, kein zweiter Arbeitsbaum" "rc=$rc, angelegt=$da" $ok
  # --- s34b: im Lauf-Arbeitsbaum auf main wechseln, das der Haupt-Arbeitsbaum haelt
  schritt test "$(git branch --show-current)" = main || return 1
  git -C "$kern" switch -q main >/dev/null 2>&1; rc=$?
  zweig=$(git -C "$kern" branch --show-current)
  [ $rc -ne 0 ] && [ "$zweig" = lauf/kern ] && ok=0 || ok=1
  verdikt "s34b switch auf den Zweig eines anderen Arbeitsbaums: LAUT" "rc!=0, Arbeitsbaum bleibt auf lauf/kern" "rc=$rc, Zweig=$zweig" $ok
  # --- s34c: zwei Laeufe, zwei Arbeitsbaeume, dieselbe Datei — dieselben
  # Schreibvorgaenge wie s24d, nur getrennt. Vorbedingung: jeder Arbeitsbaum
  # steht auf seinem Lauf-Zweig — sonst haengt das Verdikt an s34b.
  schritt git worktree add -q "$index" -b lauf/index || return 1
  schritt test "$(git -C "$kern" branch --show-current)" = lauf/kern || return 1
  schritt test "$(git -C "$index" branch --show-current)" = lauf/index || return 1
  printf '%s\n' '- slice-003 (Cache) — vorvergeben.' >> "$kern/docs/plan/planning/wave-1-basis.md"
  printf '%s\n' '- slice-003 (Index) — vorvergeben.' >> "$index/docs/plan/planning/wave-1-basis.md"
  schritt git -C "$kern" commit -qam "Anspruch Cache (Lauf kern)" || return 1
  schritt git -C "$index" commit -qam "Anspruch Index (Lauf index)" || return 1
  cache=$(git show lauf/kern:docs/plan/planning/wave-1-basis.md | grep -c 'slice-003 (Cache)' || true)
  idx=$(git show lauf/index:docs/plan/planning/wave-1-basis.md | grep -c 'slice-003 (Index)' || true)
  [ "$cache" = 1 ] && [ "$idx" = 1 ] && ok=0 || ok=1
  verdikt "s34c zwei Laeufe, zwei Arbeitsbaeume, dieselbe Datei: beide Staende erhalten" "1x Cache auf lauf/kern, 1x Index auf lauf/index" "Cache=$cache, Index=$idx" $ok
  # --- s34d: ein zweiter Klon checkt denselben Lauf-Zweig aus — keine Sperre
  schritt git push -q origin lauf/kern || return 1
  cd "$WORK/sim" || return 1
  schritt git clone -q origin.git alice-klon2 || return 1
  git -C alice-klon2 switch -q lauf/kern >/dev/null 2>&1; rc=$?
  zweig=$(git -C alice-klon2 branch --show-current)
  # Vorbedingung: der Arbeitsbaum haelt den Zweig noch — sonst waere die
  # Stille kein Befund ueber den Klon
  schritt test "$(git -C "$kern" branch --show-current)" = lauf/kern || return 1
  [ $rc -eq 0 ] && [ "$zweig" = lauf/kern ] && ok=0 || ok=1
  verdikt "s34d zweiter Klon checkt denselben Lauf-Zweig aus: STILL (keine Sperre)" "rc=0, Klon auf lauf/kern, waehrend der Arbeitsbaum ihn haelt" "rc=$rc, Zweig=$zweig" $ok
}

# s34e-h: wo der Arbeitsbaum liegt. d-check liest das Dateisystem, nicht git —
# ein Arbeitsbaum unter dem Repo-Verzeichnis ist fuer ihn eine zweite Kopie. Die
# Pfad-Regeln der Konfiguration gelten von der Wurzel aus: Die ADR im Ziel-
# Verzeichnis von `ids` darf ihre Kennung nackt nennen, dieselbe Datei in der
# Kopie liegt ausserhalb und meldet id-unlinked. Verdikte an Dateizahl und Befund.
dateien() { printf '%s' "$1" | grep -o '[0-9]* Datei(en) geprüft' | grep -o '^[0-9]*'; }
s34_worktree_ort() {
  topo; cd "$WORK/sim/alice" || return 1
  local kopie=".claude/worktrees/lauf-x/docs/plan/adr/0001-kern.md"
  sed -i 's/^modules: \[links, anchors, planning\]$/modules: [links, anchors, ids, planning]/' .d-check.yml
  printf '%s\n' 'ids:' '  patterns:' "    - regex: 'ADR-\d{4}'" '      target: docs/plan/adr/' '      link-policy: always' >> .d-check.yml
  printf '\nSiehe ADR-0001.\n' >> docs/plan/adr/0001-kern.md
  schritt grep -q '^modules: \[links, anchors, ids, planning\]$' .d-check.yml || return 1
  schritt grep -qF "regex: 'ADR-\d{4}'" .d-check.yml || return 1
  schritt git add -A && schritt git commit -qm "ids aktiv, ADR nennt sich nackt" || return 1
  # Vorbedingung: ohne Arbeitsbaum ist der Baum still — die nackte Kennung liegt
  # im Ziel-Verzeichnis
  out=$(dcheck "$WORK/sim/alice"); basis=$(dateien "$out")
  schritt test -n "$basis" || return 1
  schritt still "$out" || return 1
  # --- s34e: Arbeitsbaum im Repo, wo ein Werkzeug ihn anlegt
  schritt git worktree add -q .claude/worktrees/lauf-x -b lauf/x || return 1
  schritt test -f "$kopie" || return 1
  out=$(dcheck "$WORK/sim/alice"); n=$(dateien "$out")
  [ "$n" = $((2*basis)) ] && befund_in "$out" "$kopie" "ADR-0001" "id-unlinked" && ok=0 || ok=1
  verdikt "s34e Arbeitsbaum unter dem Repo-Verzeichnis: LAUT (doppelte Dateizahl, Befund in der Kopie)" "$((2*basis)) Dateien, id-unlinked auf $kopie" "$n Dateien / $(echo "$out"|tail -1)" $ok
  # --- s34f: derselbe Aufbau, git ignoriert den Pfad
  printf '.claude/worktrees/\n' >> .gitignore
  schritt git check-ignore -q .claude/worktrees/lauf-x || return 1
  out=$(dcheck "$WORK/sim/alice"); n=$(dateien "$out")
  [ "$n" = $((2*basis)) ] && befund_in "$out" "$kopie" "ADR-0001" "id-unlinked" && ok=0 || ok=1
  verdikt "s34f derselbe Arbeitsbaum, git ignoriert ihn: LAUT (d-check liest kein .gitignore)" "weiter $((2*basis)) Dateien und id-unlinked in der Kopie" "$n Dateien / $(echo "$out"|tail -1)" $ok
  # --- s34g: Arbeitsbaum neben dem Repo, ohne Eintrag. Gilt per Bauform: der
  # Lauf haengt nur das Repo-Verzeichnis ein, ein Geschwister-Verzeichnis sieht
  # er nie — genau das ist die Aussage.
  rm -f .gitignore
  schritt git worktree remove --force .claude/worktrees/lauf-x || return 1
  schritt git worktree add -q "$WORK/sim/alice-lauf-y" -b lauf/y || return 1
  schritt test -f "$WORK/sim/alice-lauf-y/.d-check.yml" || return 1
  schritt test ! -e .claude/worktrees/lauf-x || return 1
  out=$(dcheck "$WORK/sim/alice"); n=$(dateien "$out")
  [ "$n" = "$basis" ] && still "$out" && ok=0 || ok=1
  verdikt "s34g Arbeitsbaum neben dem Repo: STILL (Basis-Dateizahl, kein Befund)" "$basis Dateien, 0 Befunde" "$n Dateien / $(echo "$out"|tail -1)" $ok
  # --- s34h: wieder ein Arbeitsbaum im Repo, scan.ignore nennt den Pfad
  schritt git worktree add -q .claude/worktrees/lauf-z -b lauf/z || return 1
  schritt test -f .claude/worktrees/lauf-z/.d-check.yml || return 1
  sed -i 's#^  roots: \["\."\]$#  roots: ["."]\n  ignore: [".claude/worktrees/**"]#' .d-check.yml
  schritt grep -qF 'ignore: [".claude/worktrees/**"]' .d-check.yml || return 1
  out=$(dcheck "$WORK/sim/alice"); n=$(dateien "$out")
  [ "$n" = "$basis" ] && still "$out" && ok=0 || ok=1
  verdikt "s34h Arbeitsbaum im Repo, scan.ignore nennt ihn: STILL (Basis-Dateizahl, kein Befund)" "$basis Dateien, 0 Befunde" "$n Dateien / $(echo "$out"|tail -1)" $ok
}

# s35 — Report-Stub (Kurs-Welle 172). Ein Review-Report bekommt beim Archivieren
# einen Stub am bisherigen Pfad, wenn nach dem Lauf noch ein Verweis auf die Datei
# bleibt; sonst genuegt das Archiv. Drei Reports: r3 hat einen Verweis aus einer
# Datei, die bleibt; r4 einen aus einem Report, den die Welle nicht einsammelt
# (der haeufigste Fall im Konsumenten); r5 keinen. Erwartete Stille ist eine
# Aussage: r5 bekommt KEINEN Stub, und `links` ist danach still.
s35_report_stub() {
  topo; cd "$WORK/sim/alice" || return 1
  P=docs/plan/planning
  mkdir -p docs/reviews
  volltext "$P/done/slice-003-cache.md"   "slice-003 — Cache"   "wave-2-ausbau"
  volltext "$P/done/slice-004-fixture.md" "slice-004 — Fixture" "wave-2-ausbau"
  volltext "$P/done/slice-005-wartung.md" "slice-005 — Wartung" "wave-2-ausbau"
  volltext "$P/done/slice-051-laufend.md" "slice-051 — Laufend" "wave-3-offen"
  volltext "$P/done/wave-2-ausbau.md"     "wave-2-ausbau — Ausbau" "wave-2-ausbau"
  R3=docs/reviews/2026-08-30-slice-003-review.md
  R4=docs/reviews/2026-08-30-slice-004-review.md
  R5=docs/reviews/2026-08-30-slice-005-review.md
  R51=docs/reviews/2026-08-31-slice-051-review.md
  printf '# Review slice-003\n\n## Befund\n\nHIGH-1: die Zusage traegt den Sensor nicht.\n' > "$R3"
  printf '# Review slice-004\n\n## Befund\n\nMEDIUM-2: das Gate blieb still.\n' > "$R4"
  printf '# Review slice-005\n\n## Befund\n\nLOW-3: ein Satz fehlt.\n' > "$R5"
  printf '# Review slice-051\n\nVorbefund: siehe [Review slice-004](2026-08-30-slice-004-review.md).\n' > "$R51"
  printf '# Notiz\n\nBeleg: [Review slice-003](reviews/2026-08-30-slice-003-review.md).\n' > docs/notiz.md
  schritt git add -A && schritt git commit -qm "wave-2 geschlossen, Reports liegen" || return 1
  out=$(dcheck "$WORK/sim/alice"); still "$out" || { echo "  KAPUTT ($CUR): Ausgangsstand nicht still: $(echo "$out"|tail -1)"; return 1; }

  archiviere "$WORK/sim/alice" wave-2-ausbau || { echo "  KAPUTT ($CUR): archiviere fehlgeschlagen"; return 1; }
  schritt git add -A && schritt git commit -qm "wave-2 archiviert" || return 1

  [ -f "$R3" ] && [ -f "$R4" ] && [ ! -e "$R5" ] && ok=0 || ok=1
  verdikt "s35a Report mit bleibendem Verweis: Stub am alten Pfad; ohne Verweis: kein Stub" "r3 und r4 liegen, r5 fehlt" "r3=$([ -f "$R3" ] && echo ja || echo nein) r4=$([ -f "$R4" ] && echo ja || echo nein) r5=$([ -e "$R5" ] && echo ja || echo nein)" $ok

  zeiger=$(grep -c 'ARCHIVIERT\*\* — Volltext:' "$R3"); h2=$(grep -c '^## ' "$R3")
  imzip=$(unzip -p "$P/done/wave-2-ausbau/archive.zip" "$R3" 2>/dev/null | grep -c 'HIGH-1')
  [ "$zeiger" = 1 ] && [ "$h2" = 0 ] && [ "$imzip" = 1 ] && ok=0 || ok=1
  verdikt "s35b Report-Stub traegt Archiv-Zeiger, keine Abschnitte; der Volltext liegt im Archiv" "Zeiger 1, H2 0, Volltext im Zip 1" "Zeiger=$zeiger, H2=$h2, Zip=$imzip" $ok

  out=$(dcheck "$WORK/sim/alice")
  still "$out" && ok=0 || ok=1
  verdikt "s35c beide Verweise loesen nach dem Archivieren unveraendert auf" "0 Befunde" "$(echo "$out"|tail -1)" $ok

  rm -f "$R3"; schritt git add -A && schritt git commit -qm "Stub von r3 entfernt" || return 1
  out=$(dcheck "$WORK/sim/alice")
  befund_in "$out" "docs/notiz.md" "reviews/2026-08-30-slice-003-review.md" "target-missing" && ok=0 || ok=1
  verdikt "s35d Gegenprobe: ohne den Stub meldet links target-missing auf dem Verweis" "target-missing in docs/notiz.md" "$(echo "$out"|tail -1)" $ok
}

# ---------------------------------------------------------------------------
echo "Team-Sim — Image: $IMG"; echo "Arbeitsverzeichnis: $WORK"; [ -n "$SELECT" ] && echo "Auswahl: $SELECT"; echo
lauf s01 s01_doppel_anspruch
lauf s02 s02_stille_nummer
lauf s03 s03_register_doppelzeile
lauf s04 s04_zwei_wellen_und_waves
lauf s04 s04g_eroeffnet_unter_waves
lauf s04 s04c_leerer_anspruch
lauf s05 s05_mr_hybrid
lauf s06 s06_branch_protection
lauf s07 s07_sichtung_liest_alt
lauf s08 s08_closure_unter_anspruch
lauf s09 s09_vorvergabe
lauf s10 s10_inhaber_feld
lauf s11 s11_adr_immutabel_im_team
lauf s12 s12_belege_mergen
lauf s13 s13_gleicher_pfad_laut
lauf s14 s14_schwelle_im_merge
lauf s15 s15_pfadidentitaet
lauf s16 s16_beleg_immutabel
lauf s17 s17_zwei_slugs_still
lauf s18 s18_alias_und_invalidierung
lauf s19 s19_archivierung
lauf s20 s20_sensor_datei
lauf s21 s21_zitierform
lauf s22 s22_rtm_vollstaendigkeit
lauf s23 s23_gate_index
lauf s24 s24_vorabvergabe
lauf s25 s25_gegenstand_uebernommen
lauf s26 s26_matrix_planungsspalten
lauf s27 s27_adr_kennung_linkpflicht
lauf s28 s28_guide_datei_wildwuchs
lauf s29 s29_wip_lauf_zweig_feld
lauf s30 s30_werkzeug_teil
lauf s31 s31_review_deckung
lauf s32 s32_wellen_praefix_globs
lauf s33 s33_pinsync_stellen_abgleich
lauf s34 s34_worktree_lauf
lauf s34 s34_worktree_ort
lauf s35 s35_report_stub
echo; echo "Ergebnis: $PASS PASS, $FAIL FAIL, $KAPUTT KAPUTT — Ergebnisdatei: $TSV"
if [ "${SIM_CLEAN:-0}" = 1 ]; then cat "$TSV"; rm -rf "$WORK"; fi
[ $FAIL -eq 0 ] && [ $KAPUTT -eq 0 ]
