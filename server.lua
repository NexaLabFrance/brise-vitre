local busy, locks, last = {}, {}, {}
-- Autorité serveur : ne jamais accepter un masque envoyé par un client.
local broken = {}
local glassKey = Config.glassStateKey
local function resetGlass(v)
    if type(v)~='number' or not DoesEntityExist(v) or GetEntityType(v)~=2 then return false end
    broken[v]=nil
    Entity(v).state:set(glassKey,0,true)
    return true
end
exports('clearBrokenWindows',resetGlass)
AddEventHandler('entityRemoved',function(v) broken[v]=nil end)

local function tell(player, msg)
    TriggerClientEvent('bspp_brisevitre:notice',player,msg)
end

local equipped, equipLast = {}, {}
local function publish()
    local snapshot={}
    for id in pairs(equipped) do snapshot['p'..id]=true end
    GlobalState.bsppBrisevitreEquipped=snapshot
end
publish()

local function permitted(player)
    if Config.ace and not IsPlayerAceAllowed(player, Config.ace) then
        return nil,'Tu n’as pas accès à cet outil.'
    end
    if Config.requireItem and (GetResourceState('ox_inventory') ~= 'started'
        or (exports.ox_inventory:Search(player,'count',Config.item) or 0) < 1) then
        return nil,'Il te faut le brise-vitre dans ton inventaire.'
    end
    return true
end
local function holster(player, silent)
    if not equipped[player] then return end
    equipped[player]=nil
    publish()
    if not silent then TriggerClientEvent('bspp_brisevitre:equipped',player,false) end
end

RegisterNetEvent('bspp_brisevitre:equip',function(off)
    local player=source
    if off==true or equipped[player] then return holster(player,false) end
    local now=GetGameTimer()
    if equipLast[player] and now-equipLast[player]<450 then return end
    equipLast[player]=now
    local ped=GetPlayerPed(player)
    if ped==0 or not DoesEntityExist(ped) or GetEntityHealth(ped)<=0 then return end
    local ok,reason=permitted(player)
    if not ok then return tell(player,reason) end
    equipped[player]={ped=ped}
    publish()
    TriggerClientEvent('bspp_brisevitre:equipped',player,true)
end)

CreateThread(function()
    while true do
        Wait(950)
        local changed=false
        for id,entry in pairs(equipped) do
            local ped=GetPlayerPed(id)
            if ped==0 or ped~=entry.ped or not DoesEntityExist(ped)
                or GetEntityHealth(ped)<=0 or not permitted(id) then
                equipped[id]=nil
                changed=true
                TriggerClientEvent('bspp_brisevitre:equipped',id,false)
            end
        end
        if changed then publish() end
    end
end)

local function validate(player, n, index, mode)
    local spec = Config.windows[index]
    local ped = GetPlayerPed(player)
    if ped == 0 or not DoesEntityExist(ped) or GetEntityHealth(ped) <= 0 then return end
    if not equipped[player] or equipped[player].ped~=ped then return nil,'Équipe le brise-vitre d’abord.' end
    local allowed,why=permitted(player)
    if not allowed then return nil,why end
    local v = NetworkGetEntityFromNetworkId(n)
    if v == 0 or not DoesEntityExist(v) or GetEntityType(v) ~= 2 then
        return nil,'Ce véhicule n’est plus disponible.'
    end
    if GetPlayerRoutingBucket(player) ~= GetEntityRoutingBucket(v) then return end
    -- GetVehicleClass n'est pas exposé côté serveur ; les classes sont filtrées côté client.
    local vehicleModel = GetEntityModel(v)
    if Config.deniedModels[vehicleModel]
        or (next(Config.allowedModels) and Config.allowedModels[vehicleModel] ~= true) then
        return nil,'Véhicule incompatible.'
    end
    if GetEntitySpeed(v) > Config.maxSpeed then return nil,'Attends que le véhicule soit à l’arrêt.' end
    local current = GetVehiclePedIsIn(ped,false)
    if mode == 'inside' then
        if current ~= v or GetPedInVehicleSeat(v,spec.seat) ~= ped then
            return nil,'Cette vitre ne correspond pas à ta place.'
        end
    else
        if current ~= 0 then return nil,'Descends du véhicule pour utiliser ce côté.' end
        local delta = GetEntityCoords(ped) - GetEntityCoords(v)
        if #delta > Config.outsideServerRadius or math.abs(delta.z) > 2.0 then
            return nil,'Tu es trop loin de la vitre.'
        end
        local h = math.rad(GetEntityHeading(v))
        if (delta.x * math.cos(h) + delta.y * math.sin(h)) * spec.side < .12 then
            return nil,'Approche-toi de ce côté du véhicule.'
        end
    end
    if ((broken[v] or 0) & (1 << index)) ~= 0 then return nil,'Cette vitre est déjà brisée.' end
    return v
end

RegisterNetEvent('bspp_brisevitre:request',function(n,index,mode)
    local actor = source
    if type(n) ~= 'number' or not (n >= 1 and n <= 65535) or n % 1 ~= 0
        or type(index) ~= 'number' or not (index >= 0 and index <= 3) or index % 1 ~= 0
        or (mode ~= 'inside' and mode ~= 'outside') then return end
    local now = GetGameTimer()
    if busy[actor] or (last[actor] and now-last[actor] < Config.cooldown) then return end
    last[actor] = now
    local v, msg = validate(actor,n,index,mode)
    if not v then if msg then tell(actor,msg) end return end
    local key = n*4+index
    if locks[key] then return end
    local ticket = {equip=equipped[actor]}
    busy[actor],locks[key] = ticket,ticket
    TriggerClientEvent('bspp_brisevitre:cue',actor,actor,mode)
    SetTimeout(Config.impactDelay,function()
        local function finish(result)
            if locks[key] == ticket then locks[key] = nil end
            if busy[actor] ~= ticket then return end
            busy[actor] = nil
            if result then tell(actor,result) end
        end
        if not GetPlayerName(actor) or busy[actor] ~= ticket or equipped[actor] ~= ticket.equip then return finish() end
        local fresh,why = validate(actor,n,index,mode)
        if fresh ~= v then return finish(why or 'Action interrompue.') end
        local mask=(broken[v] or 0) | (1 << index)
        broken[v]=mask
        Entity(v).state:set(glassKey,mask,true)
        finish()
    end)
end)

AddEventHandler('playerDropped',function()
    local ticket=busy[source]
    holster(source,true);equipLast[source]=nil
    busy[source],last[source]=nil,nil
    if ticket then
        for key,t in pairs(locks) do if t == ticket then locks[key]=nil end end
    end
end)

AddEventHandler('onResourceStop',function(resource)
    if resource==GetCurrentResourceName() then GlobalState.bsppBrisevitreEquipped={} end
end)
