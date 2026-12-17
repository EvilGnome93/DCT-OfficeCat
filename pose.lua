-- How the cat holds itself: walking, sneaking, sitting, sleeping, purring, blinking. Plain Lua without any game objects.
-- It gives every part of cat_model.lua its angles; look.lua puts the parts there.
--
-- Centimetres and degrees, x forward, z up, 0 = the middle of the standing body. A positive pitch lifts the nose.
local model = require("cat_model")

local Pose = {}
Pose.__index = Pose

local FLOOR = -23.2                       -- the ankles of a standing cat
local FEET = { front = 10, back = -13.5 }
local SNEAK_SPEED = 140                   -- cm per second: faster than this the cat is after something
local SIT_AFTER = 2.5                     -- seconds without walking
local SLEEP_AFTER = 20                    -- and this long: it lies down for a nap
local HAPPY, EYES_SHUT = 6, 1.5           -- seconds of purring after petting, the first ones with closed eyes
-- name, end of the body, when in a step it moves (a walking cat moves its paws one by one)
local LEGS = { { "bl", "back", 0 }, { "fl", "front", 0.25 }, { "br", "back", 0.5 }, { "fr", "front", 0.75 } }
local HIPS = {}
for _, p in ipairs(model.parts) do
  local leg = p.name:match("^(%a%a)_upper$")
  if leg then HIPS[leg] = p.pivot end
end
-- The bend of every piece of the tail.
local TAIL = {
  stand = { -34, -22, -14, -4, 14, 26 }, sneak = { 14, 4, -8, -10, -10, -8 },
  sit = { -22, -16, 0, 0, 0, 0 }, sleep = { 50, 4, -52, 0, 0, 0 }, happy = { -56, -24, -6, 2, 12, 24 },
}

local function lerp(a, b, t) return a + (b - a) * t end
local function toward(v, goal, step) return v < goal and math.min(goal, v + step) or math.max(goal, v - step) end
local function ease(t) return t * t * (3 - 2 * t) end

function Pose.new(random)
  return setmetatable({ random = random or math.random, time = 0, step = 0, idle = 0, moving = 0, sitting = 0, sleeping = 0, sneaking = 0,
    happy = 0, purr = 0, blink_at = 2 }, Pose)
end

function Pose:asleep() return self.sleeping > 0.5 end

-- It was petted. A sleeping cat sleeps on, others stay awake for a while.
function Pose:please()
  self.purr = HAPPY
  if not self:asleep() then self.idle = 0 end
end

-- The bones from hip to knee to ankle, bent so that the ankle comes at x, z. Returns how far both turned.
local function bend(bones, hx, hz, x, z, knee_forward)
  local k, a = bones.knee, bones.ankle
  local l1, l2 = math.sqrt(k[1] ^ 2 + k[3] ^ 2), math.sqrt(a[1] ^ 2 + a[3] ^ 2)
  local d = math.sqrt((x - hx) ^ 2 + (z - hz) ^ 2)
  local way = math.atan(z - hz, x - hx)
  d = math.max(math.abs(l1 - l2) + 0.1, math.min(l1 + l2 - 0.05, d))
  local c = (l1 * l1 + d * d - l2 * l2) / (2 * l1 * d)
  local a1 = way + (knee_forward and 1 or -1) * math.acos(math.max(-1, math.min(1, c)))
  local a2 = math.atan(hz + d * math.sin(way) - hz - l1 * math.sin(a1), hx + d * math.cos(way) - hx - l1 * math.cos(a1))
  local function turned(new, old) return (math.deg(new - old) + 180) % 360 - 180 end
  return turned(a1, math.atan(k[3], k[1])), turned(a2, math.atan(a[3], a[1]))
end

-- dt: seconds, cm: how far the cat walked in them, air: 0 to 1, how far into the air it is.
-- Returns { part = { pitch, yaw, x, z } } (x and z: how far the part moved, only for the body and the head) and whether the eyes are closed.
function Pose:update(dt, cm, air)
  air = air or 0
  self.time = self.time + dt
  self.purr = math.max(0, self.purr - dt)
  local walks = cm > 0.01
  self.idle = walks and 0 or self.idle + dt
  local fast = walks and dt > 0 and cm / dt > SNEAK_SPEED
  self.moving = toward(self.moving, walks and 1 or 0, dt * 6)
  self.sneaking = toward(self.sneaking, fast and 1 or 0, dt * 2.5)
  self.happy = toward(self.happy, self.purr > 0 and 1 or 0, dt * 2.5)
  local rest = self.idle > SIT_AFTER and air == 0
  self.sitting = toward(self.sitting, rest and 1 or 0, dt * (rest and 1.4 or 4))
  local nap = rest and self.idle > SLEEP_AFTER
  self.sleeping = toward(self.sleeping, nap and 1 or 0, dt * (nap and 0.7 or 3))
  self.step = (self.step + cm / lerp(26, 36, self.sneaking)) % 1

  local t, sit, sneak, happy = self.time, ease(self.sitting), ease(self.sneaking), ease(self.happy)
  local sleep = ease(self.sleeping)
  local breath = math.sin(t * 2.2) * (1 - sleep) + 2.5 * math.sin(t * 1.3) * sleep
  local out = {}
  local pitch = 38 * sit - 3 * sneak + 10 * air
  local bx = -2 * sit
  pitch, bx = lerp(pitch, -3, sleep), lerp(bx, 0, sleep)
  local bz = -9 * sit - 4 * sneak + 0.2 * breath + 0.5 * self.moving * math.sin(4 * math.pi * self.step)
  bz = lerp(bz, -16.6 + 0.2 * breath, sleep)
  out.body = { pitch, 0, bx, bz }

  local c, s = math.cos(math.rad(pitch)), math.sin(math.rad(pitch))
  for _, l in ipairs(LEGS) do
    local name, which = l[1], l[2]
    local front = which == "front"
    local x, z, droop = FEET[which], FLOOR, 0
    -- On the floor for the first part of a step, then through the air to the front.
    local p = (self.step + l[3]) % 1
    local reach = self.moving * 7
    if p < 0.6 then x = x + reach * (1 - p / 0.3)
    else
      local q = (p - 0.6) / 0.4
      local up = math.sin(math.pi * q) * self.moving
      x, z, droop = x + reach * (2 * ease(q) - 1), z + 3.6 * up, -28 * up
    end
    x = x + lerp((front and -3.5 or 9.5) * sit, front and 18.6 or 6, sleep) + (front and 4 or -4) * air
    z = z + (front and 4 or 1) * air
    local h = HIPS[name]
    local hx, hz = bx + h[1] * c - h[3] * s, bz + h[1] * s + h[3] * c
    local a1, a2 = bend(model.legs[which], hx, hz, x, z, not front)
    out[name .. "_upper"], out[name .. "_lower"], out[name .. "_paw"] = { a1 - pitch, 0 }, { a2 - a1, 0 }, { droop - a2, 0 }
  end

  -- It looks around while it has nothing to do.
  local look = math.sin(t * 0.55) * math.sin(t * 0.23 + 1) * 34 * (1 - self.moving) * (1 - happy)
  look = lerp(look, 14, sleep)
  out.head = { -pitch - 30 * sleep + 1.2 * breath * (1 - self.moving) + 7 * happy - 2 * sneak
    + 2 * self.moving * math.sin(4 * math.pi * self.step + 1), look, 1 * sleep, -2.5 * sleep }

  for i = 1, 6 do
    local a = lerp(lerp(TAIL.stand[i], TAIL.sneak[i], sneak), TAIL.happy[i], happy * (1 - sit))
    a = lerp(lerp(a, TAIL.sit[i], sit), TAIL.sleep[i], sleep)
    local sway = math.sin(t * lerp(1.7, 5, sneak) - 0.7 * i) * lerp(6, 4, sneak) * (1 - 0.6 * sit) * (1 - 0.9 * sleep)
    out["tail" .. i] = { a, sway + lerp((i > 1 and 27 or 12) * sit, i > 3 and 40 or i == 3 and 25 or 0, sleep) }
  end

  if t > self.blink_at + 0.14 then self.blink_at = t + 1.5 + 4 * self.random() end
  return out, self.purr > HAPPY - EYES_SHUT or sleep > 0.8 or t >= self.blink_at
end

return Pose
