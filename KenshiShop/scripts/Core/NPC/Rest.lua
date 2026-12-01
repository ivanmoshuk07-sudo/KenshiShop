local Live=require('Core.NPC.LiveState')
local Origin=require('Core.NPC.OriginTown')
local Gate=require('Core.Ownership.ConstructionGate')
local Retirement=require('Core.Ownership.Retirement')
local Transport=require('Core.NPC.Transport')
local Log=require('Diagnostics')

local BAR='100-KenshiShop.mod'
local ENTER_BUILDING=156
local CHAIR=17
local OPERATE_MACHINE,OPERATE_AUTOMATIC=87,152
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

local function readyBuilding(handle,town,template)
 local key=Origin.handleID(handle)
 if not key or Retirement.retired(key) then return nil end
 local b=Live.call(handle,'getBuilding')
 if Live.call(b,'isValid')~=true or Live.call(b,'isPhysical')~=true
  or Origin.field(Live.call(b,'getGameData'),'stringID')~=template
  or townID(b)~=town or Live.call(b,'hasInterior')~=true then return nil end
 if Gate.ready(b) then return b end
end

local function nearest(home,town)
 local origin=Live.call(home,'getPosition')
 if not Transport.valid(origin) then return nil end
 local count,best,bestKey,distance=0,nil,nil,nil
 for key,record in pairs(known)do
  if not record.town or record.town==town then
   count=count+1
   if count>MAX_TAVERNS then return nil end
   local b=readyBuilding(record.handle,town,BAR)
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

local function isSeatTask(task)
 return task==OPERATE_MACHINE or task==OPERATE_AUTOMATIC
end

local function ours(task)
 return (task.key==ENTER_BUILDING or isSeatTask(task.key)) and task.priority==LOW_PRIORITY
  and type(task.weight)=='number' and math.abs(task.weight-WEIGHT)<0.00001
end

local function jobsFor(bb,field)
 local jobs=bb[field]
 assert(jobs and #jobs<=64,'NATIVE_REST_JOBS_UNAVAILABLE '..field)
 return jobs
end

-- beta.8.13 added marked enter-building jobs to patrol blackboards.
-- Remove those jobs during handoff so they cannot compete with the FCS package.
function M.clearPatrolJobs(bb)
 for _,field in ipairs({'leaderJobs','squadJobs','squadJobs2'})do
  local jobs=jobsFor(bb,field)
  for slot=#jobs,1,-1 do
   local job=jobs[slot]
   if job.key==ENTER_BUILDING and ours(job) then jobs:removeAt(slot) end
  end
 end
end

local function setJob(bb,target,key)
 key=key or ENTER_BUILDING
 local jobs=jobsFor(bb,'leaderJobs')
 local id=Origin.handleID(target)
 local kept,changed=false,false
 for slot=#jobs,1,-1 do
  local task=jobs[slot]
  if ours(task) then
   if not kept and task.key==key and id and Origin.handleID(task.subject)==id
    and task.startTime==0 and task.endTime==24 then
    kept=true
   else
    jobs:removeAt(slot);changed=true
   end
  end
 end
 if kept or not id then return changed end
 local count=#jobs
 bb:addSquadJob(2,key,target,LOW_PRIORITY,WEIGHT,0,0,0,24)
 local job=jobs[count+1]
 assert(#jobs==count+1 and ours(job) and job.key==key and Origin.handleID(job.subject)==id
  and job.startTime==0 and job.endTime==24,'NATIVE_REST_JOB_NOT_REGISTERED')
 return true
end

local function seatInBar(chair,barID,member)
 if Live.call(chair,'isValid')~=true or Live.call(chair,'isPhysical')~=true
  or Live.call(chair,'isDestroyed')~=false or Live.call(chair,'getIsOutsideFurniture')~=false
  or Origin.id(Live.call(chair,'furnitureParentBuilding'))~=barID then return end
 local seat=Live.call(chair,'getUseableStuff')
 if Live.call(seat,'getSpecialFunction')~=CHAIR then return end
 local key=Live.call(seat,'getDefaultTask')
 if not isSeatTask(key) then return end
 if Origin.handleID(Live.call(seat,'getOccupant'))~=Origin.handleID(member)
  and (Live.call(seat,'couldIOperate',member)~=true or Live.call(seat,'isFreeSlot',member)~=true) then return end
 local handle=Live.call(seat,'getHandle')
 if Origin.handleID(handle) then return handle,key end
end

local function findSeat(bar,barID,char,jobs)
 if not bar or not barID then return end
 local member=Live.call(char,'getHandle')
 if not Origin.handleID(member) then return end
 for _,job in ipairs(jobs)do
  if ours(job) and isSeatTask(job.key) then
   local handle,key=seatInBar(Live.call(job.subject,'getBuilding'),barID,member)
   if handle then return handle,key end
  end
 end
 if not lektor or type(lektor.new)~='function' then return end
 local seats=lektor.new('Building*')
 local ok=pcall(function()bar:findAllFurnitureWithFunction(seats,CHAIR)end)
 if not ok or #seats>MAX_TAVERNS then return end
 for i=1,#seats do
  local handle,key=seatInBar(seats[i],barID,member)
  if handle then return handle,key end
 end
end

local function bind(s,bb,town,char)
 local jobs=jobsFor(bb,'leaderJobs')
 local target
 for i=1,#jobs do
  local task=jobs[i]
  if ours(task) then
   local candidate=task.subject
   if isSeatTask(task.key) then
    local chair=Live.call(candidate,'getBuilding')
    candidate=Live.call(Live.call(chair,'furnitureParentBuilding'),'getHandle')
   end
   if readyBuilding(candidate,town,BAR) then target=candidate;break end
  end
 end
 target=target or nearest(s.building,town)
 local bar=Live.call(target,'getBuilding')
 local seat,key=findSeat(bar,Origin.handleID(target),char,jobs)
 local changed=setJob(bb,seat or target,key)
 return Origin.handleID(target) or 'NO_TAVERN',changed,Origin.handleID(seat),key
end

function M.tick(s,ms)
 local work=s.work
 if not work or not work.done or not work.cremationJob or not work.cremationJob.target or #ms~=1 then return end
 local leader=ms[1]
 local char=leader.char
 local state=work.rest or {failures=0};work.rest=state
 if state.revision~=revision then state.failures=0 end
 if state.failures>=3 then return end
 if state.revision==revision and s.now>=(state.checkedAt or 0) and s.now<(state.nextAt or 0) then return end
 state.revision=revision;state.checkedAt=s.now;state.nextAt=s.now+CHECK_MINUTES

 local town=townID(s.building)
 local bb=Live.call(char,'getBlackboard')
 local orders=Live.call(char,'getOrdersReciever')
 if not town or not bb or Live.call(orders,'hasOrders')~=false or Live.halted(char) then return end
 local ok,target,changed,seat,seatTask=pcall(bind,s,bb,town,char)
 state.ready=ok
 if not ok then state.failures=state.failures+1 else state.failures=0 end
 if ok and changed then
  local task=Live.call(Live.call(orders,'getCurrentGoal'),'key')
  if (task==0 or task==14 or task==ENTER_BUILDING or isSeatTask(task))
   and Live.call(orders,'hasOrders')==false and not Live.halted(char) then
   Live.call(orders,'setNeedGOAP')
  end
 end
 if state.status~=target or state.seat~=seat then
  state.status=target;state.seat=seat;state.seatTask=seatTask
  Log.console('NPC_REST building='..s.key..' leader='..leader.key
   ..' '..(ok and 'target=' or 'error=')..tostring(target)
   ..(seat and ' seat='..seat..' task='..seatTask or ''))
 end
end

return M
