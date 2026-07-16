# Enemy AI and Strategy Skills

This document details the decision-making algorithms, weight-based card selections, and specific battle behaviors of all enemies in the Jank Pot card battle game. Use this reference to understand and train AI agents against rival strategy types.

---

## AI System Architecture

Enemy actions are governed by a combination of weighted deck builds and real-time state evaluation:

```
                  ┌──────────────────────────────┐
                  │        EnemyCatalog          │
                  │   (Loads Enemy Definitions)  │
                  └──────────────┬───────────────┘
                                 │
                  ┌──────────────▼───────────────┐
                  │       EnemyController        │
                  │ (Manages HP, Hand, Spawning) │
                  └──────────────┬───────────────┘
                                 │
                  ┌──────────────▼───────────────┐
                  │    EnemyStrategyContext      │
                  │  (Stores Turn & State Info)  │
                  └──────────────┬───────────────┘
                                 │
                  ┌──────────────▼───────────────┐
                  │   EnemyStrategyEvaluator     │
                  │ (Computes Play Probability)  │
                  └──────────────────────────────┘
```

---

## Strategy Catalog

Every enemy has a designated `strategy_id` defined in its resource def. The `EnemyStrategyEvaluator` translates this ID into turn-by-turn probabilities for **Rock**, **Paper**, and **Scissors**.

### 1. Simple Biased Strategies
These enemies favor a specific type of card and compile their starting decks with higher ratios of that type:

| Strategy ID | Primary Type | Weight Distribution | Deck Count Ratio [R, P, S] | Common Enemies |
|-------------|--------------|---------------------|----------------------------|----------------|
| `rock_bias` | ROCK | `[55%, 25%, 20%]` | `[5, 2, 2]` | Pebble Grunt |
| `paper_bias`| PAPER | `[20%, 55%, 25%]` | `[2, 5, 2]` | Paper Moth |
| `scissors_bias` | SCISSORS | `[25%, 20%, 55%]` | `[2, 2, 5]` | Tin Cutter |

---

### 2. Reactive & Contextual Strategies
These AI types adjust their play weights based on the player's last action, previous clash results, or their own health status:

#### `dice_imp`
- **Behavior:** Detests repetition.
- **Logic:** Evaluates the last card type played by itself. It gives that type a low weight (`20%`) and splits the remaining weight (`48.5%` each) between the other two types.
- **Objective:** Constantly rotate card choices to remain unpredictable.

#### `echo`
- **Behavior:** Repeats actions when losing or drawing.
- **Logic:**
  - If the last round was a **loss**: 65% chance to repeat its own last played card.
  - If the last round was a **draw**: 45% chance to repeat its last played card.
  - Otherwise: Balanced (`33%` each).

#### `counter_player`
- **Behavior:** Attempts to beat the player's last card type.
- **Logic:** Reads the player's last played card type and weighs its counter heavily:
  - Counter Type: `65%`
  - Same Type: `20%`
  - Losing Type: `15%`

#### `mirror_player`
- **Behavior:** Copies the player's last card type.
- **Logic:** Reads the player's last played card type and weighs it heavily:
  - Same Type: `60%`
  - Counter Type: `20%`
  - Losing Type: `20%`

#### `avoid_last`
- **Behavior:** Actively avoids its last played card type.
- **Logic:** Gives its own last played card type a minimal `10%` weight, and splits `45%` each between the other two choices.

#### `bruise_toad`
- **Behavior:** Opportunistic punisher.
- **Logic:**
  - If it **won** the last round: 70% chance to counter the player's last played card type.
  - Otherwise: Plays a balanced mix (`[35%, 30%, 35%]`).

#### `blood_magpie`
- **Behavior:** Stubborn loser.
- **Logic:**
  - If it **lost** the last round: 70% chance to repeat its own last played card type.
  - Otherwise: Plays a balanced mix (`33%` each).

---

### 3. Phased & Complex Boss Strategies

#### `gambler`
- **Behavior:** Hoards and unleashes upgraded/high-rarity weapons.
- **Logic:**
  - Every **3rd turn**: Identifies the highest-rarity card in its hand and plays that card type with a high weight (`70%`).
  - Other turns: Boosts the play weight of all upgraded (non-basic) cards currently in its hand by `25.0`.

#### `fog_witch`
- **Behavior:** Cycles focus type.
- **Logic:** Divides the battle into 3-turn phases. At the start of each phase, it picks a random card type to favor, giving it `55%` weight (and `25%/20%` to the others) for those 3 turns.

#### `ledger` (Ledger Golem)
- **Behavior:** Cyclic accountant.
- **Logic:** Follows a strict turn cycle. It prefers the type matching `(turn_count % 3)` (0 = Rock, 1 = Paper, 2 = Scissors) with `75%` weight, and other types with `12.5%`.

#### `mad_hatter` (Mad Hatter Boss)
- **Behavior:** Deceptive advertiser (identical card-play to `hatter_mimic`) with a signature draw-lock passive.
- **Card-play logic:** Advertises a random face weapon on its status at battle start, but splits its play weight equally (`46%` each) between that advertised type and the type that *counters* it (`8%` to the third). The strategy delegates to the shared `_hatter_mimic()` evaluator; `advertised_face()` returns its face so the dossier shows `{face}`.
- **Boss passive (draw-lock):** Only when the player *loses* a clash, the single card drawn to replace the played card is locked for one turn — greyed-out and un-playable, reusing the mist-veil disabled visual. Win or draw and the next draw is normal; the opening hand is never cursed. Driven by the `disables_drawn_card` flag on `EnemyDef`; the lock is a transient `locked_this_turn` flag on the drawn `CardDef`, set during the post-turn refill (only when the clash result is `LOSE`) and cleared at the next turn's resolve.

#### `hatter_mimic`
- **Behavior:** Deceptive advertiser.
- **Logic:** Chooses a random card type to "advertise" on its status (its face) at start of battle. However, it splits its play weight equally (`46%` each) between that advertised type and the type that *counters* it.

#### `iron_tortoise`
- **Behavior:** Analytical predictor that fortifies when damaged.
- **Logic:**
  - Normal state: Predicts the player's next throw and counters it. The prediction scores each type by `player_history * 2 + player_remaining_counts` (proven habits weigh double the cards still in hand + draw pile) and picks the highest. It then favours the counter to that type with `60%` weight (`20%` to the others). Falls back to a moderate Rock bias (`[50%, 30%, 20%]`) only when there is no signal at all (opening move vs an even, untouched deck).
  - Low health (**HP <= 3**): Abandons the analysis and turtles up — heavy Rock bias (`[70%, 20%, 10%]`).
- **Data used:** `player_type_history` (cumulative throws) and `player_remaining_counts` (hand + draw pile), both supplied via `EnemyStrategyContext`.

#### `guillotine_duke`
- **Behavior:** Punishes Paper plays.
- **Logic:**
  - Standard state: Heavy Scissors bias (`[25%, 20%, 55%]`).
  - If player played **Paper** last turn: Scissors weight rises to a massive `75%` (`[15%, 10%, 75%]`).

---

## Strategic Counter-Cheat Sheet

For training AI agents to defeat these strategies:

| Enemy Strategy | Best Counter Strategy |
|----------------|----------------------|
| `rock_bias` | Play **Paper** heavy. |
| `iron_tortoise` (healthy) | It counters your *most-played / most-held* type. Throw against your own habit — play the type that beats what it expects, i.e. the counter to the counter of your dominant type. When you drop it to **HP ≤ 3**, it reverts to heavy Rock — punish with **Paper**. |
| `paper_bias` | Play **Scissors** heavy. |
| `mad_hatter` | Same as `hatter_mimic` — play the counter to their counter (beats both the advertised face and its counter). Winning clashes also keeps your draws un-cursed; every loss locks your next fresh card for a turn. |
| `scissors_bias` / `guillotine_duke` | Play **Rock** heavy. Avoid Paper when Duke prepares. |
| `dice_imp` / `avoid_last` | Predict that the enemy will *not* repeat its last card type. |
| `echo` / `blood_magpie` | If the enemy lost, expect them to play the same card. Play the counter to it. |
| `counter_player` | Play the type that beats their expected counter (i.e. play what loses to your own last card). |
| `mirror_player` | Play the counter to your own last card. |
| `bruise_toad` | If you lost, expect them to counter your last card. Play the type that beats that counter. |
| `ledger` | Cycle through [Paper, Scissors, Rock] matching the 3-turn pattern. |
| `hatter_mimic` | Play the counter to their counter (which beats both their advertised face and their counter). |
