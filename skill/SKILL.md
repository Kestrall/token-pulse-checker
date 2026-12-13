---
name: token-bar
description: Affiche la consommation de tokens (fenêtre de contexte + limites 5h/7j de l'abonnement) sous forme de barres de progression dans la status line de Claude Code, sous le prompt à côté de « auto mode on ». Utiliser quand l'utilisateur veut activer, désactiver, régler ou dépanner la barre de tokens / jauge de contexte / consommation.
---

# token-bar

Le rendu est fait par `~/.claude/skills/token-bar/statusline.sh`, branché sur la clé
`statusLine` de `~/.claude/settings.json`. Claude Code l'exécute à chaque rafraîchissement
avec le JSON de session sur stdin. Le skill ne sert qu'à l'installer, le régler ou le retirer.

Affichage, une jauge par ligne (lisible même en fenêtre étroite) :
```
🧠 Contexte   ▕█████████▌·····▏ 64% 128k/200k · 72k libres
⏳ Session 5h ▕████████████▊··▏ 85% · reset 2h05
📅 Semaine    ▕██████████████▌▏ 97% ⚠
🤖 Agents     ▕██████·········▏ 40% sonnet 30k · haiku 10k · ~25k éq. opus économisés
⚡ rtk        ▕██▌············▏ 17% 355k tokens économisés
```
- `Contexte` : tokens dans la fenêtre de contexte actuelle (input + cache), et ce qui reste avant compaction.
- `Session 5h` / `Semaine` : quota d'abonnement utilisé et temps avant reset (affiché seulement si Claude Code transmet `rate_limits`).
- `Agents` : part des tokens de la session traitée par des sous-agents sur un autre modèle, et économie estimée en tokens du modèle principal (tokens pondérés par leur coût : cache lu 0,1, sortie 5 ; prix d'entrée $/M figés dans le script). Absente sans sous-agent.
- `rtk` : taux moyen et tokens économisés par rtk (`rtk gain`, cumul de tous les projets). Absente si rtk n'est pas installé.
- Vert < 60 %, jaune < 80 %, orange < 95 %, rouge (et ⚠) à partir de 95 %. Les jauges d'économie gardent une couleur fixe : cyan pour Agents, magenta pour rtk.

## Activer
Avec jq, ajouter dans `~/.claude/settings.json` sans toucher au reste :
```bash
f=~/.claude/settings.json; tmp=$(mktemp)
jq '.statusLine = {"type":"command","command":"~/.claude/skills/token-bar/statusline.sh","padding":0}' "$f" > "$tmp" && mv "$tmp" "$f"
```

## Ligne « Connexions »
Une pastille par lien de la session (verte = joignable, rouge = coupé) : l'API, via `ANTHROPIC_BASE_URL`
(`rtk-proxy:8080`, avec le statut du dernier appel vers Anthropic lu dans `~/.config/rtk/llm-proxy/rtk-proxy.db`),
claude-token-guardian (`:8787`), chaque serveur MCP de `~/.claude.json` (processus lancé), et les hooks rtk/graphify
(commande présente). Ce ne sont que des tests locaux, sans aucun appel réseau.

## Désactiver
```bash
f=~/.claude/settings.json; tmp=$(mktemp); jq 'del(.statusLine)' "$f" > "$tmp" && mv "$tmp" "$f"
```

## Régler
- Langue : `TOKEN_BAR_LANG=fr` ou `en` en tête de la commande `statusLine` (sinon déduite de `$LANG`).
- Bannière « T O K E N · P U L S E » + modèle de la session : `TOKEN_BAR_BANNER=0` pour la masquer ; titre et dégradé dans la fonction `banner()`.
- Largeur des barres : préfixer la commande par `TOKEN_BAR_WIDTH=25 ` (15 par défaut).
- Seuils / couleurs / libellés : fonction `bar()` du script.

## Dépanner
Préfixer la commande par `TOKEN_BAR_DEBUG=1 ` : le dernier JSON reçu est écrit dans
`~/.claude/skills/token-bar/last-input.json`, ce qui permet de voir les champs réellement fournis.
Tester hors Claude Code : `echo '{}' | ~/.claude/skills/token-bar/statusline.sh`.
