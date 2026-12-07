local packages = {}

local function notify(message, nType)
    lib.notify({ title = 'SH Delivery', description = message, type = nType or 'inform' })
end

RegisterCommand(Config.Command, function()
    notify('Open the Drone Delivery app on your phone.', 'inform')
end, false)

exports('OpenDroneShop', function()
    notify('Open the Drone Delivery app on your phone.', 'inform')
end)

RegisterNUICallback('close', function(_, cb)
    cb({ ok = true })
end)

-- App asks: can I place an order right now? (under open sky?)
RegisterNUICallback('canOrder', function(_, cb)
    local ped = PlayerPedId()
    local sheltered = IsPedSheltered(ped)
    cb({ ok = not sheltered })
end)

RegisterNUICallback('order', function(data, cb)
    local ped = PlayerPedId()

    if IsPedSheltered(ped) then
        cb({ ok = false, reason = 'sheltered' })
        return
    end

    local coords = GetEntityCoords(ped)
    TriggerServerEvent('sh_drone_delivery:server:placeOrder', data.cart, {
        x = coords.x, y = coords.y, z = coords.z
    })
    cb({ ok = true })
end)

RegisterNUICallback('getShopData', function(_, cb)
    local shop = lib.callback.await('sh_drone_delivery:getShop', false)
    cb(shop or {})
end)

RegisterNetEvent('sh_drone_delivery:client:registerPackage', function(orderId, entity)
    if not DoesEntityExist(entity) then return end
    packages[orderId] = entity
    exports.ox_target:addLocalEntity(entity, {
        {
            name = ('sh_delivery_collect_%s'):format(orderId),
            icon = 'fa-solid fa-box-open',
            label = 'Collect delivery package',
            distance = Config.PackageCollectDistance,
      onSelect = function()
    local dict = 'pickup_object'
    local clip = 'pickup_low'
    RequestAnimDict(dict)
    local timeout = GetGameTimer() + 2000
    while not HasAnimDictLoaded(dict) and GetGameTimer() < timeout do Wait(50) end
    TaskPlayAnim(PlayerPedId(), dict, clip, 8.0, -8.0, 1200, 0, 0, false, false, false)
    RemoveAnimDict(dict)
    Wait(1200)
    TriggerServerEvent('sh_drone_delivery:server:collect', orderId)
end
        }
    })
end)

RegisterNetEvent('sh_drone_delivery:client:removePackage', function(orderId)
    local entity = packages[orderId]
    if entity and DoesEntityExist(entity) then
        exports.ox_target:removeLocalEntity(entity)
        DeleteEntity(entity)
    end
    packages[orderId] = nil
end)

RegisterNetEvent('sh_drone_delivery:client:packageCollected', function(orderId)
    TriggerEvent('sh_drone_delivery:client:removePackage', orderId)
end)

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for _, entity in pairs(packages) do
        if DoesEntityExist(entity) then DeleteEntity(entity) end
    end
end)