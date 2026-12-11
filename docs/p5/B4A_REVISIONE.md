# P5 B4a: material for review

Working tree on `fase2/servizi`, HEAD `12b66d6`. Nothing committed. The full diff is in `B4A_diff_completo.patch`. Note that `tests/unit/test_services.gd` also contains the B0 tests, which are not committed either.

## 1. Diff summary

| File | Change |
|---|---|
| `scripts/enterprise/services.gd` | New `migrate(s)`: calls `to_v3(s)`, then if `v < 4` sets `v = 4` and creates `evenings = {"booked":{}, "audience":{}}`. New `to_v3(s)`: changes only `v` from 2 to 3. `week` calls `migrate` in place of the old inline 2→3 step, still only while `Hours.off` is false and before `Lessons.settle` and `Hours.advance`. |
| `scripts/persistence/world_save.gd` | `ENTERPRISE_VERSION` from 3 to 4. New `before_evenings(saved)`: true when `enterprise` is missing, is not a dictionary, or has `v < 4`. It does not look at `work`. |
| `scripts/world/enterprise_desk.gd` | In `services_on`, after the existing steps to 2 and 3: if `enterprise.v < 4`, set it to 4. |
| `scripts/world/world.gd` | One new line after the `pre-prodotti` line: if the save is not empty, `services_on()` is true and `before_evenings(saved)` is true, the file is copied once to `world.json.pre-serate-<seed>`. |
| `tests/unit/test_proof_b.gd` | `_state` also removes `evenings`, as it already removed `hours` and `v`. |
| `tests/unit/test_registry.gd` | New E19b and E19c. |
| `tests/unit/test_services.gd` | B0-T1 calls `to_v3`; B0-T2 now expects version 4; new E19a, E19d and `FakeWorld`. |

## 2. Points to check

### Migration: `to_v3`, version 4, order, idempotence

- **Order of operations.** `migrate` runs `to_v3` first and the step to 4 second. Both steps run before `Lessons.settle` and `Hours.advance` in `week`. As before, the hours register is created by `Hours.advance`, not by the migration.
- **When it runs.** `work.v` moves to 4 at the first week of play, not when the save is loaded. This is the same moment the 2→3 step already used. Between loading and the first week a save can therefore have `enterprise.v` 4 with `work.v` still 3. The runs saved after 7 days or more and always reached 4/4.
- **Idempotence.** E19a runs the migration twice and checks the second run changes nothing. Both steps are guarded by `v < 3` and `v < 4`.
- **Edge case not covered.** A state with `v` 4 but no `evenings` would stay without `evenings`. No save in circulation can be in that state: version 4 exists only from B4a.
- **`Hours.off`.** It is a static flag, false by default; only the `test_hours` tests set it to true. With it on, neither `migrate` nor the old 2→3 step runs, as before B4a.

### `pre-serate` backup

- **When the copy is made.** It is made from the file on disk during loading, before the world writes its first save. The file therefore still holds the original version.
- **Identical and never overwritten.** `keep_copy` does nothing when the copy already exists. This is checked on the real file in E19c and in the M4-B and C5 runs, before and after a second load (hashes in §4).
- **Different from `pre-prodotti`.** The condition does not require `work`, so a town played with services off (C5) also gets its copy.

### Saves with services off

- No `work` key, no `evenings`, `enterprise.v` stays 1:
  - in all four off saves at 104 days;
  - in M4-A.
- No `pre-serate` copy in M4-A.
- Compared key by key with B0, only `clock_minutes` differs, and only in the decimals (for example `150180.137…` against `150180.141…`). It differs the same way in the off runs, so it is not caused by B4a; the fingerprints match.

### Saves with services on

- Key by key against B0, eight saves (104 and 260 days, seeds 1–4). The only differences are `clock_minutes` (decimals), `enterprise.v`, `enterprise.work.v` and `enterprise.work.evenings`.
- People, households, money, firms, orders and hours are identical.

### Tests E19a–E19d: what they really cover

| Test | Covers | Does not cover |
|---|---|---|
| E19a | A real state, built from 8 weeks of firms, moved back to v3 without `evenings`. After `migrate`: v4, empty `evenings`, every other key identical, a second migration changes nothing. A v2 state through `Services.week` reaches v4 with `evenings` and `hours`. | That the v2 state passes through 3 is shown only by the final state, not step by step. |
| E19b | `ENTERPRISE_VERSION` is 4; a v4 save is read; a v5 save is refused. | That the game before B4a (limit 3) refuses a v4 save: the code makes it so, but no test runs the old game. I removed the only line about it because it was always true (`4 > 3`). |
| E19c | `before_evenings` in five cases: C5 without `work`, D-181a, P1, before D-179, already at v4. Copy byte for byte; unchanged after a second save and a second load. | The line in `world.gd` itself: it is covered by the M4-B and C5 runs, not by a unit test. |
| E19d | With config off: `services_on` returns false and an enterprise register, with and without `work`, stays the same. With config on: `enterprise.v` becomes 4 and no `evenings` are written at load time. | That no copy is made with services off: the M4-A run checks it (no copy files). |

Mutation check, filtered suites, originals restored and MD5 checked afterwards:

| Mutation | Result |
|---|---|
| A: no `evenings` | E19a fails |
| B: no `enterprise.v` 4 | E19d fails |
| C: `before_evenings` with `< 3` | E19c fails |
| D: `ENTERPRISE_VERSION` 3 | E19b and E19c fail |

The tests catch real faults and do not only confirm the current code. The limits listed in the table above remain.

### Proof B

- Proof B checks that the hours register leaves the D-180 behaviour unchanged. It does this by comparing the firm state with the register on and with it off.
- `evenings` is created by `migrate`, which runs only with the register on, so the comparison saw one extra key.
- `_state` already removed `hours` and `v` for the same reason. It now also removes `evenings`: one line, approved by you.
- The comparison of everything else is unchanged and gives "26 settimane identiche" for B and C.

## 3. The `--check-only` problem

Same check on the three files, before and after B4a. Both versions come from clean copies: `git archive HEAD`, and the same plus the B4a patch.

| File | Before B4a | After B4a |
|---|---|---|
| `enterprise_desk.gd` | `Identifier not found: Log` (line 39) | identical |
| `world.gd` | `Could not preload … item_umbrella.png` (clean copy without imported files) | identical |
| `test_services.gd` | passes | `Identifier not found: Config` (line 393) |

Inside the repository `world.gd` stops earlier, at `Log` on line 312, which B4a does not touch.

- **`enterprise_desk.gd` and `world.gd`:** they already failed before B4a, in the same way. This is a limit of the isolated check, which does not load the autoloads, not a regression.
- **`test_services.gd`:** the change comes from B4a. E19d is the first unit test that uses the `Config` autoload, to switch `enterprise.services` off and back on; it restores the value and its source at the end. In the full suite it compiles and runs. Only the isolated check of this file no longer passes.
- **If you prefer, I can avoid it:** reach the autoload with `Engine.get_main_loop().root.get_node("Config")` instead of `Config`. I have not done it: no further changes without your approval.

## 4. Run results

**Fingerprints** (`times.csv`, 0 problems, 0 script errors):

| Run | s1 | s2 | s3 | s4 |
|---|---|---|---|---|
| off 104 | `9a0d8e12c541` | `3c2223d6444e` | `60cdc969b4a5` | `83181ce6a52c` |
| on 104 (B4a reference) | `6c3df9a8727c` | `7fa3ae288499` | `efd5ad095114` | `165e062aa61c` |
| on 260 (B4a reference) | `3e732ec00154` | `6563e76bbdd4` | `84461d61c3c4` | `154e64c717e8` |

The off fingerprints are identical to the history. The on fingerprints change from B0 as expected (B0 on 104: `b3d3c4af917d`…; on 260: `5d4679ab4198`…).

**M4-A:**
- Source: the B0 off save, seed 1, MD5 `3fd0cb20…`.
- Run: 7 days, services and products off.
- End: `enterprise.v` 1, no `work`, files only `world.json` and `world.json.bak`, no copies.

**M4-B:**
- Source: `m4_v2.json` with `enterprise.v` set to 2 and `work.products` removed, to imitate a D-181a save. MD5 `61d5637cff875bb63a882513b201aade`.
- Run: services and products on.
- End: `enterprise.v` 4, `work.v` 4, `evenings` `{"audience":{},"booked":{}}`.
- `pre-serate-1` and `pre-prodotti-1` both have MD5 `61d5637c…`, the same as the source.
- After a second load (7 more days) the hashes are unchanged.

**C5:**
- Source: the off save, MD5 `3fd0cb20c01bcb50374567dc92b421bb`.
- Run: services and products on.
- End: v4/v4 with empty `evenings`.
- `pre-servizi-1` and `pre-serate-1` both have MD5 `3fd0cb20…`, the same as the source.
- After a second load they are unchanged.

## 5. Two facts to decide on

1. **New town with products off.** In `services_on`, `enterprise.v` goes from 2 straight to 4, skipping 3. Before B4a it stayed at 2. It follows the plan ("`enterprise.v` = 4 in `services_on`"), and the version tells which game can read the save, not which content it has. Still, it is a behaviour change to confirm.
2. **`enterprise.v` 4 with `work.v` 3 until the first week.** This is the same lag the 2→3 step already had. It is harmless, because the game reading the save is the same game that migrates it.

## 6. Suite and git status

- Suite: `659 test, 659 superati, 0 falliti`, exit 0 (`suite3.txt`).
- `git status --short`: the 7 files in §1 plus the 3 `art_ref/*.png.import` files, to be excluded as usual. Nothing staged, no commit.
