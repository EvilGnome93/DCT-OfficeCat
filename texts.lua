-- What the player reads. %s is the name of a rack.
local M = {}

local TEXTS = {
  en = {
    arrived = "A cat wandered into your datacenter.",
    left = "The cat got bored and left.",
    struck = "The cat stepped on the power button of %s!",
    petted = "You petted the cat. It purrs.",
    restless = "The cat is getting restless again...",
    prompt = "Pet the cat", name = "Cat",
  },
  nl = {
    arrived = "Er is een kat je datacenter binnengewandeld.",
    left = "De kat verveelde zich en is vertrokken.",
    struck = "De kat stapte op de aan/uit-knop van %s!",
    petted = "Je hebt de kat geaaid. Hij spint.",
    restless = "De kat wordt weer onrustig...",
    prompt = "Aai de kat", name = "Kat",
  },
}
local KINDS = { struck = "warning", petted = "success" }

M.language = "auto"

function M.get(key)
  local code = M.language
  if code == "auto" then code = DCT.language() end
  return (TEXTS[code] or TEXTS.en)[key]
end

-- A message in the game's corner, on this PC only.
function M.say(key, name)
  local text = M.get(key)
  if name then text = text:format(name) end
  DCT.toast(text, KINDS[key] or "info")
end

return M
