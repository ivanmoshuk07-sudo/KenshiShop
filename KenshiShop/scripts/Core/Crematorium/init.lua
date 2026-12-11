local Config=require('Core.Police.Services.Config')
local Scheduler=require('Core.NPC.Scheduler')
local driver=require('Core.Crematorium.NPC')
local queue=Scheduler.new('crematorium',{{name='undertaker',driver=driver}})
local loaded={}
local function resume(b)
 local key=b:getHandle():toString()
 if not loaded[key] and queue.cancelPending(b) then
  require('Diagnostics').console('NPC_CREMATION_LOAD_SPAWN_SUPPRESSED building='..key..' resume_existing_only')
 end
 loaded[key]=true
 return queue.resume(b)
end

return {sid=Config.crematorium,name='crematorium',enqueue=queue.start,
 npcStart=queue.start,npcResume=resume,npcStatus=queue.status,npcCheck=queue.check,
 resetSession=function()loaded={};queue.resetSession();require('Core.Crematorium.Binding').reset()end}
