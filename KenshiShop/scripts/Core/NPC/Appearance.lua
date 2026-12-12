-- The prosthetics seller uses the mod's skeleton. Other roles keep their FCS race.
local M={roboticsRace='7116-KenshiShop.mod'} -- 1.1.5: headless skeleton (was 7110)
local function isRoboticsRace(character)
 local ok,matches=pcall(function()
  local race=character:getRace()
  return race and race.robot==true and race.data and race.data.stringID==M.roboticsRace
 end)
 return ok and matches
end
local function takeOffHelmet(inv)
 if not AttachSlot or AttachSlot.ATTACH_HAT==nil then return false,'HAT_ENUM_UNAVAILABLE' end
 local ok,section=pcall(inv.getSectionOfType,inv,AttachSlot.ATTACH_HAT)
 if not ok then return false,'HAT_SLOT_ERROR '..tostring(section) end
 if not section then return true,'helmet_none(slot_absent)' end
 local got,item=pcall(section.getItem,section)
 if not got then return false,'HAT_READ_ERROR '..tostring(item) end
 if not item then return true,'helmet_none' end
 local removed,yes=pcall(inv.removeItemAutoDestroy,inv,item,1)
 if not removed or not yes then return false,'HAT_REMOVE_ERROR '..tostring(yes) end
 local verified,remaining=pcall(section.getItem,section)
 if not verified then return false,'HAT_VERIFY_ERROR '..tostring(remaining) end
 if remaining then return false,'HAT_STILL_PRESENT' end
 return true,'helmet_removed=1'
end
-- Read the native RaceData.noHats flag, not a guessed race name.
-- Safe to call on existing saved KenshiShop NPCs: no race or other equipment changes.
function M.enforceNoHats(character)
 local ok,r=pcall(character.getRace,character)
 if not ok or not r then return false,'RACE_READ_FAILED' end
 local yes,forbidden=pcall(function()return r.noHats end)
 if not yes then return false,'NO_HATS_FLAG_UNAVAILABLE' end
 if forbidden~=true then return true,'hat_allowed_by_race' end
 local inv=character.inventory
 if not inv then return false,'INVENTORY_UNAVAILABLE' end
 return takeOffHelmet(inv)
end
function M.apply(character,world,shop)
 if not character or not world or not world.gamedata then return false,'APPEARANCE_API_MISSING' end
 if shop~='robotics' then
  -- Preserve FCS random race and gear, except hats explicitly forbidden by that race.
  local ok,r=pcall(character.getRace,character)
  if not ok or not r then return false,'NPC_RACE_READ_FAILED' end
  local rid='UNKNOWN'
  local dataOK,data=pcall(function()return r.data end)
  if dataOK and data then
   local keyOK,key=pcall(function()return data.stringID end)
   if keyOK and key then rid=tostring(key) end
  end
  local forbidden,hat= M.enforceNoHats(character)
  if not forbidden then return false,'race='..rid..' '..tostring(hat) end
  -- 1.1.5: new security chief looks like the hero "Горн" (never blocks the caller).
  local gornOK,_,gorn=pcall(function()return require('Core.Police.NPC.GornLook').apply(character,world)end)
  local gornInfo=gornOK and tostring(gorn) or ('gorn_error '..tostring(_))
  return true,'race='..rid..' custom_FCS_race_preserved; '..tostring(hat)..'; '..gornInfo
 end
 local raceInfo='skeleton_from_FCS'
 if not isRoboticsRace(character) then
  local t=(itemType and itemType.RACE) or 7
  local got,data=pcall(world.gamedata.getData,world.gamedata,M.roboticsRace,t)
  if not got or not data then return false,'RACE_DATA_MISSING '..M.roboticsRace..' type='..t end
  local changed,reason=pcall(character.setRace,character,data)
  if not changed then return false,'RACE_SET_FAILED '..tostring(reason) end
  if not isRoboticsRace(character) then return false,'ROBOTICS_RACE_NOT_APPLIED' end
  raceInfo='race_converted'
 end
 local inv=character.inventory
 if not inv then return false,'INVENTORY_UNAVAILABLE' end
 local done,head=takeOffHelmet(inv)
 if not done then return false,head end
 return true,raceInfo..' '..head
end
return M
