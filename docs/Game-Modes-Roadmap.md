---
diataxis: explanation
---

# Game-mode roadmap: which games could this app score next

This document explains **which additional board and card games fs-game-score could support**, what new scoring capabilities each would require, and in what priority order they are worth building. It is a direction-setting explanation, not a how-to — for the rules of the modes that already ship, see **[Game-Modes.md](Game-Modes.md)**.

The app works best for **round-based games where a single person keeps score**. Every suggestion below stays inside that sweet spot: players enter (or the app calculates) a number per round, and totals accumulate.

## What the engine can already do

Today's scoring engine is a generic **per-round, per-player integer accumulator**:

- Fixed grid of **2–8 players × 1–20 rounds**, chosen up front on the splash screen (a mode may narrow the round choices — Golf offers only 9 or 18).
- Twelve modes selected by one enum, `GameMode` (`standard`, `phase10`, `frenchDriving`, `skyjo`, `golf`, `hearts`, `rummy`, `uno`, `farkle`, `rummikub`, `ohHell`, `wizard`), declared in `lib/model/game_rules.dart`. Each mode's behaviour lives in one immutable `GameRules` descriptor returned by `rulesFor(GameMode)`; `GameConfiguration` getters are thin facades over it.
- Four optional extension points on `Player`:
  - a per-round **extra attribute** — `Phases` (`lib/model/phases.dart`);
  - per-round **lock flags** — `RoundStates` (`lib/model/round_states.dart`);
  - a **calculated score** from French Driving attributes — `FrenchDrivingRoundAttributes` (`lib/model/french_driving_round_attributes.dart`);
  - a **calculated score** from bid + tricks taken — `BidTricksRoundAttributes` (`lib/model/bid_tricks_round_attributes.dart`).
- Input validation via `lib/model/score_filters.dart` (`none`, `endsWith0or5`, `signedDigits`).
- Two standings signals on the score table:
  - the "reached the target" style: when `endGameScore > 0`, a player whose total crosses it is shown bold + italic, in every mode (`lib/presentation/player_game/player_game_cell.dart`);
  - a **leader marker** in low-score-wins modes, from `Players.leaderIndices(WinDirection)` (`lib/model/players.dart`, `lib/presentation/score_table.dart`).

**Not modeled today:** teams or partnerships, bags / sandbag penalties, dealer rotation, score multipliers, subtractive or par scoring, a dynamic (unbounded) round count, a game-over state, and any **board layout other than the sequential round grid** (for example fixed named categories that are each filled once, as in Yahtzee). These gaps are what the remaining tiers below fill.

Three reusable precedents are worth copying when building new modes: the **calculated round editors** (`lib/presentation/player_round/french_driving_round_panel.dart` and `bid_tricks_round_panel.dart`) and the **per-round dropdown attribute** (`round_phase_dropdown.dart`), all wired through the splash mode picker (`lib/presentation/splash_screen.dart`, `_buildGameModeField`).

## Priority tiers

### Open defects (fix before new tiers)

A defect in a mode that already ships outranks any new game, so these come first.

None open.

- **D1 — a bid 0 / tricks 0 round was not recorded** (Oh Hell, Wizard; Tier 1A). ✅ **Fixed in 2.1.0.** The bid and tricks fields used to default to `0`, so confirming an untouched `0`/`0` wrote no score. In addition, every keystroke stored a score (a bid alone stored a miss), and clearing a field saved `0`. Now `bid` and `tricksTaken` are nullable: empty means "not entered". The round score is stored only once both are entered, and clearing either returns the round to not played. A typed `0`/`0` scores a made zero-bid (Oh Hell 10, Wizard 20). The stopgap in-app note `bidTricksZeroBidNote` was removed.

### Phase 0 — generic rules abstraction (foundation)

**Status: ✅ delivered.** Implemented as `lib/model/game_rules.dart` (`GameRules` descriptor + `rulesFor(GameMode)`); see [Tier-0 rules abstraction plan](plans/2026-07-14-tier-0-rules-abstraction.md). The four existing modes behave identically (covered by the existing per-mode integration tests plus `test/game_rules_test.dart`).

Before this phase, per-mode behaviour was hard-coded as `switch` / `if` on the `GameMode` enum across the model, splash screen, and round editors. That had scaled fine to four modes, but the Tier 1–2 work multiplies the branches — bidding formulas, team grouping, and low-score-wins each fork mode behaviour in several files at once — so building those on top of the old structure would have entrenched the branching further.

Phase 0 replaced the per-mode `switch` with a **config-driven rules abstraction** so later tiers add data, not scattered conditionals. The behaviours formerly derived ad hoc on `GameConfiguration` (`numPhases`, `allowNegativeScores`, `enablePhases`) and per-mode UI selection now live in a single **rules descriptor** per mode that declares:

- the per-round **input shape** (`RoundInput`: `typedScore`, `calculatedFrenchDriving`, and — since Tier 1A — `calculatedBidTricks`) and its suggested validation filter, plus the bid/tricks formula (`bidScoring`, a data-only `BidScoring`) for bidding modes;
- **aggregation** (`ScoreAggregation.sumPerPlayer`, still the only value; per-team roll-up is Tier 1B) and **win direction** (`WinDirection.highestWins`, plus `lowestWins` since Tier 2) — kept as separate fields because they compose independently;
- the **end / win condition** (`EndCondition.reachTargetHighlight`, plus `loserThreshold` since Tier 2);
- whether phases are collected, the suggested end-game target, and the round counts the splash screen offers.

- **Unlocks:** nothing player-visible on its own — it is the substrate every tier below plugs into.
- **Touch points delivered:** new `lib/model/game_rules.dart`; `lib/model/game.dart` getters delegate to it; splash auto-config and the round editors (`lib/presentation/player_round/`) read from it. The `aggregation` / `endCondition` fields started with a single value each as the seam later tiers extend; Tier 2 has since added `loserThreshold` and the separate `winDirection` field, while `aggregation` still waits on Tier 1B.

Doing this first is a deliberate trade: it delays the first new game, but Tiers 1–4 then become "add a descriptor (plus any genuinely new primitive)" rather than "thread another `switch` case through the model, splash, editors, and tests."

### Tier 1 — build first

**Status: 🟡 1A partly delivered** — the bid/tricks calculated-score primitive ships as **Oh Hell** and **Wizard** (see [spec](specs/2026-07-18-tier-1-bidding-trick-taking.md)); its zero-bid defect (D1) is fixed; see [Open defects](#open-defects-fix-before-new-tiers). The other bidding games and team/partnership totals (1B) remain.

These two were chosen as the first game-facing priority because trick-taking card games are the largest untapped family of "round-based, one scorekeeper" games, and they need the same two new primitives. They are built as Phase 0 descriptors plus the new primitives each requires.

**A. Bidding / trick-taking mode.** Generalize the Phase-10 "extra attribute per round" into **bid + result → calculated round score**, reusing the French Driving calculated-score pattern. This shipped as `BidTricksRoundAttributes` plus a round editor modeled on `french_driving_round_panel.dart` (`bid_tricks_round_panel.dart`).

- **Delivered:** Oh Hell / Up-and-Down-the-River and Wizard — the individual-scoring bidding games.
- **Remaining:** Spades, Euchre, Pinochle, Bridge, Rook, Pitch. Most are partnership games, so they wait on 1B; Spades also needs **bags / sandbag penalties**, which carry state across rounds rather than scoring each round on its own.
- **Formula on the descriptor (done):** Tier 1A first shipped one `RoundInput` value per variant, with the formula picked by a `switch` and the editor picked by comparisons on it. That design debt was paid down before the 2.1.0 release. Each bidding mode now sets `roundInput: RoundInput.calculatedBidTricks` and a data-only `bidScoring: BidScoring(exactBase, exactPerBid, missPerTrick)` (`game_rules.dart`). Oh Hell is `ohHellScoring` (10, 1, 0) and Wizard is `wizardScoring` (20, 10, −10). The editor checks the single `calculatedBidTricks` value. A new variant whose rules fit exact-or-per-trick-miss scoring (e.g. Spades without bags) adds a `BidScoring` value, not an enum case. Bags and nil bids would need new fields.

**B. Team / partnership totals.** Group players into teams and total (and highlight) per team.

- **Unlocks (paired with A):** Spades, Euchre, Pinochle, Bridge, Canasta, Rook.
- **Engine gaps:** a new `ScoreAggregation` value for team roll-up; team assignment at setup (`splash_screen.dart`); team roll-up in the Total column (`player_game_cell.dart`, `lib/model/players.dart`); grouped CSV export.
- **Compatibility cost:** team assignment is new data in the saved game and in the live-share snapshot, so it changes the shared wire shape — see [Cross-cutting constraints](#cross-cutting-constraints).

### Tier 2 — high leverage, smaller

**Status: 🟡 delivered as scoped** — `WinDirection.lowestWins`, `EndCondition.loserThreshold` and `Players.leaderIndices` ship **Golf** and **Hearts** (see [spec](specs/2026-07-17-tier-2-low-score-wins.md)). Dominoes and penalty-target Rummy remain.

**Low-score-wins + loser-threshold end condition.** Before this tier, `endGameScore` only styled players who _reached_ it, identically in every mode, and nothing identified a winner. Tier 2 added a per-mode "lowest total wins" direction with a leader marker, and a per-mode flag declaring that "the game ends when someone crosses the target."

- **Unlocks:** Hearts, Golf (card game), dominoes (Muggins / Mexican Train), Rummy scored to a penalty target. Golf the sport is par-relative scoring, which is [Tier 4](#tier-4--stretch-capabilities).
- **What `loserThreshold` does today:** it is metadata. No code reads it at runtime, so a Hearts player crossing 100 gets the same bold + italic style every mode uses; nothing ends the game, locks rounds, or announces a winner. The spec kept a game-over banner, auto-lock at the threshold, and ranking beyond first place out of scope. Those are the natural follow-ups if the "game ends" half of the flag is to mean something.
- **Future — negative Golf scores:** Golf's descriptor sets `allowNegativeScores: false`, but many card-Golf variants score cards below zero (for example jokers or 2s at −2). Today the score field strips the minus sign, so typing `-2` silently stores `2`, which can change the leader in a lowest-wins game. Allowing negatives is a one-field descriptor change. It also rules out treating `0` as "not played", because `0` is a legitimate card-Golf score; unplayed rounds stay `null`.
- **Future — players who drop out:** the leader marker counts only rounds every player has scored, so a player who stops playing freezes the marker at the last round they entered. The app has no way to remove or retire a player mid-game. The workaround is to keep entering a filler score for the dropped player: a high score such as 100 in a lowest-wins game like Golf, so they can't lead, or 0 in a highest-wins game. A "player is out" state that the leader calculation skips would remove the need for filler scores.

### Tier 3 — easy reskins (little new machinery)

**Status: 🟡 mostly delivered** — Rummy, Uno, Farkle, Rummikub (see [spec](specs/2026-07-18-tier-3-reskins.md)) and Golf (Tier 2) ship as descriptor presets. Boggle / Scrabble / trivia remain; they score adequately under Standard today, so a named preset is a convenience rather than a gap.

Standard / Skyjo / calculated variants that mostly need a new enum value, some labels, and a suggested target default:

- **Rummy / Gin / 500 Rummy** — Skyjo-like, target 500.
- **Uno** — target 500.
- **Farkle / 10,000** — target 10,000.
- **Golf (card game)** — Skyjo plus low-score-wins.
- **Rummikub** — negatives for tiles left in hand.
- **Boggle / Scrabble / trivia** — Standard, high-score-wins.

(Yahtzee was formerly listed here as a "French-Driving-style calculated grid." It is not a reskin — its board is a fixed set of named categories rather than sequential rounds, so it now lives in [Tier 5](#tier-5--alternative-board-layouts-a-second-axis).)

### Tier 4 — stretch capabilities

**Status: not started.**

New scoring shapes that go beyond the additive accumulator:

- **Subtractive / countdown** scoring — Darts 501.
- **Par / relative (±)** scoring per round — Golf (the sport), mini-golf.
- **Per-player handicap / starting offset.**
- **Dynamic (unbounded) round count** for race-to-N games — Cribbage (121), Scrabble. This one also changes how saved games restore, because the stored round count would no longer be fixed at setup.

### Tier 5 — alternative board layouts (a second axis)

**Status: not started.**

Tiers 1–4 all vary the **scoring shape** on top of one fixed **board layout**: the sequential `rounds × players` grid. A distinct family of games keeps per-player columns but replaces sequential rounds with a **fixed set of named categories**, each filled **once**, where players must see at a glance which categories are still available and which are already used. That is a different _board_, not a different _formula_ — the largest new-machinery item on the roadmap, which is why it is called out as its own axis rather than a Tier-3 reskin. It is listed last for effort, not importance.

- **Unlocks:** Yahtzee (13 categories, upper-section +35 bonus, grand total) and Yahtzee-likes (_That's Pretty Clever_, _Roll Through the Ages_). Bowling (ten frames with strike/spare carry-forward) is a related fixed-row board with a custom running total; Wizard / Oh Hell's **bid-vs-made two-value cell** is a related primitive but stays on the round grid (built under [Tier 1](#tier-1--build-first)).
- **Engine gaps:** a **category-board layout** alongside the round grid — fixed named rows, per-cell **used / available** state, and calculated **section subtotals / bonuses**; a new board widget distinct from the score table (`lib/presentation/player_game/`); splash setup that picks a category set instead of a round count (`splash_screen.dart`). The seam is a **board-layout descriptor on `GameRules`**, mirroring how the `aggregation` / `endCondition` fields were reserved for Tiers 1–2.
- **Collaboration model (decide before building):** the app's core assumption is a **single scorekeeper** with **read-only spectators** (live share = one host writes, others mirror). Yahtzee is naturally played with **each player filling their own card**, which breaks that model. For category-board games we may want **each user to keep their own score** (per device / per user) and **not offer live share** at all — rather than force the read-only host/spectator flow onto a game it doesn't fit. This is likely a **general decision for any mode that is not a single-scorekeeper score sheet**, not just Yahtzee: such modes either opt out of live share or need a genuinely multi-writer model instead of read-only mirroring. Settle the interaction model first, before the board widget.

## Cross-cutting constraints

Every tier pays some of these costs. They are easy to leave out of an estimate because none of them is about scoring.

- **Live-share wire shape.** The host broadcasts `GameConfiguration` and the players as JSON snapshots, and spectators only accept a host on the same **major** app version (see [Game-Sync.md — Handshake and validation](Game-Sync.md#handshake-and-validation)). New data in a snapshot — team assignment, bags, a variable round count, a category board — changes that shape and calls for a **major** version bump. A purely additive field that older spectators can safely ignore is the one case to argue otherwise, and that argument should be made explicitly each time, as the Tier 1A spec did.
- **New modes on older spectators.** A spectator that doesn't know a mode falls back to Standard when it reads the snapshot (`GameConfiguration.fromJson`). So within one major version, a newer host's new mode shows on an older spectator as a plain Standard grid, without that mode's leader marker or calculated-score display.
- **Saved games.** `PlayersNotifier` restores the saved roster and scores only when the saved dimensions match the current game. Anything that changes dimensions or adds per-player structure — teams, dynamic round counts, a category board — needs a deliberate restore and migration story, not just a new field.
- **Localization.** Every new mode name, editor label, and semantic label ships in all three locales (English, Spanish, French).
- **Accessibility and test keys.** New editors and totals need semantic labels and repeatable per-player / per-round widget keys, following the existing key helpers, so integration tests and screen readers can reach them.

## What to build next

Read together, the tiers suggest this order for the remaining work:

1. ~~**D1**~~ — ✅ fixed in 2.1.0 (a bid 0 / tricks 0 round is now scored).
2. ~~**Move the bidding formula onto the descriptor**~~ — ✅ done in 2.1.0 (`GameRules.bidScoring`); Spades and friends now add data rather than enum cases.
3. **Tier 1B teams, with bags** — the largest remaining unlock (Spades, Euchre, Pinochle, Bridge, Canasta, Rook), and likely the first change whose wire impact is not purely additive (older spectators would show per-player totals for a team game).
4. **Negative Golf scores** — a one-field descriptor change; see [Tier 2](#tier-2--high-leverage-smaller).
5. **Loser-threshold follow-ups** — a game-over state and auto-lock, if Hearts and future penalty-target games should actually end.
6. **Tier 4**, then **Tier 5** — each needs the most new machinery, and Tier 5 needs its collaboration model decided first.

## Architectural note

Before [Phase 0](#phase-0--generic-rules-abstraction-foundation), adding a mode meant a new `GameMode` enum value plus per-mode behaviour hard-coded as `switch` / `if` on the enum across `GameConfiguration` getters, the splash screen, and the round editors. That scaled fine to four modes but would have compounded with each new tier.

Phase 0 introduced the **generic rules abstraction** (`lib/model/game_rules.dart`) ahead of the game-facing tiers, so a mode's behaviour is now declared once in a `GameRules` descriptor. Adding a game still needs its genuinely new primitives — a bid attributes class, a round-editor panel, team grouping, l10n keys, and tests — but it plugs those into the descriptor rather than threading another `switch` case through the model, splash, editors, and tests. Win direction and end condition are now descriptor fields (`winDirection`, `endCondition`) that Tier 2 filled in; team grouping is the `aggregation` value Tier 1B will add. Bidding modes follow the same pattern: their formula is the `bidScoring` descriptor field. The [Tier-5](#tier-5--alternative-board-layouts-a-second-axis) category board is a further descriptor field — a **board layout** — rather than a fork of the score table.
