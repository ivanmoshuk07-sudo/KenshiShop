-- 1.1.3: every layout count check passes at load, and the bar layout no longer
-- contains the two metal walls and the bed NPC got stuck on.
package.path=assert(arg[1])..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
KenshiLua={log=function()end}
assert(require('FloorPlan'),'FloorPlan must load (it asserts every layout count)')
local bar=require('Core.Bar.Building.FurnitureData')
assert(#bar.objects==98,'bar layout has '..#bar.objects..' objects')
local function at(id,x,z)
 for _,o in ipairs(bar.objects)do
  if o.id==id and math.abs(o.p[1]-x)<0.01 and math.abs(o.p[3]-z)<0.01 then return true end
 end
end
assert(not at('52211-Newwworld.mod',-74.1398,41.237) and not at('52211-Newwworld.mod',-55.3914,65.6246))
assert(not at('3460-otto.mod',47.0234,48.2934))
assert(at('52211-Newwworld.mod',-28.4371,80.5234) and at('52211-Newwworld.mod',-70.9123,17.9029),'other walls stay')
print('PASS layouts load; bar has 98 objects without the removed walls and bed')
