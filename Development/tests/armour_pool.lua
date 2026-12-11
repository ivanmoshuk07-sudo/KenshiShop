-- 1.1.4 Waystation armour pool: rule and in-memory append, no game data changes on file.
local root=assert(arg[1])
package.path=root..'/?.lua;'..root..'/?/init.lua;'..package.path
local logs={}
package.loaded.Diagnostics={console=function(m)logs[#logs+1]=m end,error=function(m)logs[#logs+1]='ERR '..m end,info=function()end}
local Pool=require('Core.NPC.ArmourPool')
local passed=0
local function test(name,fn)fn();passed=passed+1;print('PASS '..name)end
local function item(sid,name,cls,slot,kind)
 return {stringID=sid,name=name,type=kind or 3,idata={class=cls,slot=slot}}
end
local function list(rows)
 local d={rows=rows}
 function d:getListSize(cat)assert(cat=='clothing');return #self.rows end
 function d:getFromList(cat,i)return self.rows[i+1][1]end
 function d:addToList(cat,sid,a,b,c)assert(cat=='clothing' and a==0 and b==100 and c==0);self.rows[#self.rows+1]={sid,a,b,c}end
 return d
end
test('rule keeps light/medium armour and non-heavy hats only',function()
 assert(Pool.eligible(item('a','Leather Shirt',1,5)))
 assert(Pool.eligible(item('b','Chainmail',2,8)))
 assert(Pool.eligible(item('c','Straw Hat',0,3)))
 assert(Pool.eligible(item('d','Flared Helmet',2,3)))
 for _,x in ipairs({{item('e','Mercenary Plate',3,5),'heavy'},{item('f','Rag Shirt',0,5),'cloth'},
   {item('g','Device',1,10),'device'},{item('h','!Device Placeholder',1,5),'name'},
   {item('i','Haircut22_attachment',1,3),'name'},{item('j','Разболтанные кандалы',1,9),'name'},
   {item('k','Iron Fist (WIP DONT USE IT)',2,6),'name'},{{stringID='l',name='x',type=3,idata={}},'no_class'}})do
  local ok,why=Pool.eligible(x[1]);assert(not ok and why==x[2],tostring(why))
 end
end)
test('ensure appends only new matching armour once and logs counts',function()
 local pool=list({{'a',0,100,0}})
 local data={item('a','Leather Shirt',1,5),item('b','Chainmail',2,8),item('e','Plate',3,5),item('c','Straw Hat',0,3),
  item('w','Sword',1,5,0)}
 local main={};for _,d in ipairs(data)do main[d]=true end
 local gm={mainList=main,getData=function(_,sid,kind)return sid==Pool.POOL and kind==49 and pool or nil end}
 local ok,s=Pool.ensure(gm)
 assert(ok and s.added==2 and s.existing==1 and s.armour==4 and #pool.rows==3)
 assert(logs[#logs]:find('ARMOUR_POOL_READY',1,true) and logs[#logs]:find('added=2',1,true))
 local again,s2=Pool.ensure(gm);assert(again and s2==s and #pool.rows==3)
end)
test('missing pool record fails without touching data',function()
 Pool.resetSession()
 local ok,why=Pool.ensure({mainList={},getData=function()return nil end})
 assert(not ok and why=='POOL_RECORD_MISSING' and logs[#logs]:find('ARMOUR_POOL_FAIL',1,true))
end)
test('scan error keeps vanilla list and is logged',function()
 Pool.resetSession()
 local pool=list({{'a',0,100,0}})
 local gm={getData=function()return pool end}
 setmetatable(gm,{__index=function(_,k)if k=='mainList' then error('no set') end end})
 local ok,why=Pool.ensure(gm)
 assert(not ok and why=='SCAN_FAILED' and #pool.rows==1 and logs[#logs]:find('ARMOUR_POOL_SCAN_FAIL',1,true))
end)
print('Armour pool tests passed: '..passed)
