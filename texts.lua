-- What the player reads. %s is the name of a rack. The cat is called Derp.
local M = {}

local TEXTS = {
  en = {
    arrived = "Derp the cat wandered into your datacenter.",
    left = "Derp got bored and left.",
    struck = "Derp stepped on the power button of %s!",
    still_off = "%s is still off since Derp stepped on it.",
    petted = "You petted Derp. He purrs.",
    restless = "Derp is getting restless again...",
    prompt = "Pet Derp", name = "Derp",
    voice = {      -- what DataAI says when the cat switched a rack off
      "Unauthorized paw detected. A rack has been switched off. Recommendation: pet Derp.",
      "A rack was switched off by a cat. This is not covered by the warranty.",
      "Security notice. The intruder is small, furry and has no access badge. One rack is off.",
    },
  },
  nl = {
    arrived = "Derp de kat is je datacenter binnengewandeld.",
    left = "Derp verveelde zich en is vertrokken.",
    struck = "Derp stapte op de aan/uit-knop van %s!",
    still_off = "%s staat nog steeds uit sinds Derp erop stapte.",
    petted = "Je hebt Derp geaaid. Hij spint.",
    restless = "Derp wordt weer onrustig...",
    prompt = "Aai Derp", name = "Derp",
    voice = {
      "Onbevoegde poot gedetecteerd. Er is een rack uitgeschakeld. Aanbeveling: aai Derp.",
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
