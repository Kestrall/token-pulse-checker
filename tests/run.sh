#!/usr/bin/env bash
# Tests du rendu : chaque cas passe un JSON de session au script et vérifie la sortie.
set -u
cd "$(dirname "$0")/.." || exit 1
SCRIPT=skill/statusline.sh
export PATH="$PWD/tests/bin:$PATH"  # faux rtk : sortie stable
# Environnement isolé : français, sans bannière (comptage de lignes), config Claude vide, pas de proxy
CLAUDE_CONFIG_DIR=$(mktemp -d)
export TOKEN_BAR_LANG=fr TOKEN_BAR_BANNER=0 CLAUDE_CONFIG_DIR
unset ANTHROPIC_BASE_URL
fail=0

render() { sed "s/RESET/$(( $(date +%s) + 7500 ))/" "tests/fixtures/$1.json" | "$SCRIPT"; }

plain() { sed 's/\x1b\[[0-9;]*m//g'; }
check() { # $1 = nom, $2 = sortie, $3 = motif attendu (grep -F), cherché avec puis sans couleurs
  if printf '%s' "$2" | grep -qF -- "$3" || printf '%s' "$2" | plain | grep -qF -- "$3"; then echo "ok   $1"
  else echo "FAIL $1 : « $3 » absent de :"; printf '%s\n' "$2"; fail=1; fi
}
absent() {
  if printf '%s' "$2" | grep -qF -- "$3"; then echo "FAIL $1 : « $3 » ne devrait pas apparaître"; fail=1
  else echo "ok   $1"; fi
}

out=$(render subscription)
check  "contexte : pourcentage fourni"      "$out" " 64%"
check  "contexte : tokens et reste"         "$out" "128k/200k · 72k libres"
check  "contexte : jaune à 64 %"            "$out" $'\033[33m'
check  "Session 5h : orange à 85 %"                 "$out" $'\033[38;5;208m'
check  "Session 5h : compte à rebours"              "$out" "reset 2h0"
check  "Semaine : rouge vif à 97 %"              "$out" $'\033[1;31m'
check  "Semaine : alerte à 97 %"                "$out" "97% ⚠"
check  "barre au huitième près (64 % de 15)"   "$out" "█████████▌·····"

check  "une jauge par ligne (+ connexions)" "$(printf "%s\n" "$out" | wc -l)" "5"

out=$(render api)
check  "API : pourcentage calculé"          "$out" "  5%"
check  "API : fenêtre 1M"                   "$out" "51k/1.0M"
absent "API : pas de barre Session 5h"      "$out" "Session 5h"

out=$(render empty)
check  "JSON vide : barre à 0 %"            "$out" "  0% 0/200k"

out=$(echo '{"context_window":{"used_percentage":130}}' | "$SCRIPT")
check  "plafonné à 100 %"                   "$out" "100%"

out=$(render agents)
# opus 60k (doublon ignoré), sonnet 30k, haiku 10k → 40 % délégué ; éco = 30k×(1−2/4) + 10k×(1−0,1/4) = 24750
check  "agents : part déléguée"             "$out" " 40% sonnet 30k · haiku 10k"
check  "agents : économie en éq. opus"      "$out" "~25k éq. opus économisés"
absent "agents : pas de ligne sans transcript" "$(render subscription)" "Agents"
check  "rtk : tokens économisés"            "$out" " 17% 355k tokens économisés"

out=$(TOKEN_BAR_BANNER=1 render subscription)
check  "bannière : titre"                   "$out" "T O K E N · P U L S E"
out=$(TOKEN_BAR_LANG=en render subscription)
check  "anglais : contexte"                 "$out" "128k/200k · 72k free"
check  "anglais : semaine"                  "$out" "Week"
out=$(TOKEN_BAR_LANG=en render agents)
check  "anglais : économie"                 "$out" "~25k eq. opus saved"

out=$(render empty)
check  "connexions : API directe"           "$out" "API direct"
out=$(ANTHROPIC_BASE_URL=http://127.0.0.1:1 render empty)
check  "connexions : proxy coupé en rouge"  "$out" $'API→proxy:1 \033[31m●'

exit $fail
