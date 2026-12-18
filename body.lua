-- The cat in the world of the host: where it is, how it walks and what it does to a rack. The brain decides.
local racks = require("racks")
local nav = require("nav")
local look = require("look")

local M = {}

local SPEED, HUNT_SPEED = 110, 170      -- cm per second
local HOP_SECONDS, HOP_HEIGHT = 0.45, 22
local TURN = 420                        -- degrees per second
local AWAY_FROM_PLAYER = 600            -- cm: the cat does not appear right in front of somebody
-- Now and then a stroll far away: into the office rooms and yards of other mods, wherever the walking map goes.
local STROLL_CHANCE, STROLL_RADIUS, NEAR_RADIUS = 0.3, 4000, 700   -- cm
local FLOOR_STEP = 100                  -- cm: higher or lower than this is another floor (the Second Floor mod)
local OTHER_FLOOR = 0.4                 -- of the far strolls, this many go up or down the stairs

local actor = nil
local pos, yaw, aim = nil, 0, 0         -- aim: the way the cat turns to
local route, speed = nil, SPEED
local face = nil                        -- what the cat looks at once it has arrived
local hop = nil                         -- seconds into a jump

local function distance(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
-- Going straight without a way is only all right on one floor: else the cat walks up through the air (18.12.2026).
local function same_floor(a, b) return math.abs(a.z - b.z) < FLOOR_STEP end

local function far_from_players(p)
  for _, pawn in ipairs(DCT.find_all("DCTCharacter")) do
    local l = pawn:K2_GetActorLocation()
    if distance(p, { x = l.X, y = l.Y }) < AWAY_FROM_PLAYER then return false end
  end
  return true
end

-- The shortest complete way to the front or back of a rack, or nil.
local function way_to(from, rack)
  local best, best_length
  for _, spot in ipairs(racks.spots(rack)) do
    local points, complete = nav.path(from, spot)
    if points and complete then
      local length = 0
      for i = 2, #points do length = length + distance(points[i - 1], points[i]) end
      if not best or length < best_length then best, best_length = points, length end
    end
  end
  return best
end

local function walk(points, how_fast, look_at)
  route, speed, face = { table.unpack(points, 2) }, how_fast, look_at
end

-- A place on the walkable floor near a rack, best out of sight of the players, or nil. Racks off the game's walking
-- map have none: the cat only appears where it can walk (18.12.2026). Upstairs with the Second Floor mod it walks on
-- its own map (upstairs.lua) once that is measured.
local function place_near(rack)
  local middle, place = racks.position(rack), nil
  for _ = 1, 12 do
    local p = nav.random_place(middle, 1800)
    if p and way_to(p, rack) then
      local far = far_from_players(p)
      if far or not place then place = p end
      if far then break end
    end
  end
  return place or nav.random_place(racks.spots(rack)[1], 100)
end

function M.appear()
  local list, place = racks.targets(), nil   -- no running rack: no fun for a cat
  for i = 1, math.min(#list, 6) do
    place = place_near(list[i])
    if place then break end
  end
  if not place then return false end
  pos, yaw, aim, route, face, hop = { x = place.x, y = place.y, z = place.z }, 0, 0, nil, nil, nil
  actor = look.create(pos)
  -- Other players see this same cat.
  actor:SetReplicates(true)
  actor:SetReplicateMovement(true)
  pcall(function() actor.bAlwaysRelevant = true end)
  return true
end

function M.alive() return actor ~= nil and DCT.valid(actor) end

-- The world is gone and the cat with it: touch nothing.
function M.forget()
  actor, route, face, hop = nil, nil, nil, nil
  look.forget()
end

function M.leave()
  look.clear()
  M.forget()
end

function M.is(other)
  return M.alive() and DCT.valid(other) and other:GetAddress() == actor:GetAddress()
end

function M.stop() route, face = nil, nil end
function M.arrived() return route == nil end
function M.hop() hop = 0 end
function M.petted()
  if not look.asleep() then M.hop() end
  look.please()
end
function M.place() return pos end

-- Sets off to a random place. Returns the seconds the walk takes, or nil when it stays.
function M.wander()
  local far = math.random() < STROLL_CHANCE
  local to = far and math.random() < OTHER_FLOOR and nav.other_floor(pos, 1500)
    or nav.random_place(pos, far and STROLL_RADIUS or NEAR_RADIUS)
  local points, complete = nil, false
  if to then points, complete = nav.path(pos, to) end
  if not points or (far and not complete) then return nil end
  walk(points, SPEED)
  local length = 0
  for i = 2, #points do length = length + distance(points[i - 1], points[i]) end
  return length / SPEED
end

-- Walks to a player standing at `at` (on the floor) and looks at them. Without a way there it goes straight, but
-- only on its own floor. Returns whether it set off.
function M.come_to(at)
  local to = nav.random_place(at, 150) or at
  local points, complete = nav.path(pos, to)
  if points and complete then walk(points, HUNT_SPEED, at); return true end
  if not same_floor(pos, to) then return false end
  walk({ pos, to }, HUNT_SPEED, at)
  return true
end

-- Picks a rack and sets off. Returns the rack, or nil when there is none. Without a way there, the cat goes straight
-- across the floor, but never to a rack on another floor.
function M.hunt()
  local list = racks.targets()
  for i = 1, math.min(#list, 6) do
    local points = way_to(pos, list[i])
    if points then
      walk(points, HUNT_SPEED, racks.position(list[i]))
      return list[i]
    end
  end
  for _, rack in ipairs(list) do
    local spot = racks.spots(rack)[1]
    if spot and same_floor(pos, spot) then
      walk({ pos, spot }, HUNT_SPEED, racks.position(rack))
      return rack
    end
  end
  return nil
end

M.can_strike = racks.can_strike

function M.strike(rack)
  M.hop()
  return racks.switch_off(rack)
end

local function turn_to(p)
  if distance(p, pos) > 1 then aim = math.deg(math.atan(p.y - pos.y, p.x - pos.x)) end
end

-- Turns the short way round. Returns whether the cat turned.
local function turn(dt)
  local d = (aim - yaw + 180) % 360 - 180
  if math.abs(d) < 0.1 then return false end
  yaw = yaw + math.max(-TURN * dt, math.min(TURN * dt, d))
  return true
end

-- Moves the cat. Called many times per second, dt in seconds.
function M.tick(dt)
  if not M.alive() then return end
  local moves = route ~= nil or hop ~= nil
  local left = route and speed * dt or 0
  local walked = left
  while route and left > 0 do
    local to = route[1]
    local d = distance(pos, to)
    turn_to(to)
    if d <= left then
      pos, left = { x = to.x, y = to.y, z = to.z }, left - d
      table.remove(route, 1)
      if #route == 0 then route = nil end
    else
      local k = left / d
      pos = { x = pos.x + (to.x - pos.x) * k, y = pos.y + (to.y - pos.y) * k, z = pos.z + (to.z - pos.z) * k }
      left = 0
    end
  end
  if not route and face then turn_to(face); face = nil end
  local up = 0
  if hop then
    hop = hop + dt
    if hop >= HOP_SECONDS then hop = nil else up = HOP_HEIGHT * math.sin(math.pi * hop / HOP_SECONDS) end
  end
  look.animate(dt, walked, up / HOP_HEIGHT)
  if not turn(dt) and not moves then return end
  actor:K2_SetActorLocationAndRotation({ X = pos.x, Y = pos.y, Z = pos.z + look.HEIGHT + up },
    { Pitch = 0, Yaw = yaw, Roll = 0 }, false, {}, true)
end

return M
