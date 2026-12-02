# Survive the Snow Globe! — rules for every Claude thread

Morris doesn't code. Claude writes everything. Design: `docs/design.md` (source of truth for numbers and features).
Morris's vault (Mac): `~/Documents/Obsidian Vault` — read `Roblox Knowledge/` and `Memories/Lessons Learned.md` before building.

## Game rules (never break)
- Skill beats luck. Luck is free; Robux never touches odds, Gifts, drops, or survival.
- A kid on a phone gets it in 1 second. Phone first.
- Never sell at a painful moment (no offers on the toss screen). No casino words or looks.
- Bright toy cartoon, never horror. The giant kid is cheerful.
- Simple scope, every piece polished. Look at your work (Studio MCP screenshot) before showing Morris.

## How the code is laid out (Rojo)
| Folder | Syncs to | What |
|---|---|---|
| `src/shared` | ReplicatedStorage.Shared | **The contract.** Config, CycleState, Rarity, Ornaments, DataSchema, Remotes |
| `src/server` | ServerScriptService.Server | `Main.server.luau` boots every module in `Services/` (Init, then Start) |
| `src/client` | StarterPlayerScripts.Client | `Main.client.luau` boots every module in `Controllers/`; UI is built in code (`UI/`) |
| `src/server/Packages` | | Vendored ProfileStore (don't edit) |

The map, models and lighting live in the Studio place (built with the Studio MCP), not in files.
Map parts are found by CollectionService tags in `Config.Tags` (HoldSpot, SnowflakeSpawn, TreasureSpawn, TossLanding, ToyShop, AreaGate, PlayerSpawn) with an `AreaId` attribute where needed.

## The contract (src/shared) — change it only with care
- New remote? Add its name to `Remotes.luau` with its argument list in a comment. Never create remotes elsewhere.
- New number? Put it in `Config.luau`. Never hard-code tunables.
- Rarity and Ornaments are pure Luau (no Roblox APIs) so Lune tests can run them.
- Saved data shape is `DataSchema.luau`. Only `DataService` writes saved data. Bump `Version` for shape changes.
- If you must change a shared file, keep it backward compatible (add, don't rename) and say so in your PR.

## Who owns what (parallel threads)
Each thread edits only its own files, on its own branch, and opens a PR to `main`.
| Thread | Owns |
|---|---|
| core | CycleService, SnowflakeService, HoldSpotService, TossService |
| chase | TreasureService, ShopService, LeaderboardService |
| data/money | DataService, MonetizationService, AdventService, DataController |
| ui | HudController, ShopController, ShelfController, `src/client/UI/*` |
| fx | ShakeController, FxController, SoundController |
| map | The Studio place (Workspace, Lighting) via Studio MCP, tagged per `Config.Tags` |

## Server decides everything
Cycle state, which spots glow, holds (distance-checked), rolls, first touch, prices, purchases. Clients only ask and display.

## Checks
`bash scripts/check.sh` (StyLua, Selene, Rojo build, Lune tests). Run before every PR. Tools pinned in `rokit.toml` (`rokit install`).

## Rojo
- `rojo serve` runs on Morris's Mac in `~/Documents/Github/survive-the-snow-globe`; keep it connected (Morris's rule). Log: `/tmp/rojo-snowglobe.log`.
- Never delete or rename files while it runs (it crashes; restart and click Connect).
- Never edit scripts inside Studio; edit files.
- Only one code thread writes in the Mac folder at a time. Cloud threads push branches; the Mac pulls `main`.
