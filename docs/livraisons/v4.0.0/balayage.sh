#!/bin/bash
# balayage.sh <sortie> : 42 suites réparties sur deux arbres au même commit (un .dart_tool chacun),
# puis example, l'analyse du dépôt et les gates.
O=$1; mkdir -p "$O"; : > "$O/sweep.tsv"; : > "$O/resume.txt"
M=${M:-/home/zakarius/DEV/zcrud}; W=${W:-/home/zakarius/DEV/zcrud-worktrees/tableau}
[ "$(git -C $M rev-parse HEAD)" = "$(git -C $W rev-parse HEAD)" ] || { echo "arbres différents"; exit 2; }
A="zcrud_generator zcrud_core zcrud_markdown zcrud_session zcrud_screen zcrud_flashcard zcrud_geo zcrud_note zcrud_navigation zcrud_mindmap zcrud_firestore zcrud_get zcrud_list zcrud_select zcrud_menu zcrud_html zcrud_media"
run(){ t=$1; p=$2; [ -d "$t/packages/$p/test" ] || return; s=$(date +%s); (cd $t/packages/$p && timeout 1200 $([ $p = zcrud_generator ] && echo "dart test -j 6" || echo "flutter test --no-pub -j 6") -r compact > "$O/$p.log" 2>&1); rc=$?
 printf "%s\t%s\t%ss\t%s\n" $p $rc $(( $(date +%s)-s )) "$(tr '\r' '\n' < "$O/$p.log" | grep -v '^\s*$' | tail -1 | cut -c1-70)" >> "$O/sweep.tsv"; }
( for p in $A; do run $M $p; done; cd $M/example && timeout 900 flutter test --no-pub -j 6 -r compact > "$O/example.log" 2>&1; echo -e "example\t$?\t-\t$(tr '\r' '\n' < "$O/example.log" | grep -v '^\s*$' | tail -1 | cut -c1-70)" >> "$O/sweep.tsv" ) &
( for p in $(ls $W/packages); do case " $A " in *" $p "*) ;; *) run $W $p;; esac; done ) &
wait
cd $M; dart run melos run analyze > "$O/analyze.log" 2>&1; echo "analyze RC=$? E/W=$(grep -cE '^\s*(error|warning) - ' "$O/analyze.log")" >> "$O/resume.txt"
dart run melos run verify > "$O/verify.log" 2>&1; echo "verify RC=$?" >> "$O/resume.txt"
git status --short | grep -v lock >> "$O/resume.txt"
awk -F'\t' '$2!=0' "$O/sweep.tsv" | sed 's/^/ROUGE /' >> "$O/resume.txt"
awk -F'\t' '{ if (match($4,/\+[0-9]+/)) p+=substr($4,RSTART+1,RLENGTH-1); n++ } END{print n" suites, "p" tests verts"}' "$O/sweep.tsv" >> "$O/resume.txt"
