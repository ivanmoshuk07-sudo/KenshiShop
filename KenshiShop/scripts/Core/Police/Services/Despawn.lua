-- Remove KenshiShop service NPC that have left a town, out in the open after
-- they walk past its borders. Same engine call as the City Builder and
-- KenshiCoop mods: GameWorld::destroy(character, false, reason).
--
-- Eligible: members of a departed (retired) service platoon that is loaded,
-- whose platoon has no home in an active building, standing outside every
-- player-owned town. Only handle strings are kept between checks; each
-- character is resolved again right before destroy, as KenshiCoop's
-- REPLICATION_PITFALLS (#15) requires. A fully removed platoon identity is
-- released, so a later squad reusing the same string ID is never touched.
-- A member still inside the town STUCK_MINUTES after its squad was first seen
-- there (path blocked, e.g. Mars standing where Kenshi logs "Edge path
-- impossible") is removed where it stands.
local Config=require('Core.Police.Services.Config')
local Store=require('Core.Police.Services.Store')
local Roster=require('Core.Police.Services.Roster')
local Transport=require('Core.NPC.Transport')
local Origin=require('Core.NPC.OriginTown')
local Live=require('Core.NPC.LiveState')
local Log=require('Diagnostics')

local M={}
local CHECK_FRAMES=120
local STUCK_MINUTES=60
local REASON='KenshiShop: left town'
local frames,touched,disabled=0,{},nil
local insideSince={}
-- KS.purge(true): every member of these platoons is removed wherever it
-- stands, even in a player town or at a working shop (session only; the
-- retired flag in the save covers squads that load later outside a town).
local purge={}
function M.purge(ids)
 for _,id in ipairs(ids)do if type(id)=='string' then purge[id]=true end end
end

local function report(text)Log.console('KS_DESPAWN '..text)end
local function dataID(d)return Origin.field(d,'stringID')end
local function pid(p)return Live.call(p,'getPlatoonStringID')end
local function factionID(o)return dataID(Live.call(Live.call(o,'getFaction'),'getData'))end

-- True when this pid had at least one member removed in this session.
function M.touched(id)return touched[id]==true end

local function insidePlayerTown(c)
 local town=Live.call(c,'getCurrentTownLocation')
 return town~=nil and Live.call(Live.call(town,'getFaction'),'isThePlayer')==true
end

local function activeHome(p)
 local key=Origin.handleID(Origin.field(Live.call(p,'getOwnerships'),'_homeBuilding'))
 return key~=nil and not Store.retiredBuilding(key),key
end

-- One pass. Returns the number of characters removed.
function M.scan()
 if disabled or not Store.evacuationReady() or not Store.hasRetiredPlatoons() then return 0 end
 local w=Live.readyWorld()
 if not w then return 0 end
 local groups,complete=Roster.platoons()
 if not complete then return 0 end
 local okClock,now=pcall(Live.clock)
 if not okClock then now=nil end
 local victims,present={},{}
 for list,group in ipairs(groups)do
  for _,p in ipairs(group)do
   local id=pid(p)
   if type(id)=='string' and Store.retiredPlatoon(id) and Config.templates[dataID(Origin.field(p,'squadTemplate'))]
     and factionID(p)==Config.faction then
    present[id]=present[id] or {members=0}
    if list==1 then
     local ms=Transport.members(w,p,nil)
     present[id].members=type(ms)=='table' and #ms or -1
     local busy,home=activeHome(p)
     if purge[id] then
      for _,m in ipairs(type(ms)=='table' and ms or {})do
       victims[#victims+1]={pid=id,key=m.key,hand=Live.call(m.char,'getHandle'),why='PURGE'}
      end
     elseif busy then
      present[id].skip='ACTIVE_HOME '..tostring(home)
     else
      local inside={}
      for _,m in ipairs(type(ms)=='table' and ms or {})do
       if not insidePlayerTown(m.char) then victims[#victims+1]={pid=id,key=m.key,hand=Live.call(m.char,'getHandle'),why='OUTSIDE'}
       else inside[#inside+1]=m end
      end
      if #inside==0 then insideSince[id]=nil
      elseif now then
       if not insideSince[id] or insideSince[id]>now then insideSince[id]=now end
       if now-insideSince[id]>=STUCK_MINUTES then
        for _,m in ipairs(inside)do
         victims[#victims+1]={pid=id,key=m.key,hand=Live.call(m.char,'getHandle'),why='STUCK'}
        end
       end
      end
     end
    else
     present[id].members=-1 -- unloaded: no characters to remove until it loads
    end
   end
  end
 end
 local removed=0
 for _,v in ipairs(victims)do
  local c=Live.call(v.hand,'getCharacter')
  if c and Origin.id(c)==v.key then
   local ok,result=pcall(function()return w:destroy(c,false,REASON)end)
   c=nil
   if ok and result~=false then
    removed=removed+1;touched[v.pid]=true
    local row=present[v.pid]
    if row and row.members>0 then row.members=row.members-1 end
    report('pid='..v.pid..' member='..v.key..' result=DESTROYED why='..v.why)
   else
    report('pid='..v.pid..' member='..v.key..' result=DESTROY_FAILED '..tostring(result))
    if not ok then
     -- A binding error repeats every pass; stop and leave NPC to walk home.
     disabled=tostring(result);report('DISABLED '..disabled)
     return removed
    end
   end
  end
 end
 -- Release identities whose platoon is gone or emptied after our removals.
 for id in pairs(touched)do
  local row=present[id]
  if (not row or row.members==0) and Store.releasePlatoon(id) then
   insideSince[id]=nil;purge[id]=nil
   report('pid='..id..' result=RELEASED (no members left)')
  end
 end
 return removed
end

function M.tick()
 frames=frames+1
 if frames<CHECK_FRAMES then return end
 frames=0
 local ok,err=pcall(M.scan)
 if not ok then report('SCAN_ERROR '..tostring(err)) end
end

function M.status()
 return 'despawn watcher='..(disabled and ('DISABLED '..disabled) or 'ON')..' departed_platoons='..tostring(Store.hasRetiredPlatoons())
end

function M.reset()
 frames=0;touched={};disabled=nil;insideSince={};purge={}
end

return M
