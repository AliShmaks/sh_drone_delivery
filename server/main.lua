local QBCore = exports.qbx_core

local Orders = {}
local nextOrderId = 0

local function getPlayer(src)
    return QBCore:GetPlayer(src)
end

local function notify(src, description, nType)
    TriggerClientEvent('ox_lib:notify', src, {
        title = 'SH Delivery',
        description = description,
        type = nType or 'inform'
    })
end

local function validProduct(name)
    for _, product in ipairs(Config.Products) do
        if product.name == name then return product end
    end
end

lib.callback.register('sh_drone_delivery:getShop', function()
    return {
        title = Config.ShopTitle,
        fee = Config.DeliveryFee,
        products = Config.Products
    }
end)

RegisterNetEvent('sh_drone_delivery:server:placeOrder', function(cart, coords)
    local src = source
    local Player = getPlayer(src)
    if not Player then return end

    if type(cart) ~= 'table' or type(coords) ~= 'table' then return end

    local x, y, z = tonumber(coords.x), tonumber(coords.y), tonumber(coords.z)
    if not x or not y or not z or x ~= x or y ~= y or z ~= z then
        notify(src, 'Invalid delivery location.', 'error')
        return
    end
    local target = vector3(x, y, z)

    local cleanItems, total, count = {}, Config.DeliveryFee, 0
    for name, amount in pairs(cart) do
        local product = validProduct(name)
        amount = tonumber(amount)
        if product and amount and amount % 1 == 0 and amount > 0 then
            count = count + amount
            if count > Config.MaxItemsPerOrder then
                notify(src, 'Your order is too large.', 'error')
                return
            end
            cleanItems[#cleanItems + 1] = { name = product.name, label = product.label, amount = amount }
            total = total + product.price * amount
        end
    end

    if #cleanItems == 0 then
        notify(src, 'Your basket is empty.', 'error')
        return
    end

    local paymentType = Config.Payment
    local money = Player.PlayerData.money and Player.PlayerData.money[paymentType] or 0
    if money < total then
        notify(src, ('Not enough %s. Total: $%d'):format(paymentType, total), 'error')
        return
    end

    if not Player.Functions.RemoveMoney(paymentType, total, 'sh-drone-delivery') then
        notify(src, 'Payment failed.', 'error')
        return
    end

    nextOrderId = nextOrderId + 1
    local orderId = nextOrderId
    Orders[orderId] = {
        owner = src,
        items = cleanItems,
        coords = { x = target.x, y = target.y, z = target.z },
        status = 'preparing'
    }

    notify(src, Config.Text.orderReceived, 'success')
    SetTimeout(Config.DeliveryDelaySeconds * 1000, function()
        local order = Orders[orderId]
        if not order or order.owner ~= src then return end
        local Orderer = getPlayer(src)
        if not Orderer then
            Orders[orderId] = nil
            return
        end
        order.status = 'in_transit'

        TriggerClientEvent('sh_drone_delivery:client:startDelivery', src, orderId, order.coords, order.items)

       local deliveryPos = vector3(
    order.coords.x,
    order.coords.y,
    order.coords.z
)

for _, pid in ipairs(GetPlayers()) do
    local other = tonumber(pid)

    if other and other ~= src then
        local ped = GetPlayerPed(other)

        if ped and ped ~= 0 then
            local playerPos = GetEntityCoords(ped)

            if #(deliveryPos - playerPos) <= 150.0 then
                TriggerClientEvent(
                    'sh_drone_delivery:client:seeDelivery',
                    other,
                    orderId,
                    order.coords
                )
            end
        end
    end
end

        notify(src, Config.Text.droneIncoming, 'inform')
    end)
end)

RegisterNetEvent('sh_drone_delivery:server:collect', function(orderId)
    local src = source
    orderId = tonumber(orderId)
    local order = orderId and Orders[orderId]
    if not order or order.owner ~= src or order.status ~= 'delivered' then
        notify(src, 'This package is not yours or is not ready.', 'error')
        return
    end

    local Player = getPlayer(src)
    if not Player then return end

    for _, item in ipairs(order.items) do
        local canCarry = exports.ox_inventory:CanCarryItem(src, item.name, item.amount)
        if not canCarry then
            notify(src, 'Not enough inventory space. Make room and try again.', 'error')
            return
        end
    end

    for _, item in ipairs(order.items) do
        local success = exports.ox_inventory:AddItem(src, item.name, item.amount)
        if not success then
            notify(src, 'An item could not be added. Contact staff.', 'error')
            return
        end
    end

    Orders[orderId] = nil
    TriggerClientEvent('sh_drone_delivery:client:removePackage', src, orderId)
    notify(src, Config.Text.collected, 'success')
end)

RegisterNetEvent('sh_drone_delivery:server:delivered', function(orderId)
    local src = source
    orderId = tonumber(orderId)
    local order = orderId and Orders[orderId]
    if not order or order.owner ~= src or order.status ~= 'in_transit' then return end
    order.status = 'delivered'
    notify(src, Config.Text.packageReady, 'success')
end)

AddEventHandler('playerDropped', function()
    local src = source
    for id, order in pairs(Orders) do
        if order.owner == src then Orders[id] = nil end
    end
end)