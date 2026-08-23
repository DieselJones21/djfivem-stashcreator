# dj-stashcreator

In-game stash creator for [ox_inventory](https://github.com/overextended/ox_inventory). Staff place, edit, and lock stashes without touching config files.

Stashes support editable **slots**, **weight**, **job locks**, **gang locks**, **player locks**, and a per-stash **interaction prompt**. Opening is handled by **interact** when it is running, with automatic fallbacks.

## Features

- Create a stash at your current position with `/stash`
- Edit label, slots, weight, and the in-game interaction prompt
- Optional personal lockers (unique inventory per player at the same spot)
- Job, gang, and player locks that can be added or removed in-game
- Interact, sleepless_interact, ox_target, or ox_lib text UI
- Server-side access and distance checks, plus an ox_inventory `openInventory` hook
- Incremental client sync — no per-frame stash loops
- oxmysql persistence with automatic table creation

## Dependencies

| Resource | Required |
| --- | --- |
| [ox_lib](https://github.com/overextended/ox_lib) | Yes |
| [ox_inventory](https://github.com/overextended/ox_inventory) | Yes |
| [oxmysql](https://github.com/overextended/oxmysql) | Yes |
| [interact](https://github.com/darktrovx/interact) | Recommended |
| [ox_target](https://github.com/overextended/ox_target) | Optional fallback |
| [sleepless_interact](https://github.com/Sleepless-Development/sleepless_interact) | Optional fallback |

Framework support is automatic: **qbx_core**, **qb-core**, **es_extended**, **ox_core**, or standalone (ACE + license locks).

## Install

1. Drop this folder into `resources` as `dj-stashcreator`.
2. Import `sql/stashes.sql` if you want to create the table yourself. The resource also creates `dj_stashes` on start.
3. Add permissions, then start the resource **after** ox_lib, oxmysql, ox_inventory, and your interact/target resource.

```cfg
ensure oxmysql
ensure ox_lib
ensure ox_inventory
ensure interact
ensure dj-stashcreator

add_ace group.admin djstashes.admin allow
```

## In-game usage

Use `/stash` (configurable) as staff.

1. **Create stash here** — set label, slots, weight, and the interaction prompt.
2. Add any job, gang, or player locks. Leave them empty for a public stash.
3. Save. The prompt you typed is what players see on interact / target.
4. **Nearby stashes** or **All stashes** to edit, move, teleport, or delete.

Player locks accept a citizen id, license, or character identifier. You can also lock to yourself or the closest player.

## Locks

If no locks are set, anyone can open the stash.

If any locks are set, access follows `Config.LockMode`:

- `any` (default) — the player must match **one** configured lock type
- `all` — the player must match **every** configured lock type

Examples with `any`:

- Police grade 2+ **or** citizen `ABC12345`
- Ballas grade 0+ **or** police grade 0+

Staff can always open locked stashes when `Config.AdminBypassLocks` is true. Distance is still enforced.

## Interaction

`Config.Interact = 'auto'` picks the first running system in this order:

1. `interact` (darktrovx)
2. `sleepless_interact`
3. `ox_target`
4. `ox_lib` text UI (`[E] Open Stash`)

Set a specific system if you do not want auto-detect:

```lua
Config.Interact = 'interact'
```

The prompt is stored per stash. Changing it in the editor updates the in-game option immediately for every client.

## Config

See `config.lua` for command, ACE permission, framework staff groups, weight unit, slot/weight limits, interact distances, and lock mode.

Weight is typed in **kg** by default and stored as grams for ox_inventory (`100` kg → `100000`).

## Exports

Server:

```lua
exports['dj-stashcreator']:GetStash(id)
exports['dj-stashcreator']:GetStashes()
exports['dj-stashcreator']:CreateStash({
    label = 'Locker',
    slots = 50,
    weight = 100000, -- grams
    prompt = 'Open Locker',
    personal = false,
    jobs = { { name = 'police', grade = 0 } },
    gangs = {},
    players = {},
    coords = vec3(0.0, 0.0, 0.0),
    heading = 0.0,
})
exports['dj-stashcreator']:DeleteStash(id)
```

Client:

```lua
exports['dj-stashcreator']:openCreator()
exports['dj-stashcreator']:openStash(id)
```

## Notes

- Deleting a stash removes the world point and the row in `dj_stashes`. ox_inventory may still hold items under that stash id until you clear them there.
- Always validate access on the server. Clients only request an open; ox_inventory is opened with `forceOpenInventory` after lock and distance checks.
