-- A corpse furnace is a workplace, not a dwelling. Native home assignment
-- may reject it. Use a verified platoon + furnace mission/job target instead.
local O=require('Core.NPC.OriginTown')
local Live=require('Core.NPC.LiveState')
local M={}
local claims={}
local TEMPLATE='11601-KenshiShop.mod'
local FACTION='400-KenshiShop.mod'
local BUILDING='106-KenshiShop.mod'
local function faction(o)return O.field(O.call(O.call(o,'getFaction'),'getData'),'stringID')end
local function sid(o)return O.field(O.call(o,'getGameData'),'stringID')end
local function pid(p)return O.call(p,'getPlatoonStringID')end
local function template(p)return O.field(O.field(p,'squadTemplate'),'stringID')end
function M.reset()claims={}end
function M.furnace(b)
 if sid(b)~=BUILDING or O.call(b,'isValid')~=true or O.call(b,'isDestroyed')~=false or O.call(b,'isPhysical')~=true then return nil end
 local f=O.call(b,'getUseableStuff')
 if O.call(f,'getSpecialFunction')==11 and O.call(f,'getDefaultTask')==136 and O.id(f) then return f end
end
function M.matches(p,b)
 return template(p)==TEMPLATE and faction(p)==FACTION and O.id(b)~=nil and sid(b)==BUILDING
end
local function targets(p,c)
 local result={}
 local function add(h)local k=O.handleID(h);if k then result[k]=h end end
 add(O.field(O.call(p,'getOwnerships'),'_homeBuilding'))
 add(O.field(O.call(c,'getOwnerships'),'_homeBuilding'))
 for _,bb in ipairs({O.call(p,'getBlackboard') or false,O.call(c,'getBlackboard') or false})do
  add(O.field(O.call(bb,'getCurrentPackage'),'missionTarget'))
 end
 local orders=O.call(c,'getOrdersReciever')
 local n=O.call(orders,'getPermajobCount')
 if type(n)=='number' and n>=0 and n<=32 then
  for i=0,n-1 do
   local j=O.call(orders,'getPermajobData',i)
   if O.call(j,'key')==137 then add(O.field(j,'subject')) end
  end
 end
 return result
end
function M.find(b,cfg)
 local key=O.id(b);local furnace=M.furnace(b);local target=O.id(furnace)
 if not key or not target then return nil,'FURNACE_NOT_READY' end
 local w=Live.readyWorld()
 if not w then return nil,'WORLD_LOADING' end
 local f=O.call(O.field(w,'factionMgr'),'getFactionByStringID',FACTION)
 if not f then return nil,'FACTION_UNAVAILABLE' end
 local found,seen={},{}
 local unresolved=false
 local town=O.id(O.call(b,'getTown'));local bp=O.call(b,'getPosition')
 for _,method in ipairs({'getActivePlatoons','getUnloadedPlatoons'})do
  local list=O.call(f,method)
  if not list then return nil,'FACTION_ROSTER_INCOMPLETE' end
  local ok,n=pcall(function()return #list end)
  if not ok or n>250 then return nil,'FACTION_ROSTER_UNREADABLE' end
  for i=1,n do
   local p=list[i]
   if not p or not template(p) then return nil,'PLATOON_ENTRY_UNAVAILABLE' end
   if template(p)==TEMPLATE then
    local id=pid(p)
    if not id or faction(p)~=FACTION then return nil,'UNDERTAKER_ID_UNVERIFIED' end
    if not seen[id] then
     seen[id]=true
     if O.field(p,'isDead')~=true then
      local c=O.call(O.call(p,'getActivePlatoon'),'getSquadLeader')
      local refs=targets(p,c)
      local rank
      if (not claims[id] or claims[id]==key) and (refs[key] or refs[target] or claims[id]==key) then rank=2
      elseif not claims[id] then
       local elsewhere=false
       for _,h in pairs(refs)do
        local other=O.call(h,'getBuilding')
        if other and sid(other)==BUILDING and O.id(other)~=key then elsewhere=true end
       end
       if not elsewhere then
       local pos=O.call(c,'getPosition')
       local ct=O.id(O.call(c,'getCurrentTownLocation'))
       -- Legacy unbound worker: recover only a visible matching character
       -- close to this furnace in this town. Never infer from template alone.
       if c and sid(c)=='11600-KenshiShop.mod' and O.call(c,'isValid')==true and O.call(c,'isDead')==false
        and town and ct==town and pos and bp and type(pos.x)=='number' and type(pos.z)=='number'
        and (pos.x-bp.x)^2+(pos.z-bp.z)^2<=170^2 then rank=1
       else unresolved=true end
       end
      end
      if rank then found[#found+1]={p=p,id=id,rank=rank} end
     end
    end
   end
  end
 end
 local best,ambiguous
 for _,row in ipairs(found)do
  if not best or row.rank>best.rank then best=row;ambiguous=false
  elseif row.rank==best.rank then ambiguous=true end
 end
 if ambiguous then return nil,'AMBIGUOUS_EXISTING_SQUADS undertaker' end
 if best and (best.rank==2 or not unresolved) then
  claims[best.id]=key
  return best.p,'EXISTING_SQUAD '..best.id..' furnace_binding_rank='..best.rank
 end
 if best or unresolved then return nil,'UNBOUND_UNDERTAKER_PRESENT_NO_SPAWN' end
 return false,'NO_MATCHING_SAVED_SQUAD'
end
function M.claim(p,b)
 if not M.matches(p,b) then return false end
 local id,key=pid(p),O.id(b)
 if not id or (claims[id] and claims[id]~=key) then return false end
 for other,building in pairs(claims)do if other~=id and building==key then return false end end
 claims[id]=key;return true
end
function M.attested(s)
 return M.matches(s.platoon,s.building) and claims[pid(s.platoon)]==s.key and M.furnace(s.building)~=nil
end
function M.bind(s,bb)
 if not M.attested(s) or faction(s.building)~=FACTION then return false,'FURNACE_BINDING_UNVERIFIED' end
 local ok,err=pcall(function()
  local package=assert(bb:getCurrentPackage(),'PACKAGE_UNAVAILABLE')
  package.missionTarget=s.building:getHandle()
  assert(O.handleID(O.field(package,'missionTarget'))==s.key,'FURNACE_MISSION_NOT_APPLIED')
 end)
 return ok,ok and nil or tostring(err)
end
function M.verify(s,bb)
 return M.attested(s) and faction(s.building)==FACTION
  and O.handleID(O.field(O.call(bb,'getCurrentPackage'),'missionTarget'))==s.key
end
return M
