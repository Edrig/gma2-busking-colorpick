// Lance le serveur MCP gma3 (github.com/bdstark/gma3-mcp) installé par tools/setup-gma3-mcp.*
// Dossier : GMA3_MCP_DIR, sinon ~/gma3-mcp (Mac, Linux, Windows).
import { homedir } from "node:os";
import { join } from "node:path";
import { existsSync } from "node:fs";
import { pathToFileURL } from "node:url";

const dir = process.env.GMA3_MCP_DIR || join(homedir(), "gma3-mcp");
const entry = join(dir, "dist", "index.js");
if (!existsSync(entry)) {
  console.error(`gma3-mcp introuvable : ${entry}. Lance tools/setup-gma3-mcp (sh sur Mac, .ps1 sur Windows).`);
  process.exit(1);
}
// Windows : la bibliothèque onPC est dans %ProgramData%\MALightingTechnology
if (process.platform === "win32" && !process.env.GMA3_INSTALL_DIR) {
  process.env.GMA3_INSTALL_DIR = join(process.env.ProgramData || "C:\\ProgramData", "MALightingTechnology");
}
await import(pathToFileURL(entry).href);
