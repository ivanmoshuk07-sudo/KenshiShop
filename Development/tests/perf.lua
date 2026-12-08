-- 1.1.2 measurement build: timing wrapper and per-game-hour PERF windows.
package.path=assert(arg[1])..'/?.lua;'..arg[1]..'/?/init.lua;'..package.path
local count=0
local function test(name,fn)fn();count=count+1;print('PASS '..name)end
local logged={}
KenshiLua={log=function(line)logged[#logged+1]=line end}
local hooks={}
Events={on=function(event,fn)hooks[#hooks+1]={event=event,fn=fn};return #hooks end,off=function()end}
local minute,ready,clockReads=0,true,0
package.loaded['Core.NPC.LiveState']={
 readyWorld=function()return ready and {} or nil end,
 clock=function()clockReads=clockReads+1;assert(ready,'clock read from an uninitialized world');return minute end}
local Perf=require('Core.Perf')
local function frames(n)for _=1,n do hooks[1].fn()end end
local function perfLines()
 local out={}
 for _,line in ipairs(logged)do if line:find('%[CONSOLE%] PERF ')then out[#out+1]=line end end
 return out
end

test('off by default: wrapped calls run directly and record nothing',function()
 assert(Perf.enabled()==false and #hooks==0)
 local f=Perf.wrap('frame.idle',function(x)return x*2,'ok' end)
 local a,b=f(21);assert(a==42 and b=='ok')
 assert(Perf.call('ctrl.idle',function()return 7 end)==7)
 assert(not table.concat(Perf.lines('t'),'\n'):find('idle'))
end)

test('start installs one frame hook and repeated start is a no-op',function()
 assert(Perf.start()==true and #hooks==1 and hooks[1].event=='MyGUI::Gui::eventFrameStart')
 assert(Perf.start()==true and #hooks==1)
end)

test('wrap and call return every result and propagate errors unchanged',function()
 local f=Perf.wrap('frame.test',function(a,b)return a,b,nil,'tail' end)
 local a,b,c,d=f(1,2)
 assert(a==1 and b==2 and c==nil and d=='tail')
 local x,y=Perf.call('ctrl.sum',function(p,q)return p+q,'ok' end,2,3)
 assert(x==5 and y=='ok')
 local ok,err=pcall(Perf.call,'ctrl.boom',function()error('BOOM',0)end)
 assert(not ok and err=='BOOM')
 local lines=Perf.lines('t')
 assert(lines[1]:find('^PERF window reason=t '))
 local text=table.concat(lines,'\n')
 assert(text:find('PERF frame.test calls=1 ') and text:find('PERF ctrl.sum calls=1 '))
 assert(not text:find('ctrl.boom'),'a failed call is not recorded')
end)

test('Events.on drop-in keeps the frame event and prefixes the label',function()
 local before=#hooks
 local seen=0
 local id=Perf.on('Unit',function()seen=seen+1 end)
 assert(id==before+1 and hooks[id].event=='MyGUI::Gui::eventFrameStart')
 hooks[id].fn();assert(seen==1)
 assert(table.concat(Perf.lines('t'),'\n'):find('PERF frame.Unit calls=1 '))
 table.remove(hooks,id)
end)

test('one summary per game hour, then a fresh window',function()
 Perf.reset();logged={};minute=100
 frames(30)                       -- first check: window starts at minute 100
 Perf.call('ctrl.Duty',function()end)
 minute=159;frames(30);assert(#perfLines()==0,'59 game minutes: no output yet')
 minute=160;frames(30)
 local lines=perfLines()
 assert(#lines==2 and lines[1]:find('reason=game_hour') and lines[1]:find(' frames=90 '))
 assert(lines[2]:find('PERF ctrl.Duty calls=1 '))
 logged={};minute=219;frames(30);assert(#perfLines()==0)
 minute=220;frames(30);assert(#perfLines()==1,'empty window still reports the header')
end)

test('loading another save closes the window instead of mixing it',function()
 Perf.reset();logged={};minute=500;frames(30)
 minute=480;frames(30);assert(perfLines()[1]:find('reason=clock_rewind'))
 logged={};minute=900;frames(30);assert(perfLines()[1]:find('reason=clock_jump'))
 logged={};minute=959;frames(30);assert(#perfLines()==0)
 minute=960;frames(30);assert(perfLines()[1]:find('reason=game_hour'))
end)

test('frame hook time counts toward worst frame, other labels do not',function()
 Perf.reset()
 local busy=Perf.wrap('frame.busy',function()local t=os.clock();while os.clock()-t<0.003 do end end)
 busy();frames(1)
 local header=Perf.lines('t')[1]
 local worst=tonumber(header:match('worst_frame_ms=([%d%.]+)'))
 assert(worst and worst>=2.5,'worst frame '..tostring(worst))
 Perf.reset()
 Perf.call('ctrl.busy',function()local t=os.clock();while os.clock()-t<0.003 do end end);frames(1)
 assert(tonumber(Perf.lines('t')[1]:match('worst_frame_ms=([%d%.]+)'))<1)
end)

test('main menu: the game clock is never read before the world is ready',function()
 Perf.reset();logged={};ready=false;clockReads=0;minute=0
 frames(300)
 assert(clockReads==0 and #perfLines()==0)
 ready=true;minute=1000;frames(30);assert(clockReads==1)
 minute=1060;frames(30);assert(perfLines()[1]:find('reason=game_hour'))
end)

test('stop writes the last window, removes the hook and turns timing off',function()
 logged={}
 local offs=0;local off=Events.off;Events.off=function(id)offs=offs+1 end
 Perf.call('ctrl.last',function()end)
 assert(Perf.stop()==true and Perf.enabled()==false and offs==1)
 assert(perfLines()[1]:find('reason=stopped'))
 Perf.call('ctrl.after',function()end)
 assert(not table.concat(Perf.lines('t'),'\n'):find('ctrl.after'))
 Events.off=off
end)

print('Perf measurement tests passed: '..count)
