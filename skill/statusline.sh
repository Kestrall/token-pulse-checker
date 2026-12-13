#!/usr/bin/env bash
# Barre(s) de progression tokens pour la status line Claude Code.
# Lit le JSON de session sur stdin (fourni par Claude Code à chaque rafraîchissement).
input=$(cat)
[ -n "$TOKEN_BAR_DEBUG" ] && printf '%s' "$input" > "$HOME/.claude/skills/token-bar/last-input.json"

WIDTH=${TOKEN_BAR_WIDTH:-15}

bar() { # $1 = % (0-100), $2 = icône, $3 = libellé (aligné sur 10 col.), $4 = suffixe, $5 = couleur fixe (jauges d'économie)
  local pct=${1%.*}; [ -z "$pct" ] && pct=0
  (( pct > 100 )) && pct=100; (( pct < 0 )) && pct=0
  local color=$5 warn=""
  if [ -z "$color" ]; then
    if   (( pct >= 95 )); then color='\033[1;31m'; warn=" ⚠"   # rouge vif
    elif (( pct >= 80 )); then color='\033[38;5;208m'         # orange
    elif (( pct >= 60 )); then color='\033[33m'               # jaune
    else                       color='\033[32m'; fi             # vert
  fi
  # Remplissage au huitième de case près : barre fluide même sur 15 colonnes.
  local eighths=$(( pct * WIDTH * 8 / 100 )) parts=(" " "▏" "▎" "▍" "▌" "▋" "▊" "▉")
  local filled=$(( eighths / 8 )) rem=$(( eighths % 8 )) full rest tip=""
  (( rem > 0 )) && tip=${parts[rem]}
  full=$(printf '%*s' "$filled" ''); full=${full// /█}
  rest=$(printf '%*s' $(( WIDTH - filled - (rem > 0) )) ''); rest=${rest// /·}
  printf "%s \033[1m%-10s\033[0m \033[2m▕\033[0m${color}%s%s\033[2m%s▏\033[0m${color}%3d%%\033[0m%s\033[2m%s\033[0m" \
    "$2" "$3" "$full" "$tip" "$rest" "$pct" "$warn" "$4"
}

human() { awk -v n="$1" 'BEGIN{ if(n>=1e6) printf "%.1fM", n/1e6; else if(n>=1e3) printf "%.0fk", n/1e3; else printf "%d", n }'; }

until_reset() { # epoch -> "2h14" / "3j"
  local s=$(( ${1%.*} - $(date +%s) )); (( s < 0 )) && s=0
  if (( s >= 86400 )); then printf '%dj%02dh' $((s/86400)) $((s%86400/3600))
  else printf '%dh%02d' $((s/3600)) $((s%3600/60)); fi
}

# --- Fenêtre de contexte -------------------------------------------------
size=$(jq -r '.context_window.context_window_size // 200000' <<<"$input")
used=$(jq -r '.context_window.current_usage
               | if . == null then 0 else
                 ((.input_tokens//0)+(.cache_creation_input_tokens//0)+(.cache_read_input_tokens//0)) end' <<<"$input")
pct=$(jq -r '.context_window.used_percentage // empty' <<<"$input")
[ -z "$pct" ] && pct=$(( size > 0 ? used * 100 / size : 0 ))
left=$(( size - used )); (( left < 0 )) && left=0
out=$(bar "$pct" "🧠" "Contexte" " $(human "$used")/$(human "$size") · $(human "$left") libres")

# --- Limites d'abonnement (si Claude Code les fournit) -------------------
for win in "five_hour:⏳:Session 5h" "seven_day:📅:Semaine"; do
  IFS=: read -r key icon label <<<"$win"
  p=$(jq -r ".rate_limits.${key}.used_percentage // empty" <<<"$input")
  [ -z "$p" ] && continue
  r=$(jq -r ".rate_limits.${key}.resets_at // empty" <<<"$input")
  suffix=""; [ -n "$r" ] && suffix=" · reset $(until_reset "$r")"
  out+="\n$(bar "$p" "$icon" "$label" "$suffix")"  # une jauge par ligne : rien n'est coupé en fenêtre étroite
done

# --- Délégation aux sous-agents (session en cours) ------------------------
# Tokens pondérés par leur coût : entrée 1, cache écrit 1,25, cache lu 0,1, sortie 5.
# Économie = tokens des autres modèles × (1 − prix du modèle / prix du modèle principal).
# shortcut: prix d'entrée $/M figés (2026-11), à mettre à jour à chaque nouveau modèle.
tr=$(jq -r '.transcript_path // empty' <<<"$input")
if [ -f "$tr" ]; then
  main=$(jq -r '.model.id // empty' <<<"$input")
  deleg=$(cat "$tr" "${tr%.jsonl}"/subagents/*.jsonl 2>/dev/null | jq -rs --arg main "$main" '
    def price: if   test("fable-5-2")  then 8   elif test("fable")  then 10
               elif test("opus-5-5")   then 4   elif test("opus")   then 5
               elif test("sonnet-4")   then 3   elif test("sonnet") then 2
               elif test("haiku-4")    then 1   elif test("haiku")  then 0.1 else null end;
    def short: capture("claude-(?<f>[a-z]+)").f // .;
    [ .[] | select(.type=="assistant" and .message.usage and (.message.model|test("^claude"))) ]
    | unique_by(.message.id)
    | group_by(.message.model)
    | map({m: .[0].message.model, eq: (map(.message.usage | (.input_tokens//0) + 1.25*(.cache_creation_input_tokens//0)
                                        + 0.1*(.cache_read_input_tokens//0) + 5*(.output_tokens//0)) | add)})
    | (if $main == "" then (max_by(.eq).m // "") else $main end) as $mm
    | ($mm | price) as $pm
    | (map(select(.m != $mm)) | sort_by(-.eq)) as $sub
    | if ($sub|length) == 0 or $pm == null then empty else
        [ ((($sub|map(.eq)|add) * 100 / (map(.eq)|add)) | floor),
          ($sub | map("\(.m|short) \(.eq|floor)") | join(" ")),
          ($sub | map(.eq * (1 - ((.m|price) // $pm) / $pm)) | add | floor),
          ($mm | short) ] | @tsv end')
  if [ -n "$deleg" ]; then
    IFS=$'\t' read -r dpct dlist dsaved dmain <<<"$deleg"
    detail=""
    # shellcheck disable=SC2086 # découpage voulu : "modèle tokens modèle tokens…"
    set -- $dlist
    while [ $# -ge 2 ]; do detail+=" $1 $(human "$2") ·"; shift 2; done
    out+="\n$(bar "$dpct" "🤖" "Agents" "${detail} ~$(human "$dsaved") éq. $dmain économisés" '\033[36m')"
  fi
fi

# --- rtk (cumul de tous les projets) -------------------------------------
if command -v rtk >/dev/null; then
  read -r rsaved rpct < <(rtk gain --text -f json 2>/dev/null | jq -r '.summary | "\(.total_saved // 0) \(.avg_savings_pct // 0)"' 2>/dev/null)
  [ -n "$rsaved" ] && out+="\n$(bar "$rpct" "⚡" "rtk" " $(human "$rsaved") tokens économisés" '\033[35m')"
fi

printf '%b\n' "$out"
