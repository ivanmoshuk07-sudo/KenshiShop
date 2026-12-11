-- Read-only compatibility view; real layouts now live with their shops.
return {
 ['100-KenshiShop.mod']=require('Core.Bar.Building.FurnitureData'),
 ['101-KenshiShop.mod']=require('Core.Engineering.Building.FurnitureData'),
 ['102-KenshiShop.mod']=require('Core.Armour.Building.FurnitureData'),
 ['103-KenshiShop.mod']=require('Core.Weapons.Building.FurnitureData'),
 ['104-KenshiShop.mod']=require('Core.Robotics.Building.FurnitureData'),
 ['105-KenshiShop.mod']=require('Core.Police.Building.FurnitureData'),
 ['106-KenshiShop.mod']={name='crematorium',objects={}},
 ['107-KenshiShop.mod']=require('Core.Waystation.Building.FurnitureData'),
}
