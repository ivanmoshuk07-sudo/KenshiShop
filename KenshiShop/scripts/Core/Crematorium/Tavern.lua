local Live=require('Core.NPC.LiveState')
local Origin=require('Core.NPC.OriginTown')
local Gate=require('Core.Ownership.ConstructionGate')
local Retirement=require('Core.Ownership.Retirement')
local Transport=require('Core.NPC.Transport')
local Log=require('Diagnostics')

local BAR='100-KenshiShop.mod'
local ENTER_BUILDING=156
local LOW_PRIORITY=1
local WEIGHT=1.085
local CHECK_MINUTES=15
local MAX_TAVERNS=256
local known={}
local revision=0
local M={}

local function townID(building)
 return Origin.handleID(Live.call(building,'getTownHandle'))
end

-- The existing build and load callbacks supply handles. Resolve objects only
-- later, from the regular NPC monitor.
function M.observe(bar)
 local handle=Live.call(bar,'getHandle')
 local key=Origin.handleID(handle)
 if not key then return end
 known[key]={handle=handle,town=townID(bar)}
 revision=revision+1
end

function M.resetSession()
 known={}
 revision=0
end

local function readyBar(handle,town)
 local key=Origin.handleID(handle)
 if not key or Retirement.retired(key) then return nil end
 local b=Live.call(handle,'getBuilding')
 if Live.call(b,'isValid')~=true or Live.call(b,'isPhysical')~=true
  or Origin.field(Live.call(b,'getGameData'),'stringID')~=BAR
  or townID(b)~=town or Live.call(b,'hasInterior')~=true then return nil end
 if Gate.ready(b) then return b end
end

local function nearest(furnace,town)
 local origin=Live.call(furnace,'getPosition')
 if not Transport.valid(origin) then return nil end
 local count,best,bestKey,distance=0,nil,nil,nil
 for key,record in pairs(known)do
  if not record.town or record.town==town then
   count=count+1
   if count>MAX_TAVERNS then return nil end
   local b=readyBar(record.handle,town)
   local at=Live.call(b,'getPosition')
   if Transport.valid(at) then
    local d=Transport.distance2D(origin,at)
    if not distance or d<distance or (d==distance and key<bestKey) then
     best,bestKey,distance=record.handle,key,d
    end
   end
  end
 end
 return best
end

local function ours(jobs)
 assert(jobs and #jobs<=64,'NATIVE_LEADER_JOBS_UNAVAILABLE')
 for slot=1,#jobs do
  local task=jobs[slot]
  if task.key==ENTER_BUILDING and task.priority==LOW_PRIORITY and math.abs(task.weight-WEIGHT)<0.00001 then
   return slot,task.subject
  end
 end
end

local function bind(s,bb,town)
 local jobs=bb.leaderJobs
 local slot,saved=ours(jobs)
 if readyBar(saved,town) then return Origin.handleID(saved),false end
 local target=nearest(s.building,town)
 if slot then jobs:removeAt(slot) end
 if not target then return 'NO_TAVERN',slot~=nil end

 -- A standard AI goal on this one-member squad. The engine chooses it only
 -- after the normal permanent jobs and urgent goals, and enters via the door.
 bb:addSquadJob(2,ENTER_BUILDING,target,LOW_PRIORITY,WEIGHT,0,0,0,24)
 local _,bound=ours(jobs)
 local key=Origin.handleID(target)
 assert(key and Origin.handleID(bound)==key,'TAVERN_JOB_NOT_REGISTERED')
 return key,true
end

function M.tick(s,ms)
 local work=s.work
 if not work or not work.done or not work.cremationJob or not work.cremationJob.target or #ms~=1 then return end
 local char=ms[1].char
 local state=work.tavernRest or {failures=0};work.tavernRest=state
 if state.revision~=revision then state.failures=0 end
 if state.failures>=3 then return end
 if state.revision==revision and s.now>=(state.checkedAt or 0) and s.now<(state.nextAt or 0) then return end
 state.revision=revision;state.checkedAt=s.now;state.nextAt=s.now+CHECK_MINUTES

 local town=townID(s.building)
 local bb=Live.call(char,'getBlackboard')
 local orders=Live.call(char,'getOrdersReciever')
 if not town or not bb or Live.call(orders,'hasOrders')~=false or Live.halted(char) then return end
 local ok,target,changed=pcall(bind,s,bb,town)
 if not ok then state.failures=state.failures+1 else state.failures=0 end
 if ok and changed then
  local goal=Live.call(orders,'getCurrentGoal')
  local task=Live.call(goal,'key')
  if task==0 or task==14 or task==ENTER_BUILDING or task==nil then Live.call(orders,'setNeedGOAP') end
 end
 if state.status~=target then
  state.status=target
  Log.console('NPC_TAVERN_REST building='..s.key..' member='..ms[1].key
   ..' '..(ok and 'target=' or 'error=')..tostring(target))
 end
end

return M
