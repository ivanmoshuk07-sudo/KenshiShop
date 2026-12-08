-- TEST: remove a departed chief squad from the world, out of the player's
-- sight. Only chief squads from a completed departure (retired platoons) are
-- eligible. A queued squad is destroyed with the engine's own
-- Faction::destroyPlatoon once it is unloaded (no live characters near the
-- player), then a census verifies it is gone. The queue is session-only: after
-- a reload, run KS.despawnChief(true) again.
local Config=require('Core.Police.Services.Config')
local Store=require('Core.Police.Services.Store')
local Roster=require('Core.Police.Services.Roster')
local Origin=require('Core.NPC.OriginTown')
local Live=require('Core.NPC.LiveState')
local Log=require('Diagnostics')

local M={}
local CHIEF='310-KenshiShop.mod'
local CHECK_FRAMES=60
local pending,hook,frames={},nil,0
local lastState={}

local function report(text)Log.console('KS_DESPAWN '..text)end
local function dataID(d)return Origin.field(d,'stringID')end
local function pid(p)return Live.call(p,'getPlatoonStringID')end
local function faction()
 return Live.call(Origin.field(getGameWorld(),'factionMgr'),'getFactionByStringID',Config.faction)
end

-- Every departed chief squad, with where it is. list 1 = active, 2 = unloaded.
local function census()
 local groups,complete,why=Roster.platoons()
 if not complete then return nil,why end
 local found={}
 for list,group in ipairs(groups)do
  for _,p in ipairs(group)do
   local id=pid(p)
   if dataID(Origin.field(p,'squadTemplate'))==CHIEF and type(id)=='string' and id~='' then
    found[id]=found[id] or {platoon=p,list=list,retired=Store.retiredPlatoon(id)}
   end
  end
 end
 return found
end

local function describe(id,row)
 local p=row.platoon
 local bb=Live.call(p,'getBlackboard')
 local package=dataID(Origin.field(Live.call(bb,'getCurrentPackage'),'packageData'))
 return 'pid='..id..' state='..(row.list==1 and 'LOADED' or 'UNLOADED')
  ..' departed='..tostring(row.retired)..' home='..tostring(Origin.handleID(Origin.field(Live.call(p,'getOwnerships'),'_homeBuilding')))
  ..' target_town='..tostring(Origin.id(Origin.field(bb,'targetTown')))
  ..' target_name='..tostring(Live.call(Origin.field(bb,'targetTown'),'getName'))..' package='..tostring(package)
  ..' queued='..tostring(pending[id]==true)
end

local function stopWatching()
 if hook then pcall(Events.off,hook);hook=nil end
end

-- Destroy one unloaded, departed chief squad and verify the census.
local function destroy(id)
 local found,why=census()
 if not found then return false,'CENSUS_UNAVAILABLE '..tostring(why) end
 local row=found[id]
 if not row then pending[id]=nil;return true,'ALREADY_GONE' end
 if not row.retired then pending[id]=nil;return false,'NOT_DEPARTED' end
 local state=(row.list~=2 or Live.call(row.platoon,'getActivePlatoon')) and 'LOADED' or 'UNLOADED'
 if lastState[id]~=state then
  lastState[id]=state
  report('pid='..id..' check='..state..(state=='LOADED' and ' (move every player character far away)' or ''))
 end
 if state=='LOADED' then return false,'WAITING_UNLOAD' end
 local f=faction()
 if not f then return false,'FACTION_UNAVAILABLE' end
 report('pid='..id..' ABOUT_TO_DESTROY via Faction:destroyPlatoon')
 local p=row.platoon
 row.platoon=nil
 local ok,err=pcall(function()f:destroyPlatoon(p)end)
 p=nil
 if not ok then pending[id]=nil;return false,'DESTROY_ERROR '..tostring(err) end
 local after,afterWhy=census()
 if not after then return false,'VERIFY_CENSUS_UNAVAILABLE '..tostring(afterWhy) end
 pending[id]=nil
 if after[id] then return false,'STILL_PRESENT_AFTER_DESTROY state='..(after[id].list==1 and 'LOADED' or 'UNLOADED') end
 return true,'DESTROYED_VERIFIED'
end

local function tick()
 frames=frames+1
 if frames<CHECK_FRAMES then return end
 frames=0
 for id in pairs(pending)do
  local done,result=destroy(id)
  if done or result~='WAITING_UNLOAD' then report('pid='..id..' result='..result) end
 end
 if not next(pending)then stopWatching()end
end

local function watch()
 if hook or not Events or type(Events.on)~='function' then return hook~=nil end
 local ok,token=pcall(Events.on,'MyGUI::Gui::eventFrameStart',function()
  local fine,err=pcall(tick)
  if not fine then report('TICK_ERROR '..tostring(err)) end
 end)
 if ok and token then hook=token;frames=0;return true end
 report('WATCH_UNAVAILABLE '..tostring(token))
 return false
end

-- confirm=false: list departed chiefs. confirm=true: queue them for removal.
function M.chief(confirm)
 local lines={}
 local function add(text)lines[#lines+1]=text;report(text)end
 if not Store.evacuationReady() then add('STORE_NOT_READY: wait for the save data to load');return lines end
 local found,why=census()
 if not found then add('CENSUS_UNAVAILABLE '..tostring(why));return lines end
 local ids={}
 for id in pairs(found)do ids[#ids+1]=id end
 table.sort(ids)
 local eligible=0
 for _,id in ipairs(ids)do
  local row=found[id]
  if row.retired then
   eligible=eligible+1
   if confirm then pending[id]=true end
   add((confirm and 'QUEUED ' or 'DEPARTED ')..describe(id,row))
  else
   add('ACTIVE_CHIEF_SKIPPED '..describe(id,row))
  end
 end
 if eligible==0 then add('NO_DEPARTED_CHIEF: leave a town first (dialogue or KS.leaveTown(true))') end
 if confirm and eligible>0 then
  if watch() then
   add('WATCHING: move ALL player characters far away so the chief squad unloads; result: KS_DESPAWN pid=... result=DESTROYED_VERIFIED')
   -- An already unloaded squad is handled on the next check.
  else
   for id in pairs(pending)do pending[id]=nil end
   add('NOT_QUEUED: frame watcher unavailable')
  end
 elseif not confirm then
  add('PREVIEW only. Queue for removal: KS.despawnChief(true)')
 end
 return lines
end

function M.reset()
 stopWatching()
 pending={};frames=0;lastState={}
end

return M
