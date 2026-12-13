-- Native FCS goals: role work and emergency care. Lua only performs the handoff.
local Live=require('Core.NPC.LiveState')
local Log=require('Diagnostics')
local Nodes=require('Core.NPC.NativeNodes')
local Goals=require('Core.NPC.NativeGoals')
local Posts=require('Core.NPC.PostJobs')
local Home=require('Core.NPC.HomeAssignment')
local Service=require('Core.NPC.ServiceTown')
local Origin=require('Core.NPC.OriginTown')
local Activate=require('Core.NPC.NativeActivation')
local PostDuty=require('Core.NPC.PostDuty')
-- 1.1.5: patrol rest is in the tower (12107); the bar package 12106 sent patrols to other towns.
local BAR_LABEL='KS Patrol rest in tower'
local M={}
function M.isWorkingPackage(cfg,name)
 local _,label=M.package(cfg)
 if not label then return false end
 if name==label then return true end
 if cfg.towerPosts or (cfg.role=='patrol' and cfg.serviceHired and not cfg.patrolNight) then
  if name=='KSB2 Indoor guards' or name=='KS Day patrol and tower rest' or name=='KSB2 Town patrol' or name=='KSB3 Hired night patrol' then return true end
 end
 if cfg.role=='patrol' then
  if name==BAR_LABEL or name=='KS Day patrol and recovery' or name=='KS Night patrol and recovery' then return true end
  if cfg.patrolNight then return name=='KSB3 Hired night patrol' or name=='KS Night patrol and tavern rest' end
  if name=='KSB2 Town patrol' or name=='KS Day patrol and tavern rest' then return true end
  for _,version in ipairs({'KS90','KS87','KS86','KS85','KS84','KS83','KS82'})do
   if name==version..' Town patrol' then return true end
  end
 end
 if cfg.role=='undertaker' and (name=='KS Undertaker duty' or name=='KS Undertaker service') then return true end
 if cfg.role=='cat' and (name=='KS Mars bar and town' or name=='KS Mars passive bar and town'
  or name=='KS Mars bar rounds' or name=='KS Mars bar and city patrol') then return true end
 if cfg.role=='dog' and name=='KS Bim town watch' then return true end
 for _,version in ipairs({'KSB2','KS90','KS87','KS86','KS85','KS84','KS83','KS82'})do
  if name==label:gsub('KSB2',version)then return true end
 end
 return name==({trader=(cfg.shop=='bar' or cfg.shop=='robotics' or cfg.shop=='waystation') and 'KS Native Trader 24h' or 'KS Native Trader 06-23',guard='KS Native Indoor guards',chief='KS Native Police chief',patrol='KS Native Town patrol'})[cfg.role]
end
function M.package(cfg,now)
 if cfg.role=='trader' then
  if cfg.shop=='bar' or cfg.shop=='robotics' or cfg.shop=='waystation' then return '10000-KenshiShop.mod','KSB2 Trader 24h' end
  return '10001-KenshiShop.mod','KSB2 Trader 06-23'
 elseif cfg.role=='guard' then return '10002-KenshiShop.mod','KSB2 Indoor guards'
 elseif cfg.role=='chief' then return '10003-KenshiShop.mod','KSB2 Police chief'
 elseif cfg.role=='undertaker' then return '12001-KenshiShop.mod','KS Undertaker service and patrol'
 elseif cfg.role=='dog' then return '11703-KenshiShop.mod','KS Bim chief and town'
 elseif cfg.role=='cat' then return '12000-KenshiShop.mod','KS Mars town patrol'
 elseif cfg.role=='patrol' then
  if type(now)=='number' and PostDuty.day(now)==(cfg.patrolNight==true) then
   return '12107-KenshiShop.mod',BAR_LABEL
  end
  if cfg.patrolNight then return '12101-KenshiShop.mod','KS Night patrol and recovery' end
  return '12100-KenshiShop.mod','KS Day patrol and recovery'
 end
end
local function say(s,event,why)
 Log.console('NPC_ROLE_'..event..' shop='..s.cfg.shop..' role='..s.cfg.role..' building='..s.key..' '..tostring(why or ''))
end
local function fail(s,r,why)
 r.tries=r.tries+1;say(s,'FAIL',tostring(why)..' attempt='..r.tries..'/3')
 return false
end
-- Remove only the old tavern jobs carrying the mod's priority/weight marker.
local function clearOldRest(bb,undertaker)
 local fields=undertaker and {'leaderJobs'} or {'leaderJobs','squadJobs','squadJobs2'}
 for _,field in ipairs(fields)do
  local jobs=bb[field]
  assert(jobs and #jobs<=64,'NATIVE_REST_JOBS_UNAVAILABLE '..field)
  for slot=#jobs,1,-1 do
   local job=jobs[slot]
   local key,weight=job.key,job.weight
   if (key==156 or (undertaker and (key==87 or key==152))) and job.priority==1
    and type(weight)=='number' and math.abs(weight-1.085)<0.00001 then jobs:removeAt(slot) end
  end
 end
end
function M.ensurePassive(c)
 local stats=Live.call(c,'getStats')
 local flag=Origin.field(stats,'passiveCombatMode')
 if type(flag)=='boolean' then
  if flag then return true end
  local ok=pcall(function()stats.passiveCombatMode=true end)
  return ok and Origin.field(stats,'passiveCombatMode')==true
 end
 local orders=MessageForB and MessageForB.StandingOrder
 local passive=orders and orders.M_SET_ORDER_PASSIVE or 13
 if Live.call(c,'getStandingOrder',passive)==true then return true end
 Live.call(c,'setStandingOrder',passive,true)
 return Live.call(c,'getStandingOrder',passive)==true
end
function M.ensure(s,ms)
 local id,label=M.package(s.cfg,s.now)
 if not id then return false end
 local ap=Live.call(s.platoon,'getActivePlatoon')
 local lead=ap and Live.call(ap,'getSquadLeader')
 local h=lead and Live.call(lead,'getHandle')
 local key=h and Live.call(h,'toString')
 if not key then return false end
 local r=s.work
 if not r then r={leader=key,tries=0,setup={}};s.work=r
 elseif r.leader~=key then
  -- A paid replacement/new leader needs initialization, while surviving
  -- members keep their completed setup and native activation records.
  r.leader=key;r.tries=0;r.done=false;r.homeDone=false;r.rosterDirty=true
 end
 local bb=Live.call(lead,'getBlackboard')
 local current=bb and Live.call(bb,'getCurrentAIPackageName')
 -- Switch only between our own shift packages. Retry interrupted handoffs
 -- without re-initializing characters or counting a shift as mission drift.
 if s.cfg.role=='patrol' then
  if r.targetLabel~=label then r.tries=0;r.retryAt=nil;r.targetLabel=label end
  if r.retryAt then
   if s.now<r.retryAt then return false end
   r.retryAt=nil;r.tries=0;r.missionDrifts=0;r.activation=nil;r.driftLimit=nil
  end
  if r.installed and current~=label and M.isWorkingPackage(s.cfg,current) then
   r.installed=false;r.activation=nil;r.missionDrifts=0;r.driftLimit=nil
  end
 end
 if r.rosterDirty and (M.isWorkingPackage(s.cfg,current) or current=='KS Medic Robotics Rescue') then
  r.installed=false;r.homeDone=false;r.done=false;r.tries=0;r.rosterDirty=nil
 end
 if r.installed and current==label and Service.verify(s,bb)
  and (s.cfg.role~='undertaker' or require('Core.Crematorium.Binding').verify(s,bb)) then r.done=true;return true end
 if r.installed and current~=label then
  r.done=false
  if r.foreign~=current then say(s,'DEFER','NATIVE_PACKAGE_CHANGED '..tostring(current));r.foreign=current end
  return false -- do not replace a later native contract/emergency package
 end
 r.done=false
 if s.cfg.role=='undertaker' and (r.tries>=3 or (r.missionDrifts or 0)>=3) and s.now then
  r.cremationRetry=r.cremationRetry or s.now+30
  if s.now>=r.cremationRetry then r.tries=0;r.cremationRetry=nil;r.homeDone=false;r.missionDrifts=0;r.activation=nil;r.driftLimit=nil end
 end
 if r.tries>=3 then
  if s.cfg.role=='patrol' and s.now then r.retryAt=s.now+10 end
  return false
 end
 if r.installed and (r.missionDrifts or 0)>=3 then
  if s.cfg.role=='patrol' and s.now then r.retryAt=s.now+10 end
  if not r.driftLimit then say(s,'FAIL','MISSION_REBIND_LIMIT max=3');r.driftLimit=true end
  return false
 end
 if not ms or #ms<1 or #ms>s.cfg.count or Live.call(ap,'getSquadSize')~=#ms then return false end
 local found=false
 for _,mate in ipairs(ms)do
  if mate.key==key then found=true end
  local busy,why=Live.halted(mate.char)
  local orders=Live.call(mate.char,'getOrdersReciever')
  if Live.call(orders,'hasOrders')~=false then busy=true;why='NATIVE_ORDERS_OR_UNKNOWN'end
  local active=Live.call(Live.call(orders,'getCurrentGoal'),'key')
  if ({[25]=true,[57]=true,[58]=true,[60]=true,[70]=true,[99]=true,[100]=true,[105]=true,[106]=true,[142]=true,[148]=true})[active] then busy=true;why='NATIVE_CARE_'..active end
  if s.cfg.role=='undertaker' and (active==136 or active==137 or active==138) then
   busy=true;why='NATIVE_CORPSE_WORK_'..active
  end
  local carried=Live.call(mate.char,'getCarryingObject')
  if busy or not carried or Live.call(carried,'isNull')~=true then
   if not r.busyLogged then say(s,'DEFER',why or 'CARRYING_OR_UNKNOWN');r.busyLogged=true end
   return false
  end
 end
 if not found then return false end
 r.busyLogged=false
 local owns=Live.call(s.platoon,'getOwnerships')
 local ok,home=pcall(function()return owns._homeBuilding:toString()end)
 if s.cfg.role=='undertaker' then
  if not require('Core.Crematorium.Binding').attested(s) then return false end
 elseif not ok or home~=s.key then return false end -- ownership lifecycle may still be loading
 local old=bb and Live.call(bb,'getCurrentAIPackageName')
 if type(old)~='string' then return fail(s,r,'BLACKBOARD_UNAVAILABLE') end
 local world=getGameWorld()
 local data=world and Live.call(world.gamedata,'getData',id,72)
 if not data then return fail(s,r,'PACKAGE_MISSING '..id) end
 -- Initialize member AI BEFORE installing the final package. An initializer
 -- must not later overwrite the selected work package or its home context.
 for _,mate in ipairs(ms)do
  if not r.setup[mate.key] then
   if s.cfg.role=='patrol' or s.cfg.role=='cat' then
    local _,post=Posts.find(mate.char)
    if Posts.ours(post) then
     local cleared,why=Posts.clear(mate.char)
     if not cleared then
      if r.postWhy~=why then say(s,'DEFER',why);r.postWhy=why end
      return false
     end
    end
   end
   -- One-time cleanup of only alpha.82/.83 goals marked by this mod.
   -- Native goals and player orders are never globally cleared.
   for _,task in ipairs({1,30,5})do
    local _,removed=Goals.remove(mate.char,task)
    local active,orders=Goals.current(mate.char)
    if removed and active==task then Live.call(orders,'clearCurrentGoal',false)end
   end
   local yes,err=pcall(mate.char.setupPlatoonAI,mate.char)
   if not yes then return fail(s,r,'SETUP_FAILED '..mate.key..' '..tostring(err)) end
   r.setup[mate.key]=true
  end
 end
 if not r.homeDone then
  local yes,why=Home.ensure(s,ms,bb)
  if not yes then
   if why=='HOME_FACTION_NOT_READY' or why=='BUILDING_TOWN_UNAVAILABLE' then
    if r.homeWhy~=why then say(s,'WAIT_HOME',why);r.homeWhy=why end
    return false
   end
   return fail(s,r,'HOME_ASSIGN '..tostring(why))
  end
  r.homeDone=true
 end
 if s.cfg.role=='cat' then
  if not M.ensurePassive(lead) then return fail(s,r,'MARS_PASSIVE_UNAVAILABLE') end
  local services=rawget(_G,'KenshiShopPoliceServices')
  if services and services.restoreBarResident then
   local ok,why=services.restoreBarResident(s)
   if not ok then
    if r.barWhy~=why then say(s,'WAIT_HOME',why);r.barWhy=why end
    return false
   end
  end
 end
 if s.cfg.role~='undertaker' and s.cfg.role~='patrol' and not s.cfg.pet then
  local nodeOK,nodeWhy=Nodes.ensure(s,s.building)
  if not nodeOK then
   if r.nodeWhy~=nodeWhy then say(s,'WAIT_NODES',nodeWhy);r.nodeWhy=nodeWhy end
   return false
  end
 end
 if Live.call(bb,'getCurrentAIPackageName')~=label or (s.cfg.role=='patrol' and not r.installedLabel) then
  -- AI-only migration preserves approved stock, including saved care packages.
  local yes,err=pcall(bb.replaceAIPackage,bb,data)
  if not yes then return fail(s,r,'ASSIGN_FAILED '..tostring(err)) end
 end
 if Live.call(bb,'getCurrentAIPackageName')~=label then return fail(s,r,'PACKAGE_VERIFY_FAILED') end
 if r.installed then r.missionDrifts=(r.missionDrifts or 0)+1 end
 local bound,why=Service.bind(s,bb)
 if not bound then return fail(s,r,'SERVICE_ASSIGN '..tostring(why)) end
 if s.cfg.role=='undertaker' then
  local ready,reason=require('Core.Crematorium.Binding').bind(s,bb)
  if not ready then return fail(s,r,'FURNACE_ASSIGN '..tostring(reason)) end
 end
 if (s.cfg.role=='patrol' or s.cfg.towerPosts or s.cfg.role=='undertaker') and not r.restMigrated then
  local cleaned,err=pcall(clearOldRest,bb,s.cfg.role=='undertaker')
  if not cleaned then return fail(s,r,'OLD_REST_JOB '..tostring(err)) end
  r.restMigrated=true
 end
 if s.cfg.role=='dog' then
  local services=rawget(_G,'KenshiShopPoliceServices')
  if services and services.bindChief then services.bindChief(s,bb)end
 end
 local awake,err=Activate.ensure(r,ms)
 if not awake then return fail(s,r,'NATIVE_ACTIVATION '..tostring(err)) end
 if s.cfg.role=='patrol' then r.tries=0 end
 r.done=true;r.installed=true;r.installedLabel=label
 local priorities=s.cfg.role=='undertaker' and 'urgent=3 furnace_job=native'
  or (s.cfg.role=='cat' and 'passive=true')
  or (s.cfg.role=='dog' and 'urgent=3 work=2')
  or 'urgent=3 work=1'
 say(s,'READY','package='..id..' label='..label..' service='..tostring(Origin.id(s.building:getTown()))..' '..priorities..' gameplay=UNVERIFIED')
 return true
end
function M.status(s)
 local r=s.work
 local status=not r and 'PENDING' or (r.done and 'PACKAGE_READY' or ((r.tries>=3 or r.driftLimit) and 'FAILED' or 'WAIT_SAFE'))
 local own=Live.call(s.platoon,'getOwnerships')
 local ap=Live.call(s.platoon,'getActivePlatoon')
 local bb=Live.call(Live.call(ap,'getSquadLeader'),'getBlackboard')
 return status..' origin='..tostring(Origin.id(Origin.field(own,'_homeTown')))
  ..' service='..tostring(Origin.id(Live.call(s.building,'getTown')))
  ..' mission='..tostring(Origin.handleID(Live.call(bb,'getMissionTown',false)))
end
return M
