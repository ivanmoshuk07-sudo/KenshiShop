-- 1.1.5 KS.towerSync: keeps layout items, removes old mod furniture, never touches other models.
local root=assert(arg[1])
package.path=root..'/?.lua;'..root..'/?/init.lua;'..package.path
local logs={}
package.loaded.Diagnostics={console=function(m)logs[#logs+1]=m end,error=function(m)logs[#logs+1]='ERR '..m end,info=function()end}
local layout=require('Layouts')['105-KenshiShop.mod']
local function hand(k)return {toString=function()return k end}end
local function item(k,model,p)
 return {b={getHandle=function()return hand(k)end,model=model},key=k,model=model,pos={x=p[1],y=p[2],z=p[3]}}
end
local inside={}
for i,x in ipairs(layout.objects)do if not x.outside then inside[#inside+1]=i end end
local missingWanted={inside[3],inside[10],inside[20]}
local skip={};for _,i in ipairs(missingWanted)do skip[i]=true end
local children={}
for _,i in ipairs(inside)do
 if not skip[i] then local x=layout.objects[i];children[#children+1]=item('k'..i,x.id,x.p) end
end
children[#children+1]=item('old1','3472-otto.mod',{44.5,289.0,15.1})  -- old table on the roof
children[#children+1]=item('old2','3468-otto.mod',{44.8,289.1,4.1})   -- old stool on the roof
children[#children+1]=item('genmod','1542350-GenMod.mod',{-35.6,4.3,-27.1}) -- player's own bed
children[#children+1]=item('campbed','16845-nodes_otto1.mod',{10.8710938,288.888123,13.3886719}) -- retired mod camp bed
children[#children+1]=item('owncamp','16845-nodes_otto1.mod',{-40,4.3,-40}) -- player's own camp bed elsewhere
package.loaded['Core.Ownership.Furniture']={
 geometry=function(_,l)
  local out={}
  for i,x in ipairs(l.objects)do out[#out+1]={index=i,id=x.id,outside=x.outside==true,pos={x=x.p[1],y=x.p[2],z=x.p[3]}}end
  return out
 end,
 linkedChildren=function()return children end}
local created,destroyed
package.loaded['Core.Police.Building.Interior']={complete=function(_,idx,sync)
 assert(sync==true);created=idx
 for _,i in ipairs(idx)do local x=layout.objects[i];children[#children+1]=item('new'..i,x.id,x.p)end
 return {status='INTERIOR_DONE',placed=#idx,failed=0}
end}
package.loaded['Core.Ownership.NPCFurnitureRestore']={request=function()return true,'QUEUED'end}
local tower={getHandle=function()return hand('tower')end,getGameData=function()return {stringID='105-KenshiShop.mod'}end,isValid=function()return true end}
function getGameWorld()return {destroy=function(_,b)destroyed=(destroyed or 0)+1
 for i,c in ipairs(children)do if c.b==b then table.remove(children,i);break end end;return true end}end
function getPlayerInterface()return nil end
local Sync=require('Core.Police.Building.Sync')
Sync.towers=function()return {tower}end
local plan=assert(Sync.plan(tower))
assert(plan.kept==#inside-3 and #plan.missing==3 and #plan.remove==3 and #plan.foreign==2,
 'kept='..plan.kept..' missing='..#plan.missing..' remove='..#plan.remove..' foreign='..#plan.foreign)
local preview=table.concat(Sync.run(false),'\n')
assert(preview:find('missing=3',1,true) and preview:find('remove=3',1,true) and not destroyed and not created,preview)
local out=table.concat(Sync.run(true),'\n')
assert(destroyed==3 and #created==3,out)
assert(out:find('after: building=tower layout_inside='..#inside..' kept='..#inside..' missing=0 remove=0 foreign_kept=2',1,true),out)
print('Tower sync tests passed')
