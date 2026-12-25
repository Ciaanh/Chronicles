# Chronicles test suite

Standalone unit tests for the addon's pure-logic modules. They run under a
plain Lua 5.1 interpreter — no WoW client required — so they can run locally
and in CI. LuaJIT 2.1 implements the same 5.1 language and runs the suite
unchanged.

193 specs as of v2.3.0. Some of them cover UI mixins rather than pure logic:
`VerticalListItem_spec` exercises the shared rail row's `Init` and `OnClick`,
because both fail *silently* when their data shape drifts (a row renders blank,
or a click writes a selection no book consumer reads). Anything that is pure
table or string manipulation over stubs is in reach even when it lives in `UI/`.

## Running

From the repo root:

```sh
./tests/run.sh                # luac -p over every addon Lua file outside Libs/, then the suite
```

`LUA=` / `LUAC=` override the interpreter paths (the defaults are Windows'). The suite alone runs
from anywhere, since its paths resolve relative to the runner: `lua tests/run_tests.lua`.

Exit code is non-zero if any check or test fails; `.github/workflows/tests.yml` runs `tests/run.sh`
on every push to `main`, every pull request and before a release.

Or through the workspace harness, which finds the interpreter itself:

```powershell
./tools/harness.ps1 test -Addon Chronicles
```

## How it works

Addon modules use the `local FOLDER_NAME, private = ...` vararg bootstrap that
the WoW client provides. The harness reproduces that:

- **`harness.lua`** — `loadModule(relpath, private)` loads a module chunk and
  invokes it with `("Chronicles", private)`, exactly as the client would. Each
  spec supplies its own `private` table pre-populated with stubbed dependencies.
- **`wow_stubs.lua`** — minimal stubs for the WoW globals some modules touch at
  load time or in a tested code path (`CreateFrame`, `strsplit`, `C_Timer`,
  `geterrorhandler`). Only what the tested modules reference is stubbed — this
  is not a full WoW API.
- **`ui_harness.lua`** — `UI.login(options)` loads every file `Chronicles.xml` lists
  against a mock widget API, in an environment of its own, then replays a login with
  the given SavedVariables. For behaviour that only shows with the parts wired
  together. It draws nothing: layout and art still have to be checked in game.
- **`framework.lua`** — a tiny describe/it framework with a handful of
  assertions and a reporter that sets the exit code.
- **`run_tests.lua`** — wires the above together and runs every spec in
  `specs/` in a deterministic order.

## Coverage

The main ones (`run_tests.lua` lists them all, in order):

- `TableUtils` — `Set`, `Length`, `DeepCopy`, `Merge`, `Filter`: main paths plus
  nil/empty edges and copy-vs-alias guarantees.
- `StringUtils` — `ContainsHTML` marker detection, including partial tags.
- `ValidationUtils` — the type predicates, `ValidateTable`'s two `allowEmpty`
  spellings, `IsValidYear` against both the fallback bounds and injected
  `mythos`/`futur` constants, and the event / character / faction / period
  entity validators with one field invalidated at a time.
- `TimelineBusiness` — the timeline math: `calculateTimelineConfig` (including
  the boundary constants `historyStartYear`, `mythos`, `futur`),
  `consolidateTimelinePeriods`, `getStepValueIndex`, and
  `calculateTimelinePagination`.
- `StateManager` — `rehydrate`: subscriber re-emission, unknown and invalid
  keys, and the no-re-persist guarantee.
- `EventManager` — `Validator` required-field enforcement, including dynamic
  indexed timeline label events.
- `UIIntegration` — the window's parts together on the shipped data: year
  navigation, the event rail after a settings change, the Settings panel after
  login, the filter strip, the window's scale and position, and the frFR keys.

## Adding a spec

1. Create `tests/specs/MyModule_spec.lua`.
2. Pull the globals the runner injects: `local T, H = _G.T, _G.H`.
3. Build a `private` with `H.newPrivate()`, stub any dependencies, then
   `H.loadModule("Core/.../MyModule.lua", private)`.
4. Register the file name in the `specs` list in `run_tests.lua`.
