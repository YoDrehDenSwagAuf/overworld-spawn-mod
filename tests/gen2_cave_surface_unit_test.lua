-- Gen 2 cave/dungeon maps resolve to the CAVE surface, so they spawn at all.
--
-- The bug this pins: `data.field` has no Gen 2 home (the engine's own schema
-- says so), so Surface.isIndoorEncounterMap's Gen 1 rule can never run on
-- Gold or Crystal and its headless fallback -- a list of Gen 1 ids and Gen 1
-- tileset names -- always decides.  Johto matches almost none of it, so
-- every cave fell past the CAVE branch in Surface.resolve and came back
-- `supported = false`.  Not a wrong surface: no spawns at all, on 37 of the
-- 91 Crystal maps that have a grass encounter table.
--
-- The map defs below are the real shape and the real values, read from a
-- built Crystal cache (data/generated/maps.lua).
-- Run: lua tests/gen2_cave_surface_unit_test.lua
package.path = "./?.lua;./?/init.lua;" .. package.path

local failures = 0
local function check(cond, msg)
  if not cond then
    failures = failures + 1
    io.stderr:write("FAIL: " .. tostring(msg) .. "\n")
  else
    print("ok  " .. tostring(msg))
  end
end
local function eq(a, b, msg)
  check(a == b, string.format("%s (got %s expected %s)", msg, tostring(a), tostring(b)))
end

local V = {
  mod = {
    id = "overworld_wild_spawns",
    path = ".",
    log = { info = function() end, warn = function() end },
    options = { get = function() return nil end },
  },
  path = ".",
}

local modules = {}
function V.require(name)
  if modules[name] ~= nil then return modules[name] end
  local chunk = assert(loadfile("lib/" .. name .. ".lua"))
  local value = chunk(V)
  modules[name] = value
  return value
end

local Surface = V.require("surface")

-- A Gen 2 game: no data.field at all, which is the whole point.
local gen2Game = { data = {} }

local function map(id, environment, tileset)
  return { id = id, def = { environment = environment, tileset = tileset } }
end

-- Every one of these was reported NOT indoor before the fix.
local CAVES = {
  { "VICTORY_ROAD", "CAVE", "TILESET_CAVE" },
  { "MOUNT_MOON", "CAVE", "TILESET_CAVE" },        -- id misses `MT_` by one char
  { "ICE_PATH_1F", "CAVE", "TILESET_ICE_PATH" },
  { "WHIRL_ISLAND_NW", "CAVE", "TILESET_DARK_CAVE" },
  { "MOUNT_MORTAR_1F_INSIDE", "CAVE", "TILESET_DARK_CAVE" },
  { "ROCK_TUNNEL_1F", "CAVE", "TILESET_DARK_CAVE" },
  { "SLOWPOKE_WELL_B1F", "CAVE", "TILESET_CAVE" },
  { "TOHJO_FALLS", "CAVE", "TILESET_CAVE" },
  { "ILEX_FOREST", "CAVE", "TILESET_FOREST" },
  -- Gold files the towers as DUNGEON, not CAVE.  They roll wild encounters
  -- off walkable floor the same way, so the distinction is a label.
  { "TIN_TOWER_2F", "DUNGEON", "TILESET_TOWER" },
  { "SPROUT_TOWER_3F", "DUNGEON", "TILESET_TOWER" },
  { "BURNED_TOWER_1F", "DUNGEON", "TILESET_TOWER" },
  { "RUINS_OF_ALPH_INNER_CHAMBER", "DUNGEON", "TILESET_RUINS_OF_ALPH" },
}

for _, row in ipairs(CAVES) do
  local id, env, tileset = row[1], row[2], row[3]
  check(Surface.isIndoorEncounterMap(gen2Game, map(id, env, tileset)),
    id .. " (" .. env .. ") is an indoor encounter map")
end

-- An outdoor Gen 2 map must NOT become a cave: it has real grass cells and
-- Surface.resolve's first branch owns it.
for _, row in ipairs({
  { "ROUTE_29", "ROUTE", "TILESET_JOHTO" },
  { "NEW_BARK_TOWN", "TOWN", "TILESET_JOHTO" },
  { "ROUTE_36_NATIONAL_PARK_GATE", "GATE", "TILESET_GATE" },
  { "ELMS_LAB", "INDOOR", "TILESET_LAB" },
}) do
  check(not Surface.isIndoorEncounterMap(gen2Game, map(row[1], row[2], row[3])),
    row[1] .. " (" .. row[2] .. ") is not a cave")
end

-- Gen 1 defs carry no `environment`, so the Gen 1 rule still decides and its
-- behaviour is unchanged.
local gen1Game = { data = {} }
check(Surface.isIndoorEncounterMap(gen1Game,
  { id = "MT_MOON_1F", def = { tileset = "CAVERN" } }),
  "gen1 MT_MOON_1F still indoor via the CAVERN tileset")
check(not Surface.isIndoorEncounterMap(gen1Game,
  { id = "ROUTE_1", def = { tileset = "OVERWORLD" } }),
  "gen1 ROUTE_1 still not indoor")

-- And the Gen 1 index rule is still reachable when field data IS present.
local gen1WithField = {
  data = { field = { indoorEncounters = { firstIndoorMap = 37,
    excludedTileset = "FOREST" } } },
}
check(Surface.isIndoorEncounterMap(gen1WithField,
  { id = "ROCK_TUNNEL_1F", def = { index = 82, tileset = "CAVERN" } }),
  "gen1 index rule still applies when data.field exists")
check(not Surface.isIndoorEncounterMap(gen1WithField,
  { id = "VIRIDIAN_FOREST", def = { index = 51, tileset = "FOREST" } }),
  "gen1 FOREST exclusion still applies")

-- The surface a cave resolves to, end to end: an encounter table with slots
-- but no grass cells on the map, which is exactly a cave.
local caveMap = map("VICTORY_ROAD", "CAVE", "TILESET_CAVE")
caveMap.widthCells, caveMap.heightCells = 4, 4
caveMap.isGrassCell = function() return false end
local resolved = Surface.resolve(gen2Game, caveMap,
  { grass = { rate = 10, slots = { { species = "GRAVELER", level = 34 } } } })
eq(resolved.surface, Surface.CAVE, "VICTORY_ROAD resolves to the CAVE surface")
eq(resolved.supported, true, "and is supported, so it can spawn")
eq(resolved.tileMode, "walkable", "on walkable tiles, not grass tiles")

if failures > 0 then
  io.stderr:write(tostring(failures) .. " failure(s)\n")
  os.exit(1)
end
print("all gen2 cave surface checks passed")
