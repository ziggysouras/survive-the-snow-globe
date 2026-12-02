---
tags:
  - new-game
  - design
  - snow-globe
---

# Survive the Snow Globe - Design v1

Back to [[Ideas Inbox]]. Comes from [[Roblox Ideas - 2026-12-02 (Round 2)]]. **Status: picked by Morris ("looks good", 2026-12-02). Not final until Morris says "final".** This is the optimized design for the first build.

**One line:** "You're tiny, you live inside a snow globe, and a giant kid keeps shaking it. Hold on, then grab the treasure that falls."

**Title on Roblox:** `[❄️] Survive the Snow Globe!` (name free on 2026-12-02; re-check the day we publish).

## Pillars (every feature serves one)
1. **HOLD ON!** The shake is the 1-second moment: run, grab, scream, laugh.
2. **Treasure rain.** Every shake drops loot. Luck decides what falls; skill decides who survives and who gets there first.
3. **Cozy and bright.** Toy-box Christmas village, chunky glossy UI, nothing scary.

---

## What changed in this final pass (and why)
| Before | Now | Why |
|---|---|---|
| Hold spots were fixed | **The glowing hold spots change every shake** | Stops camping; you have to run, so it's skill |
| Only first-touch race drops | **Every player also gets a personal Gift** + shared race drops | Slow or phone players still get a roll; nobody feels robbed |
| No bad-luck protection | **Visible pity counter**: a Diamond Ice or better within 40 Gifts | Matches [[Pity Counter]] and [[Rare Chase]] |
| Plain rarity names | Exaggerated names (Frosty → Globe-ception) | Morris's rule in [[Rarity and Tier Names]] |
| 40 ornaments | **25 ornaments** across 3 areas | Fits 3 prompts; still about 10 hours to finish the main shelf |
| Golden Globe needed everything | Golden Globe needs the **21 main ornaments**; Cosmic and Secret add bragging upgrades | Earned in days, not months |
| Grip Mittens pass (helped you survive) | Removed | Paying to survive is paying to win |
| Shrink the player (Humanoid scale) | Normal-size player, **giant props and a giant face outside** | Scaling breaks camera and collisions; the size gag still reads |
| 90-second cycle | **75-second cycle** | Less waiting; [[Zero Dead Time]] |
| Survivors got nothing extra | **Survive streak**: x1.1 snowflakes per shake survived, up to x2 | Rewards skill every round |
| Giant face undefined | A cheerful cartoon kid with mittens and rosy cheeks who giggles | A huge face on the glass could read as creepy; Morris wants bright, not horror |

---

## The 75-second cycle
| Phase | Time | What happens |
|---|---|---|
| **Collect** | 50 s | Scoop glowing snowflakes (walk over them). Sell at the Toy Shop. Open your Gift. |
| **Warning** | 5 s | Big **SHAKE!** countdown, the giant kid's face slides up to the glass, a rumble starts. Hold spots light up (gold glow + beam). |
| **Shake** | 6 s | Camera wobbles and tilts, snow blasts sideways. Players on a hold spot are safe. Everyone else gets **tossed**. |
| **Treasure Rain** | 14 s | Snow settles. Each player gets a **Gift** at their feet. **3 shared treasures** fall on random spots (6 in a Mega Shake). First touch wins. |

- **Mega Shake:** every 5th shake (about every 6 minutes). Bigger tilt, louder giggle, better odds, double the shared treasures.
- **Hold spots:** lampposts, trees, chimneys and the town clock. Each holds **2 players**. Active spots each round = `ceil(players × 0.4)`, picked at random, so about **1 in 5 players gets tossed** if nobody is fast. Solo or 2-player servers always get at least 1 spot.
- **Tossed:** you fly to a random safe spot in the globe (tween), see 2 seconds of dizzy stars, and **drop half your satchel snowflakes**, which spill as pickups. You **never** lose coins, ornaments or your shelf. Your survive streak resets. You still get your Gift.

## Treasure and rarity (all free; Robux never touches this)
Each Gift and shared treasure rolls on the server from the area you're standing in.

| Rarity | Base chance | Effect when found |
|---|---|---|
| **Frosty** | 62% | Snow puff |
| **Sparkly** | 25% | Sparkles |
| **Glacier** | 9% | Blue light beam |
| **Diamond Ice** | 3.4% | Beam + server banner |
| **Aurora** | 0.55% | Server banner, everyone's arrow points to it |
| **Cosmic Blizzard** | 1 in 2,000 | Whole sky turns aurora colors, slow-mo landing |
| **Globe-ception (Secret)** | 1 in 50,000, **Mega Shake shared drops only** | Whole-server moment: your name written on the glass. One ornament in the game. |

- **Better odds deeper** ([[Rare Chase]]): Candy Cane Forest gives x1.5 Aurora and Cosmic chances, Santa's Workshop gives x2. Mega Shakes give x2 Diamond Ice and up.
- **Pity counter:** on screen, "Diamond Ice+ in 40". It resets when you get one.
- **Duplicates** turn into coins (rarer = more). No trading in v1.

## The 25 ornaments
- **3 areas:** Snowy Village (start), Candy Cane Forest, Santa's Workshop.
- **Each area has 7 main ornaments:** 2 Frosty, 2 Sparkly, 1 Glacier, 1 Diamond Ice, 1 Aurora. That's 21 total.
- **Plus 1 Cosmic Blizzard per area (3) and 1 Secret = 25.**
- Example Village set: Snowflake Charm, Cocoa Mug, Mitten, Candy Cane, Toy Soldier (Glacier), Music Box (Diamond Ice), Glowing Reindeer Bell (Aurora), Ice Dragon (Cosmic).
- Art: Gemini concepts first, every ornament from several angles ([[Model Sheet Rules]], [[Art Pipeline]]).

## Layered loops
- **10 seconds:** scoop snowflakes, run to a glowing hold spot.
- **5 minutes:** sell, upgrade satchel, boots or scoop magnet.
- **10 minutes:** unlock Candy Cane Forest (2,500 coins), then Santa's Workshop (15,000 coins). Each new area has better odds and new ornaments.
- **Day-scale:** fill the shelf. About 10 hours for the 21 main ornaments, about 20+ hours for a Cosmic.
- **Top-tier reward (earned, never bought or random):** complete the 21 → the **Golden Globe**, a little snow globe floating over your head with warm glow, embers and a dark cartoon outline ([[Morris's Art Taste]]). Each Cosmic adds a new color ring around it. Globe-ception adds a crown. Every tier looks louder than the last.

## Upgrades (coins)
| Upgrade | Levels |
|---|---|
| Satchel (carry cap) | 50 → 100 → 250 → 600 → 1,500 snowflakes |
| Boots (walk speed) | 16 → 18 → 20 → 22 → 24 |
| Scoop Magnet (pickup radius) | 0 → 6 → 10 → 14 studs |

Snowflakes sell for 1 coin each, times your streak multiplier. Prices get tuned in playtest.

## Money (follows [[Fair Monetization]])
**Game passes**
- **Big Satchel:** 2x carry cap. About 149 R$.
- **Auto-Sell:** sell from anywhere. About 199 R$.
- **Frost Trail VIP:** cosmetic snow trail + chat tag. About 99 R$.

**Developer products (repeat buys)**
- **Snow Day:** server-wide 2x snowflakes for 15 min, your name in the sky. About 99 R$.
- **Snow Angel x3:** keep your satchel when tossed. Bought in the shop only, **never shown on the toss screen**. About 49 R$.
- **Giant's Hug:** the kid hugs the globe, confetti snow falls with your name. About 25 R$.

**Never sold:** Gifts, odds, luck, extra treasure for yourself, a "Shake Now" button, or anything that helps you survive. With nothing random sold, there are no paid random items, so we don't need [[Paid Random Items Rules]] checks.

## Seasonal plan
- **Target launch: about 12 Dec.** Christmas traffic peaks 20 Dec to 1 Jan.
- **Advent Calendar:** a free daily Gift from launch to 25 Dec (Clean The Ballpit! runs one too).
- **January:** swap to a New Year globe (fireworks shake), then a beach globe. Same code, new skins and ornament set.

## Phone and UI ([[Mobile First UI]])
- When near a glowing hold spot, a huge **HOLD!** button appears (at least 80 px, clear of the joystick and jump).
- Countdown in the top-center, with nothing in the top-left.
- Pity counter and satchel bar sit under the countdown. Fredoka One, chunky glossy buttons.

## Tech notes (easy-code rule)
- **Server owns everything** ([[Server Decides Everything]]): cycle state, which spots glow, rolls, who touched first, what's in a Gift. Clients only get "show this ornament" after the roll.
- Cycle = one server loop with 4 states, sent to clients by a RemoteEvent.
- Shake = client camera shake + tilt. Toss = server sets the character's CFrame along a short tween to a random safe point.
- Hold = ProximityPrompt, 2-seat cap, distance checked on the server.
- Rarity table = one ModuleScript shared by Gifts, shared drops and any balance test, so the numbers never drift ([[Lessons Learned]]).
- Saving = ProfileStore (coins, upgrades, shelf, pity, streak best).
- Not used: custom physics, vehicles, PvP aiming, pathfinding, terrain, character scaling.

## 3-prompt build
1. **Core:** greybox dome and village, snowflake spawning and scooping, satchel, Toy Shop sell, coins leaderstat, 4-phase cycle, random glowing hold spots, camera shake, toss and spill, survive streak. *Done when:* 2 test players in Studio can collect, survive and get tossed.
2. **Chase:** rarity module, Gifts, shared treasures with beams and banners, pity counter, Treasure Shelf UI, upgrades, area gates, ProfileStore, leaderboards (Rarest Find, Best Streak). *Done when:* a full shelf saves and loads.
3. **Money and polish:** passes and products with ProcessReceipt, Golden Globe reward, Advent Calendar, phone UI pass, sounds and particles, Gemini-concept art swapped in. *Done when:* everything works on a phone in Studio's device emulator.

**Difficulty:** 4/10.

## Risks and fixes
| Risk | Fix |
|---|---|
| Getting tossed feels bad | Lose only half your satchel, never progress. Funny dizzy stars, Snow Angel, still get your Gift |
| Rare drops go to the fastest kid | Personal Gifts + pity counter; shared race drops are the bonus |
| Giant face reads as creepy | Cheerful cartoon kid, mittens, giggles, bright colors |
| Seasonal drop-off | Theme swaps in January |
| Exploiters claiming drops | Server checks distance and the first touch |
| Empty servers | Spots and drops scale down; solo works |

## First fun gate
- Do testers laugh or yell during the shake?
- Do they stay for at least 5 shakes (about 6 minutes)?
- Does the first Diamond Ice banner make the whole server run?

See [[Playtest Gates]].

## Related
[[Ideas Inbox]] · [[Roblox Ideas - 2026-12-02 (Round 2)]] · [[Fair Monetization]] · [[Product Principles]] · [[Rare Chase]] · [[Pity Counter]] · [[Rarity and Tier Names]] · [[Morris's Art Taste]] · [[New Game Kickoff]]
