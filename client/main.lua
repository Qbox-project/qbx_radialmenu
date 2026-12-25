local config = require 'config.client'
local isDowned = false

-----------------------
------- Events --------
-----------------------

if config.vehicleSeats then
    lib.onCache('vehicle', function(vehicle)
        if vehicle then
            setupVehicleMenu(true)
            local vehicleSeats = {}
            local veh = vehicle
            local amountOfSeats = GetVehicleModelNumberOfSeats(GetEntityModel(veh))

            local seatTable = {
                [1] = locale('options.driver_seat'),
                [2] = locale('options.passenger_seat'),
                [3] = locale('options.rear_left_seat'),
                [4] = locale('options.rear_right_seat')
            }

            for i = 1, amountOfSeats do
                vehicleSeats[#vehicleSeats + 1] = {
                    id = 'vehicleSeat' .. i,
                    label = seatTable[i] or locale('options.other_seats'),
                    icon = 'caret-up',
                    onSelect = function()
                        if cache.vehicle then
                            TriggerEvent('radialmenu:client:ChangeSeat', i,
                                seatTable[i] or locale('options.other_seats'))
                        else
                            exports.qbx_core:Notify(locale('error.not_in_vehicle'), 'error')
                        end
                        lib.hideRadial()
                    end
                }
            end

            lib.registerRadial({
                id = 'vehicleSeatsMenu',
                items = vehicleSeats
            })
        else
            setupVehicleMenu(false)
        end
    end)

end

-----------------------
------ Functions ------
-----------------------

local function convert(tbl)
    local label = tostring(tbl.label or tbl.title or tbl.id or '')

    if tbl.items then
        local items = {}
        for _, v in pairs(tbl.items) do
            items[#items + 1] = convert(v)
        end

        lib.registerRadial({
            id = tbl.id .. 'Menu',
            items = items
        })

        return {
            id = tbl.id,
            label = label,
            icon = tbl.icon,
            menu = tbl.id .. 'Menu'
        }
    end

    local args = tbl.args or tbl.arg
    local action
    if tbl.event then
        action = function()
            if tbl.type == 'server' then
                TriggerServerEvent(tbl.event, args)
            elseif tbl.type == 'command' or tbl.type == 'qbcommand' then
                ExecuteCommand(tbl.event)
            else
                TriggerEvent(tbl.event, args)
            end
        end
    elseif tbl.serverEvent then
        action = function()
            TriggerServerEvent(tbl.serverEvent, args)
        end
    elseif tbl.action then
        action = function()
            local handler = tbl.action(args)
            if type(handler) == 'function' or getmetatable(handler)?.__call then
                handler()
            end
        end
    elseif tbl.command then
        action = function()
            ExecuteCommand(args and tbl.command .. ' ' .. args or tbl.command)
        end
    end

    return {
        id = tbl.id,
        label = label,
        icon = tbl.icon,
        onSelect = tbl.onSelect or function()
            if action then
                action()
            end
        end,
        keepOpen = tbl.keepOpen or tbl.shouldClose == false
    }
end

function setupVehicleMenu(seat)
    if isDowned then return end

    local vehicleMenu = {
        id = 'vehicle',
        label = locale('options.vehicle'),
        icon = 'car',
        menu = 'vehicleMenu'
    }

    local vehicleItems = {{
        id = 'vehicle-flip',
        label = locale('options.flip'),
        icon = 'car-burst',
        onSelect = function()
            TriggerEvent('radialmenu:flipVehicle')
            lib.hideRadial()
        end
    }}

    vehicleItems[#vehicleItems + 1] = convert(config.vehicleDoors)

    vehicleItems[#vehicleItems + 1] = convert(config.vehicleWindows)

    if config.enableExtraMenu then
        vehicleItems[#vehicleItems + 1] = convert(config.vehicleExtras)
    end

    if config.vehicleSeats and seat then
        local seatsItem = convert(config.vehicleSeats)
        seatsItem.menu = 'vehicleSeatsMenu'
        vehicleItems[#vehicleItems + 1] = seatsItem
    end

    lib.registerRadial({
        id = 'vehicleMenu',
        items = vehicleItems
    })

    lib.addRadialItem(vehicleMenu)
end

local function setupRadialMenu()
    if isDowned then return end

    setupVehicleMenu()

    for _, v in pairs(config.menuItems) do
        lib.addRadialItem(convert(v))
    end

    if config.gangItems[QBX.PlayerData.gang.name] then
        lib.addRadialItem(convert({
            id = 'gangInteractions',
            label = locale('general.gang_radial'),
            icon = 'skull-crossbones',
            items = config.gangItems[QBX.PlayerData.gang.name]
        }))
    end

    if not config.jobItems[QBX.PlayerData.job.name] or not QBX.PlayerData.job.onduty then
        return
    end

    lib.addRadialItem(convert({
        id = 'jobInteractions',
        label = locale('general.job_radial'),
        icon = 'briefcase',
        items = config.jobItems[QBX.PlayerData.job.name]
    }))
end

local function isPolice()
    return QBX.PlayerData.job.type == 'leo' and QBX.PlayerData.job.onduty
end

local function isEMS()
    return QBX.PlayerData.job.type == 'ems' and QBX.PlayerData.job.onduty
end

local function removeRadialMenu()
    lib.hideRadial()
    lib.removeRadialItem('vehicle')
    lib.removeRadialItem('gangInteractions')
    lib.removeRadialItem('jobInteractions')

    for _, item in pairs(config.menuItems) do
        lib.removeRadialItem(item.id)
    end
end

local function removeCharacterItems()
    lib.removeRadialItem('emergencybutton2')
    lib.removeRadialItem('gangInteractions')
    lib.removeRadialItem('jobInteractions')
    lib.disableRadial(false)
end

-- Events
RegisterNetEvent('radialmenu:client:deadradial', function(isDead)
    isDowned = isDead
    if isDead then
        local ispolice, isems = isPolice(), isEMS()
        if not ispolice and not isems then
            return lib.disableRadial(true)
        end
        removeRadialMenu()
        lib.addRadialItem({
            id = 'emergencybutton2',
            label = locale('options.emergency_button'),
            icon = 'circle-exclamation',
            onSelect = function()
                if ispolice then
                    TriggerEvent('police:client:SendPoliceEmergencyAlert')
                elseif isems then
                    TriggerServerEvent('hospital:server:emergencyAlert')
                end
                lib.hideRadial()
            end
        })
    else
        removeCharacterItems()
        if QBX.PlayerData.job then setupRadialMenu() end
    end
end)

RegisterNetEvent('radialmenu:client:ChangeSeat', function(id, label)
    local isSeatFree = IsVehicleSeatFree(cache.vehicle, id - 2)
    local speed = GetEntitySpeed(cache.vehicle)
    local hasHarness = exports.qbx_seatbelt:HasHarness()
    if hasHarness then
        return exports.qbx_core:Notify(locale('error.race_harness_on'), 'error')
    end

    if not isSeatFree then
        return exports.qbx_core:Notify(locale('error.seat_occupied'), 'error')
    end

    local kmh = speed * 3.6

    if kmh > 100.0 then
        return exports.qbx_core:Notify(locale('error.vehicle_driving_fast'), 'error')
    end

    SetPedIntoVehicle(cache.ped, cache.vehicle, id - 2)
    exports.qbx_core:Notify(locale('info.switched_seats', label))
end)

RegisterNetEvent('qb-radialmenu:trunk:client:Door', function(plate, door, open, vehicleNetId)
    local vehicle = vehicleNetId and NetworkGetEntityFromNetworkId(vehicleNetId) or cache.vehicle
    if not vehicle then
        return
    end

    local pl = qbx.getVehiclePlate(vehicle)
    if pl ~= plate then
        return
    end

    if open then
        SetVehicleDoorOpen(vehicle, door, false, false)
    else
        SetVehicleDoorShut(vehicle, door, false)
    end
end)

RegisterNetEvent('qb-radialmenu:client:noPlayers', function()
    exports.qbx_core:Notify(locale('error.no_people_nearby'), 'error', 2500)
end)

---Doors moved by a client that does not own the vehicle fall back for everyone else.
---@param vehicle number
---@param door number
---@param open boolean
function SetVehicleDoor(vehicle, door, open)
    if not NetworkHasControlOfEntity(vehicle) then
        TriggerServerEvent('qb-radialmenu:trunk:server:Door', open, qbx.getVehiclePlate(vehicle), door)
    elseif open then
        SetVehicleDoorOpen(vehicle, door, false, false)
    else
        SetVehicleDoorShut(vehicle, door, false)
    end
end

RegisterNetEvent('qb-radialmenu:client:openDoor', function(id)
    local door = id
    local coords = GetEntityCoords(cache.ped)
    local closestVehicle = cache.vehicle or lib.getClosestVehicle(coords, 5.0, false)
    if closestVehicle and closestVehicle ~= 0 then
        SetVehicleDoor(closestVehicle, door, GetVehicleDoorAngleRatio(closestVehicle, door) <= 0.0)
    else
        exports.qbx_core:Notify(locale('error.no_vehicle_found'), 'error', 2500)
    end
end)

RegisterNetEvent('qbx_radialmenu:client:toggleWindows', function(id)
    local window = id
    local vehicle = cache.vehicle

    if vehicle ~= false then
        if IsVehicleWindowIntact(vehicle, window) then
            RollDownWindow(vehicle, window)
        else
            RollUpWindow(vehicle, window)
        end
    else
        exports.qbx_core:Notify(locale('error.no_vehicle_found'), 'error', 2500)
    end
end)

RegisterNetEvent('radialmenu:client:setExtra', function(id)
    local extra = id
    if cache.vehicle ~= nil then
        if cache.seat == -1 then
            SetVehicleAutoRepairDisabled(cache.vehicle, true) -- Forces Auto Repair off when Toggling Extra [GTA 5 Niche Issue]
            if DoesExtraExist(cache.vehicle, extra) then
                if IsVehicleExtraTurnedOn(cache.vehicle, extra) then
                    qbx.setVehicleExtra(cache.vehicle, extra, false)
                    exports.qbx_core:Notify(locale('error.extra_deactivated', extra), 'error', 2500)
                else
                    qbx.setVehicleExtra(cache.vehicle, extra, true)
                    exports.qbx_core:Notify(locale('success.extra_activated', extra), 'success', 2500)
                end
            else
                exports.qbx_core:Notify(locale('error.extra_not_present', extra), 'error', 2500)
            end
        else
            exports.qbx_core:Notify(locale('error.not_driver'), 'error', 2500)
        end
    end
end)

RegisterNetEvent('radialmenu:flipVehicle', function()
    if GetResourceState('qbx_smallresources') ~= 'started' then return end
    exports.qbx_smallresources:FlipVehicle()
end)

AddEventHandler('onResourceStart', function(resource)
    if cache.resource ~= resource then
        return
    end
    if LocalPlayer.state.isLoggedIn then
        setupRadialMenu()
    end
end)

-- Sets the metadata when the player spawns
AddEventHandler('QBCore:Client:OnPlayerLoaded', function()
    isDowned = false
    removeCharacterItems()
    setupRadialMenu()
end)

RegisterNetEvent('QBCore:Client:OnJobUpdate', function(job)
    lib.removeRadialItem('jobInteractions')
    setupRadialMenu()
end)

RegisterNetEvent('QBCore:Client:SetDuty', function(onDuty)
    lib.removeRadialItem('jobInteractions')
    if onDuty and not isDowned and config.jobItems[QBX.PlayerData.job.name] then
        lib.addRadialItem(convert({
            id = 'jobInteractions',
            label = locale('general.job_radial'),
            icon = 'briefcase',
            items = config.jobItems[QBX.PlayerData.job.name]
        }))
    end
end)

RegisterNetEvent('QBCore:Client:OnGangUpdate', function(gang)
    lib.removeRadialItem('gangInteractions')
    if not isDowned and config.gangItems[gang.name] and next(config.gangItems[gang.name]) then
        lib.addRadialItem(convert({
            id = 'gangInteractions',
            label = locale('general.gang_radial'),
            icon = 'skull-crossbones',
            items = config.gangItems[gang.name]
        }))
    end
end)

local function createQBExport(name, cb)
    AddEventHandler(('__cfx_export_qb-radialmenu_%s'):format(name), function(setCB)
        setCB(cb)
    end)
end

local function addOption(data, id)
    data.id = data.id or id and id
    lib.addRadialItem(convert(data))
    return data.id
end

exports('AddOption', addOption)
createQBExport('AddOption', addOption)

local function removeOption(id)
    lib.removeRadialItem(id)
end

exports('RemoveOption', removeOption)
createQBExport('RemoveOption', removeOption)
