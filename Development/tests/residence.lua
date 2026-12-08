-- 1.1.3: the trader may replace a KenshiShop pet in the shop's resident slot,
-- never any other foreign resident.
package.path=assert(arg[1])..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
local count=0
local function test(name,fn)fn();count=count+1;print('PASS '..name)end
local Residence=require('Core.NPC.Residence')
local function faction(id)return {getData=function()return {stringID=id}end}end
local function handle(p)return {getPlatoon=function()return p end,toString=function()return 'h:'..p.pid end}end
local function platoon(pid,template,factionID)
 local p={pid=pid,squadTemplate={stringID=template}}
 p.getPlatoonStringID=function()return pid end
 p.getFaction=function()return faction(factionID or '400-KenshiShop.mod')end
 p.getHandle=function()return handle(p)end
 return p
end
local function building(resident)
 local b={residentSquad=resident and handle(resident) or nil,calls=0}
 b.getHandle=function()return {toString=function()return 'bar'end}end
 b.getFaction=function()return faction('400-KenshiShop.mod')end
 b.setResidentSquad=function(self,p)self.calls=self.calls+1;self.residentSquad=handle(p)end
 return b
end
local function trader()
 local t=platoon('Merchants_16','300-KenshiShop.mod')
 t.getOwnerships=function()return {_homeBuilding={toString=function()return 'bar'end}}end
 return t
end

test('Mars in the bar resident slot is replaced by the bartender',function()
 local b=building(platoon('Merchants_18','11802-KenshiShop.mod'))
 local ok,why=Residence.bind(b,trader(),platoon('Merchants_17','7800-KenshiShop.mod'))
 assert(ok and why=='NATIVE_SETTER' and b.calls==1,tostring(why))
 assert(b.residentSquad:getPlatoon().pid=='Merchants_16')
end)

test('Bim in a resident slot is replaced as well',function()
 local b=building(platoon('Merchants_20','11702-KenshiShop.mod'))
 assert(Residence.bind(b,trader(),nil))
end)

test('a foreign squad, or a pet template of another faction, is never overwritten',function()
 local b=building(platoon('Townsfolk_3','999-gamedata.base','204-gamedata.base'))
 local ok,why=Residence.bind(b,trader(),nil)
 assert(not ok and why=='UNEXPECTED_RESIDENT' and b.calls==0)
 b=building(platoon('Stray_1','11802-KenshiShop.mod','204-gamedata.base'))
 ok,why=Residence.bind(b,trader(),nil)
 assert(not ok and why=='UNEXPECTED_RESIDENT' and b.calls==0)
end)

test('the guard squad and an empty slot keep working as before',function()
 local guard=platoon('Merchants_17','7800-KenshiShop.mod')
 assert(Residence.bind(building(guard),trader(),guard))
 assert(Residence.bind(building(nil),trader(),guard))
end)

print('Residence slot tests passed: '..count)
