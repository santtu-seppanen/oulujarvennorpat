#!/bin/zsh
# Ajaa kaikki toiminnalliset testit (headless) aikarajalla, rinnakkain RINN kerrallaan, ja tiivistää tulokset.
#   tools/testit/kaikki.sh [--lapipeli] [--moninpeli]
#     --lapipeli   lisäksi läpipeli kaikilla hahmoilla ja tavoilla (4 x voitto/laiska/haviö)
#     --moninpeli  lisäksi moninpelitestit kahdella roolilla (käynnistää paikallisen palvelimen: cd server && npx wrangler dev)
# Lokit: $LOKIT (oletus /tmp/norpat_testit/<testi>.log). Vika = poistumiskoodi ≠ 0, VIKA-rivi tai SCRIPT ERROR.
# Kuvatestit (*_kuvat.gd) eivät kuulu tähän: ne ajetaan ilman --headless ja katsotaan silmin.
set -u
cd "${0:A:h}/../.."
LOKIT=${LOKIT:-/tmp/norpat_testit}
RINN=${RINN:-3}
AIKARAJA=${AIKARAJA:-900}
mkdir -p $LOKIT
rm -f $LOKIT/*.log $LOKIT/*.exit
# Jokaisella testillä on oma kotikansio (HOME): rinnakkaiset testit eivät sotke toistensa tallennuksia eivätkä pelaajan omia (#40).
KODIT=$(mktemp -d ${TMPDIR:-/tmp}/norpat_kodit.XXXXXX)
trap 'rm -rf "$KODIT"' EXIT
G=(godot --headless --fixed-fps 60 --path .)

jobs_list=()
for f in tools/testit/*.gd; do
  b=${f:t:r}
  case $b in
    *kuvat*|kuvat|_sisa|pajatso_laukaisin|lapipeli|moninpelitesti|tennismoninpeli|molkkymoninpeli) continue;;
  esac
  jobs_list+=("$b|$G -s $f")
done
if [[ " $* " == *" --lapipeli "* ]]; then
  for h in 0 1 2 3; do for m in voitto laiska haviö; do
    jobs_list+=("lapipeli_${h}_$m|$G -s tools/testit/lapipeli.gd -- $h $m")
  done; done
fi

aja() {  # nimi|komento
  local name=${1%%|*} cmd=${1#*|}
  mkdir -p $KODIT/$name
  HOME=$KODIT/$name perl -e "alarm $AIKARAJA; exec @ARGV" zsh -c "$cmd" > $LOKIT/$name.log 2>&1
  echo $? > $LOKIT/$name.exit
}

running=0
for j in "${jobs_list[@]}"; do
  aja "$j" &
  running=$((running + 1))
  if (( running >= RINN )); then wait -n 2>/dev/null || wait; running=$((running - 1)); fi
done
wait

if [[ " $* " == *" --moninpeli "* ]]; then
  (cd server && npx wrangler dev --port 8787 > $LOKIT/_palvelin.log 2>&1) &
  srv=$!
  for i in {1..30}; do grep -q "Ready on" $LOKIT/_palvelin.log 2>/dev/null && break; sleep 2; done
  for t in moninpelitesti tennismoninpeli molkkymoninpeli; do
    room="T$RANDOM"
    aja "${t}_host|$G -s tools/testit/$t.gd -- --rooli=host --huone=$room --palvelin=ws://localhost:8787" &
    host_pid=$!
    sleep 3
    aja "${t}_vieras|$G -s tools/testit/$t.gd -- --rooli=vieras --huone=$room --palvelin=ws://localhost:8787"
    wait $host_pid  # ei pelkkä wait: se odottaisi myös taustalla käyvää palvelinta
  done
  pkill -P $srv 2>/dev/null; kill $srv 2>/dev/null; pkill -f "wrangler dev --port 8787" 2>/dev/null
fi

vikoja() {  # loki -> 0, jos läpi
  local code=$(cat $LOKIT/$1.exit 2>/dev/null || echo "?")
  local v=$(grep -cE "^(\[[a-z]+\] )?VIKA|SCRIPT ERROR" $LOKIT/$1.log)
  [[ $code == 0 && $v == 0 ]]
}

ok=0; bad=0; flaky=()
for l in $LOKIT/*.log; do
  n=${l:t:r}
  [[ $n == _* || $n == *_uusinta ]] && continue
  if ! vikoja $n && [[ $n != moninpelitesti_* && $n != tennismoninpeli_* && $n != molkkymoninpeli_* ]]; then
    # Uusinta yksinään: kuormasta johtuva ajoitusvika ei ole oikea vika, mutta se raportoidaan epävakaana (#27).
    for j in "${jobs_list[@]}"; do
      [[ ${j%%|*} == $n ]] && aja "${n}_uusinta|${j#*|}"
    done
    if vikoja ${n}_uusinta; then
      flaky+=($n)
      ok=$((ok + 1))
      continue
    fi
  fi
  if vikoja $n; then
    ok=$((ok + 1))
  else
    bad=$((bad + 1))
    echo "VIKA $n (koodi $(cat $LOKIT/$n.exit 2>/dev/null), uusinnassakin vika)"
    grep -E "^(\[[a-z]+\] )?VIKA|SCRIPT ERROR" $l | head -3 | sed 's/^/    /'
  fi
done
(( ${#flaky} > 0 )) && echo "EPÄVAKAA (vika rinnakkain, läpi yksinään): ${flaky[*]}"
echo "Testejä $((ok + bad)): läpi $ok, vikoja $bad. Lokit: $LOKIT"
(( bad == 0 ))
