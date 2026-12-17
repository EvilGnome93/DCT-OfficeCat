-- Ways across the floor, from the game's own navigation mesh (the one its employees walk on).
local M = {}

local NAV = "/Script/NavigationSystem.Default__NavigationSystemV1"
local ABOVE_FLOOR = 10     -- cm: the mesh lies this much above the floor (measured 17.12.2026)

local function vector(p) return { X = p.x, Y = p.y, Z = p.z } end

-- Points on the floor from `from` to `to`, and true when they go all the way. nil when there is no way at all.
function M.path(from, to)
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

-- A random place on the floor around `at`, or nil. Places on top of racks and shelves don't count.
function M.random_place(at, radius)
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

return M
