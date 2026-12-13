#!/usr/bin/env bash
# Installe TPC : copie le skill dans ~/.claude/skills/tpc
# et branche la status line dans ~/.claude/settings.json (sauvegarde faite avant).
set -euo pipefail

command -v jq >/dev/null || { echo "❌ jq est requis (apt install jq / brew install jq)"; exit 1; }

SRC="$(cd "$(dirname "$0")" && pwd)/skill"
CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
DEST="$CLAUDE_DIR/skills/tpc"
SETTINGS="$CLAUDE_DIR/settings.json"

mkdir -p "$DEST"
cp "$SRC/statusline.sh" "$SRC/SKILL.md" "$DEST/"
chmod +x "$DEST/statusline.sh"

[ -f "$SETTINGS" ] || echo '{}' > "$SETTINGS"
current=$(jq -r '.statusLine.command // empty' "$SETTINGS")
rm -rf "$CLAUDE_DIR/skills/token-bar" "$CLAUDE_DIR/skills/token-pulse"  # anciens noms du projet
if [ -n "$current" ] && [[ "$current" != *tpc/statusline.sh* && "$current" != *token-bar/statusline.sh* && "$current" != *token-pulse/statusline.sh* ]]; then
  echo "⚠️  Une status line existe déjà : $current"
  read -r -p "La remplacer par TPC ? [o/N] " ans
  [[ "$ans" =~ ^[oOyY] ]] || { echo "Skill copié, status line inchangée."; exit 0; }
fi

cp "$SETTINGS" "$SETTINGS.bak-tpc"
tmp=$(mktemp)
jq --arg cmd "$DEST/statusline.sh" \
   '.statusLine = {"type":"command","command":$cmd,"padding":0}' "$SETTINGS" > "$tmp"
mv "$tmp" "$SETTINGS"

echo "✅ TPC installé. Sauvegarde : $SETTINGS.bak-tpc"
echo "   Relance Claude Code si la barre n'apparaît pas tout de suite."
