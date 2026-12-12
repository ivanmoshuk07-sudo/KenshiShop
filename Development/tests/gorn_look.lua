-- 1.1.5 Gorn: only the security chief gets record 11920 and the name; failures never block.
local root=assert(arg[1])
package.path=root..'/?.lua;'..root..'/?/init.lua;'..package.path
local logs={}
package.loaded.Diagnostics={console=function(m)logs[#logs+1]=m end,error=function(m)logs[#logs+1]='ERR '..m end,
 info=function(m)logs[#logs+1]=m end}
local Gorn=require('Core.Police.NPC.GornLook')
local Appearance=require('Core.NPC.Appearance')
local passed=0
local function test(name,fn)logs={};fn();passed=passed+1;print('PASS '..name)end
local function has(prefix)for _,l in ipairs(logs)do if l:sub(1,#prefix)==prefix then return l end end end
local look={name='KS Gorn appearance',sdata={head='5346-chareditor.mod',['hair style']='59435-Ark Haircuts.mod',
 beard='1535303-Mediocre Hairstyles.mod'},fdata={Height=110},bdata={['sex female']=false}}
local function world(known)
 local gm={}
 function gm:getData(s,t)if s=='11920-KenshiShop.mod' and t==66 then return known.look~=false and look or nil end
  return known[s] and {stringID=s} or nil end
 return {gamedata=gm}
end
local function chief(template)
 local c={name='Начальник охраны',data={sdata={head='old'},fdata={Height=90}},calls={}}
 c.app={female=false,hairStyle={stringID='59435-Ark Haircuts.mod'}}
 function c.app:setGender(f)c.calls.gender=f end
 function c.app:updateAppearance()c.calls.update=(c.calls.update or 0)+1 end
 function c:getGameData()return {stringID=template}end
 function c:getAppearanceData()return self.data end
 function c.data:updateFrom(from,mod)assert(from==look and mod==false)
  for k,v in pairs(from.sdata)do self.sdata[k]=v end;self.fdata.Height=from.fdata.Height;return true end
 function c.data:addString(k,v)self.sdata[k]=v end
 function c:setAppearanceData(d)assert(d==self.data);self.calls.set=true end
 function c:getAppearance()return self.app end
 function c:getRace()return {data={stringID='7102-KenshiShop.mod'}}end
 function c:setName(n)self.name=n end
 function c:getName()return self.name end
 c.inventory={getSectionOfType=function()return nil end}
 return c
end
local all={['5346-chareditor.mod']=true,['59435-Ark Haircuts.mod']=true,['1535303-Mediocre Hairstyles.mod']=true}
test('chief gets the look and the name, every step logged',function()
 local c=chief('7310-KenshiShop.mod')
 local ok,info=Gorn.apply(c,world(all))
 assert(ok and info=='gorn_look_applied',info)
 assert(c.name=='Начальник охраны Горн' and c.calls.set and c.calls.update==1 and c.calls.gender==false)
 assert(c.data.sdata.head=='5346-chareditor.mod' and c.data.fdata.Height==110)
 assert(has('GORN_STEP UPDATE_FROM') and has('GORN_STEP VERIFY') and has('GORN_READY name=Начальник охраны Горн missing_refs=0'))
end)
test('other NPCs are untouched',function()
 local c=chief('7311-KenshiShop.mod')
 assert(select(2,Gorn.apply(c,world(all)))=='not_chief' and c.name=='Начальник охраны' and not c.calls.set and #logs==0)
end)
test('missing beard reference is cleared and reported',function()
 local c=chief('7310-KenshiShop.mod')
 local some={['5346-chareditor.mod']=true,['59435-Ark Haircuts.mod']=true}
 assert(Gorn.apply(c,world(some)))
 assert(c.data.sdata.beard=='' and has('GORN_STEP REF_CLEARED beard') and has('GORN_READY name=Начальник охраны Горн missing_refs=1'))
end)
test('missing record fails, is logged, and never blocks Appearance.apply',function()
 local c=chief('7310-KenshiShop.mod')
 local w=world({look=false})
 assert(not Gorn.apply(c,w) and has('ERR GORN_FAIL step=LOOK_RECORD'))
 c.getRace=function()return {noHats=false,data={stringID='7102-KenshiShop.mod'}}end
 local ok,info=Appearance.apply(c,w,'police')
 assert(ok and info:find('gorn_fail=LOOK_RECORD',1,true) and c.name=='Начальник охраны',info)
end)
print('Gorn look tests passed: '..passed)
