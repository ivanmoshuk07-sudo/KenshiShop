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
function getGameWorld()
 return {getTimeStamp_inGameHours=function()
  return {getTotalHours=function()return clock end}
 end}
end
local function advance(minutes)
 clock=clock+minutes/60
 for _=1,20 do for _,callback in pairs(hooks)do callback() end end
end
package.loaded.Diagnostics={console=function()end,error=function(message)error(message)end}
for _,name in ipairs({'Bar','Engineering','Armour','Weapons','Robotics','Police'})do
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

package.loaded['Core.NPC.NativeCare']={tick=function()error('corpse is not a rescue patient')end}
package.loaded['Core.NPC.PostDuty']={tick=function()error('undertaker does not occupy a scripted post')end}
local Duty=require('Core.NPC.Duty')
local Tavern=require('Core.NPC.Rest')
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
 local leaderJobs={{key=58,priority=3,weight=1}}
 function leaderJobs:removeAt(slot)table.remove(self,slot)end
 local bb={leaderJobs=leaderJobs}
 function bb:addSquadJob(who,task,subject,priority,weight,targeting,ending,first,last)
  assert(who==2 and (task==156 or task==87) and priority==1 and targeting==0 and ending==0 and first==0 and last==24)
  assert(enabled and #jobs==2)
  self.leaderJobs[#self.leaderJobs+1]={key=task,subject=subject,priority=priority,weight=weight,startTime=first,endTime=last}
 end
 local o={
  getPermajobCount=function()return #jobs end,
  getPermajobData=function(_,i)return jobs[i+1]end,
  isJobsEnabled=function()return enabled end,
  setJobsEnabled=function(_,value)enabled=value end,
  hasOrders=function()return false end,
  getCurrentGoal=function()return {key=function()return enabled and 137 or 0 end}end,
  setNeedGOAP=function()error('must not interrupt native corpse work')end,
 }
 local c={getOrdersReciever=function()return o end,getBlackboard=function()return bb end,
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
  enabled=true
 end
 local s={cfg=Config.copy(Config.undertaker),building=b,work={done=false},now=1,key=id}
 local ms={{key='joe-'..id,char=c}}
 return s,ms,jobs,o,function(v)busy=v end,function()return adds end,leaderJobs
end
local s,ms,jobs,orders,setBusy,adds,leaderJobs=assignment('a')
assert(Duty.tick(s,ms) and adds()==0)
s.work.done=true
setBusy(true)
assert(Duty.tick(s,ms) and adds()==0 and s.work.cremationJob.attempts==0)
setBusy(false)
assert(Duty.tick(s,ms) and adds()==1 and #jobs==2)
assert(s.work.cremationJob.target=='furnace-a')
assert(s.duty.members['joe-a'].state=='NATIVE_TASK_137')
s.now=3;Duty.tick(s,ms)
assert(s.work.postAudit.rows['joe-a'].result=='CORPSE_DISPOSAL_ACTIVE')
assert(s.work.postAudit.rows['joe-a'].post=='furnace-a')
assert(Duty.tick(s,ms) and adds()==1)
assert(#leaderJobs==1)

local foreign=building('foreign-bar',true,true,'100-KenshiShop.mod')
foreign.town='foreign-town'
local partial=building('partial-bar',true,false,'100-KenshiShop.mod')
local near=building('near-bar',true,true,'100-KenshiShop.mod');near.x=5
local far=building('far-bar',true,true,'100-KenshiShop.mod');far.x=30
for _,tavern in ipairs({foreign,partial,far,near})do Tavern.observe(tavern)end
setBusy(true)
assert(Duty.tick(s,ms) and #leaderJobs==1)
setBusy(false)
s.now=18
assert(Duty.tick(s,ms) and #leaderJobs==2)
assert(leaderJobs[2].subject:toString()=='near-bar')
assert(leaderJobs[1].key==58 and #jobs==2 and adds()==1)

-- A load recovers the native job, even if Joe is outside the delivery radius.
Tavern.resetSession()
orders:setJobsEnabled(false)
s.work={done=true}
assert(Duty.tick(s,ms) and adds()==1 and orders:isJobsEnabled())
assert(s.work.cremationJob.target=='furnace-a')
assert(#leaderJobs==2 and leaderJobs[2].subject:toString()=='near-bar')

near.isDestroyed=function()return true end
Tavern.observe(far)
s.now=33
assert(Duty.tick(s,ms) and #leaderJobs==2 and leaderJobs[2].subject:toString()=='far-bar')
far.isDestroyed=function()return true end
s.now=48
assert(Duty.tick(s,ms) and #leaderJobs==1 and leaderJobs[1].key==58)
assert(#jobs==2 and adds()==1)
local second,secondMS,_,_,_,secondAdds=assignment('b')
second.work.done=true
assert(Duty.tick(second,secondMS) and secondAdds()==1 and second.work.cremationJob.target=='furnace-b')

-- Joe uses the native default task of a verified free chair in his tavern.
Tavern.resetSession()
local sittingBar=building('sitting-bar',true,true,'100-KenshiShop.mod')
local seat=building('tavern-seat',true,true,'3461-otto.mod')
function seat:furnitureParentBuilding()return sittingBar end
function seat:isPhysical()return true end
function seat:getIsOutsideFurniture()return false end
local free=false
local c=secondMS[1].char
function c:getHandle()return handle('joe-b')end
local machine={
 getSpecialFunction=function()return 17 end,
 getDefaultTask=function()return 87 end,
 getHandle=function()return seat:getHandle()end,
 couldIOperate=function(_,who)assert(who:toString()=='joe-b');return true end,
 isFreeSlot=function()return free end,
}
function seat:getUseableStuff()return machine end
function sittingBar:findAllFurnitureWithFunction(out,key)
 assert(key==17)
 out[1]=seat
end
lektor={new=function(kind)assert(kind=='Building*');return {}end}
Tavern.observe(sittingBar)
second.now=20;Duty.tick(second,secondMS)
local seatJobs=c:getBlackboard().leaderJobs
assert(#seatJobs==2 and seatJobs[2].key==156 and seatJobs[2].subject:toString()=='sitting-bar')
free=true;second.now=35;Duty.tick(second,secondMS)
assert(#seatJobs==2 and seatJobs[2].key==87 and seatJobs[2].priority==1)
assert(seatJobs[2].subject:toString()=='tavern-seat' and secondAdds()==1)
local assigned=seatJobs[2]
second.now=50;Duty.tick(second,secondMS)
assert(#seatJobs==2 and seatJobs[2]==assigned and secondAdds()==1)
lektor=nil
print('PASS Joe uses a verified native chair job without replacing his furnace job')

-- A different furnace job must never be overwritten or duplicated.
jobs[1].subject=handle('furnace-other')
s.work={done=true}
for _=1,5 do Duty.tick(s,ms)end
assert(adds()==1 and s.work.cremationJob.attempts==3 and not s.work.cremationJob.target)
print('PASS construction, permanent furnace job, same-town tavern rest, save recovery and duplicate prevention')

Tavern.resetSession()
local tower=building('tower',true,true,Config.tower)
local tavern=building('tavern',true,true,'100-KenshiShop.mod')
local otherTown=building('other-town-tavern',true,true,'100-KenshiShop.mod');otherTown.town='other-town'
Tavern.observe(otherTown)
Tavern.observe(tavern)
local names={[2]='leaderJobs',[0]='squadJobs',[1]='squadJobs2'}
for _,entry in ipairs({
 {Config.copy('311-KenshiShop.mod'),'tavern',{{0,6},{23,24}}},
 {Config.forHire(1),'tavern',{{6,23}}},
 {Config.forHire(2,Config.hired),'tower',{{0,6},{23,24}}},
})do
 local cfg,target,hours=table.unpack(entry)
 local bb={}
 for _,name in pairs(names)do
  bb[name]={{key=58,priority=3,weight=1}}
  bb[name].removeAt=function(self,slot)table.remove(self,slot)end
 end
 function bb:addSquadJob(who,task,subject,priority,weight,targeting,ending,first,last)
  assert(task==156 and priority==1 and targeting==0 and ending==0)
  local jobs=self[names[who]]
  jobs[#jobs+1]={key=task,subject=subject,priority=priority,weight=weight,startTime=first,endTime=last}
 end
 local squad={}
 for i=1,3 do
  local _,testMembers=assignment('patrol-'..i)
  local m=testMembers[1]
  m.char.getBlackboard=function()return bb end
  m.char.getOrdersReciever=function()return {
   hasOrders=function()return false end,
   getCurrentGoal=function()return {key=function()return 58 end,priority=3}end,
   setNeedGOAP=function()error('rest cannot interrupt urgent care')end,
  }end
  squad[i]=m
 end
 local state={cfg=cfg,building=tower,key='tower',work={done=true,leader=squad[1].key},now=359}
 for _,now in ipairs({359,360,1379,1380,1440,1800})do
  state.now=now;Tavern.tick(state,squad)
  assert(state.work.rest.ready and state.work.rest.status==target)
  for _,name in pairs(names)do
   local jobs=bb[name]
   assert(#jobs==#hours+1 and jobs[1].key==58)
   for i,shift in ipairs(hours)do
    local job=jobs[i+1]
    assert(job.subject:toString()==target and job.startTime==shift[1] and job.endTime==shift[2])
   end
  end
 end
end
print('PASS all three native patrol rest schedules, unchanged follower and urgent tasks, no duplicated goals at shift boundaries')
