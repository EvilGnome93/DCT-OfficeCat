-- The racks: which ones the cat may pick, where it stands to reach the button, and switching one off.
local M = {}

local RUNNING, THROTTLED = 4, 5     -- EDCTRackStatus
local REACH = 115                   -- cm from the middle of a rack to the cat

-- Running, without an outage. Racks that can't have an outage (OutageFactor 0) are storage arrays and cabinets of other
-- mods: those are left alone.
function M.can_strike(rack)
  if not DCT.valid(rack) then return false end
  local ok, yes = pcall(function()
    local status = rack.Runtime.Status
    return rack.bPoweredOn == true and (status == RUNNING or status == THROTTLED)
      and rack.NetworkState == 0 and rack.OutageFactor > 0
  end)
  return ok and yes == true
end

-- All racks the cat may pick, in random order.
function M.targets()
  local out = {}
  for _, rack in ipairs(DCT.find_all("DCTServerRack")) do
    if M.can_strike(rack) then table.insert(out, math.random(#out + 1), rack) end
  end
  return out
end

-- The name the player gave it, or the game's own ("Rack 03").
function M.name(rack)
  local ok, custom = pcall(function() return DCT.value(rack.CustomRackName) end)
  if ok and type(custom) == "string" and custom ~= "" then return custom end
  local okn, name = pcall(function() return DCT.value(rack:GetRackName()) end)
  return okn and type(name) == "string" and name ~= "" and name or "?"
end

function M.position(rack)
  local l = rack:K2_GetActorLocation()
  return { x = l.X, y = l.Y, z = l.Z }
end

-- Where the cat can stand: in front of the rack, or behind it.
function M.spots(rack)
  local l, f = rack:K2_GetActorLocation(), rack:GetActorForwardVector()
  return {
    { x = l.X + f.X * REACH, y = l.Y + f.Y * REACH, z = l.Z },
    { x = l.X - f.X * REACH, y = l.Y - f.Y * REACH, z = l.Z },
  }
end

function M.is_off(rack)
  if not DCT.valid(rack) then return false end
  local ok, off = pcall(function() return rack.bPoweredOn == false end)
  return ok and off
end

-- Switches the rack off with the game's own function. Returns its name, or nil when that did not work. Host only.
function M.switch_off(rack)
  if not M.can_strike(rack) then return nil end
  rack:SetPoweredOn(false)
  return rack.bPoweredOn == false and M.name(rack) or nil
end

return M
