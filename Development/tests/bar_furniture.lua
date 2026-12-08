-- Exercise the release layout, matcher, manual command and frame retries with fake game objects.
package.path=arg[1]..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
local layout=require('Core.Bar.Building.FurnitureData')
local Transform=require('Transform')
local Audit=require('Core.Ownership.Furniture')
local records,objects,log,errors={},{},{},{}
package.loaded.Diagnostics={
 console=function(s)log[#log+1]=s end,info=function()end,error=function(s)errors[#errors+1]=s end,
}
local Restore=require('Core.Bar.Building.FurnitureRestore')
local console=require('KenshiLuaConsole')
local frame
Events={
 on=function(_,fn)assert(not frame);frame=fn;return 1 end,
 off=function()frame=nil end,
}
local function advance(n)
 for i=1,n do assert(frame,'retry stopped early')() end
end
local function contains(s,fragment)assert(s:find(fragment,1,true),s)end
local function faction(id)
 local f={getData=function()return {stringID=id}end}
 local ap={getSquadSize=function()return 1 end}
 f.getActivePlatoons=function()return {{getActivePlatoon=function()return ap end}}end
 f.factionOwnerships={getOwnedBuildingPtrs=function(_,out)
  for _,b in ipairs(objects)do
   if b.valid and b.owner==f then out[#out+1]=b end
  end
 end}
 return f,ap
end
local player,playerAP=faction('204-gamedata.base')
local npc,npcAP=faction('400-KenshiShop.mod')
local world={gamedata={getData=function(_,id)return records[id]end},
 factionMgr={getFactionByStringID=function(_,id)if id=='400-KenshiShop.mod' then return npc end end}}
getGameWorld=function()return world end
getPlayerInterface=function()return {getFaction=function()return player end}end
lektor={new=function()return {}end}
local function building(key,id,position,parent)
 local b={owner=npc,valid=true,writes=0,
  getGameData=function()return records[id]end,getPosition=function()return position end,
  furnitureParentBuilding=function()return parent end,
  isValid=function(self)return self.valid end,getFaction=function(self)return self.owner end,
  isThePlayer=function(self)return self.owner==player end,
  setFaction=function(self,f,ap)
   assert(self.valid and self.owner~=f)
   assert((f==player and ap==playerAP) or (f==npc and ap==npcAP))
   self.owner=f;self.writes=self.writes+1
  end,
 }
 local handle={toString=function()return key end,getBuilding=function()return b end,isNull=function()return false end}
 b.getHandle=function()return handle end
 objects[#objects+1]=b
 return b
end
local barID='100-KenshiShop.mod'
records[barID]={stringID=barID,name='Bar'}
local origin,rotation={x=0,y=0,z=0},{w=1,x=0,y=0,z=0}
local bar=building('bar',barID,origin)
bar.getOrientation=function()return rotation end
bar.getScale=function()return 1 end
local names={['52211-Newwworld.mod']='Interior Wall: Metal',['3461-otto.mod']='Bench',
 ['3468-otto.mod']='Stool',['3460-otto.mod']='Bed'}
local children={}
for i,item in ipairs(layout.objects) do
 records[item.id]={stringID=item.id,name=names[item.id] or 'Fixture'}
 local parent
 if not item.outside then parent=bar end
 children[i]=building('item'..i,item.id,Transform.world(origin,rotation,1,item),parent)
 if item.outside then children[i].owner=player end
end
-- 1.1.3: the layout keeps two metal partitions (#6/#7). Drop them and a
-- player bench as the third fixture, so recomputing the split from only
-- surviving seats would fail.
for _,i in ipairs({6,7,35})do children[i].valid=false end
local otherBar={getHandle=function()return {toString=function()return 'otherBar' end}end}
local foreign=building('foreign',layout.objects[6].id,children[6]:getPosition(),otherBar)
foreign.owner=player
local _,report,items,plan=Audit.auditBar(bar)
contains(report,'matched=95');contains(report,'wrong=20')
contains(report,'6:52211-Newwworld.mod (Interior Wall: Metal), 7:52211-Newwworld.mod (Interior Wall: Metal), 35:3461-otto.mod (Bench)')
assert(not items[6] and not items[7] and not items[35] and items[36]==children[36])
assert(plan.sharedPlayer==18 and plan.sharedNPC==18)

assert(Restore.request(bar,'LOAD'))
advance(25)
contains(log[#log],'success=true complete=false')
contains(log[#log],'status=PARTIAL');contains(log[#log],'matched=95/98 fixed=20 remaining=0 missing=3')
local function verifyOwners()
 local writes=0
 for i,b in ipairs(children) do
  if b.valid then assert(b.owner==(plan.owners[i]=='PLAYER' and player or npc),'slot '..i) end
  writes=writes+b.writes
 end
 assert(bar.owner==npc and foreign.owner==player and foreign.writes==0)
 return writes
end
assert(verifyOwners()==20)
console.ownerScan()
contains(console.barSplitRepair(1),'status=PARTIAL')
assert(verifyOwners()==20)
children[35].valid=true
advance(70)
contains(log[#log],'matched=96/98 fixed=1 remaining=0 missing=2')
assert(verifyOwners()==21)
advance(90)
contains(log[#log],'matched=96/98 fixed=0 remaining=0 missing=2')
assert(not frame and #errors==0 and verifyOwners()==21)

for _,i in ipairs({6,7})do children[i].valid=true;children[i].owner=player end
contains(console.barSplitRepair(1),'status=PASS')
assert(verifyOwners()==23)
local complete,reason=Restore.apply(bar,'REPEAT')
assert(complete and reason=='ALL_CORRECT' and verifyOwners()==23)

-- A duplicate at the same position has no unique identity. Neither one moves.
local twin=building('twin',layout.objects[14].id,children[14]:getPosition(),bar)
children[14].owner=npc
local _,partial,partialStatus=Restore.apply(bar,'AMBIGUOUS')
assert(partialStatus=='PARTIAL');contains(partial,'missing_indices=14')
assert(twin.writes==0 and children[14].owner==npc)
twin.valid=false
-- A surviving bench close to a missing slot still belongs to its own layout slot.
local p=layout.objects[16].p
layout.objects[14].p={p[1]+1,p[2],p[3]}
children[14].valid=false
local _,_,nearby=Audit.auditBar(bar)
assert(not nearby[14] and nearby[16]==children[16])
for _,b in ipairs(children)do b.valid=false end
complete,reason=Restore.apply(bar,'EMPTY')
assert(not complete);contains(reason,'matched=0/98 fixed=0')
assert(foreign.writes==0 and bar.writes==0)
print('PASS partial bar furniture, full missing list, stable split, retries, manual repair and unique matches')
