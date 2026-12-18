-- For co-op guests: the host runs the cat. This finds the host's cat, dresses it and tells the player what it does.
-- NOT TESTED with a second player yet.
local look = require("look")
local racks = require("racks")
local texts = require("texts")
local corner = require("corner")

local M = {}

local SEEN_FROM_HOST = 1       -- ENetRole: the actor belongs to the host
local NEAR = 300               -- cm: a rack that goes off this close to the cat was the cat
local cat, failed, was_on = nil, {}, {}

-- The only basic mesh actor that comes from the host while playing is the cat.
local function find_cat()
  for _, a in ipairs(FindAllOf("StaticMeshActor") or {}) do
    local ok, role = pcall(function() return a:IsValid() and a:GetLocalRole() end)
    if ok and role == SEEN_FROM_HOST and DCT.valid(a) and not failed[a:GetAddress()] then return a end
  end
  return nil
end

function M.forget()
  cat, failed, was_on = nil, {}, {}
  look.forget()
end

-- Moves legs, head and tail while the host moves the cat. Called many times per second.
local last, last_at = nil, 0
function M.tick()
  if not cat or not DCT.valid(cat) then last = nil; return end
  local l = cat:K2_GetActorLocation()
  local now = os.clock()
  if last then look.animate(math.min(now - last_at, 0.2), math.sqrt((l.X - last.X) ^ 2 + (l.Y - last.Y) ^ 2)) end
  last, last_at = { X = l.X, Y = l.Y }, now
end

function M.is(other)
  return cat ~= nil and DCT.valid(cat) and DCT.valid(other) and other:GetAddress() == cat:GetAddress()
end

function M.look_for_cat()
  if cat and DCT.valid(cat) then return end
  if cat then cat = nil; look.clear(); texts.say("left") end
  local a = find_cat()
  if not a then return end
  local ok, e = pcall(look.dress, a)
  if ok then cat = a; texts.say("arrived")
  else failed[a:GetAddress()] = true; DCT.warn("the cat could not be dressed: %s", tostring(e)) end
end

function M.watch_racks()
  local here = cat and DCT.valid(cat) and cat:K2_GetActorLocation() or nil
  for _, rack in ipairs(DCT.find_all("DCTServerRack")) do
    local key, on = rack:GetAddress(), rack.bPoweredOn == true
    if here and was_on[key] and not on then
      local p = racks.position(rack)
      if (p.x - here.X) ^ 2 + (p.y - here.Y) ^ 2 < NEAR * NEAR then
        texts.say("struck", racks.name(rack))
        corner.add(rack, racks.name(rack))
      end
    end
    was_on[key] = on
  end
end

return M
