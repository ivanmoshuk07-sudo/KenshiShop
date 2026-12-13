-- KenshiShop 1.1.5: KS.towerSync() brings an already built police tower to the
-- current mod furniture (Core/Police/Building/FurnitureData.lua). Interior items only.
--  * a layout item already present (same model within MATCH of its place) is kept;
--  * a linked interior item of a model used by the mod layout that matches no
--    layout place is removed (old mod furniture);
--  * a linked item of any other model (player's own furniture) is never touched;
--  * missing layout items are created by the same factory as at construction.
-- Without apply=true it only reports. Every step is logged (TOWER_SYNC_*).
local Log=require('Diagnostics')
local Furniture=require('Core.Ownership.Furniture')
local M={}
local SID='105-KenshiShop.mod'
local MATCH=0.5
-- Mod furniture that a later layout replaced at the same place: removed only at
-- these exact places (test10: the 2 roof camp beds became skeleton repair beds).
local RETIRED={objects={
 {id="16845-nodes_otto1.mod",p={10.8710938,288.888123,13.3886719},q={-0.565641701,0.000107859843,-0.824650764,-0.000813030754},outside=false},
 {id="16845-nodes_otto1.mod",p={50.2734375,289.101624,-0.3984375},q={-0.565635026,0.00402590772,-0.824640989,-0.00285419216},outside=false},
}}
local function call(o,m,...)
 if not o then return nil end
 local ok,f=pcall(function()return o[m]end)
 if not ok or type(f)~='function' then return nil end
 local good,v=pcall(f,o,...)
 if good then return v end
end
local function key(b)local h=call(b,'getHandle');return h and call(h,'toString') end
local function sid(b)
 local d=call(b,'getGameData')
 local ok,v=pcall(function()return d and d.stringID end)
 return ok and v and tostring(v) or nil
end
local function dist(a,b)
 local dx,dy,dz=a.x-b.x,a.y-b.y,a.z-b.z
 return math.sqrt(dx*dx+dy*dy+dz*dz)
end
function M.towers()
 local out,seen={},{}
 local w=getGameWorld()
 local ui=getPlayerInterface()
 local factions={ui and call(ui,'getFaction'),w and w.factionMgr and call(w.factionMgr,'getFactionByStringID','400-KenshiShop.mod')}
 for _,f in ipairs(factions)do
  local owned=f and f.factionOwnerships
  if owned and lektor then
   local arr=lektor.new('Building*')
   if pcall(owned.getOwnedBuildingPtrs,owned,arr,nil) then
    for i=1,math.min(#arr,4000)do
     local b=arr[i]
     local k=b and key(b)
     if k and not seen[k] and sid(b)==SID and call(b,'isValid')==true then seen[k]=true;out[#out+1]=b end
    end
   end
  end
 end
 return out
end
function M.plan(parent)
 local layout=require('Layouts')[SID]
 local wanted,err=Furniture.geometry(parent,layout)
 if not wanted then return nil,err end
 local items,why=Furniture.linkedChildren(parent)
 if not items then return nil,why end
 local modModels={}
 for _,x in ipairs(layout.objects)do modModels[tostring(x.id)]=true end
 local pairs_={}
 for wi,want in ipairs(wanted)do
  if not want.outside then
   for ci,c in ipairs(items)do
    if c.model==want.id and c.pos then
     local d=dist(want.pos,c.pos)
     if d<=MATCH then pairs_[#pairs_+1]={w=wi,c=ci,d=d} end
    end
   end
  end
 end
 table.sort(pairs_,function(a,b)return a.d<b.d end)
 local wUsed,cUsed={},{}
 for _,p in ipairs(pairs_)do
  if not wUsed[p.w] and not cUsed[p.c] then wUsed[p.w]=true;cUsed[p.c]=true end
 end
 local plan={kept=0,missing={},remove={},foreign={},inside=0}
 for wi,want in ipairs(wanted)do
  if not want.outside then
   plan.inside=plan.inside+1
   if wUsed[wi] then plan.kept=plan.kept+1 else plan.missing[#plan.missing+1]=want.index end
  end
 end
 local retired=Furniture.geometry(parent,RETIRED) or {}
 local function isRetired(c)
  for _,r in ipairs(retired)do
   if c.model==r.id and c.pos and dist(r.pos,c.pos)<=MATCH then return true end
  end
  return false
 end
 for ci,c in ipairs(items)do
  if not cUsed[ci] then
   if c.model and (modModels[c.model] or isRetired(c)) then plan.remove[#plan.remove+1]=c
   else plan.foreign[#plan.foreign+1]=c end
  end
 end
 return plan
end
local function describe(k,plan)
 local miss={}
 local layout=require('Layouts')[SID]
 for _,i in ipairs(plan.missing)do miss[#miss+1]=i..':'..tostring(layout.objects[i].id) end
 local rem={}
 for _,c in ipairs(plan.remove)do rem[#rem+1]=tostring(c.model) end
 return 'building='..k..' layout_inside='..plan.inside..' kept='..plan.kept..' missing='..#plan.missing
  ..' remove='..#plan.remove..' foreign_kept='..#plan.foreign
  ..(#miss>0 and (' missing_items='..table.concat(miss,',')) or '')
  ..(#rem>0 and (' remove_items='..table.concat(rem,',')) or '')
end
function M.run(apply,given)
 local lines={}
 local towers=(given and #given>0) and given or M.towers()
 if #towers==0 then
  Log.console('TOWER_SYNC_NONE no_loaded_tower')
  return {'TOWER_SYNC_NONE: no loaded KenshiShop tower; stand next to the tower and retry'}
 end
 for _,parent in ipairs(towers)do
  local k=key(parent)
  local plan,why=M.plan(parent)
  if not plan then
   Log.error('TOWER_SYNC_PLAN_FAIL building='..tostring(k)..' reason='..tostring(why))
   lines[#lines+1]='TOWER_SYNC_PLAN_FAIL '..tostring(why)
  else
   local text=describe(k,plan)
   Log.console('TOWER_SYNC_PLAN '..text..' apply='..tostring(apply==true))
   lines[#lines+1]='TOWER_SYNC_PLAN '..text
   if apply==true and (#plan.remove>0 or #plan.missing>0) then
    local w=getGameWorld()
    local removed=0
    for _,c in ipairs(plan.remove)do
     local ok,err=pcall(function()return w:destroy(c.b,false,'KenshiShop tower sync')end)
     if ok then removed=removed+1 end
     Log.console('TOWER_SYNC_REMOVE building='..k..' item='..tostring(c.key)..' model='..tostring(c.model)
      ..' ok='..tostring(ok)..' error='..tostring(ok and 'NONE' or err))
    end
    local result={status='NOTHING_TO_CREATE',placed=0,failed=0}
    if #plan.missing>0 then
     result=require('Core.Police.Building.Interior').complete(parent,plan.missing,true) or {status='NIL'}
    end
    Log.console('TOWER_SYNC_CREATE building='..k..' status='..tostring(result.status)
     ..' placed='..tostring(result.placed)..' failed='..tostring(result.failed))
    local okR,whyR=require('Core.Ownership.NPCFurnitureRestore').request(parent,'TOWER_SYNC')
    Log.console('TOWER_SYNC_OWNER_REPAIR building='..k..' queued='..tostring(okR)..' detail='..tostring(whyR))
    local after=M.plan(parent)
    local text2=after and describe(k,after) or 'PLAN_UNAVAILABLE'
    Log.console('TOWER_SYNC_DONE removed='..removed..'/'..#plan.remove..' '..text2)
    lines[#lines+1]='TOWER_SYNC_DONE removed='..removed..'/'..#plan.remove..' create='..tostring(result.status)..' | after: '..text2
   end
  end
 end
 return lines
end
return M
