-- ============================================================
-- SH Drone Delivery — Phone Adapter
-- Auto-detects the phone system running on the server and
-- registers the Drone Delivery app on it.
--
-- Supported phones:
--   • SH-Phone       (event-based, custom)
--   • LB Phone       (export: AddCustomApp)
--   • Quasar         (export: addCustomApp)
--   • YSeries        (export: AddCustomApp)
--   • Nash Phone     (export: AddCustomApp)
--
-- If no supported phone is running, the app simply won't register
-- and the resource continues working via server-side logic only.
-- ============================================================

local APP = {
    id          = 'drone_delivery',
    name        = 'Drone Delivery',
    description = 'Order items, delivered by drone.',
    developer   = 'SHARARAH RP',
    category    = 'Utilities',
    colour      = '#4b83ff',
    icon        = 'https://cfx-nui-sh_drone_delivery/web/icon.png',
    ui          = 'https://cfx-nui-sh_drone_delivery/web/index.html',
    defaultApp  = true,
}

-- Phones in priority order. If multiple are running, the first match wins.
local PHONES = {
    { resource = 'SH-Phone',      type = 'sh-phone' },
    { resource = 'lb-phone',      type = 'lb-phone' },
    { resource = 'qs-smartphone', type = 'quasar' },
    { resource = 'yseries',       type = 'yseries' },
    { resource = 'nash_phone',    type = 'nash' },
}

local function registerShPhone()
    TriggerEvent('sh-phone:addCustomApp', {
        id          = APP.id,
        name        = APP.name,
        description = APP.description,
        developer   = APP.developer,
        category    = APP.category,
        colour      = APP.colour,
        icon        = APP.icon,
        ui          = APP.ui,
        defaultApp  = APP.defaultApp,
    })
end

local function registerLbPhone()
    exports['lb-phone']:AddCustomApp({
        identifier  = APP.id,
        name        = APP.name,
        description = APP.description,
        developer   = APP.developer,
        ui          = APP.ui,
        icon        = APP.icon,
        defaultApp  = APP.defaultApp,
    })
end

local function registerQuasar()
    exports['qs-smartphone']:addCustomApp({
        id          = APP.id,
        label       = APP.name,
        description = APP.description,
        ui          = APP.ui,
        icon        = APP.icon,
        defaultApp  = APP.defaultApp,
    })
end

local function registerYSeries()
    exports.yseries:AddCustomApp({
        key         = APP.id,
        name        = APP.name,
        description = APP.description,
        defaultApp  = APP.defaultApp,
        ui          = APP.ui,
        icon        = APP.icon,
    })
end

local function registerNash()
    exports['nash_phone']:AddCustomApp({
        identifier  = APP.id,
        name        = APP.name,
        description = APP.description,
        ui          = APP.ui,
        icon        = APP.icon,
        defaultApp  = APP.defaultApp,
    })
end

local REGISTRARS = {
    ['sh-phone'] = registerShPhone,
    ['lb-phone'] = registerLbPhone,
    ['quasar']   = registerQuasar,
    ['yseries']  = registerYSeries,
    ['nash']     = registerNash,
}

local function registerOnPhone(phoneType)
    local fn = REGISTRARS[phoneType]
    if not fn then return end
    local ok, err = pcall(fn)
    if not ok then
        print(('[sh_drone_delivery] Failed to register on %s: %s'):format(phoneType, tostring(err)))
    end
end

local function findRunningPhone()
    for _, phone in ipairs(PHONES) do
        if GetResourceState(phone.resource) == 'started' then
            return phone
        end
    end
    return nil
end

CreateThread(function()
    -- Wait for any supported phone to start (up to 60s, then give up)
    local phone = findRunningPhone()
    local waited = 0
    while not phone and waited < 60000 do
        Wait(500)
        waited = waited + 500
        phone = findRunningPhone()
    end

    if not phone then
        print('[sh_drone_delivery] No supported phone detected. App will not appear on any phone.')
        return
    end

    -- Give the phone a moment to finish booting before registration
    Wait(2000)
    registerOnPhone(phone.type)
end)

-- Re-register when a phone restarts (e.g. server restart of the phone)
for _, phone in ipairs(PHONES) do
    AddEventHandler('onClientResourceStart', function(resource)
        if resource ~= phone.resource then return end
        Wait(2000)
        if GetResourceState(phone.resource) == 'started' then
            registerOnPhone(phone.type)
        end
    end)
end