local Live=require('Core.NPC.LiveState')
local Origin=require('Core.NPC.OriginTown')
local Gate=require('Core.Ownership.ConstructionGate')
local Retirement=require('Core.Ownership.Retirement')
local Transport=require('Core.NPC.Transport')
local Log=require('Diagnostics')
local Config=require('Core.Police.Services.Config')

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

local function jobsFor(bb,group)
 local jobs=bb[group.field]
 assert(jobs and #jobs<=64,'NATIVE_REST_JOBS_UNAVAILABLE '..group.field)
 return jobs
end

local LEADER={field='leaderJobs',type=2}
local GROUPS={LEADER,{field='squadJobs',type=0},{field='squadJobs2',type=1}}
local ALL_DAY={{0,24}}
local DAYS={{6,23}}
local NIGHTS={{0,6},{23,24}}

local function setJobs(bb,group,target,hours,key)
 key=key or ENTER_BUILDING
 local jobs=jobsFor(bb,group)
 local id=Origin.handleID(target)
 local kept,changed={},false
 for slot=#jobs,1,-1 do
  local task=jobs[slot]
  if ours(task) then
   local match
   if task.key==key and id and Origin.handleID(task.subject)==id then
    for index,shift in ipairs(hours)do
     if task.startTime==shift[1] and task.endTime==shift[2] and not kept[index] then match=index;break end
    end
   end
   if match then kept[match]=true
   else jobs:removeAt(slot);changed=true end
  end
 end
 if not id then return changed end
 for index,shift in ipairs(hours)do
  if not kept[index] then
   local count=#jobs
   bb:addSquadJob(group.type,key,target,LOW_PRIORITY,WEIGHT,0,0,shift[1],shift[2])
   local job=jobs[count+1]
   assert(#jobs==count+1 and ours(job) and job.key==key and Origin.handleID(job.subject)==id
    and job.startTime==shift[1] and job.endTime==shift[2],'NATIVE_REST_JOB_NOT_REGISTERED')
   changed=true
  end
 end
 return changed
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

local function bind(s,bb,town,patrol,char)
 local tower=s.cfg.restPlace=='tower'
 local target
 if tower then
  local home=Live.call(s.building,'getHandle')
  if readyBuilding(home,town,Config.tower) then target=home end
 else
  local jobs=jobsFor(bb,LEADER)
  for i=1,#jobs do
   local task=jobs[i]
   if ours(task) then
    local candidate=task.subject
    if not patrol and isSeatTask(task.key) then
     local chair=Live.call(candidate,'getBuilding')
     candidate=Live.call(Live.call(chair,'furnitureParentBuilding'),'getHandle')
    end
    if readyBuilding(candidate,town,BAR) then target=candidate;break end
   end
  end
  target=target or nearest(s.building,town)
 end
 local hours=patrol and (s.cfg.patrolNight and DAYS or NIGHTS) or ALL_DAY
 local changed=false
 if patrol then
  -- Both follower slots use the same building as the leader, with their own
  -- native travel goals. Patrol and follow work remains timed in the FCS.
  for _,group in ipairs(GROUPS)do
   if setJobs(bb,group,target,hours) then changed=true end
  end
 else
  local bar=Live.call(target,'getBuilding')
  local seat,key=findSeat(bar,Origin.handleID(target),char,jobsFor(bb,LEADER))
  changed=setJobs(bb,LEADER,seat or target,hours,key)
  if seat then return Origin.handleID(target),changed,Origin.handleID(seat),key end
 end
 return Origin.handleID(target) or (tower and 'NO_TOWER' or 'NO_TAVERN'),changed
end

function M.tick(s,ms)
 local work=s.work
 local patrol=s.cfg.role=='patrol'
 if not work or not work.done then return end
 if not patrol and (not work.cremationJob or not work.cremationJob.target or #ms~=1) then return end
 local leader
 for _,m in ipairs(ms)do
  if m.key==work.leader or not patrol then leader=m;break end
 end
 if not leader then return end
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
 local ok,target,changed,seat,seatTask=pcall(bind,s,bb,town,patrol,char)
 state.ready=ok
 if not ok then state.failures=state.failures+1 else state.failures=0 end
 if ok and changed then
  for _,m in ipairs(ms)do
   local receiver=Live.call(m.char,'getOrdersReciever')
   local task=Live.call(Live.call(receiver,'getCurrentGoal'),'key')
   if (task==0 or task==14 or task==ENTER_BUILDING or (not patrol and isSeatTask(task)))
    and Live.call(receiver,'hasOrders')==false
    and not Live.halted(m.char) then Live.call(receiver,'setNeedGOAP') end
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
