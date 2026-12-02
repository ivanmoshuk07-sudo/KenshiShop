package.path=assert(arg[1])..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
local logs={}
package.loaded.Diagnostics={console=function(line)logs[#logs+1]=line end,error=function(line)logs[#logs+1]=line end}
local Relations=require('Core.FactionRelations')
local Care=require('Core.NPC.NativeCare')

local function logged(fragment)
 for _,line in ipairs(logs)do if line:find(fragment,1,true) then return true end end
 return false
end

local function scenario(mirrors)
 logs={}
 local function faction(id,player)
  local f={id=id,isThePlayer=function()return player end,getData=function()return {stringID=id}end}
  local data={}
  local function record(other)
   if not data[other] then data[other]={relation=0} end
   return data[other]
  end
  f.relations={
   getFactionRelation=function(_,other)return record(other).relation end,
   getRelationData=function(_,other)return record(other) end,
   isEnemy=function(_,other)return record(other).relation< -10 end,
   isAlly=function(_,other)return record(other).relation>=50 end,
   setRelation=function(_,other,value)
    assert(f~=other and not f:isThePlayer() and not other:isThePlayer())
    assert(Relations.isModFaction(f)~=Relations.isModFaction(other),'unexpected faction pair')
    record(other).relation=value
    if mirrors then other.relations:getRelationData(f).relation=value end
   end,
  }
  return f
 end
 local player=faction('player',true)
 local tribe=faction('tribe',false)
 local guild=faction('guild',false)
 local merchants=faction('400-KenshiShop.mod',false)
 local guards=faction('401-KenshiShop.mod',false)
 player.relations:getRelationData(tribe).relation=60
 tribe.relations:getRelationData(player).relation=-31
 player.relations:getRelationData(guild).relation=17
 guild.relations:getRelationData(player).relation=17
 tribe.relations:getRelationData(guild).relation=75
 merchants.relations:getRelationData(player).relation=100
 merchants.relations:getRelationData(guards).relation=100
 local world={initialized=true,gameResetting=false,factionMgr={getAllFactions=function()
  return {player,tribe,merchants,guild,guards}
 end}}
 local function assertSynced()
  for _,ks in ipairs({merchants,guards})do
   assert(ks.relations:getFactionRelation(tribe)==60)
   assert(tribe.relations:getFactionRelation(ks)==-31)
   assert(ks.relations:getFactionRelation(guild)==17)
   assert(guild.relations:getFactionRelation(ks)==17)
  end
  assert(player.relations:getFactionRelation(tribe)==60 and tribe.relations:getFactionRelation(player)==-31)
  assert(tribe.relations:getFactionRelation(guild)==75 and guild.relations:getFactionRelation(tribe)==0)
  assert(merchants.relations:getFactionRelation(guards)==100)
  assert(merchants.relations:getFactionRelation(player)==100)
 end
 return world,player,assertSynced
end

for _,mirrors in ipairs({false,true})do
 local world,player,assertSynced=scenario(mirrors)
 assert(Relations.sync(world,player))
 assertSynced()
 assert(logged('mirrored_forward='..tostring(mirrors)))
 assert(logged('method='..(mirrors and 'directional_records' or 'setRelation')))
 assert(logged('pairs=4 values_ok=4 status_ok=4'))
end
print('PASS directional and reciprocal setters preserve both requested values and other diplomacy')

do
 local world,player,assertSynced=scenario(false)
 local hook,n= nil,0
 function getGameWorld()return world end
 function getPlayerInterface()return {getFaction=function()return player end}end
 Events={on=function(name,callback)
  assert(name=='MyGUI::Gui::eventFrameStart' and not hook)
  hook=callback;n=n+1;return n
 end,off=function(token)assert(token==n and hook);hook=nil end}
 world.initialized=false
 Relations.onLoad();hook();assert(hook and not logged('KS_RELATIONS_DONE'))
 world.initialized=true;hook();assert(not hook);assertSynced()
 Relations.onLoad();hook();assert(not hook and n==2)
 world.initialized=false
 Relations.onLoad()
 for _=1,300 do hook() end
 assert(not hook and logged('KS_RELATIONS_LOAD_TIMEOUT'))
end
print('PASS one synchronization per load, with bounded readiness wait')

local function loadedNPC(factionID,active,carrying,isPlayer)
 local function task(key)return {key=function()return key end} end
 local function list(...)
  local tasks={...}
  function tasks:removeAt(index)table.remove(self,index)end
  return tasks
 end
 local orders={
  goals={list(task(105),task(58),task(148),task(106))},
  squadAIPackage={list(task(142),task(57),task(36),task(136))},
  hasOrders=function()return false end,
  getCurrentGoal=function()return task(active)end,
  clearCurrentGoal=function(_,force)assert(force==false);active=nil end,
  setNeedGOAP=function(self)self.reevaluated=true end,
 }
 return {
  getFaction=function()return {getData=function()return {stringID=factionID}end}end,
  isPlayerCharacter=function()return isPlayer end,
  getOrdersReciever=function()return orders end,
  getCarryingObject=function()return {isNull=function()return not carrying end}end,
 },orders
end

do
 local c,orders=loadedNPC('400-KenshiShop.mod',148,false,false)
 Care.removeSearch(c)
 local personal,squad=orders.goals[1],orders.squadAIPackage[1]
 assert(#personal==2 and personal[1]:key()==58 and personal[2]:key()==106)
 assert(#squad==3 and squad[1]:key()==57 and squad[2]:key()==36 and squad[3]:key()==136)
 assert(not orders:getCurrentGoal():key() and orders.reevaluated)
 local old,carrying=loadedNPC('401-KenshiShop.mod',106,true,false)
 Care.removeSearch(old)
 assert(carrying:getCurrentGoal():key()==106 and #carrying.goals[1]==2)
 for _,case in ipairs({{'vanilla',false},{'400-KenshiShop.mod',true}})do
  local c2,o2=loadedNPC(case[1],148,false,case[2])
  Care.removeSearch(c2)
  assert(o2:getCurrentGoal():key()==148 and #o2.goals[1]==4 and not o2.reevaluated)
 end
end
print('PASS loaded mod NPCs lose only the rescue search tasks')
