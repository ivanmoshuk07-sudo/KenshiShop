-- Confirmed native deaths only. Save records contain IDs and scalar metadata;
-- copied home building handles stay in this session-local cache.
local Config=require('Core.Police.Services.Config')
local Store=require('Core.Police.Services.Store')
local Transport=require('Core.NPC.Transport')
local Log=require('Diagnostics')
local M={}
local skipLogged={}
local LIMIT=12000
local buildings={}
local function field(o,k)
 local ok,v=pcall(function()return o and o[k]end)
 if ok then return v end
end
local function call(o,k,...)
 local fn=field(o,k)
 if type(fn)~='function' then return nil,false end
 local ok,v=pcall(fn,o,...)
 if ok then return v,true end
 return nil,false
end
local function text(v)return type(v)=='string' and v~='' and v or nil end
local function handleID(h)
 if call(h,'isNull')==true then return nil end
 return text(call(h,'toString'))
end
local function id(o)return handleID(call(o,'getHandle'))end
local function dataID(d)return text(field(d,'stringID'))end
local function factionID(o)return dataID(call(call(o,'getFaction'),'getData'))end
local function world()
 local fn=rawget(_G,'getGameWorld')
 if type(fn)~='function' then return nil end
 local ok,w=pcall(fn);return ok and w or nil
end
local function platoonID(p)return text(call(p,'getPlatoonStringID'))end
local function platoon(c)
 -- Character.getPlatoon returns ActivePlatoon, whose me is the saved Platoon.
 local ap=call(c,'getPlatoon')
 return field(ap,'me') or (platoonID(ap) and ap or nil)
end
local function lists(w,strict)
 local faction=call(field(w,'factionMgr'),'getFactionByStringID',Config.faction)
 if not faction then return {},false,'FACTION_UNAVAILABLE' end
 local out,complete={},true
 for _,method in ipairs({'getActivePlatoons','getUnloadedPlatoons'})do
  local list,ok=call(faction,method)
  if ok and list then
   local success,values=pcall(function()
    local n=#list;assert(n>=0 and n%1==0 and n<=LIMIT,'PLATOON_SCAN_LIMIT')
    local copy={}
    for i=1,n do
     local p=list[i]
     if strict then assert(p,'NATIVE_PLATOON_ENTRY_UNAVAILABLE') end
     if p then copy[#copy+1]=p end
    end
    return copy
   end)
   if success then out[#out+1]=values else complete=false end
  else complete=false end
 end
 if complete then return out,true end
 return out,false,'FACTION_ROSTER_UNAVAILABLE'
end
local function homeHandle(p,c)
 local h=field(call(p,'getOwnerships'),'_homeBuilding')
 if handleID(h) then return h end
 h=field(call(c,'getOwnerships'),'_homeBuilding')
 if handleID(h) then return h end
end
local function rememberBuilding(o,key)
 local h=call(o,'getHandle')
 if handleID(h)==key then buildings[key]=h end
end
local function seedHandle(w)
 -- There is no Lua hand constructor. getHandle and _homeBuilding return
 -- owned value copies in KenshiLua; fromString may safely mutate a fresh copy.
 local grouped=lists(w)
 for _,list in ipairs(grouped)do for _,p in ipairs(list)do
  local h=call(p,'getHandle')
  if handleID(h) then return h end
  h=homeHandle(p)
  if handleID(h) then return h end
 end end
 local set=field(w,'charUpdateListMain')
 if set then
  local ok,h=pcall(function()
   local n=0
   for c in pairs(set)do
    n=n+1;if n>LIMIT then break end
    local candidate=call(c,'getHandle')
    if handleID(candidate) then return candidate end
   end
  end)
  if ok then return h end
 end
end
function M.building(key)
 key=text(key);if not key then return nil end
 local function current(h)
  local o=call(h,'getBuilding')
  if o and call(o,'isValid')==true and id(o)==key then return o end
 end
 local found=current(buildings[key]);if found then return found end
 local h=seedHandle(world())
 if h then
  local _,ok=call(h,'fromString',key)
  if ok and handleID(h)==key then
   buildings[key]=h;return current(h)
  end
 end
end
function M.reset()
 buildings={}
 -- A save can change at the same game minute; time gating must not retain
 -- handles from the preceding world while service controllers are absent.
 if type(Transport.resetMembers)=='function' then Transport.resetMembers()end
end
function M.platoons(strict)
 local w=world()
 if not w then return {},false,'WORLD_UNAVAILABLE' end
 return lists(w,strict)
end
-- The factory is synchronous. A complete census of active and unloaded
-- platoons lets the caller compare identity sets around a null result.
function M.catPlatoons()
 local grouped,complete,why=M.platoons(true)
 if not complete then return nil,why end
 local cats={}
 for _,list in ipairs(grouped)do
  for _,p in ipairs(list)do
   local template=dataID(field(p,'squadTemplate'))
   if not template then return nil,'CAT_CENSUS_TEMPLATE_UNAVAILABLE' end
   if template==Config.cat then
    local pid=platoonID(p)
    if not pid or factionID(p)~=Config.faction then return nil,'CAT_CENSUS_ID_UNAVAILABLE' end
    cats[pid]=cats[pid] or p
   end
  end
 end
 return cats
end
function M.matchCat(order,cats)
 local meta=order.metadata
 local before=type(meta.spawnBefore)=='table' and meta.spawnBefore
 local candidate,sawNew
 for pid,p in pairs(cats)do
  if not before or not before[pid] then
   sawNew=true
   if not Store.get().patrols[pid] and not Store.retiredPlatoon(pid) and field(p,'isDead')~=true then
    local home=handleID(homeHandle(p))
    local target=handleID(field(call(call(p,'getBlackboard'),'getCurrentPackage'),'missionTarget'))
    local matching
    if meta.spawnHandle then matching=id(p)==meta.spawnHandle and (not home or home==meta.building)
    else matching=home==meta.building or (not home and target==meta.building) end
    if matching then
     if candidate then return nil,'CAT_ALLOCATION_AMBIGUOUS' end
     candidate=p
    end
   end
  end
 end
 if candidate then return candidate end
 if before and not sawNew then
  for pid in pairs(before)do if not cats[pid] then return nil,'CAT_CENSUS_CHANGED' end end
  return nil,'CAT_SPAWN_ABSENT'
 end
 return nil,'CAT_ALLOCATION_UNVERIFIED'
end
function M.hiredInTown(townID,petTemplate,buildingID)
 local grouped,complete,why=M.platoons()
 if not complete then return nil,why end
 local seen,patrols={},{}
 for _,list in ipairs(grouped)do
  for _,p in ipairs(list)do
   local template=dataID(field(p,'squadTemplate'))
   if (petTemplate and template==petTemplate) or (not petTemplate and (template==Config.hired or template==Config.hiredGuard)) then
    local pid=platoonID(p)
    if not pid or factionID(p)~=Config.faction then return nil,'HIRED_NATIVE_ID_UNVERIFIED' end
    if not seen[pid] and not Store.retiredPlatoon(pid) and field(p,'isDead')~=true then
     seen[pid]=true
     local house=homeHandle(p)
     local key=handleID(house)
     local building=call(house,'getBuilding')
     local town=id(call(building,'getTown'))
     local recorded=Store.get().patrols[pid]
     -- 1.1.3: a squad whose home cannot be tied to a town is not counted for
     -- this town; it used to refuse every order in every town.
     if not town and (not buildingID or not key or key==buildingID)
      and not (key and recorded and recorded.building==key) then
      if not skipLogged[pid] then
       skipLogged[pid]=true
       Log.console('KS_ORDER kind=census step=SKIP result=HOME_UNVERIFIED reason=pid='..tostring(pid))
      end
     end
     if town==townID and (not buildingID or key==buildingID) then
      local expected=template==Config.cat and Config.bar or Config.tower
      if not key or call(building,'isValid')~=true or id(building)~=key
       or dataID(call(building,'getGameData'))~=expected or Store.retiredBuilding(key) then
       return nil,'HIRED_NATIVE_TOWER_UNVERIFIED'
      end
      rememberBuilding(building,key)
      patrols[#patrols+1]={pid=pid,building=key,town=townID,template=template}
     end
    end
   end
  end
 end
 table.sort(patrols,function(a,b)
  local first,second=tonumber(a.pid:match('_(%d+)$')),tonumber(b.pid:match('_(%d+)$'))
  if first~=second then return (first or math.huge)<(second or math.huge) end
  return a.pid<b.pid
 end)
 return patrols
end
function M.findPlatoon(pid)
 pid=text(pid);if not pid then return nil,'PLATOON_ID_UNAVAILABLE' end
 local w=world();if not w then return nil,'WORLD_UNAVAILABLE' end
 local grouped,complete,reason=lists(w)
 for _,list in ipairs(grouped)do for _,p in ipairs(list)do
  if platoonID(p)==pid then return p end
 end end
 return nil,complete and 'TRUE_NOT_FOUND' or reason
end
function M.config(p)
 local template=dataID(field(p,'squadTemplate'))
 local cfg=Config.copy(template)
 if cfg and cfg.serviceHired then
  local pid=platoonID(p)
  local saved=pid and Store.get().patrols[pid]
  if not cfg.pet and saved and type(saved.number)=='number' then cfg=Config.forHire(saved.number,template) end
  cfg.existingID=pid
  if cfg.role=='patrol' and saved and type(saved.base)=='number' then cfg.streetSlotBase=saved.base end
 end
 return cfg
end
local function guardSlot(name)
 if type(name)~='string' then return nil end
 local floor=tonumber(name:match('^KS: Охрана %((%d+) этаж%)$'))
 if floor==1 or floor==2 then return floor end
end
local function leaderID(p)
 local ap=call(p,'getActivePlatoon')
 return id(call(ap,'getSquadLeader')) or handleID(field(p,'squadleader'))
end
function M.observe(s,ms)
 if not Store.evacuationReady() then return false,'STORE_NOT_READY' end
 if type(s)~='table' or type(ms)~='table' then return false,'ROSTER_ARGUMENTS_INVALID' end
 local cfg=s.cfg
 if not cfg or not Config.copy(cfg.template) or factionID(s.platoon)~=Config.faction then return false,'FOREIGN_PLATOON' end
 local pid=platoonID(s.platoon)
 local b=s.building
 local key=id(b)
 local town=id(call(b,'getTown'))
 if not pid or not key or not town or (s.key and s.key~=key) then return false,'ROSTER_HOME_UNAVAILABLE' end
 if Store.retiredBuilding(key) or Store.retiredPlatoon(pid) then return false,'ROSTER_RETIRED' end
 rememberBuilding(b,key)
 local roster=Store.get().roster
 local ordered,seen,used={},{},{}
 for _,m in ipairs(ms)do
  local member=id(m.char)
  if member and not seen[member] then
   seen[member]=true;ordered[#ordered+1]={key=member,char=m.char}
   local old=roster[member]
   local slot=cfg.role=='guard' and not cfg.towerPosts and guardSlot(call(m.char,'getName')) or nil
   slot=slot or (type(old)=='table' and old.slot)
   if type(slot)=='number' then used[slot]=true end
  end
 end
 table.sort(ordered,function(a,b)return a.key<b.key end)
 local lead=leaderID(s.platoon)
 for _,m in ipairs(ordered)do
  local row=roster[m.key]
  if type(row)~='table' then row={id=m.key,dead=false};roster[m.key]=row end
  local name=text(call(m.char,'getName'))
  local slot=cfg.role=='guard' and not cfg.towerPosts and guardSlot(name) or nil
  slot=slot or row.slot
  if type(slot)~='number' then slot=1;while used[slot]do slot=slot+1 end;used[slot]=true end
  row.id=m.key;row.pid=pid;row.building=key;row.town=town;row.squadTemplate=cfg.template;row.slot=slot
  row.charTemplate=dataID(call(m.char,'getGameData')) or row.charTemplate
  row.race=dataID(field(call(m.char,'getRace'),'data')) or row.race
  row.name=name or row.name
  if cfg.role=='guard' then row.floor=cfg.towerPosts and 0 or slot-1 end
  if lead then row.leader=lead==m.key end
  -- Observation never revives an already confirmed death or clears receipts.
  if call(m.char,'isDead')==true then row.dead=true end
 end
 return true,#ordered
end
function M.death(c)
 if not Store.evacuationReady() then return false,'STORE_NOT_READY' end
 if factionID(c)~=Config.faction then return false,'FOREIGN_CHARACTER' end
 if call(c,'isDead')~=true then return false,'DEATH_UNCONFIRMED' end
 local key=id(c);if not key then return false,'CHARACTER_ID_UNAVAILABLE' end
 local row=Store.get().roster[key]
 local p=platoon(c)
 if Store.retiredPlatoon(platoonID(p)) or (row and Store.retiredBuilding(row.building)) then return false,'ROSTER_RETIRED' end
 if type(row)~='table' then
  local cfg=M.config(p)
  if not cfg or factionID(p)~=Config.faction then return false,'FOREIGN_CHARACTER' end
  local h=homeHandle(p,c)
  local home=handleID(h)
  local b=call(h,'getBuilding') or (home and M.building(home))
  if not b then return false,'ROSTER_HOME_UNAVAILABLE' end
  local ok,why=M.observe({cfg=cfg,platoon=p,building=b,key=home},{ {char=c,key=key} })
  if not ok then return false,why end
  row=Store.get().roster[key]
 end
 -- The death event can arrive just after duty assigns a persistent floor
 -- name or a native race change, before the next controller observation.
 row.charTemplate=dataID(call(c,'getGameData')) or row.charTemplate
 row.race=dataID(field(call(c,'getRace'),'data')) or row.race
 row.name=text(call(c,'getName')) or row.name
 local cfg=M.config(p) or Config.copy(row.squadTemplate)
 local slot=cfg and cfg.role=='guard' and not cfg.towerPosts and guardSlot(row.name)
 if slot then row.slot=slot;row.floor=slot-1 end
 row.dead=true
 return true,row
end
function M.scan(fresh,requestedTown,expectedShops)
 if not Store.evacuationReady() then return false,'STORE_NOT_READY' end
 local w=world();if not w then return false,'WORLD_UNAVAILABLE' end
 local grouped,complete,reason=lists(w)
 local seen,count,unverified={},0,false
 local present,matchedTown,covered={},false,{}
 for _,list in ipairs(grouped)do for _,p in ipairs(list)do
  local pid=platoonID(p)
  if pid and not seen[pid] then
   seen[pid]=true
   local cfg=M.config(p)
   if cfg and factionID(p)==Config.faction and not Store.retiredPlatoon(pid) then
    local h=homeHandle(p)
    local key=handleID(h)
    if key and not Store.retiredBuilding(key) then
     -- Ownerships returns a copied hand, including for unloaded platoons.
     buildings[key]=h
     local b=call(h,'getBuilding')
     local sameTown=requestedTown and id(call(b,'getTown'))==requestedTown
     if sameTown then matchedTown=true end
     if b and (not requestedTown or sameTown) and call(p,'getActivePlatoon') then
      -- One fresh global membership pass covers every platoon in this scan;
      -- subsequent consumers share it instead of rewalking all loaded NPCs.
      local ok,ms=pcall(Transport.members,w,p,cfg.count,fresh==true)
      if ok and ms then
       fresh=false
       local observed,n=M.observe({cfg=cfg,platoon=p,building=b,key=key},ms)
       if observed then count=count+n end
       if sameTown then
        local alive=0
        for _,m in ipairs(ms)do
         if call(m.char,'isDead')==false then
          alive=alive+1;local member=id(m.char);if member then present[member]=true end
         end
        end
        if alive~=cfg.count then unverified=true end
        covered[key]=covered[key] or {};covered[key][cfg.template]=true
       end
      elseif sameTown then unverified=true
      end
     elseif sameTown then unverified=true
     end
    end
   end
  end
 end end
 local parade=field(w,'deathParade')
 if parade then
  local ok=pcall(function()
   local n=0
   for _,c in pairs(parade)do
    n=n+1;if n>LIMIT then error('CORPSE_SCAN_LIMIT')end
    if call(c,'isDead')==true then M.death(c)end
   end
  end)
  if not ok then return false,'CORPSE_ROSTER_UNAVAILABLE' end
 end
 if requestedTown then
  if unverified or not matchedTown then return false,'TOWN_ROSTER_PARTIAL' end
  for building,shop in pairs(expectedShops or {})do
   for template,cfg in pairs(Config.templates)do
    if cfg.shop==shop and not cfg.serviceHired and not (covered[building] and covered[building][template]) then
     return false,'TOWN_ROSTER_PARTIAL'
    end
   end
  end
  for member,row in pairs(Store.get().roster)do
   if row.town==requestedTown and row.dead==false and not present[member] then
    return false,'TOWN_ROSTER_PARTIAL'
   end
  end
 end
 return complete,complete and count or reason
end
return M
