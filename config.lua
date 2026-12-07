Config = {}

-- Standalone shop command: /drone
-- SH-Phone integration can call the client export OpenDroneShop (see README).
Config.Command = 'drone'
Config.Debug = false

Config.Payment = 'bank' -- 'bank' or 'cash'
Config.DeliveryFee = 150
Config.DeliveryDelaySeconds = 8 -- Delivery Time
Config.MaxItemsPerOrder = 20
Config.MaxOrderDistance = 3500.0
Config.PackageCollectDistance = 2.0

Config.DroneModel = 'ch_prop_casino_drone_02a'
Config.PackageModel = 'prop_cs_cardbox_01'
Config.DroneSpawnDistance = 100.0
Config.DroneCruiseHeight = 18.0
Config.DroneHoverHeight = 8.0
Config.DroneSpeed = 9.0
Config.LowerDurationMs = 6500
Config.RopeLength = 9.0
Config.RopeType = 4
Config.DroneLeaveDistance = 200.0

Config.ShopTitle = 'SH DELIVERY'
Config.Products = {
    { name = 'water',     label = 'Water',      price = 25,  description = 'A bottle of fresh water.' },
    { name = 'sandwich',  label = 'Sandwich',   price = 50,  description = 'A quick meal.' },
    { name = 'phone',     label = 'Phone',      price = 450, description = 'A mobile phone.' },
    { name = 'bandage',   label = 'Bandage',    price = 100, description = 'Basic medical supplies.' },
    { name = 'repairkit', label = 'Repair Kit', price = 350, description = 'A vehicle repair kit.' },
}

Config.Text = {
    orderReceived = 'Order received. Your drone is being prepared.',
    droneIncoming = 'Your Delivery drone is approaching.',
    packageReady = 'Your package has been delivered. Collect it from the box.',
    collected = 'Package collected.',
}