local Live=require('Core.NPC.LiveState')
local Origin=require('Core.NPC.OriginTown')
local Log=require('Diagnostics')
local M={}
local MOD_FACTIONS={['400-KenshiShop.mod']=true,['401-KenshiShop.mod']=true}
local MAX_WAIT_FRAMES=300
local frameHook,remaining

local function factionID(faction)
 return Origin.field(Live.call(faction,'getData'),'stringID')
end

function M.isModFaction(faction)
 return MOD_FACTIONS[factionID(faction)]==true
end

local function relation(owner,other)
 local value=owner.relations:getFactionRelation(other)
 assert(type(value)=='number' and value>-math.huge and value<math.huge,'RELATION_UNAVAILABLE')
 return value
end

local function matches(a,b)
 return math.abs(a-b)<0.0001
end

local function sameStatus(owner,other,sourceOwner,sourceOther)
 for _,name in ipairs({'isEnemy','isAlly'})do
  local actual=Live.call(owner.relations,name,other)
  local expected=Live.call(sourceOwner.relations,name,sourceOther)
  if type(actual)~='boolean' or actual~=expected then return false end
 end
 return true
end

-- The engine may update the opposite direction in setRelation. In that case
-- try the two existing directional records for a pair with different values.
local function copyDirectionalValues(ks,other,outgoing,incoming)
 local forward=ks.relations:getRelationData(other)
 local reverse=other.relations:getRelationData(ks)
 if not forward or not reverse then return false end
 local beforeForward,beforeReverse=forward.relation,reverse.relation
 local ok,verified=pcall(function()
  forward.relation=outgoing
  reverse.relation=incoming
  return matches(relation(ks,other),outgoing) and matches(relation(other,ks),incoming)
 end)
 if ok and verified then return true end
 forward.relation=beforeForward
 reverse.relation=beforeReverse
 return false
end

local function syncPair(player,ks,other)
 local outgoing,incoming=relation(player,other),relation(other,player)
 local beforeOut,beforeIn=relation(ks,other),relation(other,ks)
 local afterForwardIn,afterReverseOut=beforeIn,beforeOut
 local calledForward,calledReverse=false,false
 if not matches(beforeOut,outgoing) then
  calledForward=true
  ks.relations:setRelation(other,outgoing)
  afterForwardIn=relation(other,ks)
  afterReverseOut=relation(ks,other)
 end
 local mirroredForward=calledForward and not matches(beforeIn,afterForwardIn)
 local previousForward=afterReverseOut
 if not matches(afterForwardIn,incoming) then
  calledReverse=true
  other.relations:setRelation(ks,incoming)
  afterReverseOut=relation(ks,other)
 end
 local mirroredReverse=calledReverse and not matches(previousForward,afterReverseOut)
 local finalOut,finalIn=afterReverseOut,relation(other,ks)
 local mode='setRelation'
 if (mirroredForward or mirroredReverse) and not matches(outgoing,incoming)
  and (not matches(finalOut,outgoing) or not matches(finalIn,incoming)) then
  if copyDirectionalValues(ks,other,outgoing,incoming) then mode='directional_records' end
  finalOut,finalIn=relation(ks,other),relation(other,ks)
 end
 local valuesOK=matches(finalOut,outgoing) and matches(finalIn,incoming)
 local statusOK=sameStatus(ks,other,player,other) and sameStatus(other,ks,other,player)
 if calledForward or calledReverse or not valuesOK or not statusOK then
  Log.console(('KS_RELATIONS_PAIR mod=%s faction=%s wanted=%.4f/%.4f before=%.4f/%.4f'
   ..' after_forward_in=%.4f after_reverse_out=%.4f actual=%.4f/%.4f'
   ..' called_forward=%s called_reverse=%s mirrored_forward=%s mirrored_reverse=%s'
   ..' method=%s values_ok=%s status_ok=%s'):format(
   factionID(ks),factionID(other),outgoing,incoming,beforeOut,beforeIn,
   afterForwardIn,afterReverseOut,finalOut,finalIn,tostring(calledForward),tostring(calledReverse),
   tostring(mirroredForward),tostring(mirroredReverse),mode,tostring(valuesOK),tostring(statusOK)))
 end
 return valuesOK,statusOK
end

function M.sync(world,player)
 local manager=Origin.field(world,'factionMgr')
 local factions=Live.call(manager,'getAllFactions')
 local playerID=factionID(player)
 if not factions or not playerID or Live.call(player,'isThePlayer')~=true then return false end
 local targets,others={},{}
 for i=1,#factions do
  local faction=factions[i]
  local id=factionID(faction)
  if MOD_FACTIONS[id] then targets[#targets+1]=faction
  elseif id and id~=playerID then others[#others+1]=faction end
 end
 if #targets==0 or #others==0 then return false end
 local total,values,status=0,0,0
 for _,ks in ipairs(targets)do
  for _,other in ipairs(others)do
   total=total+1
   local ok,valuesOK,statusOK=pcall(syncPair,player,ks,other)
   if ok then
    if valuesOK then values=values+1 end
    if statusOK then status=status+1 end
   else
    Log.error('KS_RELATIONS_PAIR_ERROR mod='..factionID(ks)..' faction='..factionID(other)..' '..tostring(valuesOK))
   end
  end
 end
 Log.console(('KS_RELATIONS_DONE mod_factions=%d pairs=%d values_ok=%d status_ok=%d')
  :format(#targets,total,values,status))
 return true
end

function M.reset()
 if frameHook then Events.off(frameHook);frameHook=nil end
end

local function tick()
 local world=Live.readyWorld()
 local player=world and Live.call(getPlayerInterface(),'getFaction')
 if player then
  local ok,result=pcall(M.sync,world,player)
  if not ok then
   M.reset()
   Log.error('KS_RELATIONS_SYNC_ERROR '..tostring(result))
   return
  end
  if result then M.reset();return end
 end
 remaining=remaining-1
 if remaining<=0 then
  M.reset()
  Log.error('KS_RELATIONS_LOAD_TIMEOUT')
 end
end

function M.onLoad()
 M.reset()
 remaining=MAX_WAIT_FRAMES
 local ok,token=pcall(require('Core.Perf').on,'FactionRelations',tick)
 if ok and token then frameHook=token
 else Log.error('KS_RELATIONS_FRAME_HOOK_UNAVAILABLE') end
end

return M
