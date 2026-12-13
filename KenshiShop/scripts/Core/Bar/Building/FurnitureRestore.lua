-- KenshiShop alpha.37: bar-only, bounded two-way furniture ownership repair.
-- Exact layout/model/parent/position native match; NO creation, movement or bulk setters.
local Log=require('Diagnostics')
-- 1.1.5: the bar 50/50 seating split also applies to the second bar (KS: Путевая станция, 107).
local SPLIT={['100-KenshiShop.mod']=true,['107-KenshiShop.mod']=true}
local Audit=require('Core.Ownership.Furniture')
local Retirement=require('Core.Ownership.Retirement')
local M={}
local states={}
local MAX_ATTEMPTS=3
local MAX_FACTION_SQUADS=300
local FRAMES={25,95,185}
local TARGET='400-KenshiShop.mod'
local PHASES={'NPC','PLAYER'}
local function safe(obj,method,...)
 if not obj then return nil end
 local ok,fn=pcall(function()return obj[method] end)
 if not ok or type(fn)~='function' then return nil end
 local good,v=pcall(fn,obj,...)
 if good then return v end
 return nil
end
local function id(b)
 local d=safe(b,'getGameData')
 local ok,v=pcall(function()return d and d.stringID end)
 return ok and v and tostring(v) or nil
end
local function key(b)
 local h=safe(b,'getHandle')
 return h and safe(h,'toString') or nil
end
local function factionID(f)
 local d=safe(f,'getData')
 local ok,v=pcall(function()return d and d.stringID end)
 return ok and v and tostring(v) or 'UNKNOWN'
end
local function ownerID(b)return factionID(safe(b,'getFaction')) end
local function findAP(faction,kind)
 local list=safe(faction,'getActivePlatoons')
 local count=list and #list or 0
 if count>MAX_FACTION_SQUADS then return nil,'ACTIVE_SQUAD_SCAN_CAP' end
 for i=1,count do
  local p=list[i]
  -- The platoon comes directly from THIS faction's active-squad list.
  local ap=safe(p,'getActivePlatoon')
  local n=safe(ap,'getSquadSize')
  if ap and type(n)=='number' and n>0 and n<=40 then
   return ap,kind..'_FACTION_ACTIVE_SQUAD'
  end
 end
 if kind=='PLAYER' then
  local ui=getPlayerInterface()
  local character=safe(ui,'getAnyPlayerCharacter')
  -- Fallback is only allowed when the character actually belongs to player faction.
  if character and factionID(safe(character,'getFaction'))==factionID(faction) then
   local ap=safe(character,'getPlatoon')
   local n=safe(ap,'getSquadSize')
   if ap and type(n)=='number' and n>0 and n<=40 then return ap,'PLAYER_CHARACTER_PLATOON' end
  end
 end
 return nil,kind..'_ACTIVE_PLATOON_UNAVAILABLE'
end
local function hasOwner(item,side,playerID)
 local isPlayer=side=='PLAYER'
 return ownerID(item)==(isPlayer and playerID or TARGET) and safe(item,'isThePlayer')==isPlayer
end
local function inspect(items,plan,playerID)
 local pending={NPC={},PLAYER={}}
 local missing={}
 for index,side in ipairs(plan.owners) do
  local item=items[index]
  if safe(item,'isValid')~=true then
   missing[#missing+1]=index
  elseif not hasOwner(item,side,playerID) then
   table.insert(pending[side],index)
  end
 end
 return pending,missing
end
function M.apply(parent,source)
 if not SPLIT[id(parent)] then return false,'NOT_BAR' end
 local k=key(parent)
 if Retirement.retired(k) then return false,'BUILDING_RETIRED' end
 if not k then return false,'PARENT_HANDLE_UNAVAILABLE' end
 if ownerID(parent)~=TARGET or safe(parent,'isThePlayer')~=false then
  return false,'PARENT_NOT_NPC_OWNED'
 end
 local world=getGameWorld()
 local ui=getPlayerInterface()
 local player=ui and safe(ui,'getFaction')
 local npc=world and world.factionMgr and safe(world.factionMgr,'getFactionByStringID',TARGET)
 if not player or not npc or factionID(npc)~=TARGET then return false,'OWNER_FACTIONS_UNAVAILABLE' end
 local playerID=factionID(player)
 if playerID==TARGET or playerID=='UNKNOWN' then return false,'INVALID_PLAYER_FACTION' end
 local _,report,items,plan=Audit.auditBar(parent)
 if not items or not plan then return false,'MATCH_NOT_READY '..tostring(report) end
 local pending,missing=inspect(items,plan,playerID)
 local factions={NPC=npc,PLAYER=player}
 local squads={}
 -- Resolve both required destinations before changing ownership.
 for _,side in ipairs(PHASES) do
  if #pending[side]>0 then
   local ap,why=findAP(factions[side],side)
   if not ap then return false,side..'_AP_NOT_READY '..tostring(why) end
   squads[side]=ap
  end
 end
 -- Change NPC items FIRST; restore seating allocated to player LAST.
 local fixed=0
 for _,side in ipairs(PHASES) do
  for _,index in ipairs(pending[side]) do
   local b=items[index]
   if safe(b,'isValid')==true and not hasOwner(b,side,playerID) then
    local old=ownerID(b)
    local ok,err=pcall(b.setFaction,b,factions[side],squads[side])
    if not ok or not hasOwner(b,side,playerID) then
     Log.error('BAR_SPLIT_ITEM_FAIL building='..k..' index='..index..' target='..side
      ..' before='..old..' actual='..ownerID(b)..' native_ok='..tostring(ok)..' err='..tostring(err))
     return false,'NATIVE_ITEM_FAILED index='..index..' fixed='..fixed
    end
    fixed=fixed+1
    safe(b,'notifyChange')
    Log.info('BAR_SPLIT_ITEM_OK building='..k..' index='..index..' from='..old..' to='..ownerID(b))
    if ownerID(parent)~=TARGET or safe(parent,'isThePlayer')~=false then
     Log.error('BAR_SPLIT_PARENT_CHANGED building='..k..' index='..index)
     return false,'PARENT_CASCADE_DETECTED index='..index
    end
   end
  end
 end
 if fixed>0 then safe(parent,'notifyChange') end
 if #pending.NPC+#pending.PLAYER>0 then pending,missing=inspect(items,plan,playerID) end
 local remaining=#pending.NPC+#pending.PLAYER
 local matched=#plan.owners-#missing
 local status='INCOMPLETE'
 if matched>0 and remaining==0 then status=#missing==0 and 'PASS' or 'PARTIAL' end
 local detail='status='..status..' source='..tostring(source)..' matched='..matched..'/'..#plan.owners
  ..' fixed='..fixed..' remaining='..remaining..' missing='..#missing..' shared='..plan.sharedTotal
  ..' shared_player='..plan.sharedPlayer..' shared_npc='..plan.sharedNPC
  ..' total_player='..plan.player..' total_npc='..plan.npc
 if #missing>0 then detail=detail..' missing_indices='..table.concat(missing,',') end
 Log.console('BAR_SPLIT_RESTORE building='..k..' '..detail)
 if status=='PASS' and fixed==0 then return true,'ALL_CORRECT' end
 return status=='PASS',detail,status
end
function M.request(parent,source)
 if not SPLIT[id(parent)] then return false,'NOT_BAR' end
 local k=key(parent)
 if Retirement.retired(k) then return false,'BUILDING_RETIRED' end
 local h=safe(parent,'getHandle')
 if not k or not h then return false,'HANDLE_UNAVAILABLE' end
 local old=states[k]
 -- Repeated owner-ready events in one session never create duplicate polling loops.
 if old and old.hook then return true,'ALREADY_SCHEDULED' end
 local s={key=k,handle=h,source=tostring(source or 'UNKNOWN'),attempts=0,frames=0}
 states[k]=s
 local ok,hook=pcall(Events.on,'MyGUI::Gui::eventFrameStart',function()
  if Retirement.retired(k) then M.retire(k);return end
  s.frames=s.frames+1
  if s.attempts>=MAX_ATTEMPTS or s.frames>FRAMES[MAX_ATTEMPTS]+3 then
   if s.hook then Events.off(s.hook);s.hook=nil end
   states[k]=nil;return
  end
  if s.frames<FRAMES[s.attempts+1] then return end
  s.attempts=s.attempts+1
  local b=safe(s.handle,'getBuilding')
  local applied,passed,detail,status
  if not b or safe(b,'isValid')~=true then
   applied=false;detail='BUILDING_NOT_READY'
  else
   applied,passed,detail,status=pcall(M.apply,b,s.source..'_TRY_'..s.attempts)
  end
  local complete=applied and passed
  local success=complete or status=='PARTIAL'
  local outcome=applied and tostring(detail) or tostring(passed or detail)
  Log.console('BAR_SPLIT_ATTEMPT building='..k..' attempt='..s.attempts..'/'..MAX_ATTEMPTS
    ..' success='..tostring(success)..' complete='..tostring(complete)..' '..outcome)
  if complete or s.attempts>=MAX_ATTEMPTS then
   if not success then
    Log.error('BAR_SPLIT_RESTORE_STOP building='..k..' failed_after_3 reason='..outcome)
   end
   if s.hook then Events.off(s.hook);s.hook=nil end
   states[k]=nil
  end
 end)
 if ok and hook then s.hook=hook;return true,'SCHEDULED'
 else states[k]=nil;return false,'HOOK_FAILED '..tostring(hook) end
end
function M.retire(k)
 local s=states[k]
 if s and s.hook then Events.off(s.hook) end
 states[k]=nil
end
function M.resetSession()
 for _,s in pairs(states) do if s.hook then Events.off(s.hook) end end
 states={}
end
return M
