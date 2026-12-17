-- What the player reads. %s is the name of a rack.
local M = {}

local TEXTS = {
  en = {
    arrived = "A cat wandered into your datacenter.",
    left = "The cat got bored and left.",
    struck = "The cat stepped on the power button of %s!",
    still_off = "%s is still off since the cat stepped on it.",
    petted = "You petted the cat. It purrs.",
    restless = "The cat is getting restless again...",
    prompt = "Pet the cat", name = "Cat",
    voice = {      -- what DataAI says when the cat switched a rack off
      "Unauthorized paw detected. A rack has been switched off. Recommendation: pet the cat.",
      "A rack was switched off by a cat. This is not covered by the warranty.",
      "Security notice. The intruder is small, furry and has no access badge. One rack is off.",
    },
  },
  nl = {
    arrived = "Er is een kat je datacenter binnengewandeld.",
    left = "De kat verveelde zich en is vertrokken.",
    struck = "De kat stapte op de aan/uit-knop van %s!",
    still_off = "%s staat nog steeds uit sinds de kat erop stapte.",
    petted = "Je hebt de kat geaaid. Hij spint.",
    restless = "De kat wordt weer onrustig...",
    prompt = "Aai de kat", name = "Kat",
    voice = {
      "Onbevoegde poot gedetecteerd. Er is een rack uitgeschakeld. Aanbeveling: aai de kat.",
      "Een kat heeft een rack uitgeschakeld. Dit valt niet onder de garantie.",
      "Beveiligingsmelding. De indringer is klein, harig en heeft geen toegangspas. Eén rack staat uit.",
    },
  },
}
local KINDS = { struck = "warning", still_off = "warning", petted = "success" }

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
