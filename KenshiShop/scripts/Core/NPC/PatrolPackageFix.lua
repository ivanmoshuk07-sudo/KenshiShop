-- KenshiShop 1.1.5-test9: no KenshiShop squad may keep the old bar rest package
-- 12106 'KS Patrol hang out in a bar'. Its bar signal (17) falls back to the NPC
-- hometown (the vanilla Waystation), and a squad on its way there never reaches
-- the role handoff that would give it the new package (seen on hired night
-- patrol KS Town Merchants_32, 2026-12-13). Loaded and unloaded squads alike
-- get the tower rest package 12107 and their service town as mission town.
-- One pass per game session, 10 game minutes after the world is ready: new
-- assignments never use 12106, so only squads loaded from an old save carry it.
-- Logs the pass (PATROL_PACKAGE_FIX_PASS) and every replacement (PATROL_PACKAGE_FIX).
local Live=require('Core.NPC.LiveState')
local Origin=require('Core.NPC.OriginTown')
local Log=require('Diagnostics')
local M={}
local OLD='KS Patrol hang out in a bar'
local NEW='12107-KenshiShop.mod'
local FACTION='400-KenshiShop.mod'
local DELAY=10 -- game minutes
local startAt,done=nil,false
local function playerTown(t)
 return Origin.id(t) and Live.call(Live.call(t,'getFaction'),'isThePlayer')==true
end
function M.fix(p,data)
 local id=Live.call(p,'getPlatoonStringID')
 local bb=Live.call(p,'getBlackboard')
 if Live.call(bb,'getCurrentAIPackageName')~=OLD then return false end
 local town=Origin.field(bb,'targetTown')
 local ok,err=pcall(function()
  bb:replaceAIPackage(data)
  local package=assert(bb:getCurrentPackage(),'PACKAGE_MISSING')
  assert(Origin.field(Origin.field(package,'packageData'),'stringID')==NEW,'PACKAGE_NOT_REPLACED')
  if playerTown(town) then
   package.missionTown=town:getHandle()
   local target=package.missionTarget
   if target and Live.call(target,'isNull')==false then target:setNull();package.missionTarget=target end
  end
 end)
 Log.console('PATROL_PACKAGE_FIX pid='..tostring(id)..' loaded='..tostring(Live.call(p,'getActivePlatoon')~=nil)
  ..' service_town='..tostring(Origin.id(town))..' player_town='..tostring(playerTown(town))
  ..' result='..(ok and 'REPLACED_12106_WITH_12107' or ('ERROR '..tostring(err))))
 return ok
end
function M.tick()
 if done or not Live.readyWorld() then return end
 local now=Live.clock()
 if type(now)~='number' then return end
 if not startAt or now<startAt-DELAY then startAt=now+DELAY end
 if now<startAt then return end
 done=true
 local w=getGameWorld()
 local data=w and Live.call(w.gamedata,'getData',NEW,72)
 local faction=w and Live.call(w.factionMgr,'getFactionByStringID',FACTION)
 if not data or not faction then
  Log.error('PATROL_PACKAGE_FIX_PASS skipped reason='..(data and 'FACTION_UNAVAILABLE' or 'PACKAGE_12107_MISSING'))
  return
 end
 local checked,fixed=0,0
 for _,method in ipairs({'getActivePlatoons','getUnloadedPlatoons'})do
  local list=Live.call(faction,method)
  local n=list and #list or 0
  for i=1,math.min(n,2000)do
   local p=list[i]
   if p then
    checked=checked+1
    local ok,res=pcall(M.fix,p,data)
    if ok and res then fixed=fixed+1 end
   end
  end
 end
 Log.console('PATROL_PACKAGE_FIX_PASS checked='..checked..' fixed='..fixed..' once_per_session=true')
end
function M.resetSession() startAt=nil;done=false end
return M
