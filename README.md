<div align="center">

# ⛽ token-bar

**Ta conso de tokens Claude Code en un coup d'œil, juste sous le prompt.**

[![CI](https://github.com/Kestrall/claude-token-bar/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/Kestrall/claude-token-bar/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Kestrall/claude-token-bar?color=ff8a1f)](https://github.com/Kestrall/claude-token-bar/releases)
[![License: MIT](https://img.shields.io/badge/licence-MIT-3fb950)](LICENSE)
[![Claude Code](https://img.shields.io/badge/Claude_Code-status_line-D97757?logo=claude&logoColor=white)](https://docs.claude.com/en/docs/claude-code/statusline)
[![Bash](https://img.shields.io/badge/Bash-4EAA25?logo=gnubash&logoColor=white)](skill/statusline.sh)
[![Plateformes](https://img.shields.io/badge/Linux_%7C_macOS_%7C_WSL-0f4c75)](#installation)
[![Stars](https://img.shields.io/github/stars/Kestrall/claude-token-bar?style=social)](https://github.com/Kestrall/claude-token-bar/stargazers)

<img src="docs/hero.png" alt="token-bar dans Claude Code : barres Contexte, Session 5h et Semaine sous le prompt" width="100%">

</div>

## Pourquoi ?

Claude Code ne montre pas en permanence où tu en es. Résultat : la conversation se compacte au mauvais moment, ou tu tombes sur la limite de ton abonnement en plein travail. **token-bar** affiche jusqu'à cinq jauges qui se mettent à jour toute seules :

| Jauge | Ce qu'elle montre |
|---|---|
| **Contexte** | La mémoire de la conversation en cours : tokens utilisés, taille max, et ce qui reste libre avant que Claude Code compacte |
| **Session 5h** | Ta consommation sur la fenêtre glissante de 5 h de l'abonnement, et dans combien de temps elle se remet à zéro |
| **Semaine** | Pareil sur la limite hebdomadaire |
| **Agents** | La part de la session confiée à des sous-agents sur un modèle moins cher (Sonnet, Haiku…), et l'économie estimée en tokens du modèle principal |
| **rtk** | Les tokens économisés par rtk en condensant la sortie des commandes (cumul de tous les projets) |

Les jauges **Session 5h** et **Semaine** apparaissent avec un abonnement Pro / Max. En usage API, seule **Contexte** s'affiche. **Agents** n'apparaît que si la session a lancé des sous-agents sur un autre modèle, **rtk** que si rtk est installé.

L'économie **Agents** est une estimation : les tokens sont pondérés par leur coût (cache lu 0,1, sortie 5) puis multipliés par l'écart de prix d'entrée avec le modèle principal. Les prix sont figés dans le script.

## Les couleurs parlent d'elles-mêmes

<div align="center">
<img src="docs/demo.gif" alt="Animation : la jauge passe du vert au jaune, à l'orange puis au rouge" width="70%">
</div>

<div align="center">
<img src="docs/paliers.png" alt="Les quatre paliers de couleur" width="80%">
</div>

| | Seuil | Conseil |
|---|---|---|
| 🟢 | moins de 60 % | tout va bien |
| 🟡 | 60 à 80 % | garde un œil dessus |
| 🟠 | 80 à 95 % | bon moment pour `/compact` ou une nouvelle session |
| 🔴 | 95 % et plus | ça va compacter, ou la limite est toute proche |

## Installation

Prérequis : `bash` et [`jq`](https://jqlang.org/) (`sudo apt install jq` ou `brew install jq`).

```bash
git clone https://github.com/Kestrall/claude-token-bar.git
cd claude-token-bar
./install.sh
```

Relance Claude Code : les jauges apparaissent sous le prompt. ✨

<details>
<summary>Ce que fait l'installeur</summary>

- copie le skill dans `~/.claude/skills/token-bar/`
- ajoute la clé `statusLine` dans `~/.claude/settings.json`, sans toucher au reste
- sauvegarde l'ancien fichier en `settings.json.bak-token-bar`
- te demande avant d'écraser une status line déjà configurée
- respecte `CLAUDE_CONFIG_DIR` si tu l'utilises

</details>

Pour tout retirer : `./uninstall.sh`

## Pilote-le en parlant à Claude

token-bar s'installe aussi comme **skill Claude Code**. Pas besoin d'éditer de fichiers, demande simplement :

> « désactive la barre de tokens »
> « mets des jauges plus larges »
> « la barre n'affiche plus rien, regarde pourquoi »

## Personnaliser

| Quoi | Comment |
|---|---|
| Largeur des jauges | Préfixe la commande dans `settings.json` : `TOKEN_BAR_WIDTH=25 ~/.claude/skills/token-bar/statusline.sh` (15 par défaut) |
| Seuils, couleurs | Fonction `bar()` dans [`skill/statusline.sh`](skill/statusline.sh) |
| Langue | `TOKEN_BAR_LANG=fr` ou `en` (sinon déduite de `$LANG`) |
| Bannière « 〜 T O K E N · P U L S E 〜 » | `TOKEN_BAR_BANNER=0` pour la masquer ; titre et dégradé dans `banner()` |
| Dépannage | Préfixe par `TOKEN_BAR_DEBUG=1` : le dernier JSON reçu est écrit dans `~/.claude/skills/token-bar/last-input.json` |

Chaque jauge a sa propre ligne (environ 60 colonnes au plus). Sur un terminal très étroit, baisse `TOKEN_BAR_WIDTH`.

## Ligne Connexions

La dernière ligne affiche une pastille par lien de la session (● vert = joignable, ● rouge = coupé) :

- **API** : `direct`, ou le proxy défini par `ANTHROPIC_BASE_URL` s'il écoute. Pour rtk-proxy, elle ajoute le statut du dernier appel vers Anthropic.
- **MCP** : chaque serveur déclaré dans `~/.claude.json` dont le processus tourne.
- **Hooks** : chaque commande appelée par un hook de `settings.json` est-elle installée ?
- **guardian** : affiché seulement si claude-token-guardian est installé.

Ce ne sont que des tests locaux, sans aucun appel réseau à chaque rafraîchissement.

## Comment ça marche

Claude Code exécute la commande `statusLine` à chaque rafraîchissement et lui envoie sur stdin un JSON décrivant la session (`context_window`, `rate_limits`…). Le script le lit avec `jq` et dessine les jauges en couleurs ANSI.

🔒 **100 % local** : aucun appel réseau, aucune donnée envoyée nulle part.

Doc officielle : [Status line](https://docs.claude.com/en/docs/claude-code/statusline).

## Développement

```bash
tests/run.sh            # tests du rendu sur des sessions d'exemple (tests/fixtures/)
python3 docs/render.py  # régénère les visuels du README depuis la vraie sortie du script
```

Le workflow [`ci.yml`](.github/workflows/ci.yml) lance ShellCheck, les tests et un cycle install / désinstall sur Linux et macOS.

## Licence

[MIT](LICENSE). Fais-en ce que tu veux, une ⭐ fait toujours plaisir.
