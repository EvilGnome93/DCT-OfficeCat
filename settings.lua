-- The settings, read from config.json and kept within sane limits. Same limits as in mod.json.
local M = {}

local DEFAULTS = {
  enabled = true, misbehave = true, language = "auto",
  spawn_minutes = 5, spawn_chance = 40, visit_minutes = 20,
  mischief_minutes = 6, pet_minutes = 10, max_per_hour = 6,
}
local LIMITS = {
  spawn_minutes = { 1, 120 }, spawn_chance = { 0, 100 }, visit_minutes = { 0, 240 },
  mischief_minutes = { 1, 120 }, pet_minutes = { 1, 120 }, max_per_hour = { 0, 60 },
}

function M.clean(cfg)
  for key, limit in pairs(LIMITS) do
    local v = tonumber(cfg[key])
    if not v or v ~= v then v = DEFAULTS[key] end
    cfg[key] = math.max(limit[1], math.min(limit[2], v))
  end
  if type(cfg.enabled) ~= "boolean" then cfg.enabled = DEFAULTS.enabled end
  if type(cfg.misbehave) ~= "boolean" then cfg.misbehave = DEFAULTS.misbehave end
  return cfg
end

function M.read() return M.clean(DCT.config(DEFAULTS)) end

return M
