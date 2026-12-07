local activeDeliveries = {}

local function notify(message, nType)
    lib.notify({ title = 'SH Delivery', description = message, type = nType or 'inform' })
end

local function loadModel(model)
    local hash = joaat(model)
    if not IsModelInCdimage(hash) then return nil end
    RequestModel(hash)
    local timeout = GetGameTimer() + 10000
    while not HasModelLoaded(hash) and GetGameTimer() < timeout do Wait(50) end
    if not HasModelLoaded(hash) then return nil end
    return hash
end

local function vecFrom(t)
    return vector3(t.x + 0.0, t.y + 0.0, t.z + 0.0)
end

local function moveEntity(entity, from, to, duration)
    local started = GetGameTimer()
    while DoesEntityExist(entity) do
        local elapsed = GetGameTimer() - started
        local t = math.min(elapsed / duration, 1.0)
        local eased = t * t * (3.0 - 2.0 * t)
        local pos = from + (to - from) * eased
        SetEntityCoordsNoOffset(entity, pos.x, pos.y, pos.z, false, false, false)
        if t >= 1.0 then break end
        Wait(0)
    end
    return DoesEntityExist(entity)
end

local function snapPackageUnderDrone(package, drone, drop)
    local p = GetEntityCoords(drone)
    SetEntityCoordsNoOffset(package, p.x, p.y, p.z - (drop or 0.5), false, false, false)
end

local function createRope(drone, package)
    RopeLoadTextures()
    local timeout = GetGameTimer() + 5000
    while not RopeAreTexturesLoaded() and GetGameTimer() < timeout do Wait(50) end

    local dronePos = GetEntityCoords(drone)
    local packagePos = GetEntityCoords(package)
    local initialLength = math.max(0.75, #(dronePos - packagePos) - 0.1)

    local rope = AddRope(
        dronePos.x, dronePos.y, dronePos.z,
        0.0, 0.0, 0.0,
        Config.RopeLength, Config.RopeType, Config.RopeLength,
        0.1, 0.1, false, false, true, 1.0, false
    )

    if rope and rope ~= 0 then
        AttachEntitiesToRope(
            rope, drone, package,
            dronePos.x, dronePos.y, dronePos.z - 0.18,
            packagePos.x, packagePos.y, packagePos.z + 0.25,
            initialLength, false, false, nil, nil
        )
        RopeForceLength(rope, initialLength)
    end
    return rope
end

-- The core visual animation. Runs on every client that receives the event.
-- `isOwner` is true only on the ordering player's client.
local function playDeliveryVisual(orderId, coords, isOwner)
    if activeDeliveries[orderId] then return end
    activeDeliveries[orderId] = true

    local target = vecFrom(coords)
    local playerPed = PlayerPedId()
    local playerPos = GetEntityCoords(playerPed)
    local direction = target - playerPos
    local length = #(direction)
    if length < 1.0 then direction = GetEntityForwardVector(playerPed) else direction = direction / length end

    local spawn = target - direction * Config.DroneSpawnDistance
    spawn = vector3(spawn.x, spawn.y, target.z + Config.DroneCruiseHeight)

    local droneHash = loadModel(Config.DroneModel)
    local packageHash = loadModel(Config.PackageModel)
    if not droneHash or not packageHash then
        if isOwner then
            notify('Drone or package model could not be loaded. Check config.lua model names.', 'error')
        end
        activeDeliveries[orderId] = nil
        return
    end

    local drone = CreateObject(droneHash, spawn.x, spawn.y, spawn.z, false, false, false)
    local box = CreateObject(packageHash, spawn.x, spawn.y, spawn.z - 0.5, false, false, false)
    SetEntityAsMissionEntity(drone, true, true)
    SetEntityAsMissionEntity(box, true, true)
    SetEntityCollision(drone, false, false)
    SetEntityCollision(box, false, false)
    FreezeEntityPosition(drone, true)
    FreezeEntityPosition(box, true)
    SetEntityHeading(drone, GetHeadingFromVector_2d(direction.x, direction.y))
    SetEntityHeading(box, GetHeadingFromVector_2d(direction.x, direction.y))

    AttachEntityToEntity(
        box, drone,
        0, 0.0, 0.0, -0.5,
        0.0, 0.0, 0.0,
        false, false, false, false, 2, true
    )
    snapPackageUnderDrone(box, drone, 0.5)

    local hover = vector3(target.x, target.y, target.z + Config.DroneHoverHeight)
    local flightDistance = #(hover - spawn)
    local flightTime = math.max(5000, (flightDistance / Config.DroneSpeed) * 1000)
    moveEntity(drone, spawn, hover, flightTime)
    SetEntityCoordsNoOffset(drone, hover.x, hover.y, hover.z, false, false, false)
    FreezeEntityPosition(drone, true)
    Wait(150)

    DetachEntity(box, true, true)
    snapPackageUnderDrone(box, drone, 0.5)
    FreezeEntityPosition(box, true)

    local rope = createRope(drone, box)
    FreezeEntityPosition(box, false)

    local groundZ = target.z
    local foundGround, detectedGroundZ = GetGroundZFor_3dCoord(target.x, target.y, target.z + 50.0, false)
    if foundGround then groundZ = detectedGroundZ end

    local dronePos = GetEntityCoords(drone)
    local boxStart = GetEntityCoords(box)
    local boxEnd = vector3(dronePos.x, dronePos.y, groundZ + 0.22)

    local startDistance = #(dronePos - boxStart)
    local endDistance = #(dronePos - boxEnd)
    local ropeLen = math.max(0.6, startDistance)
    if rope and rope ~= 0 then RopeForceLength(rope, ropeLen) end

    local lowerStart = GetGameTimer()
    while GetGameTimer() - lowerStart < Config.LowerDurationMs do
        if not DoesEntityExist(drone) or not DoesEntityExist(box) then break end
        local elapsed = GetGameTimer() - lowerStart
        local t = math.min(elapsed / Config.LowerDurationMs, 1.0)
        local eased = t * t * (3.0 - 2.0 * t)
        local pos = boxStart + (boxEnd - boxStart) * eased
        SetEntityCoordsNoOffset(box, pos.x, pos.y, pos.z, false, false, false)
        if rope and rope ~= 0 then
            local wanted = startDistance + (endDistance - startDistance) * eased
            if wanted > ropeLen then ropeLen = wanted end
            RopeForceLength(rope, ropeLen)
        end
        Wait(0)
    end

    SetEntityCoordsNoOffset(box, boxEnd.x, boxEnd.y, boxEnd.z, false, false, false)
    Wait(250)

    if rope and rope ~= 0 then
        DetachRopeFromEntity(rope, drone)
        DetachRopeFromEntity(rope, box)
        DeleteRope(rope)
    end

    FreezeEntityPosition(box, false)
    SetEntityCollision(box, true, true)
    PlaceObjectOnGroundProperly(box)

    if isOwner then
        TriggerServerEvent('sh_drone_delivery:server:delivered', orderId)
        TriggerEvent('sh_drone_delivery:client:registerPackage', orderId, box)
    else
        -- Non-owners: keep the landed box on the ground for a while so they can see it,
        -- then remove it. The owner is the only one who can collect it.
        SetTimeout(30000, function()
            if DoesEntityExist(box) then DeleteEntity(box) end
        end)
    end

    FreezeEntityPosition(drone, false)
    local leave = vector3(
        hover.x - direction.x * Config.DroneLeaveDistance,
        hover.y - direction.y * Config.DroneLeaveDistance,
        hover.z + Config.DroneCruiseHeight
    )
    local leaveDistance = #(leave - hover)
    local leaveTime = math.max(5000, (leaveDistance / Config.DroneSpeed) * 1000)
    moveEntity(drone, hover, leave, leaveTime)
    if DoesEntityExist(drone) then DeleteEntity(drone) end

    SetModelAsNoLongerNeeded(droneHash)
    SetModelAsNoLongerNeeded(packageHash)
    activeDeliveries[orderId] = nil
end

-- Owner path: server sent this specifically to the ordering player
RegisterNetEvent('sh_drone_delivery:client:startDelivery', function(orderId, coords)
    CreateThread(function()
        playDeliveryVisual(orderId, coords, true)
    end)
end)

-- Nearby players path: server broadcast this to everyone in range.
-- Each nearby client runs the visual only (not the owner path).
RegisterNetEvent('sh_drone_delivery:client:seeDelivery', function(orderId, coords)
    CreateThread(function()
        playDeliveryVisual(orderId, coords, false)
    end)
end)