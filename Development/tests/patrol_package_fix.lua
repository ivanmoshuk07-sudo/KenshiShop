-- 1.1.5-test9: squads on the old bar package 12106 get 12107 and their service town.
local root=assert(arg[1])
package.path=root..'/?.lua;'..root..'/?/init.lua;'..package.path
local logs={}
package.loaded.Diagnostics={console=function(m)logs[#logs+1]=m end,error=function()end,info=function()end}
local function hand(id)return {id=id,toString=function(self)return self.id end,isNull=function(self)return self.id==nil end,setNull=function(self)self.id=nil end}end
local clock=100
package.loaded['Core.NPC.LiveState']={call=function(o,k,...)if o and o[k] then return o[k](o,...) end end,readyWorld=function()return true end,clock=function()return clock end}
local Fix=require('Core.NPC.PatrolPackageFix')
local player={isThePlayer=function()return true end}
local town={getHandle=function()return hand('424')end,getFaction=function()return player end,isValid=function()return true end}
local data={stringID='12107-KenshiShop.mod'}
local function squad(name,loaded)
 local bb={name=name,targetTown=town,pkg={missionTown=hand('49'),missionTarget=hand('bar49'),packageData={stringID='12106-KenshiShop.mod'}}}
 function bb:getCurrentAIPackageName()return self.name end
 function bb:getCurrentPackage()return self.pkg end
 function bb:replaceAIPackage(d)self.name='KS Patrol rest in tower';self.pkg={missionTown=hand('49'),missionTarget=hand('bar49'),packageData=d}end
 return {getPlatoonStringID=function()return name..'-pid' end,getBlackboard=function()return bb end,
  getActivePlatoon=function()return loaded and {} or nil end},bb
end
local p1,bb1=squad('KS Patrol hang out in a bar',false)
assert(Fix.fix(p1,data))
assert(bb1.pkg.packageData==data and bb1.pkg.missionTown:toString()=='424' and bb1.pkg.missionTarget:isNull())
assert(logs[1]:find('pid=KS Patrol hang out in a bar%-pid loaded=false service_town=424 player_town=true result=REPLACED_12106_WITH_12107'),logs[1])
local p2,bb2=squad('KS Day patrol and recovery',true)
assert(Fix.fix(p2,data)==false and bb2.name=='KS Day patrol and recovery' and #logs==1)
-- one pass per session, 10 game minutes after the world is ready
local p3,bb3=squad('KS Patrol hang out in a bar',false)
local passes=0
function getGameWorld()return {gamedata={getData=function()return data end},
 factionMgr={getFactionByStringID=function()return {getActivePlatoons=function()return {p2}end,
  getUnloadedPlatoons=function()passes=passes+1;return {p3}end}end}}end
logs={}
Fix.tick();clock=105;Fix.tick()
assert(passes==0 and bb3.name=='KS Patrol hang out in a bar','not before 10 game minutes')
clock=110;Fix.tick()
assert(passes==1 and bb3.name=='KS Patrol rest in tower')
assert(logs[#logs]=='PATROL_PACKAGE_FIX_PASS checked=2 fixed=1 once_per_session=true',logs[#logs])
clock=500;Fix.tick();assert(passes==1,'only once')
Fix.resetSession();clock=600;Fix.tick();clock=611;Fix.tick();assert(passes==2,'again after a new session')
print('Patrol package fix tests passed')
