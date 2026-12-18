-- Upstairs with the Second Floor mod (by TheBeepBoop). The game's walking map stops below that floor, so the cat
-- gets its own: the floor is measured cell by cell with traces from above (floorgrid.lua), and the stairs are taken
-- from the place the mod saves (DCTMods/DCT_SecondFloor.floor.txt). Without that mod nothing here does anything.
local Grid = require("floorgrid")

local M = {}

-- Second Floor's own numbers (floors.lua, version 1.2.0): the floor is this high, the stairs this long and wide.
local HEIGHT, RUN, WIDTH, STEPS = 425, 385, 150, 11
local FILE = "DCT_SecondFloor.floor.txt"
local CELL = 25               -- cm
local FLOOR_OFF = 12          -- cm: a trace that ends this close to the floor height hits the floor
local FROM_ABOVE = 230        -- cm above the floor: the traces start here (under a ceiling shelf, over a cat)
local PER_TICK = 60           -- traces each time scan() is called
local RESCAN = 60             -- seconds: machines come and go upstairs
local RETRY = 10              -- seconds: no floor yet (Second Floor builds it some seconds after loading)
local FOOT, LANDING = 50, 60  -- cm before the first step and past the last one
local UPSTAIRS = 100          -- cm: a place this close to the floor height is upstairs

local place, floor_z = nil, nil   -- the stairs, and the height of the floor upstairs
local grid, job = nil, nil        -- the finished map, and the one being measured
local done_at = nil

local BLACK = { R = 0, G = 0, B = 0, A = 0 }

local function trace(world, x, y, from_z, to_z)
  local lib, hit = StaticFindObject("/Script/Engine.Default__KismetSystemLibrary"), {}
  local from, to = { X = x, Y = y, Z = from_z }, { X = x, Y = y, Z = to_z }
  if not lib:LineTraceSingle(world, from, to, 0, false, {}, 0, hit, true, BLACK, BLACK, 0) then return nil end
  local h = hit.OutHit or hit
  return h.Time and from_z + h.Time * (to_z - from_z)
end

-- The line the mod saves, as a table, or nil when there is no floor.
function M.parse(line)
  local f = {}
  for k, v in (line or ""):gmatch("(%w+)=(%S+)") do f[k] = v end
  local p = { x = tonumber(f.x), y = tonumber(f.y), z = tonumber(f.z), yaw = tonumber(f.yaw), hall = f.hall }
  if not (p.x and p.y and p.z and p.yaw) then return nil end
  return p
end

local function read_place()
  local file = io.open((DCT.mod.dir .. "/../" .. FILE):gsub("\\", "/"), "r")
  if not file then return nil end
  local line = file:read("*l")
  file:close()
  return M.parse(line)
end

-- A spot along the stairs: `along` cm from the first step, `side` cm to the left.
local function at(p, along, side)
  local a = math.rad(p.yaw)
  return p.x + along * math.cos(a) - side * math.sin(a), p.y + along * math.sin(a) + side * math.cos(a)
end

-- The hall's build area: Second Floor covers all of it.
local function hall_area(p)
  for _, hall in ipairs(DCT.find_all(p.hall or "BP_DCT_Location_Datacenter_C")) do
    local ok, box = pcall(function() return hall.BuildZone.Area end)
    if ok and DCT.valid(box) then
      local c, e = box:K2_GetComponentLocation(), box:GetScaledBoxExtent()
      return { x1 = c.X - e.X, x2 = c.X + e.X, y1 = c.Y - e.Y, y2 = c.Y + e.Y }
    end
  end
  return nil
end

local function start(world)
  local p = read_place()
  if not p then place, floor_z, grid = nil, nil, nil; return end
  -- The floor must really be there: the file stays when the mod is switched off.
  local lx, ly = at(p, RUN + LANDING, 0)
  local z = trace(world, lx, ly, p.z + HEIGHT + FROM_ABOVE, p.z + HEIGHT - 60)
  local area = hall_area(p)
  if not z or math.abs(z - (p.z + HEIGHT)) > FLOOR_OFF or not area then place, floor_z, grid = nil, nil, nil; return end
  local nx, ny = math.ceil((area.x2 - area.x1) / CELL), math.ceil((area.y2 - area.y1) / CELL)
  job = { grid = Grid.new(area.x1, area.y1, CELL, nx, ny), place = p, z = z, n = 0 }
end

-- Measures a few cells. Call it often (host only); a full floor takes some seconds, then it starts again a minute later.
function M.scan(now)
  local world = DCT.world()
  if not world then return end
  if not job then
    local wait = grid and RESCAN or RETRY
    if done_at and now - done_at < wait and now >= done_at then return end
    start(world)
    if not job then done_at = now; return end
  end
  local g, z = job.grid, job.z
  local total = g.nx * g.ny
  for _ = 1, PER_TICK do
    if job.n >= total then break end
    local i, j = job.n % g.nx, job.n // g.nx
    local x, y = g:center(i, j)
    local hit = trace(world, x, y, z + FROM_ABOVE, z - 60)
    if hit and math.abs(hit - z) <= FLOOR_OFF then g:set_floor(i, j) end
    job.n = job.n + 1
  end
  if job.n >= total then
    g:finish()
    local first = grid == nil
    grid, place, floor_z, job, done_at = g, job.place, job.z, nil, now
    if first then DCT.log("Second Floor: Derp can walk on %d spots upstairs", g.count) end
  end
end

function M.forget() place, floor_z, grid, job, done_at = nil, nil, nil, nil, nil end

-- Is there an upstairs to walk on?
function M.ready() return grid ~= nil end

-- Is this place upstairs?
function M.on_floor(p) return floor_z ~= nil and math.abs(p.z - floor_z) < UPSTAIRS end

-- In front of the stairs downstairs, and the floor at the top of them.
function M.foot()
  local x, y = at(place, -FOOT, 0)
  return { x = x, y = y, z = place.z }
end

function M.landing()
  local x, y = at(place, RUN + LANDING, 0)
  return { x = x, y = y, z = floor_z }
end

-- Up the stairs from the foot to the landing (both left out): the middle of every tread lies on one slope.
function M.climb()
  local rise = (floor_z - place.z) / STEPS
  local tread = RUN / STEPS
  local points = {}
  local function add(along, z) local x, y = at(place, along, 0); points[#points + 1] = { x = x, y = y, z = z } end
  add(-5, place.z)
  add(tread / 2, place.z + rise)
  add(RUN - tread / 2, floor_z)
  add(RUN + 10, floor_z)
  return points
end

local function with_z(points)
  if not points then return nil end
  for _, p in ipairs(points) do p.z = floor_z end
  return points
end

-- A way across the floor upstairs (see floorgrid.lua).
function M.path(from, to)
  if not grid then return nil end
  local points, complete = grid:path(from.x, from.y, to.x, to.y)
  return with_z(points), complete
end

-- A random place upstairs within `radius` of `p`, or nil.
function M.random_near(p, radius)
  if not grid then return nil end
  local x, y = grid:random_near(p.x, p.y, radius)
  return x and { x = x, y = y, z = floor_z }
end

M.WIDTH = WIDTH
return M
