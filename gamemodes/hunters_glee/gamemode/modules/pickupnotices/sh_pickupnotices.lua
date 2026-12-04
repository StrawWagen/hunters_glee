-- Pickup notices, see cl_pickupnotices.lua. The server half, sv_pickupnotices.lua, does health and armor

huntersGlee_PickupNoticeTime = 5 -- gmod's own

-- Noticed by what they gave, not what they are.
-- The client can't tell, a kit at nearly full health gives less than 25
huntersGlee_StatPickups = {
    item_healthkit = true,
    item_healthvial = true,
    item_battery = true,
}

-- ammo type to the weapon class whose icon its pickup notice shows
-- weapons add their own, so it's kept through a refresh of this file
huntersGlee_AmmoPickupIcons = huntersGlee_AmmoPickupIcons or {}
