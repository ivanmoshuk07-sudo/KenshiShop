-- Every module loads with minimal engine stubs. Load-time asserts (layout
-- counts in FloorPlan / FloorAssignment) stopped Core in 1.1.3-test4:
-- "CORE_REQUIRE_ERROR FloorAssignment.lua:69: Expected 352 ... got 349".
local root=assert(arg[1])
package.path=root..'/?.lua;'..root..'/?/init.lua;'..package.path
KenshiLua={log=function()end}
Events={on=function()return 1 end,off=function()end}
local modules={}
local p=io.popen('cd "'..root..'" && find . -name "*.lua" | sort')
for line in p:lines()do
 local m=line:gsub('^%./',''):gsub('%.lua$',''):gsub('/','.'):gsub('%.init$','')
 modules[#modules+1]=m
end
p:close()
assert(#modules>=128,'found only '..#modules..' modules')
local failed={}
for _,m in ipairs(modules)do
 local ok,err=pcall(require,m)
 if not ok then failed[#failed+1]=m..': '..tostring(err)end
end
assert(#failed==0,table.concat(failed,'\n'))
assert(require('FloorAssignment').validate()==456)
print('PASS all '..#modules..' modules load; furniture totals consistent')
