local trunkBusy = {}

---@param plate any
---@return string?
local function normalizePlate(plate)
    if type(plate) ~= 'string' or #plate > 16 then return end
    local normalized = plate:match('^%s*(.-)%s*$')
    return normalized ~= '' and normalized or nil
end

---@param source number
---@param plate string
---@return number?
local function getNearbyVehicle(source, plate)
    local ped = GetPlayerPed(source)
    if ped == 0 then return end
    local playerCoords = GetEntityCoords(ped)
    for _, vehicle in ipairs(GetAllVehicles()) do
        if GetEntityRoutingBucket(vehicle) == GetPlayerRoutingBucket(source)
            and #(playerCoords - GetEntityCoords(vehicle)) <= 8.0
            and normalizePlate(GetVehicleNumberPlateText(vehicle)) == plate
        then
            return vehicle
        end
    end
end

RegisterNetEvent('qb-radialmenu:trunk:server:Door', function(open, plate, door)
    plate = normalizePlate(plate)
    if not plate or type(open) ~= 'boolean' or math.type(door) ~= 'integer' or door < 0 or door > 7 then return end
    local vehicle = getNearbyVehicle(source, plate)
    if not vehicle then return end
    TriggerClientEvent('qb-radialmenu:trunk:client:Door', NetworkGetEntityOwner(vehicle), plate, door, open, NetworkGetNetworkIdFromEntity(vehicle))
end)

RegisterNetEvent('qb-trunk:server:setTrunkBusy', function(plate, busy)
    plate = normalizePlate(plate)
    if not plate or type(busy) ~= 'boolean' or busy and not getNearbyVehicle(source, plate) then return end
    if busy then
        if trunkBusy[plate] and trunkBusy[plate] ~= source then return end
        trunkBusy[plate] = source
    elseif trunkBusy[plate] == source then
        trunkBusy[plate] = nil
    end
end)

RegisterNetEvent('qb-trunk:server:KidnapTrunk', function(targetId, vehicleNetId)
    if math.type(targetId) ~= 'integer' or targetId == source then return end
    local player = exports.qbx_core:GetPlayer(source)
    local target = exports.qbx_core:GetPlayer(targetId)
    if not player or not target then return end
    if GetPlayerRoutingBucket(source) ~= GetPlayerRoutingBucket(targetId) then return end
    local metadata = target.PlayerData.metadata
    if not (metadata.ishandcuffed or metadata.isdead or metadata.inlaststand) then return end
    if #(GetEntityCoords(GetPlayerPed(source)) - GetEntityCoords(GetPlayerPed(targetId))) > 3.0 then return end
    if math.type(vehicleNetId) ~= 'integer' then return end
    local closestVehicle = NetworkGetEntityFromNetworkId(vehicleNetId)
    if not DoesEntityExist(closestVehicle) or GetEntityType(closestVehicle) ~= 2
        or GetEntityRoutingBucket(closestVehicle) ~= GetPlayerRoutingBucket(source)
        or #(GetEntityCoords(GetPlayerPed(source)) - GetEntityCoords(closestVehicle)) > 8.0
    then
        return
    end
    TriggerClientEvent('qb-trunk:client:KidnapGetIn', targetId, vehicleNetId)
end)

lib.callback.register('qb-trunk:server:getTrunkBusy', function(_, plate)
    plate = normalizePlate(plate)
    return plate and trunkBusy[plate] ~= nil
end)

AddEventHandler('playerDropped', function()
    for plate, owner in pairs(trunkBusy) do
        if owner == source then trunkBusy[plate] = nil end
    end
end)

lib.addCommand('getintrunk', {
    help = locale("general.getintrunk_command_desc"),
}, function(source)
    TriggerClientEvent('qb-trunk:client:GetIn', source)
end)

lib.addCommand('putintrunk', {
    help = locale("general.putintrunk_command_desc"),
}, function(source)
    TriggerClientEvent('qb-trunk:client:KidnapTrunk', source)
end)
