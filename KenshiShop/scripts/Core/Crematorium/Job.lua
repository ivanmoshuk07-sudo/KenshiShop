local Live=require('Core.NPC.LiveState')
local Origin=require('Core.NPC.OriginTown')
local Log=require('Diagnostics')

local FURNACE_FUNCTION=11
local USE_FURNACE=136
local DISPOSE_CORPSES=137
local FIND_CORPSES=138
local M={}

local function registered(orders,targetID)
 local count=Live.call(orders,'getPermajobCount')
 if type(count)~='number' or count<0 or count>32 then return nil,'JOB_LIST_UNAVAILABLE' end
 local disposal,search=false,false
 for slot=0,count-1 do
  local job=Live.call(orders,'getPermajobData',slot)
  local task=Live.call(job,'key')
  if not task then return nil,'JOB_SLOT_UNAVAILABLE' end
  if task==DISPOSE_CORPSES then
   local assigned=Origin.handleID(Origin.field(job,'subject'))
   if assigned~=targetID then return nil,'DIFFERENT_FURNACE_JOB' end
   disposal=true
  elseif task==FIND_CORPSES then search=true end
 end
 if disposal and not search then return nil,'NATIVE_SEARCH_JOB_MISSING' end
 return disposal
end

local function assign(s,member)
 local b=s.building
 if Live.call(b,'isValid')~=true or Live.call(b,'isDestroyed')~=false
  or Live.call(b,'isPhysical')~=true then return nil,'FURNACE_UNAVAILABLE' end
 local furnace=Live.call(b,'getUseableStuff')
 if Live.call(furnace,'getSpecialFunction')~=FURNACE_FUNCTION
  or Live.call(furnace,'getDefaultTask')~=USE_FURNACE then return nil,'FURNACE_TASK_UNAVAILABLE' end
 local targetID=Origin.id(furnace)
 if not targetID then return nil,'FURNACE_HANDLE_UNAVAILABLE' end

 local char=member.char
 local orders=Live.call(char,'getOrdersReciever')
 local exists,why=registered(orders,targetID)
 if exists==nil then return nil,why end
 if exists and Live.call(orders,'isJobsEnabled')==true then return targetID,'RESTORED' end

 local halted,reason=Live.halted(char)
 if halted then return false,reason end
 if Live.call(orders,'hasOrders')~=false then return false,'NATIVE_ORDERS' end
 local priority=Origin.field(orders,'currentGoalPriority')
 if type(priority)=='number' and priority>=3 then return false,'URGENT_NATIVE_TASK' end
 if Live.call(Live.call(char,'getCarryingObject'),'isNull')~=true then return false,'CARRYING_OR_UNKNOWN' end

 local ok,err=pcall(function()
  if exists then
   orders:setJobsEnabled(true)
  else
   -- Use the same permanent job as shift-clicking a vanilla Corpse Furnace.
   -- The engine creates disposal (137) with a fixed target and search (138).
   char:addJob(USE_FURNACE,furnace,true,true,furnace:getPosition())
  end
 end)
 if not ok then return nil,tostring(err) end
 local added,problem=registered(orders,targetID)
 if added~=true then return nil,problem or 'NATIVE_JOB_NOT_REGISTERED' end
 if Live.call(orders,'isJobsEnabled')~=true then return nil,'NATIVE_JOBS_DISABLED' end
 return targetID,exists and 'REENABLED' or 'ASSIGNED'
end

function M.tick(s,ms)
 local work=s.work
 if not work or not work.done or #ms~=1 then return end
 local member=ms[1]
 local job=work.cremationJob
 if not job or job.member~=member.key then
  job={member=member.key,attempts=0}
  work.cremationJob=job
 end
 if job.nextCheck and s.now<job.nextCheck then return end
 if job.attempts>=3 then job.attempts=0 end

 local target,status=assign(s,member)
 if target==false then return end
 if target then
  local changed=job.target~=target
  job.target=target;job.attempts=0;job.nextCheck=s.now+30
  if changed or status~='RESTORED' then Log.console('NPC_CREMATION_JOB_READY building='..s.key..' member='..member.key
   ..' target='..target..' job=137 search=138 mode='..status) end
 else
  job.target=nil
  job.attempts=job.attempts+1
  job.nextCheck=s.now+(job.attempts>=3 and 30 or 1)
  Log.console('NPC_CREMATION_JOB_WAIT building='..s.key..' member='..member.key
   ..' attempt='..job.attempts..'/3 reason='..tostring(status))
 end
end

return M
