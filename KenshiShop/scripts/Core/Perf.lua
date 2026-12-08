-- KenshiShop PERF: CPU cost of the mod's frame work (added in 1.1.2).
-- OFF by default; KS.perf() in the KenshiLua console turns it on. While on,
-- each wrapped callback is timed with os.clock (already used by TownAudit and
-- Ownership.Manager) and once per game hour (60 game minutes) one PERF summary
-- plus one line per label is written to the KenshiLua log. While off, wrapped
-- callbacks run directly. Errors propagate exactly as before; a failed call is
-- simply not recorded.
local Log=require('Diagnostics')
local M={}
local WINDOW_MINUTES=60
local CHECK_FRAMES=30
local stats,order={},{}
local frames,frameAcc,worstFrame,over1,over5=0,0,0,0,0
local windowClock,windowMinute,hook=nil,nil,nil
local enabled=false

local function clock()
 local ok,v=pcall(os.clock)
 return ok and v or nil
end
local function record(label,t0)
 local t1=clock()
 if not t0 or not t1 then return end
 local ms=(t1-t0)*1000
 local st=stats[label]
 if not st then st={n=0,sum=0,max=0};stats[label]=st;order[#order+1]=label end
 st.n=st.n+1;st.sum=st.sum+ms
 if ms>st.max then st.max=ms end
 if label:sub(1,6)=='frame.' then frameAcc=frameAcc+ms end
end
local function finish(label,t0,...)
 record(label,t0)
 return ...
end
-- Time one call: Perf.call('label',fn,args...) returns fn's results.
function M.call(label,fn,...)
 if not enabled then return fn(...) end
 return finish(label,clock(),fn(...))
end
-- Return a timed copy of fn for Events.on and queues.
function M.wrap(label,fn)
 return function(...)
  if not enabled then return fn(...) end
  return finish(label,clock(),fn(...))
 end
end
-- Drop-in for Events.on('MyGUI::Gui::eventFrameStart',fn) with timing.
function M.on(label,fn)
 return Events.on('MyGUI::Gui::eventFrameStart',M.wrap('frame.'..label,fn))
end

local function fmt(v)return string.format('%.2f',v)end
function M.lines(reason)
 local now=clock()
 local seconds=(now and windowClock) and (now-windowClock) or 0
 local labels={}
 for _,label in ipairs(order)do if stats[label].n>0 then labels[#labels+1]=label end end
 table.sort(labels,function(a,b)return stats[a].sum>stats[b].sum end)
 local frameSum=0
 for label,st in pairs(stats)do if label:sub(1,6)=='frame.' then frameSum=frameSum+st.sum end end
 local out={('PERF window reason=%s clock_s=%s frames=%d fps=%s frame_hooks_ms=%s per_frame_ms=%s worst_frame_ms=%s frames_over_1ms=%d frames_over_5ms=%d')
  :format(tostring(reason),fmt(seconds),frames,fmt(seconds>0 and frames/seconds or 0),fmt(frameSum),
   fmt(frames>0 and frameSum/frames or 0),fmt(worstFrame),over1,over5)}
 for _,label in ipairs(labels)do
  local st=stats[label]
  out[#out+1]=('PERF %s calls=%d sum_ms=%s max_ms=%s avg_us=%s'):format(label,st.n,fmt(st.sum),fmt(st.max),fmt(st.sum*1000/st.n))
 end
 return out
end
function M.reset()
 stats,order={},{}
 frames,frameAcc,worstFrame,over1,over5=0,0,0,0,0
 windowClock=clock();windowMinute=nil
end
function M.flush(reason)
 for _,line in ipairs(M.lines(reason))do Log.console(line)end
 M.reset()
end

local function gameMinute()
 -- The game clock is read only from an initialized world, as everywhere else
 -- in the mod. In the main menu GameWorld exists but is not initialized, and
 -- reading its timestamp is a native access violation that pcall cannot catch
 -- (1.1.2-perf1 crashed on the main menu this way).
 local Live=require('Core.NPC.LiveState')
 local ready,w=pcall(Live.readyWorld)
 if not ready or not w then return nil end
 local ok,v=pcall(Live.clock)
 return ok and type(v)=='number' and v or nil
end
local function tick()
 frames=frames+1
 if frameAcc>worstFrame then worstFrame=frameAcc end
 if frameAcc>1 then over1=over1+1 end
 if frameAcc>5 then over5=over5+1 end
 frameAcc=0
 if frames%CHECK_FRAMES~=0 then return end
 local minute=gameMinute()
 if not minute then return end
 if not windowMinute then windowMinute=minute;return end
 -- Loading another save moves the clock; close the window and start anew.
 if minute<windowMinute then M.flush('clock_rewind');windowMinute=minute;return end
 if minute-windowMinute>=2*WINDOW_MINUTES then M.flush('clock_jump');windowMinute=minute;return end
 if minute-windowMinute>=WINDOW_MINUTES then M.flush('game_hour');windowMinute=minute end
end
-- Smallest observable os.clock step (MSVC clock() is ~1 ms). Sums over many
-- calls stay unbiased; a single short call reads as 0 or one step.
local function resolution()
 local t0=clock();if not t0 then return nil end
 for _=1,2000000 do
  local t=clock()
  if t and t~=t0 then return (t-t0)*1000 end
 end
 return nil
end
function M.enabled()return enabled end
function M.start()
 if hook then return true end
 M.reset()
 local ok,id=pcall(Events.on,'MyGUI::Gui::eventFrameStart',tick)
 if not ok or not id then Log.error('PERF_HOOK_UNAVAILABLE '..tostring(id));return false end
 hook=id;enabled=true
 local step=resolution()
 Log.console('PERF_START window_game_minutes='..WINDOW_MINUTES..' timer_step_ms='..(step and fmt(step) or 'unknown'))
 return true
end
function M.stop()
 if not hook then return true end
 M.flush('stopped')
 pcall(Events.off,hook);hook=nil;enabled=false
 Log.console('PERF_STOP')
 return true
end
return M
