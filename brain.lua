-- What the cat wants. Plain Lua without any game objects, so it can be tested on its own.
--
-- The body does the moving: appear(), alive(), leave(), stop(), wander(), hunt() -> prey, can_strike(prey), arrived(),
-- strike(prey) -> name of the rack or nil, is_off(prey). say(key, name, prey) shows a message.
--
-- Being happy goes through please(), with the number of minutes. Petting uses it; food and water can use it later.
local Brain = {}
Brain.__index = Brain

local GIVE_UP = 90         -- seconds the cat walks to a rack before it loses interest
local TRY_AGAIN = 30       -- seconds until it looks again when there is nothing to do
local REMIND, REMINDERS = 60, 3   -- a rack that stays off is mentioned again: every so many seconds, at most so often

function Brain.new(cfg, body, say, random)
  return setmetatable({
    cfg = cfg, body = body, say = say, random = random or math.random,
    now = 0, here = false, happy_until = 0, content = false, strikes = {}, off = {},
    next_visit = cfg.spawn_minutes * 60,
  }, Brain)
end

-- Around the average: half as long up to one and a half times as long.
function Brain:mischief_time()
  return self.now + self.cfg.mischief_minutes * 60 * (0.5 + self.random())
end

function Brain:come()
  if self.here or not self.body.appear() then return false end
  self.here, self.content, self.prey, self.happy_until = true, false, nil, 0
  self.mischief_at = self:mischief_time()
  self.leave_at = self.cfg.visit_minutes > 0 and self.now + self.cfg.visit_minutes * 60 or nil
  self.wander_at = self.now + 3
  self.say("arrived")
  return true
end

function Brain:go_away(quiet)
  self.here, self.prey, self.content = false, nil, false
  self.next_visit = self.now + self.cfg.spawn_minutes * 60
  self.body.leave()
  if not quiet then self.say("left") end
end

-- The cat is happy and does nothing bad for this many minutes. More happiness never makes it shorter.
function Brain:please(minutes)
  if not self.here then return false end
  self.happy_until = math.max(self.happy_until, self.now + minutes * 60)
  self.content = true
  self.prey = nil
  self.body.stop()
  self.wander_at = self.now + 45        -- time for a nap
  return true
end

function Brain:strikes_last_hour()
  local kept = {}
  for _, t in ipairs(self.strikes) do
    if self.now - t < 3600 then kept[#kept + 1] = t end
  end
  self.strikes = kept
  return #kept
end

function Brain:hunt_now()
  if self:strikes_last_hour() < self.cfg.max_per_hour then self.prey = self.body.hunt() end
  if not self.prey then
    self.mischief_at = self.now + TRY_AGAIN
    return false
  end
  self.give_up_at = self.now + GIVE_UP
  return true
end

function Brain:follow_prey()
  if not self.body.can_strike(self.prey) or self.now >= self.give_up_at then
    self.prey = nil
    self.body.stop()
    self.mischief_at = self.now + TRY_AGAIN
  elseif self.body.arrived() then
    local prey = self.prey
    local name = self.body.strike(prey)
    self.prey = nil
    if name then
      self.off[#self.off + 1] = { prey = prey, name = name, at = self.now + REMIND, left = REMINDERS }
      self.strikes[#self.strikes + 1] = self.now
      self.mischief_at = self:mischief_time()
      self.say("struck", name, prey)
    else
      self.mischief_at = self.now + TRY_AGAIN
    end
    self.wander_at = self.now + 4
  end
end

-- The game has no alert for a rack that is switched off and a message is easily missed, so the cat's racks are
-- mentioned again until the player switches them on.
function Brain:remind()
  for i = #self.off, 1, -1 do
    local o = self.off[i]
    if o.left <= 0 or not self.body.is_off(o.prey) then
      table.remove(self.off, i)
    elseif self.now >= o.at then
      o.at, o.left = self.now + REMIND, o.left - 1
      self.say("still_off", o.name)
    end
  end
end

-- dt: seconds of game time since the last call, 0 while the company's time stands still.
function Brain:update(dt)
  if dt <= 0 then return end
  self.now = self.now + dt
  self:remind()
  if not self.here then
    if self.now >= self.next_visit then
      self.next_visit = self.now + self.cfg.spawn_minutes * 60
      if self.random() * 100 < self.cfg.spawn_chance then self:come() end
    end
    return
  end
  if not self.body.alive() then self:go_away(true); return end

  -- With misbehave off the cat only visits: it walks around and naps, and never switches anything off.
  local naughty = self.cfg.misbehave ~= false
  if self.content and self.now >= self.happy_until then
    self.content = false
    self.mischief_at = self:mischief_time()
    if naughty then self.say("restless") end
  end
  if self.prey and not naughty then self.prey = nil; self.body.stop() end
  if self.prey then self:follow_prey(); return end
  if not self.content then
    if self.leave_at and self.now >= self.leave_at then self:go_away(); return end
    if naughty and self.now >= self.mischief_at and self:hunt_now() then return end
  end
  if self.now >= self.wander_at then
    self.wander_at = self.now + (self.content and 40 or 10) + 15 * self.random()
    self.body.wander()
  end
end

return Brain
