-- Native FCS retreat sends squads to their own hometown, including while
-- unloaded. Lua detaches the service home and verifies departure.
local Config=require('Core.Police.Services.Config')
local Roster=require('Core.Police.Services.Roster')
local Store=require('Core.Police.Services.Store')
local Live=require('Core.NPC.LiveState')
local Origin=require('Core.NPC.OriginTown')
local Transport=require('Core.NPC.Transport')
local Activate=require('Core.NPC.NativeActivation')
local Posts=require('Core.NPC.PostJobs')
local Despawn=require('Core.Police.Services.Despawn')
local Log=require('Diagnostics')

local M={}
local RETREAT='11303-KenshiShop.mod'
local CHECK_MINUTES=5
local MISSING_MINUTES=10
local REMAINING_MINUTES=120

local function dataID(data)return Origin.field(data,'stringID')end
local function factionID(p)return dataID(Live.call(Live.call(p,'getFaction'),'getData'))end
local function template(p)return dataID(Origin.field(p,'squadTemplate'))end
local function home(p)return Origin.field(Live.call(p,'getOwnerships'),'_homeBuilding')end
local function pid(p)return Live.call(p,'getPlatoonStringID')end
-- 1.1.5: the undertaker has no native home building (the game does not accept
-- the crematorium as a home, see Core/Crematorium/Binding.lua); his service
-- building is the mission target of his package. Every other squad: home only.
local function serviceKey(p,cfg)
 local key=Origin.handleID(home(p))
 if key or not cfg or cfg.role~='undertaker' then return key,key and 'HOME' or 'NONE' end
 local package=Live.call(Live.call(p,'getBlackboard'),'getCurrentPackage')
 local target=Origin.handleID(Origin.field(package,'missionTarget'))
 return target,target and 'MISSION_TARGET' or 'NONE'
end
local function retreatData(world)
 return Live.call(Origin.field(world,'gamedata'),'getData',RETREAT,72)
end

-- Platoon.isDead is not used: in game it was true for squads whose members
-- were alive and working (engineering trader at its post, Joe, Mars), so
-- those squads were skipped and stayed in town. A squad is dead only when it
-- is loaded and every member is dead; an unloaded squad counts as alive.
local function allDead(ms)
 if type(ms)~='table' or #ms==0 then return false end
 for _,m in ipairs(ms)do
  if Live.call(m.char,'isDead')~=true then return false end
 end
 return true
end
local function membersDead(w,p)
 if not Live.call(p,'getActivePlatoon') then return false end
 local ms=Transport.members(w,p,nil)
 return allDead(ms)
end

local function serviceTown(ctx)
 local town=ctx.townObject or Live.call(ctx.building,'getTown')
 if Origin.id(town)==ctx.town and Live.call(town,'isValid')==true
   and Live.call(Live.call(town,'getFaction'),'isThePlayer')==true then return town end
end

function M.plan(ctx,buildings)
 if not serviceTown(ctx) then return nil,'EVACUATION_TOWN_UNAVAILABLE' end
 if not retreatData(getGameWorld()) then return nil,'NATIVE_RETREAT_PACKAGE_UNAVAILABLE' end
 local groups,complete,why=Roster.platoons()
 if not complete then return nil,why end
 local w=getGameWorld()
 local squads,known={},{}
 local saved=Store.get()
 for _,row in pairs(saved.roster)do
  if row.town==ctx.town and row.pid and buildings[row.building] and not row.dead then known[row.pid]=true end
 end
 for id,row in pairs(saved.patrols)do
  if row.town==ctx.town and buildings[row.building] then known[id]=true end
 end
 for _,group in ipairs(groups)do
  for _,p in ipairs(group)do
   local sid=template(p)
   local key,source=serviceKey(p,Config.templates[sid])
   local id=pid(p)
   if source=='MISSION_TARGET' then
    Log.console('EVACUATION_UNDERTAKER_SCOPE pid='..tostring(id)..' building='..tostring(key)
     ..' in_scope='..tostring(buildings[key]==true)..' source=MISSION_TARGET')
   end
   if buildings[key] and Config.templates[sid] then
    if factionID(p)~=Config.faction or type(id)~='string' or id=='' then
     return nil,'EVACUATION_PLATOON_UNVERIFIED'
    end
    if not membersDead(w,p) and not Origin.npc(Origin.field(Live.call(p,'getOwnerships'),'_homeTown')) then
     return nil,'EVACUATION_NATIVE_HOMETOWN_UNAVAILABLE '..id
    end
    squads[id]={building=key,template=sid,handle=Origin.id(p)}
   elseif Config.templates[sid] and factionID(p)==Config.faction and not membersDead(w,p) then
    local nativeTown=Origin.id(Origin.field(Live.call(p,'getBlackboard'),'targetTown'))
    if nativeTown==ctx.town or (known[id] and not key) then
     return nil,'EVACUATION_SERVICE_HOME_LOADING '..tostring(id)
    end
   end
  end
 end
 local chiefPlatoon=Origin.field(Live.call(ctx.chief,'getPlatoon'),'me')
 local chief=squads[pid(chiefPlatoon)]
 if not chief or chief.building~=ctx.key or Config.templates[chief.template].role~='chief' then
  return nil,'EVACUATION_CHIEF_PLATOON_UNVERIFIED'
 end
 return squads
end

-- READ-ONLY diagnostic for KS.evacPlan(). Mirrors the selection rules of
-- M.plan for every KenshiShop-faction platoon and reports why each squad is
-- included, skipped or blocking. It never writes engine state.
function M.inspect(ctx,buildings)
 local lines={}
 local function add(text)lines[#lines+1]=text end
 buildings=buildings or {}
 local w=getGameWorld()
 add('town='..tostring(ctx.town)..' anchor='..tostring(ctx.key)
  ..' service_town='..tostring(serviceTown(ctx)~=nil)..' retreat_package='..tostring(retreatData(w)~=nil))
 local list={}
 for k in pairs(buildings)do list[#list+1]=k end
 table.sort(list)
 add('scope_buildings='..#list..' '..table.concat(list,','))
 local groups,complete,why=Roster.platoons()
 add('roster_complete='..tostring(complete)..' reason='..tostring(why or 'NONE'))
 local saved=Store.get()
 local known={}
 for _,row in pairs(saved.roster or {})do
  if row.town==ctx.town and row.pid and buildings[row.building] and not row.dead then known[row.pid]='roster' end
 end
 for pidKey,row in pairs(saved.patrols or {})do
  if row.town==ctx.town and buildings[row.building] then known[pidKey]='patrol' end
 end
 local counts={INCLUDE=0,SKIP=0,BLOCK=0,OTHER=0}
 for index,group in ipairs(groups or {})do
  for _,p in ipairs(group)do
   local id=pid(p)
   local sid=template(p)
   local cfg=Config.templates[sid]
   local key,source=serviceKey(p,cfg)
   local faction=factionID(p)
   local flagDead=Origin.field(p,'isDead')==true
   local dead=membersDead(w,p)
   local own=Live.call(p,'getOwnerships')
   local homeTown=Origin.field(own,'_homeTown')
   local nativeTown=Origin.id(Origin.field(Live.call(p,'getBlackboard'),'targetTown'))
   local memberHomes,memberNote={},'unloaded'
   if index==1 then
    local ms,err=Transport.members(w,p,cfg and cfg.count or 1)
    if ms then
     memberNote=tostring(#ms)
     local seen={}
     for _,m in ipairs(ms)do
      local mh=Origin.handleID(Origin.field(Live.call(m.char,'getOwnerships'),'_homeBuilding')) or 'nil'
      if not seen[mh] then seen[mh]=true;memberHomes[#memberHomes+1]=mh..(buildings[mh] and '(scope)' or '') end
     end
    else memberNote='ERR:'..tostring(err) end
   end
   local decision
   if buildings[key] and cfg then
    if faction~=Config.faction or type(id)~='string' or id=='' then decision='BLOCK EVACUATION_PLATOON_UNVERIFIED'
    elseif not dead and not Origin.npc(homeTown) then decision='BLOCK EVACUATION_NATIVE_HOMETOWN_UNAVAILABLE'
    else decision='INCLUDE' end
   elseif cfg and faction==Config.faction and not dead then
    if nativeTown==ctx.town or (known[id] and not key) then decision='BLOCK EVACUATION_SERVICE_HOME_LOADING'
    elseif not key then decision='SKIP HOME_BUILDING_NULL'
    else decision='SKIP HOME_OUTSIDE_SCOPE' end
   elseif not cfg then decision='OTHER TEMPLATE_NOT_KENSHISHOP_SERVICE'
   else decision='OTHER DEAD_OR_FOREIGN' end
   local head=decision:match('^%u+')
   counts[head]=(counts[head] or 0)+1
   add(decision..' pid='..tostring(id)..' list='..(index==1 and 'active' or 'unloaded')
    ..' template='..tostring(sid)..' role='..tostring(cfg and (cfg.shop..'/'..cfg.role) or 'nil')
    ..' faction='..tostring(faction)..' dead='..tostring(dead)..' platoon_flag_dead='..tostring(flagDead)
    ..' home='..tostring(key)..' home_source='..tostring(source)..' home_in_scope='..tostring(buildings[key]==true)
    ..' home_town='..tostring(Origin.id(homeTown))..' home_town_npc='..tostring(Origin.npc(homeTown))
    ..' target_town='..tostring(nativeTown)..' known='..tostring(known[id] or 'no')
    ..' members='..memberNote..' member_homes='..(#memberHomes>0 and table.concat(memberHomes,',') or '-'))
  end
 end
 local squads,planWhy=M.plan(ctx,buildings)
 local planned=0
 for _ in pairs(squads or {})do planned=planned+1 end
 add('summary include='..counts.INCLUDE..' skip='..counts.SKIP..' block='..counts.BLOCK..' other='..counts.OTHER
  ..' plan_result='..(squads and ('OK squads='..planned) or ('FAIL '..tostring(planWhy))))
 return lines
end

local function members(w,p,cfg)
 local ap=Live.call(p,'getActivePlatoon')
 if not ap then return nil end
 local count=Live.call(ap,'getSquadSize')
 local list,why=Transport.members(w,p,cfg.count)
 if not list or #list~=count then return nil,why or 'EVACUATION_ACTIVE_ROSTER_INCOMPLETE' end
 for _,m in ipairs(list)do
  if factionID(m.char)~=Config.faction or Live.call(m.char,'isPlayerCharacter')~=false then
   return nil,'EVACUATION_MEMBER_FACTION_CHANGED'
  end
 end
 return list
end

-- Body-state reads (isDown, isUnconcious, isCrippled) are not used here: on
-- KenshiShop's custom races they reported Mars as down while he stood and
-- worked, which held the whole departure. The native retreat order is safe
-- for a member who really is down; he leaves when he can walk. Being carried,
-- combat, fleeing and carrying a person still wait.
local function blocking(c)
 local carried=Live.call(c,'isBeingCarried')
 if carried==nil then return true,'UNKNOWN_isBeingCarried' end
 if carried then return true,'isBeingCarried' end
 local combat=Live.call(c,'isInCombatMode',true,true)
 if combat==nil then return true,'UNKNOWN_COMBAT' end
 if combat then return true,'COMBAT' end
 local fleeing=Live.call(c,'isFleeing')
 if fleeing==nil then return true,'UNKNOWN_FLEEING' end
 if fleeing then return true,'FLEEING' end
 local load=Live.call(c,'getCarryingObject')
 local empty=load and Live.call(load,'isNull')
 if empty==nil then return true,'UNKNOWN_CARRYING' end
 if not empty then return true,'CARRYING_PERSON' end
 return false
end

local function canDetach(ms)
 for _,m in ipairs(ms or {})do
  if Live.call(m.char,'isDead')~=true then
   local halted,why=blocking(m.char)
   if halted then return false,why end
   local orders=Live.call(m.char,'getOrdersReciever')
   if type(Live.call(orders,'hasOrders'))~='boolean' then return false,'EVACUATION_MEMBER_ORDERS_UNAVAILABLE' end
   local job=Live.call(Live.call(orders,'getCurrentGoal'),'key')
   if job==57 or job==58 or job==106 or job==148 then return false,'EVACUATION_MEMBER_HELPING_WOUNDED' end
  end
 end
 return true
end

local function outside(town,object)
 local pos=Live.call(object,'getPosition')
 return Transport.valid(pos) and (pos.x~=0 or pos.y~=0 or pos.z~=0)
  and Live.call(town,'withinBordersRange',pos,1.04)==false
end

local function clearHandle(owner,field,expected,write)
 local handle=assert(owner[field],'EVACUATION_HOME_HANDLE_UNAVAILABLE')
 if Origin.handleID(handle)==expected then
  handle:setNull() -- KenshiLua exposes a value copy, so write it back.
  if write then write(handle) else owner[field]=handle end
  assert(Live.call(owner[field],'isNull')==true,'EVACUATION_HOME_CLEAR_UNVERIFIED')
 end
end

local function packageID(package)return dataID(Origin.field(package,'packageData'))end

local function leave(w,town,p,row,state,unloaded)
 local cfg=Config.templates[row.template]
 if not cfg or template(p)~=row.template or factionID(p)~=Config.faction then
  return false,'EVACUATION_PLATOON_CHANGED'
 end
 local own=Live.call(p,'getOwnerships')
 local h=Origin.field(own,'_homeBuilding')
 local building=Origin.handleID(h)
 if not h or (building and building~=row.building) then return false,'EVACUATION_SERVICE_HOME_CHANGED' end
 local ms,why=members(w,p,cfg)
 if why or (not ms and not unloaded) then return false,why or 'EVACUATION_PLATOON_LOADING' end
 local dead=allDead(ms)
 local bb=Live.call(p,'getBlackboard')
 local package=Live.call(bb,'getCurrentPackage')
 local origin=Origin.field(own,'_homeTown')
 local originID=Origin.id(origin)
 local alreadyRetreating=packageID(package)==RETREAT
 local targetBound=alreadyRetreating and Origin.handleID(Origin.field(package,'missionTown'))==originID
   and Origin.id(Origin.field(bb,'targetTown'))==originID
 if not dead and not Origin.npc(origin) then return false,'EVACUATION_NATIVE_HOMETOWN_UNAVAILABLE' end
 if not dead and not alreadyRetreating then
  if Live.call(bb,'hasContractJob')~=false then return false,'EVACUATION_NATIVE_CONTRACT_ACTIVE' end
  local safe,reason=canDetach(ms)
  if not safe then return false,reason end
 end
 -- Do not keep reinstalling a package if the engine rejects or replaces it.
 -- Verification still runs, and a reload creates a fresh bounded attempt.
 if not dead and not alreadyRetreating and (state.attempts or 0)>=3 then
  return false,'EVACUATION_NATIVE_RETREAT_RETRY_LIMIT'
 end
 local ok,problem=pcall(function()
  local kind=assert(p:getSquadType(),'EVACUATION_SQUAD_TYPE_UNAVAILABLE')
  for _,m in ipairs(ms or {})do
   if Live.call(m.char,'isDead')~=true then
    if not alreadyRetreating then
     -- The confirmed evacuation supersedes any old delivery order to
     -- this exact NPC. Remove a tagged shift post, if one is present.
     local orders=m.char:getOrdersReciever()
     if orders:hasOrders() then
      orders:clearOrders()
      assert(not orders:hasOrders(),'EVACUATION_DELIVERY_ORDER_CLEAR_FAILED')
     end
     local _,post=Posts.find(m.char)
     if Posts.ours(post) then
      local cleared,reason=Posts.clear(m.char)
      assert(cleared,reason)
     end
    end
    local member=assert(m.char:getOwnerships(),'EVACUATION_MEMBER_OWNERSHIPS_UNAVAILABLE')
    local previous=Origin.id(member._homeTown)
    local broadcast=assert(m.char:getStateBroadcast(),'EVACUATION_MEMBER_STATE_UNAVAILABLE')
    clearHandle(broadcast,'homeBuilding',row.building)
    clearHandle(member,'_homeBuilding',row.building,function(empty)member:setHomeBuilding(empty,kind)end)
    assert(Origin.id(member._homeTown)==previous,'EVACUATION_MEMBER_HOMETOWN_CHANGED')
   end
  end
  clearHandle(own,'_homeBuilding',row.building,function(empty)own:setHomeBuilding(empty,kind)end)
  assert(Origin.id(own._homeTown)==originID,'EVACUATION_NATIVE_HOMETOWN_CHANGED')
  if p.canRefresh==true then p.canRefresh=false end
  if p.regenerates==true then p.regenerates=false end
  if dead then return end
  if not alreadyRetreating then
   local data=assert(retreatData(w),'NATIVE_RETREAT_PACKAGE_UNAVAILABLE')
   state.attempts=(state.attempts or 0)+1
   bb:replaceAIPackage(data)
   package=bb:getCurrentPackage()
   assert(packageID(package)==RETREAT,'EVACUATION_NATIVE_RETREAT_UNVERIFIED')
  end
  if not targetBound then
   package.missionTown=origin:getHandle()
   bb.targetTown=origin
   assert(Origin.handleID(package.missionTown)==originID and Origin.id(bb.targetTown)==originID,
    'EVACUATION_RETREAT_TARGET_UNVERIFIED')
   if ms then state.activation={} end
  end
  if ms and state.activation then
   local living={}
   for _,m in ipairs(ms)do if Live.call(m.char,'isDead')==false then living[#living+1]=m end end
   local active,reason=Activate.ensure(state.activation,living)
   assert(active,reason)
   state.activation=nil
  end
 end)
 if not ok then return false,tostring(problem) end
 if dead then return true end
 if not ms then return outside(town,p),'EVACUATION_UNLOADED_SQUAD_EN_ROUTE' end
 for _,m in ipairs(ms)do
  if Live.call(m.char,'isDead')~=true and not outside(town,m.char) then
   return false,'EVACUATION_SQUAD_EN_ROUTE'
  end
 end
 return true
end

function M.step(ctx,squads,progress,now)
 local town=serviceTown(ctx)
 if not town then return false,'EVACUATION_TOWN_UNAVAILABLE' end
 if progress.last and now>=progress.last and now-progress.last<CHECK_MINUTES then
  return false,progress.wait
 end
 progress.last=now
 progress.squads=progress.squads or {}
 local groups,complete,why=Roster.platoons()
 if not complete then progress.wait=why;return false,why end
 local targets={}
 for list,group in ipairs(groups)do
  for _,p in ipairs(group)do
   local id=pid(p)
   if squads[id] and not targets[id] then targets[id]={platoon=p,unloaded=list==2} end
  end
 end
 local world=getGameWorld()
 local waiting,pending=nil,0
 local reasons={}
 for id,row in pairs(squads)do
  local state=progress.squads[id] or {};progress.squads[id]=state
  local target=targets[id]
  if target and Despawn.touched(id) then
   -- The watcher removes members once they are outside; wait only for the
   -- ones still inside the town. The size-checked roster no longer applies.
   state.missingAt=nil
   local inside=false
   local ms=not target.unloaded and Transport.members(world,target.platoon,nil)
   for _,m in ipairs(type(ms)=='table' and ms or {})do
    if Live.call(m.char,'isDead')~=true and not outside(town,m.char) then inside=true;break end
   end
   if inside then pending=pending+1;reasons[#reasons+1]=tostring(id)..':EVACUATION_SQUAD_EN_ROUTE' end
  elseif target then
   state.missingAt=nil
   local done,reason=leave(world,town,target.platoon,row,state,target.unloaded)
   if not done then pending=pending+1;reasons[#reasons+1]=tostring(id)..':'..tostring(reason) end
  elseif Despawn.touched(id) then
   -- Removed by the watcher: gone for good, not a transient load gap.
   state.missingAt=nil
  else
   -- A transient empty roster at game load is not an evacuation result.
   if not state.missingAt or state.missingAt>now then state.missingAt=now end
   if now-state.missingAt<MISSING_MINUTES then pending=pending+1;reasons[#reasons+1]=tostring(id)..':EVACUATION_NATIVE_ROSTER_SETTLING' end
  end
 end
 -- Name every waiting squad, so the log shows who holds the departure.
 if #reasons>0 then table.sort(reasons);waiting=table.concat(reasons,' | ') end
 if pending==0 then
  -- Final census: a living KenshiShop service NPC outside the plan that still
  -- stands inside the town blocks completion. After REMAINING_MINUTES the
  -- departure completes anyway and names the squads, so it can never stall.
  local remaining={}
  for list,group in ipairs(groups)do
   for _,p in ipairs(group)do
    local id=pid(p)
    if list==1 and not squads[id] and Config.templates[template(p)] and factionID(p)==Config.faction then
     local ms=Transport.members(world,p,nil)
     for _,m in ipairs(type(ms)=='table' and ms or {})do
      if Live.call(m.char,'isDead')==false and not outside(town,m.char) then
       remaining[#remaining+1]=tostring(id);break
      end
     end
    end
   end
  end
  if #remaining>0 then
   table.sort(remaining)
   progress.remainingSince=progress.remainingSince or now
   local names=table.concat(remaining,',')
   if now-progress.remainingSince<REMAINING_MINUTES then
    progress.wait='EVACUATION_SQUAD_REMAINS '..names
    return false,progress.wait
   end
   progress.leftBehind=names
  end
 end
 progress.wait=waiting
 return pending==0,waiting
end

-- KS.expel(): re-send KenshiShop service squads that still stand inside a
-- player town, with the same native retreat as the departure. Buildings and
-- service records are not touched. Squads still serving an active shop are
-- skipped; a full departure for them is KS.leaveTown(). confirm=false only
-- lists what would happen.
function M.expel(town,townID,confirm)
 local lines={}
 local function add(text)lines[#lines+1]=text end
 local w=getGameWorld()
 if not retreatData(w) then return {'EXPEL_UNAVAILABLE NATIVE_RETREAT_PACKAGE_UNAVAILABLE'} end
 local groups,complete,why=Roster.platoons()
 if not complete then return {'EXPEL_UNAVAILABLE '..tostring(why)} end
 local counts={send=0,sent=0,outside=0,failed=0,skipped=0}
 for list,group in ipairs(groups)do
  for _,p in ipairs(group)do
   local sid=template(p)
   local cfg=Config.templates[sid]
   if list==1 and cfg and factionID(p)==Config.faction then
    local id=pid(p)
    local ms=Transport.members(w,p,nil)
    local inside=false
    for _,m in ipairs(type(ms)=='table' and ms or {})do
     if Live.call(m.char,'isDead')==false and not outside(town,m.char) then inside=true;break end
    end
    if inside then
     local h=home(p)
     local key=Origin.handleID(h)
     local building=key and Live.call(h,'getBuilding')
     local reason
     if Store.retiredPlatoon(id) then reason='DEPARTED_BEFORE'
     elseif not key then reason='NO_HOME'
     elseif Store.retiredBuilding(key) then reason='HOME_RETIRED'
     elseif Live.call(Live.call(building,'getFaction'),'isThePlayer')==true then reason='HOME_PLAYER_OWNED' end
     local head='pid='..tostring(id)..' role='..cfg.shop..'/'..cfg.role..' home='..tostring(key)
     if not reason then
      counts.skipped=counts.skipped+1
      add('SKIP ACTIVE_SERVICE '..head..' (full departure: KS.leaveTown)')
     elseif not confirm then
      counts.send=counts.send+1
      add('WOULD_SEND '..head..' why='..reason)
     else
      counts.send=counts.send+1
      local done,result=leave(w,town,p,{template=sid,building=key},{},false)
      local sent=done or result=='EVACUATION_SQUAD_EN_ROUTE'
      local retired,retireWhy=true,nil
      if sent and not Store.retiredPlatoon(id) then retired,retireWhy=Store.retirePlatoon(id) end
      local tail=sent and not retired and (' (not marked as departed: '..tostring(retireWhy)..'; it will walk home)') or ''
      if done then counts.outside=counts.outside+1;add('ALREADY_OUTSIDE '..head..tail)
      elseif sent then counts.sent=counts.sent+1;add('SENT '..head..tail)
      else counts.failed=counts.failed+1;add('FAILED '..head..' reason='..tostring(result))end
     end
    end
   end
  end
 end
 add('summary town='..tostring(townID)..' mode='..(confirm and 'SEND' or 'PREVIEW')
  ..' to_send='..counts.send..' sent='..counts.sent..' already_outside='..counts.outside
  ..' failed='..counts.failed..' skipped_active='..counts.skipped)
 return lines
end

return M
