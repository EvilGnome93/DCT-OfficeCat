-- Ways across the floor, from the game's own navigation mesh (the one its employees walk on). Upstairs with the Second
-- Floor mod there is none: there the cat uses its own map (upstairs.lua), and the stairs in between.
local upstairs = require("upstairs")

local M = {}

local NAV = "/Script/NavigationSystem.Default__NavigationSystemV1"
local ABOVE_FLOOR = 10     -- cm: the mesh lies this much above the floor (measured 17.12.2026)

local function vector(p) return { X = p.x, Y = p.y, Z = p.z } end

-- On the game's walking map only.
local function mesh_path(from, to)
  local nav, world = DCT.object(NAV), DCT.world()
  if not nav or not world then return nil end
  local path = nav:FindPathToLocationSynchronously(world, vector(from), vector(to), nil, nil)
  if not DCT.valid(path) then return nil end
  local points = {}
  for i = 1, #path.PathPoints do
    local p = path.PathPoints[i]
    points[i] = { x = p.X, y = p.Y, z = p.Z - ABOVE_FLOOR }
  end
  if #points < 2 then return nil end
  return points, path:IsPartial() == false
end

local function mesh_place(at, radius)
  local nav, world = DCT.object(NAV), DCT.world()
  if not nav or not world then return nil end
  for _ = 1, 8 do
    local out = {}
    local found = nav:K2_GetRandomLocationInNavigableRadius(world, vector(at), out, radius, nil, nil)
    local p = out.RandomLocation or out
    if found and type(p.X) == "number" and math.abs(p.Z - ABOVE_FLOOR - at.z) < 40 then
      return { x = p.X, y = p.Y, z = p.Z - ABOVE_FLOOR }
    end
  end
  return nil
end

local function join(...)
  local out = {}
  for _, part in ipairs({ ... }) do
    for _, p in ipairs(part) do
      local last = out[#out]
      if not last or math.abs(last.x - p.x) + math.abs(last.y - p.y) + math.abs(last.z - p.z) > 1 then out[#out + 1] = p end
    end
  end
  return out
end

local function reversed(points)
  local out = {}
  for i = #points, 1, -1 do out[#out + 1] = points[i] end
  return out
end

-- Points on the floor from `from` to `to`, and true when they go all the way. nil when there is no way at all.
-- Between the floors only a complete way to the stairs counts.
function M.path(from, to)
  local up_from, up_to = upstairs.on_floor(from), upstairs.on_floor(to)
  if not up_from and not up_to then return mesh_path(from, to) end
  if up_from and up_to then return upstairs.path(from, to) end
  if not upstairs.ready() then return nil end
  local foot, landing = upstairs.foot(), upstairs.landing()
  if up_to then
    local below, reached = mesh_path(from, foot)
    if not below or not reached then return nil end
    local above, complete = upstairs.path(landing, to)
    if not above then return nil end
    return join(below, upstairs.climb(), above), complete
  end
  local above, reached = upstairs.path(from, landing)
  if not above or not reached then return nil end
  local below, complete = mesh_path(foot, to)
  if not below then return nil end
  return join(above, reversed(upstairs.climb()), below), complete
end

-- A random place on the floor around `at`, or nil. Places on top of racks and shelves don't count.
function M.random_place(at, radius)
  if upstairs.on_floor(at) then return upstairs.random_near(at, radius) end
  return mesh_place(at, radius)
end

-- A random place on the other floor, or nil (no Second Floor).
function M.other_floor(at, radius)
  if not upstairs.ready() then return nil end
  if upstairs.on_floor(at) then return mesh_place(upstairs.foot(), radius) end
  return upstairs.random_near(upstairs.landing(), radius)
end

M.scan, M.forget = upstairs.scan, upstairs.forget

return M
