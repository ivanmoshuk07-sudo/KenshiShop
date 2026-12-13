-- Native squad package and member/home verification boundaries.
package.path=assert(arg[1])..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
local function hand(id)
 return {toString=function(self)return self.id end,isNull=function(self)return self.id==nil end,
  setNull=function(self)self.id=nil end,id=id}
end
local function faction(id,player)
 return {getData=function()return {stringID=id}end,isThePlayer=function()return player end}
end
local ks=faction('400-KenshiShop.mod',false)
local player=faction('PLAYER',true)
local origin={getHandle=function()return hand('origin')end,isValid=function()return true end,
  getFaction=function()return ks end,townType=1}
local town={getHandle=function()return hand('town')end,isValid=function()return true end,
  getFaction=function()return player end,withinBordersRange=function(_,p)return p.x<100 end}
local ctx={town='town',townObject=town,key='bar'}
local function ownership(home)
 return {_homeBuilding=hand(home),_homeTown=origin,setHomeBuilding=function(self,h,k)
  assert(k==1 and h:isNull());self._homeBuilding=h
 end}
end
local applications,activations=0,0
local function squad(id,home,loaded)
 local own=ownership(home)
 local p={isDead=false,canRefresh=true,regenerates=true,position=5,
  getPosition=function(self)return {x=self.position,y=0,z=0}end,
  getFaction=function()return ks end,getPlatoonStringID=function()return id end,
  getOwnerships=function()return own end,getSquadType=function()return 1 end,
  squadTemplate={stringID='7800-KenshiShop.mod'}}
 local bb={pkg={},hasContractJob=function()return false end,
  getCurrentPackage=function(self)return self.pkg end,replaceAIPackage=function(self,data)
   applications=applications+1;self.pkg={packageData=data}
  end}
 p.getBlackboard=function()return bb end
 local ms={}
 for i=1,2 do
  local memberOwn=ownership(home)
  local broadcast={homeBuilding=hand(home)}
  local orders={hasOrders=function(self)return self.pending==true end,
   clearOrders=function(self)self.pending=false end,
   getCurrentGoal=function()return {key=function()return 51 end}end}
  local c={position=10,getPosition=p.getPosition,getOwnerships=function()return memberOwn end,
   getFaction=p.getFaction,getStateBroadcast=function()return broadcast end,
   isDead=function()return false end,isPlayerCharacter=function()return false end,
   isBeingCarried=function()return false end,isInCombatMode=function(self)return self.halted==true end,
   isFleeing=function()return false end,getCarryingObject=function()return {isNull=function()return true end}end,
   isDown=function()return true end,isUnconcious=function()return true end,isCrippled=function()return true end,
   getOrdersReciever=function()return orders end}
  ms[i]={key=id..i,char=c}
 end
 p.ms=ms
 if loaded then p.getActivePlatoon=function()return {getSquadSize=function()return #ms end}end end
 return p,ms
end
local first,firstMembers=squad('first','bar',true)
first.squadTemplate.stringID='310-KenshiShop.mod'
ctx.chief=firstMembers[1].char
ctx.chief.getPlatoon=function()return {me=first}end
local other,otherMembers=squad('other','different-town',true)
for _,m in ipairs(otherMembers)do m.char.position=200 end -- serves another town
local unloaded=squad('unloaded','bar',false)
local groups={{first,other},{unloaded}}
local world={gamedata={getData=function(_,id,kind)
 assert(id=='11303-KenshiShop.mod' and kind==72);return {stringID=id}
end}}
function getGameWorld()return world end
package.loaded['Core.Police.Services.Roster']={platoons=function()return groups,true end}
package.loaded['Core.NPC.LiveState']={
 call=function(o,k,...)if o and o[k] then return o[k](o,...) end end,
 halted=function(c)return c.halted,'COMBAT' end}
package.loaded['Core.NPC.Transport']={
 members=function(_,p)return p.ms end,valid=function(p)return p and type(p.x)=='number'end}
package.loaded['Core.NPC.NativeActivation']={ensure=function(_,ms)
 activations=activations+#ms;return true
end}
local touchedIds={}
package.loaded['Core.Police.Services.Despawn']={touched=function(id)return touchedIds[id]==true end}
local Evacuees=require('Core.Police.Services.Evacuees')
assert(not Evacuees.plan({town='town',townObject=town,key='bar'},{bar=true}))
local plan=assert(Evacuees.plan(ctx,{bar=true}))
assert(plan.first.building=='bar' and plan.unloaded and not plan.other)
-- KS.evacPlan(): read-only, mirrors plan and names the skip reason.
local preview=table.concat(Evacuees.inspect(ctx,{bar=true}),'\n')
assert(applications==0,'inspect must not install packages')
assert(preview:find('INCLUDE pid=first',1,true) and preview:find('INCLUDE pid=unloaded',1,true))
assert(preview:find('SKIP HOME_OUTSIDE_SCOPE pid=other',1,true))
assert(preview:find('summary include=2 skip=1 block=0 other=0 plan_result=OK squads=2',1,true),preview)
assert(first:getOwnerships()._homeBuilding:toString()=='bar' and first.canRefresh==true)
local progress={}
firstMembers[1].char.halted=true
firstMembers[1].char:getOrdersReciever().pending=true
local stepDone,stepWhy=Evacuees.step(ctx,plan,progress,0)
assert(not stepDone and stepWhy:find('first:COMBAT',1,true),stepWhy) -- reason names the squad
assert(applications==1 and first:getOwnerships()._homeBuilding:toString()=='bar'
 and firstMembers[1].char:getOrdersReciever():hasOrders())
assert(unloaded:getOwnerships()._homeBuilding:isNull() and unloaded:getOwnerships()._homeTown==origin)
firstMembers[1].char.halted=false
assert(not Evacuees.step(ctx,plan,progress,3) and applications==1)
assert(not Evacuees.step(ctx,plan,progress,5))
assert(applications==2 and activations==2 and not first.regenerates and not first.canRefresh)
assert(not firstMembers[1].char:getOrdersReciever():hasOrders())
assert(first:getOwnerships()._homeBuilding:isNull() and first:getOwnerships()._homeTown==origin)
assert(other:getOwnerships()._homeBuilding:toString()=='different-town')
for _,m in ipairs(firstMembers)do
 assert(m.char:getStateBroadcast().homeBuilding:isNull() and m.char:getOwnerships()._homeTown==origin)
end
firstMembers[1].char.position=140
unloaded.position=130
assert(not Evacuees.step(ctx,plan,progress,10))
assert(applications==2 and activations==2)
firstMembers[2].char.position=145
assert(Evacuees.step(ctx,plan,{},15)) -- reload accepts the verified native package
assert(applications==2 and activations==2)
groups={{other},{}}
local reloading={}
assert(not Evacuees.step(ctx,plan,reloading,20))
assert(not Evacuees.step(ctx,plan,reloading,25))
assert(Evacuees.step(ctx,plan,reloading,30))
-- Platoon.isDead=true while members live (seen in game): still sent away.
-- A loaded squad whose members are all dead is released without a package.
applications=0
local chief2,chief2Members=squad('chief2','bar',true)
chief2.squadTemplate.stringID='310-KenshiShop.mod'
local ctx2={town='town',townObject=town,key='bar',chief=chief2Members[1].char}
ctx2.chief.getPlatoon=function()return {me=chief2}end
local ghost,ghostMembers=squad('ghost','bar',true)
ghost.isDead=true
local corpse,corpseMembers=squad('corpse','bar',true)
for _,m in ipairs(corpseMembers)do m.char.isDead=function()return true end end
groups={{chief2,ghost,corpse},{}}
local plan2=assert(Evacuees.plan(ctx2,{bar=true}))
assert(plan2.chief2 and plan2.ghost and plan2.corpse)
local preview2=table.concat(Evacuees.inspect(ctx2,{bar=true}),'\n')
assert(preview2:find('INCLUDE pid=ghost',1,true) and preview2:find('dead=false platoon_flag_dead=true',1,true),preview2)
assert(preview2:find('INCLUDE pid=corpse',1,true) and preview2:find('dead=true platoon_flag_dead=false',1,true),preview2)
local p2={}
assert(not Evacuees.step(ctx2,plan2,p2,0))
assert(applications==2,'chief2 and the flagged squad receive the retreat package, the dead squad does not')
local function retreating(p)local pkg=p:getBlackboard():getCurrentPackage();return pkg.packageData~=nil end
assert(retreating(chief2) and retreating(ghost) and not retreating(corpse))
assert(corpse:getOwnerships()._homeBuilding:isNull() and ghost:getOwnerships()._homeBuilding:isNull())
for _,ms in ipairs({chief2Members,ghostMembers})do for _,m in ipairs(ms)do m.char.position=150 end end
-- A living service squad outside the plan, still inside town, blocks completion
-- for REMAINING_MINUTES, then the departure completes and names it.
local stray=squad('stray','elsewhere',true)
groups={{chief2,ghost,corpse,stray},{}}
local done,why=Evacuees.step(ctx2,plan2,p2,5)
assert(not done and why=='EVACUATION_SQUAD_REMAINS stray',why)
assert(not Evacuees.step(ctx2,plan2,p2,60))
assert(Evacuees.step(ctx2,plan2,p2,125) and p2.leftBehind=='stray')
-- Members removed by the despawn watcher: wait only for members still inside,
-- and a squad the watcher emptied counts as gone at once (no settle delay).
do
 local walker,walkerMembers=squad('walker','bar',true)
 local vanished=squad('vanished','bar',true)
 groups={{walker},{}}
 local plan3={walker={building='bar',template='7800-KenshiShop.mod'},vanished={building='bar',template='7800-KenshiShop.mod'}}
 touchedIds.walker=true;touchedIds.vanished=true
 applications=0
 walkerMembers[1].char.position=150;walkerMembers[2].char.position=10
 local done,why=Evacuees.step(ctx2,plan3,{},200)
 assert(not done and why=='walker:EVACUATION_SQUAD_EN_ROUTE',why)
 assert(applications==0,'a squad the watcher is removing gets no new package')
 walkerMembers[2].char.position=150
 assert(Evacuees.step(ctx2,plan3,{},300),'everyone left or removed: departure completes without waiting for vanished')
 touchedIds={}
end
-- KS.expel(): a homeless straggler inside town is sent with the same retreat;
-- a squad still serving an active shop is skipped; squads outside are ignored.
applications=0
local lost=squad('lost',nil,true)
local busy=squad('busy','shop',true)
local away,awayMembers=squad('away',nil,true)
for _,m in ipairs(awayMembers)do m.char.position=300 end
groups={{lost,busy,away},{}}
local Store=require('Core.Police.Services.Store')
assert(Store.load({sdata={}})~=nil and Store.evacuationReady())
local listed=table.concat(Evacuees.expel(town,'town',false),'\n')
assert(applications==0,'preview must not send anyone')
assert(listed:find('WOULD_SEND pid=lost',1,true) and listed:find('why=NO_HOME',1,true),listed)
assert(listed:find('SKIP ACTIVE_SERVICE pid=busy',1,true) and not listed:find('pid=away',1,true),listed)
local sent=table.concat(Evacuees.expel(town,'town',true),'\n')
assert(applications==1 and sent:find('SENT pid=lost',1,true),sent)
assert(retreating(lost) and not retreating(busy) and not retreating(away))
assert(Store.retiredPlatoon('lost') and not Store.retiredPlatoon('busy'),'a sent straggler joins the departed set for the despawn watcher')
assert(sent:find('summary town=town mode=SEND to_send=1 sent=1 already_outside=0 failed=0 skipped_active=1',1,true),sent)
-- 1.1.5: the undertaker has no native home (crematorium is not accepted as one);
-- his crematorium, the mission target of his package, puts him in scope.
-- Before this fix he blocked the whole departure with SERVICE_HOME_LOADING.
do
 applications=0
 local chief3,chief3Members=squad('chief3','bar',true)
 chief3.squadTemplate.stringID='310-KenshiShop.mod'
 local ctx3={town='town',townObject=town,key='bar',chief=chief3Members[1].char}
 ctx3.chief.getPlatoon=function()return {me=chief3}end
 local digger=squad('digger',nil,true)
 digger.squadTemplate.stringID='11601-KenshiShop.mod'
 local bb=digger:getBlackboard()
 bb.pkg={missionTarget=hand('crem')}
 bb.targetTown=town
 groups={{chief3,digger},{}}
 local plan4,why4=Evacuees.plan(ctx3,{bar=true,crem=true})
 assert(plan4 and plan4.digger and plan4.digger.building=='crem',tostring(why4))
 local seen=table.concat(Evacuees.inspect(ctx3,{bar=true,crem=true}),'\n')
 assert(seen:find('INCLUDE pid=digger',1,true) and seen:find('home=crem home_source=MISSION_TARGET',1,true),seen)
 -- Crematorium outside the departure scope: he serves our town, so wait.
 local plan5,why5=Evacuees.plan(ctx3,{bar=true})
 assert(not plan5 and why5=='EVACUATION_SERVICE_HOME_LOADING digger',tostring(why5))
 -- Other roles never use the mission target as a home.
 local guard=squad('guard',nil,true)
 guard:getBlackboard().pkg={missionTarget=hand('bar')}
 guard:getBlackboard().targetTown=town
 groups={{chief3,guard},{}}
 local plan6,why6=Evacuees.plan(ctx3,{bar=true})
 assert(not plan6 and why6=='EVACUATION_SERVICE_HOME_LOADING guard',tostring(why6))
 -- The undertaker leaves with a null home handle; nothing to clear.
 groups={{chief3,digger},{}}
 for _,m in ipairs(digger.ms)do m.char:getOwnerships()._homeBuilding=hand(nil);m.char:getStateBroadcast().homeBuilding=hand(nil)end
 digger:getOwnerships()._homeBuilding=hand(nil)
 local done=Evacuees.step(ctx3,plan4,{},400)
 assert(not done and retreating(digger),'undertaker receives the native retreat')
end
print('Police evacuation native plan, safety, loaded/unloaded retreat, reload, scope and expel OK')
