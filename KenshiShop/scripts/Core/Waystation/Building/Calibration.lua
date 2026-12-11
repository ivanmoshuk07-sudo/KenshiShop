-- Independent waystation calibration boundary (1.1.4, cloned from Armour); original coordinate logic reused unchanged.
local Target='107-KenshiShop.mod'
local Correction=require('PositionCorrection')
local Floor=require('FloorAssignment')
local M={}
function M.create(config)
 assert(config and config.world, 'Missing native furniture factory')
 return Correction.create(config)
end
function M.resolve(classification,floors)
 return Floor.resolve(Target,classification,floors)
end
return M
