# What our mods can reach, and how

A map of the ways Squeegeeta's own mods (the Trainer's Squeegeeta Lua mod; Wasteland, our zombie mode, removed 2026-12-26, in the history before) reach GTA VI build 1.0.2.1
under larp, and what each way can and can't do. Written Dec 23, 2026, from ViceHook 0.31.0's documentation and native
table (`menu/luanatives.h`, `sdk/abi/natives.txt`, `docs/wiki/*`), Leonida Undead's source and what we ran ourselves.
Update it when something is tried in game.

Status words used below:

- **in game**: we, or the mod we took it from, have seen it work in this build under larp.
- **documented**: ViceHook's docs describe it as working, we haven't tried it.
- **named**: it is in ViceHook's native table with argument types, nothing more is known.
- **missing**: no function for it was found.

## The four ways in

| Way | What it is | Good for | Can't do | Built how |
|---|---|---|---|---|
| ViceMenu settings | Keys in `mods\ViceMenu.ini` `[menu]`, written by the Trainer before Play (`Write-MenuValues`) | weather and holding it, traffic and pedestrian density, police, trains, boats, wanted level, god mode, run speed, gravity and the other rows of ViceMenu's settings | anything ViceMenu has no row for; nothing reacts while playing | nothing to build |
| Lua mod | A folder under `mods\scripts\` with `main.lua` and `manifest.ini`, run by ViceMenu (Lua 5.4.7) | calling the game's script functions ("natives") by name or id, ViceHook's helpers (spawning, companions, drawing, prompts, map markers, storage, menu pages), timers and events | calling the game's internal code (only script functions), reading lists of the world's peds or cars, anything that needs C++ speed every frame for many entities | nothing to build; `Insert` reloads it in game |
| C++ plugin | An `.asi` beside `ViceHook.dll`; ViceHook loads it and gives it a script on the game's script thread | everything Lua can, plus calling the game's internal functions at known addresses (with a byte check first), reading memory structures, fast per-frame work | anything without a known address for this build; a wrong address crashes the game, so every one is checked | the Trainer builds it with Microsoft's C++ tools (as Simple Camera and WastelandCore) |
| The Trainer (PowerShell) | What happens before the game starts | which mods are in `mods\`, a session's own save copy, settings swaps, downloads, builds | anything during play | |

Rules that hold for all of them:

- Game functions are only called from the game's script thread: a Lua mod's code, or a plugin's registered script.
  Never from another thread, `DllMain` or an unload.
- A session that changes saved state (Wasteland, Zombie mode) runs on its own save copy (`wasteland\data`,
  `undead\data`), so the story save is never touched.

## By area

### World: people, traffic, police

| Function | Status | Notes |
|---|---|---|
| `PED::SET_PED_DENSITY_MULTIPLIER_THIS_FRAME`, `_SET_AMBIENT_PED_DENSITY_MULTIPLIER_THIS_FRAME`, `SET_SCENARIO_PED_DENSITY_MULTIPLIER_THIS_FRAME` | in game | each frame; 0 = no new people (Leonida Undead, Wasteland) |
| `VEHICLE::SET_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME`, `SET_RANDOM_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME`, `SET_PARKED_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME` | in game | each frame |
| `0x577DA37A39233D5C` (disable ambient road population, two bools) | in game (Leonida) | not in Lua's name table: call by id |
| `VEHICLE::SET_ALL_VEHICLE_GENERATORS_ACTIVE_IN_AREA` | in game (Leonida) | turns parked-car generators off in a box |
| `VEHICLE::SET_RANDOM_TRAINS`, `SET_RANDOM_BOATS`, `PED::SET_CREATE_RANDOM_COPS` | in game | |
| `PLAYER::SET_MAX_WANTED_LEVEL`, `CLEAR_PLAYER_WANTED_LEVEL`, `SET_POLICE_IGNORE_PLAYER`, `SET_EVERYONE_IGNORE_PLAYER` | in game | `SET_DISABLE_PLAYER_WANTED_LEVEL` is missing from Lua's table |
| `MISC::CLEAR_AREA` (vector, radius, flags) | named | flags unknown; ViceMenu's "Clear the area (50 m)" works |
| Listing the peds or cars around the player | missing in Lua | `PED::GET_PED_NEARBY_PEDS` exists but fills a game structure; Leonida reads it in C++ (Kerosene's layout). A C++ plugin could hand the list to Lua over the event bus |

### People: spawning, orders, combat

| Function | Status | Notes |
|---|---|---|
| `vh.spawn_ped`, `vh.spawn_vehicle`, `vh.spawn_object` | in game | 64-bit model keys; they wait a few frames, so only from a timer's function |
| `vh.delete_entity` | documented, 0.31.0 | Wasteland's clean-up |
| `vh.find_model`, `vh.model_name`, `vh.model_key` | in game | names from ViceMenu's spawn lists |
| `require("npc")`: spawn with a side, follow, guard, fight, leave | documented, 0.31.0 | Wasteland's dog |
| `require("nav")`: walk or drive a ped somewhere | documented, 0.31.0 | |
| `TASK::TASK_GO_TO_ENTITY`, `TASK_COMBAT_PED`, `TASK_COMBAT_HATED_TARGETS`, `TASK_WANDER_STANDARD` | in game (first two) | |
| `PED::SET_PED_COMBAT_ATTRIBUTES` 7 always fight, 23 fight armed unarmed, 43 never flee, 8 always flee | in game (Leonida) | |
| `PED::SET_PED_CAN_RAGDOLL`, `SET_RAGDOLL_BLOCKING_FLAGS`, `DISABLE_PED_INJURED_ON_GROUND_BEHAVIOUR` | in game (Leonida) | zombies that don't fall |
| `PED::SET_PED_MOVE_RATE_OVERRIDE` | in game (Leonida) | per frame |
| `PED::ADD_RELATIONSHIP_GROUP`, `SET_RELATIONSHIP_BETWEEN_GROUPS`, `SET_PED_RELATIONSHIP_GROUP_HASH` | named | for survivors and raiders that fight each other |
| `PED::APPLY_DAMAGE_TO_PED` | in game (Leonida) | animal bites |
| Last damaged bone (headshots) | in game in C++ (Leonida) | `GET_PED_LAST_DAMAGE_BONE` with a 16-byte buffer; possible from Lua with `vh.buffer` |
| Zombie-looking models | in game | `ag_beuz_m_00`, `ag_beuz_m_01`, `ag_beuz_f_00` (keys in Wasteland's main.lua) |
| Animals | in game (Leonida) | rottweiler, doberman, pit bull, German shepherd, malinois, coyote, boar, panther, black panther, bear, tiger |

### Player: health, weapons, items

| Function | Status | Notes |
|---|---|---|
| `ENTITY::GET_ENTITY_HEALTH`, `GET_ENTITY_MAX_HEALTH`, `SET_ENTITY_HEALTH` (5 arguments) | in game | |
| Armour, training levels | missing | ViceMenu's docs: can't be read or changed on this build |
| `vh.give_weapon(ped, hash)` | documented | hashes in ViceMenu's weapon list (`menu/weaponlist.h`) |
| `vh.ped_ammo`, `vh.ped_ammo_set` | documented | Wasteland's ammo crates |
| `vh.weapon_stat_set` | documented | aim numbers per weapon type |
| `vh.item_count`, `vh.item_award`, `vh.shop_items`, `vh.shop_item_add` | documented | inventory, awards, shop lists |
| `vh.change_model`, `vh.back_to_own` | documented | play as another ped (save first) |
| Criminal profile ("psycho" temperament) | in game in C++ | four internal functions (Leonida Undead, Menyoo DX12): lock mode 3 and score; WastelandCore.asi. No native, so not from Lua |
| Leads' relationship | named | `PLAYER::VI_GET/SET_LEADS_RELATIONSHIP_VALUE` |

### Weather, time, look

| Function | Status | Notes |
|---|---|---|
| ViceMenu `weather` (0 sunny ... 5 heavy fog ... 10 hurricane) and `holdWeather` | in game | Wasteland's fog |
| `MISC::SET_WEATHER_TYPE` (hash + 6 flags), `_SET_WEATHER_TYPE_FROZEN`, `CLEAR_OVERRIDE_WEATHER`, `GET_CURR_WEATHER_STATE` | named | flag meanings unknown; Dynamic Weather patches the game for its own |
| `MISC::VI_SET_WEATHER_SEASON` | named | |
| `CLOCK::SET_CLOCK_TIME`, `PAUSE_CLOCK`, `GET_CLOCK_HOURS/MINUTES` | in game (Leonida) | Wasteland's dusk |
| `vh.timecycle_var_set(var, value)` | documented | holds a look value every frame (exposure, colour); a grimmer picture |
| ViceMenu's time-cycle presets (4,591) | documented | |
| `GRAPHICS::_DISABLE_FAR_ARTIFICIAL_LIGHTS` | named | a city without power at night |
| Snow | missing | no snow weather in this build |

### Sound

| Function | Status | Notes |
|---|---|---|
| `AUDIO::STOP_PED_SPEAKING`, `DISABLE_PED_PAIN_AUDIO` | in game (first) | |
| `AUDIO::SET_AMBIENT_ZONE_STATE` (zone, bool, bool) | named | zone names unknown: the city's background hum may be one |
| Audio scenes, static emitters, audio flags | missing from Lua's table | |
| Your own sound files | in game in C++ (Leonida: XAudio2 voices), documented in Lua (`play a sound at a place`) | zombie groans, sirens |

### Doors and places

| Function | Status | Notes |
|---|---|---|
| `OBJECT::IS_DOOR_CLOSED`, `_DOOR_SYSTEM_*` | named | which doors the door system covers is unknown; Vice Living opens its own homes' doors |
| `OBJECT::FREEZE_ENTITY_POSITION`, `PLACE_OBJECT_ON_GROUND_PROPERLY` | named | Wasteland's crates |
| `MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD` | documented | 16-byte aligned buffers since 0.31.0 |

### HUD, map, phone, menus

| Function | Status | Notes |
|---|---|---|
| `vh.draw.text`, shapes, pictures, layers | in game | |
| `vh.hud.objective`, `hint`, `subtitle`, `tip`, `toast` | documented | |
| `vh.hud.prompt` + `vh.hud.pressed`, `vh.hud.choices` (up to 4) | documented | E / A to search a crate |
| `vh.marker_add` (waypoint, friendly, objective, safehouse), `marker_colour`, `marker_sprite`, `marker_add_for` | documented | Wasteland's safehouses and crates |
| `vh.phone_app_add`, `vh.phone.show(layer)` | documented | a phone app of our own (a radio, a survival map) |
| `vh.pause.row_add`, `vh.settings_tab_add`, `vh.alert.open` | documented | rows in the pause menu, a Settings tab, the game's alert page |
| `vh.page` (ViceMenu pages) | in game | F4 > Lua mods |
| `vh.text_label` | documented | change a game text |

### Story, saves, events

| Function | Status | Notes |
|---|---|---|
| Events: `player_spawned`, `player_died`, `entered_vehicle`, `wanted_changed`, `mission_started/ended`, `save_started/done`, `phone_select` | documented (`player_spawned` used) | no event for a new ped or vehicle |
| `vh.missions`, `vh.flow_state`, `vh.flow("pass ...")` | documented | |
| Hiding story markers | missing | no marker list; would need a C++ way to find the game's blips |
| `vh.store` | in game | kept per mod; Wasteland's days, kills, safehouses |
| `vh.emit` / `vh.on` (event bus) | documented | Lua, C++ plugins and VISE Luau scripts talk to each other; how a plugin would hand Lua a list of nearby peds |

## Where to look a function up

- **[game-functions.md](game-functions.md)**: all 6,868 functions a Lua mod can call, by area, with ids and argument types.

- ViceHook's native table with argument types: `menu/luanatives.h` in its source (signature letters: `v` void, `E`
  entity, `V` vector, `f` float, `i` int, `h` hash, `b` bool, `a` any or buffer; the first is the result).
- Every name with its id: `sdk/abi/natives.txt`; how sure a name is: `data/native-names.json` and `docs/NATIVE-NAMES.md`.
- ViceHook's Lua guide: `docs/wiki/lua-*.md`; C++: `docs/wiki/cpp-*.md` and `sdk/inc/main.h`.
- Leonida Undead's `src/zombie.cpp`: proven ids for zombies, animals, the area sweep, the criminal profile.
