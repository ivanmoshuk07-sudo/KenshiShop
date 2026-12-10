-- Native entry points and scope, with fake game objects. The game executes cremation.
package.path=arg[1]..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
local Config=require('Core.Police.Services.Config')
local clock,hookID=0,0
local hooks,spawns,resumes={},{},{}
local buildings={}
Events={
 on=function(event,callback)
  assert(event=='MyGUI::Gui::eventFrameStart')
  hookID=hookID+1;hooks[hookID]=callback;return hookID
 end,
 off=function(id)hooks[id]=nil end,
}
-- test18: the undertaker spawn requires an initialized world (LiveState.readyWorld).
local worldReady=true
function getGameWorld()
 return {initialized=worldReady,gameResetting=false,getTimeStamp_inGameHours=function()
  return {getTotalHours=function()return clock end}
 end}
end
local function advance(minutes)
 clock=clock+minutes/60
 for _=1,20 do for _,callback in pairs(hooks)do callback() end end
end
package.loaded.Diagnostics={console=function()end,error=function(message)error(message)end}
for _,name in ipairs({'Bar','Engineering','Armour','Weapons','Robotics','Police','Waystation'})do
 package.loaded['Core.'..name..'.init']={}
end
package.loaded['Core.NPC.Controller']={new=function(cfg)
 assert(cfg.template==Config.undertaker and cfg.shop=='crematorium' and cfg.role=='undertaker' and cfg.count==1)
 assert(cfg.faction==Config.faction and not cfg.serviceHired)
 return {
  start=function(b)
   assert(not spawns[b.key]);spawns[b.key]=1;return true
  end,
  resume=function(b)resumes[b.key]=true;return true,'EXISTING_LOOKUP'end,
  status=function()return 'TEST'end,check=function()return 'TEST'end,
  resetSession=function()end,
 }
end}

local function building(key,player,complete,id)
 local state={isComplete=complete,needMats=function(self)return not self.isComplete end,
  getTotalMats=function()return 8 end,getTotalMatsPresent=function(self)return self.isComplete and 8 or 4 end}
 local b={key=key,buildState=state,isValid=function()return true end,isDestroyed=function()return false end,
  isPhysical=function()return true end,hasInterior=function()return true end,
  isCreated=function(self)return self.buildState==nil or self.buildState.isComplete end,
  getBuildState=function(self)return self.buildState end,
  getGameData=function()return {stringID=id or Config.crematorium}end,
  getTownHandle=function(self)return {toString=function()return self.town or 'town'end}end,
  getPosition=function(self)return {x=self.x or 0,y=0,z=0}end,
  getTown=function()return {getFaction=function()return {isThePlayer=function()return player end}end}end}
 function b:getHandle()
  return {toString=function()return key end,getBuilding=function()return buildings[key]end}
 end
 buildings[key]=b;return b
end
local registry=require('Core.Registry')
local a=building('a',true,false)
local shop=assert(registry.byBuilding(a))
assert(shop.name=='crematorium' and Config.templates[Config.undertaker].driver=='Core.Crematorium.NPC')
assert(not registry.byBuilding(building('vanilla',true,true,'3962-gamedata.base')))
shop.npcResume(a);assert(not resumes.a and not next(hooks))
shop.enqueue(a);shop.enqueue(a);advance(1);assert(not spawns.a)
a.buildState.isComplete=true
advance(1);shop.enqueue(a);advance(1)
assert(spawns.a==1 and not next(hooks))
local b=building('b',true,true)
shop.enqueue(b);advance(1);assert(spawns.b==1 and not next(hooks))
shop.resetSession()
a.buildState=nil
shop.npcResume(a);advance(10)
assert(resumes.a and spawns.a==1 and not next(hooks))
local driver=require('Core.Crematorium.NPC')
assert(not driver.start(building('foreign',false,true)) and not spawns.foreign)
worldReady=false
local loadingOK,loadingWhy=driver.start(building('loading',true,true))
assert(not loadingOK and tostring(loadingWhy):find('WORLD_LOADING',1,true) and not spawns.loading)
worldReady=true

package.loaded['Core.NPC.NativeCare']={migrate=function()end,tick=function()error('corpse is not a rescue patient')end}
package.loaded['Core.NPC.PostDuty']={tick=function()error('undertaker does not occupy a scripted post')end}
local Duty=require('Core.NPC.Duty')
local function handle(id)return {toString=function()return id end}end
local function machine(id)
 return {getSpecialFunction=function()return 11 end,getDefaultTask=function()return 136 end,
  getHandle=function()return handle(id)end,getPosition=function()return {x=10,y=0,z=20}end}
end
local function assignment(id)
 local f=machine('furnace-'..id)
 local b=building(id,true,true)
 b.getUseableStuff=function()return f end
 b.isPhysical=function()return true end
 local jobs={}
 local busy,enabled,adds=false,false,0
 local o={active=0,currentGoalPriority=0,
  getPermajobCount=function()return #jobs end,
  getPermajobData=function(_,i)return jobs[i+1]end,
  isJobsEnabled=function()return enabled end,
  setJobsEnabled=function(_,value)enabled=value end,
  hasOrders=function()return false end,
  getCurrentGoal=function(self)return {key=function()return self.active end}end,
  setNeedGOAP=function()error('must not interrupt native corpse work')end,
 }
 local c={getOrdersReciever=function()return o end,
  getCarryingObject=function()return {isNull=function()return true end}end}
 for _,name in ipairs({'isDead','isDown','isUnconcious','isCrippled','isBeingCarried','isInCombatMode','isFleeing'})do
  c[name]=function()return false end
 end
 c.isInCombatMode=function()return busy end
 function c:addJob(task,target,permanent,keep,position)
  assert(task==136 and target==f and permanent and keep and position.x==10)
  adds=adds+1
  jobs[#jobs+1]={key=function()return 137 end,subject=target:getHandle()}
  jobs[#jobs+1]={key=function()return 138 end,subject=target:getHandle()}
  enabled=true;o.active=137
 end
 local s={cfg=Config.copy(Config.undertaker),building=b,work={done=false},now=1,key=id}
 local ms={{key='joe-'..id,char=c}}
 return s,ms,jobs,o,function(v)busy=v end,function()return adds end
end
local s,ms,jobs,orders,setBusy,adds=assignment('a')
assert(Duty.tick(s,ms) and adds()==0)
s.work.done=true
setBusy(true)
assert(Duty.tick(s,ms) and adds()==0 and s.work.cremationJob.attempts==0)
setBusy(false)
orders.currentGoalPriority=3
orders.active=58
assert(Duty.tick(s,ms) and adds()==0 and s.work.cremationJob.attempts==0)
orders.currentGoalPriority=1
orders.active=36
assert(Duty.tick(s,ms) and adds()==1 and #jobs==2)
assert(s.work.cremationJob.target=='furnace-a')
assert(s.duty.members['joe-a'].state=='NATIVE_TASK_137')
s.now=3;Duty.tick(s,ms)
assert(s.work.postAudit.rows['joe-a'].result=='CORPSE_DISPOSAL_ACTIVE')
assert(s.work.postAudit.rows['joe-a'].post=='furnace-a')
assert(Duty.tick(s,ms) and adds()==1)
-- The permanent job survives reload and can be enabled while patrolling.
orders:setJobsEnabled(false)
orders.active=36
s.work={done=true}
assert(Duty.tick(s,ms) and adds()==1 and orders:isJobsEnabled())
assert(s.work.cremationJob.target=='furnace-a')
assert(s.work.postAudit.rows['joe-a'].result=='NATIVE_TOWN_PATROL')
assert(s.work.postAudit.rows['joe-a'].priority==1)
local second,secondMS,_,_,_,secondAdds=assignment('b')
second.work.done=true
assert(Duty.tick(second,secondMS) and secondAdds()==1 and second.work.cremationJob.target=='furnace-b')

-- A different furnace job must never be overwritten or duplicated.
jobs[1].subject=handle('furnace-other')
s.work={done=true}
-- test18: a failed lookup is retried once per game minute, up to 3 times,
-- then paused for 30 minutes and started again; nothing is ever added.
local t=s.now
for i=0,2 do s.now=t+i;Duty.tick(s,ms)end
assert(adds()==1 and s.work.cremationJob.attempts==3 and not s.work.cremationJob.target)
s.now=t+10;Duty.tick(s,ms)
assert(adds()==1 and s.work.cremationJob.attempts==3)
s.now=t+2+30;Duty.tick(s,ms)
assert(adds()==1 and s.work.cremationJob.attempts==1 and not s.work.cremationJob.target)
print('PASS construction, permanent furnace job, safe handoff while patrolling, save recovery, duplicate prevention and timed retry')
