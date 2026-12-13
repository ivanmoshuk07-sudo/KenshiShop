-- 1.1.5: the waystation (107) uses the bar 50/50 seating split, not the all-NPC path.
local root=assert(arg[1])
package.path=root..'/?.lua;'..root..'/?/init.lua;'..package.path
package.loaded.Diagnostics={console=function()end,error=function()end,info=function()end}
local function building(sid)
 local h={toString=function()return sid..'-handle' end}
 return {getGameData=function()return {stringID=sid} end,getHandle=function()return h end}
end
local passed=0
local function test(name,fn)fn();passed=passed+1;print('PASS '..name)end
test('shared split modules accept the waystation and the bar, nothing else',function()
 local Live=require('Core.Bar.Building.LiveFurniture')
 local child={getHandle=function()return {toString=function()return 'c' end} end}
 assert(Live.register(building('107-KenshiShop.mod'),child,1,'PLAYER','x',false)==true)
 assert(Live.register(building('100-KenshiShop.mod'),child,1,'NPC','x',false)==true)
 local ok,why=Live.register(building('103-KenshiShop.mod'),child,1,'NPC','x',false)
 assert(ok==false and why=='NOT_BAR')
 local Restore=require('Core.Bar.Building.FurnitureRestore')
 local _,w103=Restore.apply(building('103-KenshiShop.mod'),'TEST')
 assert(w103=='NOT_BAR')
end)
test('all-NPC furniture path leaves the waystation to the split',function()
 local Furniture=require('Core.Ownership.Furniture')
 local ok,why=Furniture.auditAllNPC(building('107-KenshiShop.mod'))
 assert(ok==false and why=='BAR_HAS_SPECIAL_POLICY',why)
 local NPCRestore=require('Core.Ownership.NPCFurnitureRestore')
 local ok2,why2=NPCRestore.request(building('107-KenshiShop.mod'),'TEST')
 assert(ok2==false and why2=='BAR_SPLIT_ISOLATED',why2)
end)
test('waystation layout splits seats and beds 50/50, the rest stays NPC',function()
 local layout=require('Core.Waystation.Building.FurnitureData')
 local Policy=require('Core.Bar.Building.OwnerPolicy')
 local names=dofile(root..'/../../Development/tests/waystation_names.lua')
 local gd={getData=function(_,id)return names[id] and {name=names[id]} or nil end}
 local plan=assert(Policy.plan(layout,gd))
 assert(plan.sharedPlayer==plan.sharedNPC or plan.sharedPlayer==plan.sharedNPC+1)
 assert(plan.sharedTotal>0 and plan.player==plan.sharedPlayer,'only seats/beds go to the player')
 print('  shared='..plan.sharedTotal..' player='..plan.player..' npc='..plan.npc)
end)
print('Waystation split tests passed: '..passed)
