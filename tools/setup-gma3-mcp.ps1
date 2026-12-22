# Installe le serveur MCP gma3 (github.com/bdstark/gma3-mcp) dans $HOME\gma3-mcp pour que Claude Code,
# lancé dans ce dépôt, pilote grandMA3 onPC sous Windows. Lancer dans PowerShell :
#   powershell -ExecutionPolicy Bypass -File tools\setup-gma3-mcp.ps1
$ErrorActionPreference = 'Stop'

if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
  Write-Host "Git manque : winget install --id Git.Git -e --source winget  (puis rouvrir PowerShell)"; exit 1
}
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
  Write-Host "Node.js manque : winget install --id OpenJS.NodeJS.LTS -e  (puis rouvrir PowerShell)"; exit 1
}
# version de Node.js sans passer de guillemets à node (PowerShell 5 les enlève)
$major = [int]((node --version).Trim().TrimStart('v').Split('.')[0])
if ($major -lt 24) { Write-Host "Node.js $major trouvé : il faut la version 24 ou plus (winget upgrade OpenJS.NodeJS.LTS)"; exit 1 }

$dir = Join-Path $HOME 'gma3-mcp'
if (Test-Path (Join-Path $dir '.git')) { git -C $dir pull --ff-only }
else { git clone https://github.com/bdstark/gma3-mcp.git $dir }
Push-Location $dir
npm.cmd ci
npm.cmd run build
Pop-Location

# plugin bridge dans la bibliothèque onPC
$lib = Join-Path (Join-Path $env:ProgramData 'MALightingTechnology') 'gma3_library'
if (-not (Test-Path $lib)) { Write-Host "Bibliothèque onPC introuvable : $lib (lancer l'onPC une fois)"; exit 1 }
$plugins = Join-Path $lib 'datapools\plugins'
New-Item -ItemType Directory -Force -Path $plugins | Out-Null
Copy-Item (Join-Path $dir 'plugin\gma3_mcp_bridge.lua'), (Join-Path $dir 'plugin\gma3_mcp_hardkeys.lua'), `
  (Join-Path $dir 'plugin\gma3_mcp_feedback.lua'), (Join-Path $dir 'plugin\gma3_mcp_bridge.xml') -Destination $plugins -Force

Write-Host @"

Serveur MCP prêt dans $dir ; plugin bridge copié dans $plugins.
Dans la ligne de commande de l'onPC (case libre du pool Plugins, 3 ici) :

  Import Plugin Library "gma3_mcp_bridge.xml" At Plugin 3
  Plugin "gma3_mcp_bridge"

Attendre "MCP Bridge: listening on 127.0.0.1:9800", puis lancer 'claude' dans le dossier
gma2-busking-colorpick et accepter le serveur "gma3" proposé.
"@
