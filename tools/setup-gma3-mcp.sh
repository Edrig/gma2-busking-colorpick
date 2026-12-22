#!/bin/sh
# Installe le serveur MCP gma3 (github.com/bdstark/gma3-mcp) dans ~/gma3-mcp pour que Claude Code,
# lancé dans ce dépôt, pilote grandMA3 onPC (.mcp.json du dépôt). macOS ou Linux, Node.js 24+.
# Windows : tools/setup-gma3-mcp.ps1
set -e
DIR="$HOME/gma3-mcp"
command -v node >/dev/null || { echo "Node.js 24 ou plus récent est nécessaire (https://nodejs.org)"; exit 1; }
MAJOR=$(node -p 'process.versions.node.split(".")[0]')
[ "$MAJOR" -ge 24 ] || { echo "Node.js $MAJOR trouvé : il faut la version 24 ou plus"; exit 1; }
if [ -d "$DIR/.git" ]; then
  git -C "$DIR" pull --ff-only
else
  git clone https://github.com/bdstark/gma3-mcp.git "$DIR"
fi
cd "$DIR"
npm ci
npm run build
npm run install-plugin
cat <<'TXT'

Serveur MCP prêt dans ~/gma3-mcp.
Dans la ligne de commande de l'onPC (case libre du pool Plugins, 3 ici) :

  Import Plugin Library "gma3_mcp_bridge.xml" At Plugin 3
  Plugin "gma3_mcp_bridge"

Attendre "MCP Bridge: listening on 127.0.0.1:9800", puis lancer `claude` dans le dépôt
gma2-busking-colorpick et accepter le serveur "gma3" proposé.
Le bridge se relance à chaque chargement du show : Plugin "gma3_mcp_bridge".
TXT
