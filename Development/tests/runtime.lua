-- Behavioral tests with fake engine objects; these do not simulate the Kenshi AI.
local root=assert(arg[1],'scripts path required')
package.path=root..'/?.lua;'..root..'/?/init.lua;'..package.path
local passed=0
local function test(name,fn) fn();passed=passed+1;print('PASS '..name)end
local Log={console=function()end,error=function()end}
package.loaded.Diagnostics=Log
package.loaded['Core.NPC.NativeNodes']={ensure=function()return true end}
local Live=require('Core.NPC.LiveState')
local Work=require('Core.NPC.RoleAI')
local LegacyGoals=require('Core.NPC.NativeGoals')
local function legacyFixture(entries)
 local orders={goals={{},{},{},{},{}},removed=0,wakes=0}
 for _,entry in ipairs(entries)do
  orders.goals[entry[1]][#orders.goals[entry[1]]+1]={weight=entry[3],key=function()return entry[2]end}
 end
 function orders:removeGoal(key)
  self.removed=self.removed+1
  for _,tasks in ipairs(self.goals)do
   for i=#tasks,1,-1 do if tasks[i]:key()==key then table.remove(tasks,i)end end
  end
 end
 function orders:setNeedGOAP()self.wakes=self.wakes+1 end
 return {getOrdersReciever=function()return orders end},orders
end
test('legacy migration finds marked goals in every native priority bucket and removes them once',function()
 for bucket=1,5 do
  local c,o=legacyFixture({{bucket,1,1.082},{4,58,1}})
  local ok,removed=LegacyGoals.remove(c,1)
  assert(ok and removed and o.removed==1 and o.wakes==1 and #o.goals[4]==1)
  local again,changed=LegacyGoals.remove(c,1)
  assert(again and not changed and o.removed==1 and o.wakes==1)
 end
 assert(LegacyGoals.set==nil and LegacyGoals.routine==nil and LegacyGoals.clearRoutine==nil)
end)
test('legacy migration preserves unmarked native and player goals',function()
 local c,o=legacyFixture({{2,1,1},{3,30,2},{4,58,1}})
 for _,key in ipairs({1,30,5})do local ok,removed=LegacyGoals.remove(c,key);assert(ok and not removed)end
 assert(o.removed==0 and o.wakes==0 and #o.goals[2]==1 and #o.goals[3]==1 and #o.goals[4]==1)
end)
test('legacy migration preserves foreign same-key goals in either encounter order',function()
 for _,entries in ipairs({{{2,1,1.082},{4,1,1}},{{2,1,1},{4,1,1.082}}})do
  local c,o=legacyFixture(entries);local ok,removed=LegacyGoals.remove(c,1)
  assert(ok and not removed and o.removed==0 and o.wakes==0 and #o.goals[2]==1 and #o.goals[4]==1)
 end
end)
local label,replaceCount,setupCount,failMember,busy,carrying
local player={isThePlayer=function()return true end}
local town={getHandle=function()return {toString=function()return 'town'end}end,getFaction=function()return player end}
local origin={townType=2,isValid=function()return true end,getHandle=function()return {toString=function()return 'origin'end}end,
 getGameData=function()return {stringID='origin-data'}end}
local faction={getData=function()return {stringID='400-KenshiShop.mod'}end,isThePlayer=function()return false end,
 isNotARealFaction=function()return false end,relations={isEnemy=function()return false end}}
origin.getFaction=function()return faction end
origin.getPosition=function()return {x=100,y=0,z=0}end
function getSharedKing()return {townList={getAllTowns=function()return {{getHandle=function()return {toString=function()return 'origin'end,getTown=function()return origin end}end}}end}}end
local owns={_homeBuilding={toString=function()return 'home'end},_homeTown=origin}
function owns:setHomeBuilding(h)self._homeBuilding=h end
function owns:setHomeTown(t)self._homeTown=t end
local currentPackage={}
local bb={getCurrentPackage=function()return currentPackage end,getMissionTown=function()return currentPackage.missionTown end,getCurrentTownLocation=function()return town end,getCurrentAIPackageName=function()return label end,
 replaceAIPackage=function(_,data)label=data.name;currentPackage={};replaceCount=replaceCount+1 end}
local patrolJobFields={'leaderJobs','squadJobs','squadJobs2'}
local function member(key)
 local state={}
 local c={getStateBroadcast=function()return state end,getHandle=function()return {toString=function()return key end}end,
  getOwnerships=function()return owns end,
  getOrdersReciever=function()return {goals={},setNeedGOAP=function()end,hasOrders=function()return false end}end,
  getBlackboard=function()return bb end,
  getCarryingObject=function()return {isNull=function()return not carrying end}end,
  getAI=function()return {resultsCache={resetAllCaches=function()end}}end,
  reThinkCurrentAIAction=function()end,setupPlatoonAI=function() if failMember==key then error('temporarily unavailable')end;setupCount=setupCount+1 end}
 for _,name in ipairs({'isDead','isDown','isUnconcious','isCrippled','isBeingCarried','isInCombatMode','isFleeing'})do c[name]=function()return busy end end
 return {key=key,char=c}
end
local a,b=member('leader'),member('mate')
local ap={getSquadLeader=function()return a.char end,getSquadSize=function()return 2 end}
local p={getSquadType=function()return 1 end,getFaction=function()return faction end,getActivePlatoon=function()return ap end,getOwnerships=function()return owns end}
local gm={getData=function(_,id)return {name='KSB2 Indoor guards'}end}
function getGameWorld()return {gamedata=gm}end
local function state()
 owns._homeTown=origin;currentPackage={};p.myBaseHomeTownData=nil
 label='KS Medic Robotics Rescue';replaceCount=0;setupCount=0;failMember=nil;busy=false;carrying=false
 for _,field in ipairs(patrolJobFields)do
  bb[field]={removeAt=function(self,index)table.remove(self,index)end}
 end
 return {cfg={shop='bar',role='guard',count=2,faction='400-KenshiShop.mod'},key='home',platoon=p,building={getHandle=function()return {toString=function()return 'home'end}end,getFaction=function()return faction end,getTown=function()return town end,getPosition=function()return {x=0,y=0,z=0}end}}
end
test('roles choose 24h/day/guard/chief/patrol packages',function()
 for _,x in ipairs({{'bar','trader','10000'},{'robotics','trader','10000'},{'engineering','trader','10001'},
  {'weapons','trader','10001'},{'armour','trader','10001'},{'bar','guard','10002'},
  {'police','chief','10003'},{'police','patrol','12100'},{'bar','cat','12000'}})do
  local id=Work.package({shop=x[1],role=x[2]});assert(id==x[3]..'-KenshiShop.mod')
 end
end)
test('saved patrols and tower guards adopt their current packages and release only marked rest jobs',function()
 local Config=require('Core.Police.Services.Config')
 local originalLookup=gm.getData
 for _,entry in ipairs({
  {Config.copy('311-KenshiShop.mod'),'KS Day patrol and tavern rest','12100-KenshiShop.mod','KS Day patrol and recovery'},
  {Config.forHire(1),'KS Night patrol and tavern rest','12101-KenshiShop.mod','KS Night patrol and recovery'},
  {Config.copy('311-KenshiShop.mod'),'KSB2 Town patrol','12100-KenshiShop.mod','KS Day patrol and recovery'},
  {Config.forHire(1),'KSB3 Hired night patrol','12101-KenshiShop.mod','KS Night patrol and recovery'},
  {Config.forHire(2,Config.hired),'KS Day patrol and tower rest','12100-KenshiShop.mod','KS Day patrol and recovery'},
 })do
  local s=state();s.cfg=entry[1];label=entry[2];s.cfg.count=2
  gm.getData=function(_,id,kind)
   assert(id==entry[3] and kind==72)
   return {name=entry[4]}
  end
  for _,field in ipairs(patrolJobFields)do
   local jobs=bb[field]
   jobs[1]={key=156,priority=1,weight=1.085}
   jobs[2]={key=156,priority=1,weight=1}
   jobs[3]={key=148,priority=2,weight=1}
  end
  assert(Work.isWorkingPackage(s.cfg,label))
  assert(Work.ensure(s,{a,b}) and Work.ensure(s,{a,b}))
  assert(label==entry[4] and replaceCount==1)
  for _,field in ipairs(patrolJobFields)do
   local jobs=bb[field]
   assert(#jobs==2 and jobs[1].weight==1 and jobs[2].key==148)
  end
 end
 gm.getData=originalLookup
end)
test('handoff once; successful audit is idempotent',function()
 local s=state();assert(Work.ensure(s,{a,b}));assert(Work.ensure(s,{a,b}));assert(replaceCount==1 and setupCount==2)
end)
test('both patrols switch to bar rest and resume across shift boundaries and reload',function()
 local original=gm.getData
 for _,night in ipairs({false,true})do
  local s=state()
  s.cfg.role,s.cfg.shop,s.cfg.patrolNight='patrol','police',night
  gm.getData=function(_,id)
   local expected,name=Work.package(s.cfg,s.now);assert(id==expected)
   return {name=name}
  end
  for _,minute in ipairs({359,360,361,1379,1380,1381,1800})do
   s.now=minute
   local off=(minute%1440>=360 and minute%1440<1380)==night
   local expected=off and 'KS Patrol hang out in a bar' or
    (night and 'KS Night patrol and recovery' or 'KS Day patrol and recovery')
   assert(Work.ensure(s,{a,b}) and label==expected)
   local count=replaceCount
   assert(Work.ensure(s,{a,b}) and replaceCount==count)
   if minute==361 then s.work=nil end
  end
  label='External contract';s.now=2820
  assert(not Work.ensure(s,{a,b}) and label=='External contract')
 end
 gm.getData=original
end)
test('upgrading a patrol releases its saved tower post and preserves a foreign post',function()
 local s=state();s.cfg.shop='police';s.cfg.role='patrol';label='KSB2 Town patrol'
 local previousLookup,previousA,previousB=gm.getData,a.char.getOrdersReciever,b.char.getOrdersReciever
 gm.getData=function(_,id)assert(id=='12100-KenshiShop.mod');return {name='KS Day patrol and recovery'}end
 local function savedPost(w)
  local _,orders=legacyFixture({{2,51,w}})
  orders.hasOrders=function()return false end
  orders.getCurrentGoal=function()return {key=function()return 51 end}end
  return orders
 end
 local ours,foreign=savedPost(1.089),savedPost(1)
 a.char.getOrdersReciever=function()return ours end;b.char.getOrdersReciever=function()return foreign end
 assert(Work.ensure(s,{a,b}) and Work.ensure(s,{a,b}))
 assert(ours.removed==1 and foreign.removed==0 and replaceCount==1)
 gm.getData,a.char.getOrdersReciever,b.char.getOrdersReciever=previousLookup,previousA,previousB
end)
test('undertaker keeps furnace work and drops only marked tavern jobs',function()
 local s=state()
 -- test18: the undertaker has no dwelling; the furnace is bound through
 -- Core.Crematorium.Binding (claim + package mission target).
 local Binding=require('Core.Crematorium.Binding')
 Binding.reset()
 local furnace={getSpecialFunction=function()return 11 end,getDefaultTask=function()return 136 end,
  getHandle=function()return {toString=function()return 'furnace'end}end}
 local b=s.building
 b.getGameData=function()return {stringID='106-KenshiShop.mod'}end
 b.isValid=function()return true end;b.isDestroyed=function()return false end;b.isPhysical=function()return true end
 b.getUseableStuff=function()return furnace end
 local buildingHandle={toString=function()return 'home'end}
 b.getHandle=function()return buildingHandle end
 p.squadTemplate={stringID='11601-KenshiShop.mod'}
 p.getPlatoonStringID=function()return 'KS Town Merchants_13'end
 local homeBefore=owns._homeBuilding
 -- test18: the undertaker is a roaming squad (SquadType 2), not a resident.
 local squadType=1
 local originalGetType=p.getSquadType
 p.getSquadType=function()return squadType end
 p.setSquadType=function(_,k)squadType=k end
 local originalSize,originalLookup=ap.getSquadSize,gm.getData
 local nodes=package.loaded['Core.NPC.NativeNodes']
 local originalEnsure=nodes.ensure
 ap.getSquadSize=function()return 1 end
 gm.getData=function(_,id,kind)
  assert(id=='12001-KenshiShop.mod' and kind==72)
  return {name='KS Undertaker service and patrol'}
 end
 nodes.ensure=function()error('crematorium has no service posts')end
 s.cfg={shop='crematorium',role='undertaker',count=1,faction='400-KenshiShop.mod'}
 assert(Work.isWorkingPackage(s.cfg,'KS Undertaker duty'))
 label='KS Undertaker service'
 assert(Work.isWorkingPackage(s.cfg,label))
 bb.leaderJobs[1]={key=87,priority=1,weight=1.085}
 bb.leaderJobs[2]={key=152,priority=1,weight=1.085}
 bb.leaderJobs[3]={key=156,priority=1,weight=1.085}
 bb.leaderJobs[4]={key=87,priority=1,weight=1}
 bb.leaderJobs[5]={key=137,priority=2,weight=1}
 -- Without a furnace claim the role waits and installs nothing.
 assert(not Work.ensure(s,{a}) and replaceCount==0)
 assert(Binding.claim(p,b) and Binding.attested(s))
 assert(Work.ensure(s,{a}) and Work.ensure(s,{a}))
 assert(replaceCount==1 and setupCount==1 and s.work.done)
 assert(label=='KS Undertaker service and patrol' and currentPackage.missionTown:toString()=='town')
 assert(currentPackage.missionTarget==buildingHandle and Binding.verify(s,bb))
 assert(#bb.leaderJobs==2 and bb.leaderJobs[1].weight==1 and bb.leaderJobs[2].key==137)
 assert(bb.targetTown==town and owns._homeTown==origin)
 -- No dwelling is written for the furnace.
 assert(owns._homeBuilding==homeBefore and squadType==2)
 nodes.ensure=originalEnsure
 ap.getSquadSize,gm.getData=originalSize,originalLookup
 p.squadTemplate,p.getPlatoonStringID=nil,nil
 p.getSquadType,p.setSquadType=originalGetType,nil
 Binding.reset()
end)
test('combat defers handoff without spending retry budget',function()
 local s=state();busy=true;for i=1,8 do assert(not Work.ensure(s,{a,b}))end
 assert(replaceCount==0 and s.work.tries==0);busy=false;assert(Work.ensure(s,{a,b}))
end)
test('carrying a rescued character defers handoff',function()
 local s=state();carrying=true;assert(not Work.ensure(s,{a,b}));assert(replaceCount==0)
end)
test('native/player orders defer package replacement without using retry budget',function()
 local s=state();local old=a.char.getOrdersReciever
 a.char.getOrdersReciever=function()return {hasOrders=function()return true end}end
 assert(not Work.ensure(s,{a,b}));assert(replaceCount==0 and s.work.tries==0)
 a.char.getOrdersReciever=old;assert(Work.ensure(s,{a,b}))
end)
test('finishing native bed actions defer package reset even after the carried handle becomes empty',function()
 for _,task in ipairs({70,99,100,106})do
  local s=state();local old=a.char.getOrdersReciever
  a.char.getOrdersReciever=function()return {hasOrders=function()return false end,
   getCurrentGoal=function()return {key=function()return task end}end}end
  assert(not Work.ensure(s,{a,b}) and setupCount==0 and replaceCount==0 and s.work.tries==0)
  a.char.getOrdersReciever=old
 end
end)
test('missing origin is repaired without assigning the player town',function()
 local s=state();owns._homeTown=nil
 local calls=0
 owns.setHomeTown=function(self,t,kind)assert(t==origin and kind==1);self._homeTown=t;calls=calls+1 end
 assert(Work.ensure(s,{a,b}));assert(calls==1 and bb.targetTown==town)
 owns.setHomeTown=function(self,t)self._homeTown=t end
end)
test('partial member setup retries without replacing package again',function()
 local s=state();failMember='mate';assert(not Work.ensure(s,{a,b}));assert(setupCount==1)
 failMember=nil;assert(Work.ensure(s,{a,b}));assert(replaceCount==1 and setupCount==2)
end)
test('saved matching package still finishes member setup',function()
 local s=state();label='KSB2 Indoor guards';assert(Work.ensure(s,{a,b}));assert(replaceCount==0 and setupCount==2)
end)
test('saved packages through beta.1 migrate once without restocking',function()
 for _,old in ipairs({'KS Native Indoor guards','KS82 Indoor guards','KS83 Indoor guards','KS84 Indoor guards','KS85 Indoor guards','KS86 Indoor guards','KS87 Indoor guards','KS90 Indoor guards'})do
  local s=state();label=old
  assert(Work.isWorkingPackage(s.cfg,label));assert(Work.ensure(s,{a,b}))
  assert(not s.work.upgraded and label=='KSB2 Indoor guards' and replaceCount==1)
  assert(Work.ensure(s,{a,b}) and replaceCount==1)
 end
end)
test('all saved shop, chief and patrol roles adopt current packages exactly once after care ends',function()
 local originalSize=ap.getSquadSize;local originalLookup=gm.getData
 local ids={['10000-KenshiShop.mod']='KSB2 Trader 24h',['10001-KenshiShop.mod']='KSB2 Trader 06-23',
  ['10002-KenshiShop.mod']='KSB2 Indoor guards',['10003-KenshiShop.mod']='KSB2 Police chief',['12100-KenshiShop.mod']='KS Day patrol and recovery'}
 gm.getData=function(_,id)assert(ids[id]);return {name=ids[id]}end
 for _,cfg in ipairs({{'bar','trader',1,'Trader 24h'},{'robotics','trader',1,'Trader 24h'},
  {'weapons','trader',1,'Trader 06-23'},{'armour','trader',1,'Trader 06-23'},{'engineering','trader',1,'Trader 06-23'},
  {'bar','guard',2,'Indoor guards'},{'weapons','guard',2,'Indoor guards'},{'armour','guard',2,'Indoor guards'},
  {'engineering','guard',2,'Indoor guards'},{'police','chief',1,'Police chief'},{'police','patrol',3,'Town patrol'}})do
  local s=state();s.cfg.shop=cfg[1];s.cfg.role=cfg[2];s.cfg.count=cfg[3]
  local members={a,b,member('third')};for i=3,cfg[3]+1,-1 do members[i]=nil end
  ap.getSquadSize=function()return cfg[3]end
  label='KS90 '..cfg[4];assert(Work.isWorkingPackage(s.cfg,label))
  carrying=true;assert(not Work.ensure(s,members) and replaceCount==0)
  carrying=false;assert(Work.ensure(s,members) and replaceCount==1 and setupCount==cfg[3])
  local _,expected=Work.package(s.cfg)
  assert(label==expected and not s.work.upgraded)
  assert(Work.ensure(s,members) and replaceCount==1 and setupCount==cfg[3])
 end
 ap.getSquadSize=originalSize;gm.getData=originalLookup
end)
test('setup failures stop after three attempts',function()
 local s=state();failMember='leader';for i=1,10 do assert(not Work.ensure(s,{a,b}))end
 assert(s.work.tries==3 and replaceCount==0)
end)
local Catalog=require('Core.NPC.Catalog')
local function data(sid,name,refs,kind)
 local d={stringID=sid,name=name,type=kind or 52,refs=refs or {},idata={},fdata={},lists={}}
 function d:rows(cat)return cat=='vendors' and self.refs or self.lists[cat] or {} end
 function d:getListSize(cat)return #self:rows(cat) end
 function d:getFromList(cat,i)local v=self:rows(cat)[i+1];return v and v[1]end
 function d:getValueFromList(cat,i)local v=self:rows(cat)[i+1];return {v[2],v[3],v[4]}end
 function d:clearList(cat)if cat=='vendors'then self.refs={}else self.lists[cat]={}end end
 function d:addToList(cat,sid,x,y,z)local rows=self:rows(cat);rows[#rows+1]={sid,x,y,z}end
 return d
end
local own=data('307-KenshiShop.mod','KS Weapons',{{'fallback',100,0,0}})
local native=data('native','Scrap House',{{'scraplist',80,2,3}})
own.idata['gear artifacts base value']=500;native.idata['gear artifacts base value']=0;native.idata['vendor money']=100000;native.fdata['vendors refresh time']=24
local fallback=data('fallback','weapons',{},49);local scrap=data('scraplist','Scraphouse stock',{},49)
local faction=data('400-KenshiShop.mod','Our faction',{},10)
local skeletons=data('42088-rebirth.mod','Skeletons',{},10)
for i,v in ipairs({0,0,2,80,110,50})do skeletons.idata['armors '..(i-1)]=v end
local records={[own.stringID]=own,native=native,fallback=fallback,scraplist=scrap,[faction.stringID]=faction,[skeletons.stringID]=skeletons}
gm={mainList={[own]=true,[native]=true},getData=function(_,sid)return records[sid]end}
test('catalog copies native stock refs, weights and quality; source unchanged',function()
 assert(Catalog.prepare({role='trader',shop='weapons',template=own.stringID}))
 assert(own.refs[1][1]=='scraplist' and own.refs[1][2]==80 and own.refs[1][3]==2 and own.refs[1][4]==3)
 assert(own.idata['gear artifacts base value']==0);assert(own.idata['vendor money']==100000 and native.refs[1][1]=='scraplist')
end)
test('catalog rejects missing referenced data',function()
 local bad=data('bad','KS missing',{{'nonexistent',1,0,0}});records.bad=bad
 assert(not Catalog.prepare({role='trader',shop='bar',template='bad'}))
end)
test('catalog uses normal native refresh, setup once; repeated normal refresh remains native time-gated',function()
 local n,setup=0,0
 local active={getHasVendorList=function()return true end,getIsTrader=function()return true end,
  setupTraderBuildings=function()setup=setup+1 end,refreshInventory=function(_,first)assert(first==false);n=n+1 end}
 local s={work={done=true},cfg={role='trader',shop='weapons',template=own.stringID},platoon={getActivePlatoon=function()return active end}}
 assert(Catalog.ensure(s,{}));assert(Catalog.ensure(s,{}));assert(n==2 and setup==1)
end)
test('non-traders never get vendor setup',function()assert(Catalog.ensure({cfg={role='guard'}},{}))end)
test('stable native IDs work with translated names and no squad enumeration',function()
 local scrap=data('56154-rebirth.mod','Хламилище',{{'52319-rebirth.mod',100,0,0},{'56149-rebirth.mod',7,0,0},{'49375-rebirth.mod',30,0,0}})
 local mech=data('44855-rebirth.mod','Механическая лавка',{{'1502-gamedata.base',100,0,0}})
 local weapon=data('weap83','Свой продавец',{{'fallback',1,0,0}})
 local eng=data('eng83','Свой инженер',{{'fallback',1,0,0}})
 scrap.lists['special items']={{'rare-item',2,4,100}}
 weapon.lists['weapon level']={{'obsolete-level',1,0,0}}
 records[scrap.stringID]=scrap;records[mech.stringID]=mech;records.weap83=weapon;records.eng83=eng
 for _,sid in ipairs({'52319-rebirth.mod','56149-rebirth.mod','49375-rebirth.mod','1502-gamedata.base'})do records[sid]=data(sid,'Локализованный набор',{},49)end
 gm.mainList={}
 local ok,profile=Catalog.prepare({role='trader',shop='weapons',template='weap83'})
 assert(ok and profile.source=='56154-rebirth.mod' and #weapon.refs==3)
 assert(weapon.lists['special items'][1][2]==2 and #weapon.lists['weapon level']==0)
 local yes,engineering=Catalog.prepare({role='trader',shop='engineering',template='eng83'})
 assert(yes and engineering.source=='44855-rebirth.mod' and #eng.refs==3)
 assert(eng.refs[2][1]=='49375-rebirth.mod' and eng.refs[2][2]==30)
 assert(eng.refs[3][1]=='56149-rebirth.mod' and eng.refs[3][2]==7)
 assert(#scrap.refs==3 and #mech.refs==1 and scrap.lists['special items'][1][2]==2)
end)
test('bar contains native food, drink, medical and expedition lists, donor unchanged',function()
 local original=data('58699-rebirth.mod','Бар Края Мира',{{'1973-gamedata.base',100,0,0},{'44862-rebirth.mod',80,2,3},{'posters',10,0,0}})
 records[original.stringID]=original
 for _,sid in ipairs({'1973-gamedata.base','44862-rebirth.mod','posters'})do records[sid]=data(sid,'Набор',{},49)end
 local bar=data('bar84','Свой бар',{{'1973-gamedata.base',100,0,0}});records.bar84=bar
 local ok,profile=Catalog.prepare({role='trader',shop='bar',template='bar84'})
 assert(ok and profile.source==original.stringID and #bar.refs==3)
 assert(bar.refs[2][1]=='44862-rebirth.mod' and bar.refs[2][2]==80 and bar.refs[2][3]==2)
 assert(#original.refs==3 and original.refs[2][1]=='44862-rebirth.mod')
end)
test('bar cannot report ready if its required travel supplies record is absent',function()
 local record=records['44862-rebirth.mod'];records['44862-rebirth.mod']=nil
 records['missing-bar84']=data('missing-bar84','Бар',{{'1973-gamedata.base',100,0,0}})
 assert(not Catalog.prepare({role='trader',shop='bar',template='missing-bar84'}))
 records['44862-rebirth.mod']=record
end)
print('Behavioral tests passed: '..passed)
