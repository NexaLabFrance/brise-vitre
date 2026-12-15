local model, unarmed = joaat(Config.model), joaat('WEAPON_UNARMED')
local objects = {}
local equipped, requestedModel = false,false
local pose, swing, nextPose, mappedAt = nil,nil,0,nil
local lastToggle, lastTry = -10000,-10000
local function notice(msg)
    BeginTextCommandThefeedPost('STRING')
    AddTextComponentSubstringPlayerName(msg)
    EndTextCommandThefeedPostTicker(false,false)
end
RegisterNetEvent('bspp_brisevitre:notice',function(msg)
    if source == 65535 then notice(msg) end
end)

local function bone(v,name)
    local i=GetEntityBoneIndexByName(v,name)
    if i ~= -1 then return GetWorldPositionOfEntityBone(v,i) end
end

local function eligible(v)
    if not DoesEntityExist(v) or not NetworkGetEntityIsNetworked(v) then return false end
    local vehicleClass, vehicleModel = GetVehicleClass(v), GetEntityModel(v)
    if Config.deniedClasses[vehicleClass] or Config.deniedModels[vehicleModel] then return false end
    return not next(Config.allowedModels) or Config.allowedModels[vehicleModel] == true
end

local function windowPoint(v,s)
    local q=bone(v,s.bone)
    if q then return q end
    -- Some vehicles place the door-bone at its hinge. Derive a pane centre from
    -- the matching seat if available rather than pointing to the front axle.
    local d = bone(v,s.door)
    if not d then return end
    local seat=bone(v,s.seatBone)
    local door=GetOffsetFromEntityGivenWorldCoords(v,d.x,d.y,d.z)
    if seat then
        local p=GetOffsetFromEntityGivenWorldCoords(v,seat.x,seat.y,seat.z)
        return GetOffsetFromEntityInWorldCoords(v,door.x,p.y,p.z+.59)
    end
    return GetOffsetFromEntityInWorldCoords(v,door.x,door.y-.32,door.z+.52)
end

local function playerKey()
    return 'p'..GetPlayerServerId(PlayerId())
end

local function remove(id)
    local entry=objects[id]
    if not entry then return end
    objects[id]=nil
    if DoesEntityExist(entry.obj) then DeleteEntity(entry.obj) end
end

local function syncProps()
    local snapshot=GlobalState.bsppBrisevitreEquipped or {}
    local mine=playerKey()
    local want={}
    local localPed=PlayerPedId()
    if equipped and not IsEntityDead(localPed) then want[mine]=localPed end
    for _,player in ipairs(GetActivePlayers()) do
        local key='p'..GetPlayerServerId(player)
        if key~=mine and snapshot[key] then
            local ped=GetPlayerPed(player)
            if ped~=0 and DoesEntityExist(ped) and not IsEntityDead(ped) then want[key]=ped end
        end
    end
    for id,entry in pairs(objects) do
        if want[id]~=entry.ped or not DoesEntityExist(entry.obj) then remove(id) end
    end
    if not next(want) then
        if requestedModel then SetModelAsNoLongerNeeded(model);requestedModel=false end
        return
    end
    if not requestedModel or not HasModelLoaded(model) then
        RequestModel(model);requestedModel=true
    end
    if not HasModelLoaded(model) then return end
    for id,ped in pairs(want) do
        local a,b,c=Config.aimAnim,Config.impactOutside,Config.impactInside
        local grip='carry'
        if IsEntityPlayingAnim(ped,b.dict,b.clip,3) or IsEntityPlayingAnim(ped,c.dict,c.clip,3) then grip='swing'
        elseif IsEntityPlayingAnim(ped,a.dict,a.clip,3) then grip='aim' end

        local entry=objects[id]
        if not entry or entry.grip~=grip then
            local hand,x,y,z,rx,ry,rz=BriseVitreGrip(ped,grip)
            if hand then
                local obj
                if entry then
                    obj=entry.obj
                    DetachEntity(obj,false,false)
                else
                    local origin=GetEntityCoords(ped)
                    obj=CreateObjectNoOffset(model,origin.x,origin.y,origin.z,false,false,false)
                    if obj~=0 then SetEntityCollision(obj,false,false) end
                end
                if obj~=0 then
                    AttachEntityToEntity(obj,ped,hand,x,y,z,rx,ry,rz,false,false,false,true,2,true)
                    objects[id]={obj=obj,ped=ped,grip=grip}
                end
            end
        end
    end
end

local function stopPose()
    if not pose then return end
    if DoesEntityExist(pose.ped) then StopAnimTask(pose.ped,pose.anim.dict,pose.anim.clip,5.0) end
    pose,nextPose=nil,0
end

local function sustainPose(ped,now,anim)
    if swing and now<swing.finish then return end
    swing=nil
    if not anim or (pose and (pose.ped~=ped or pose.anim~=anim)) then stopPose() end
    if not anim or now<nextPose then return end
    nextPose=now+180
    if not HasAnimDictLoaded(anim.dict) then RequestAnimDict(anim.dict);return end
    if not IsEntityPlayingAnim(ped,anim.dict,anim.clip,3) then
        TaskPlayAnim(ped,anim.dict,anim.clip,6.0,-5.0,-1,anim.flags,0.0,false,false,false)
        pose={ped=ped,anim=anim}
    end
end

local function aimHandAtShoulderHeight(ped,now,inVehicle)
    local hand=Config.aimHand
    if not hand or inVehicle or (swing and now<swing.finish) or not SetIkTarget then return end
    if GetPedBoneIndex(ped,0x9D4D)==-1 then return end -- SKEL_R_UpperArm
    local shoulder=GetPedBoneCoords(ped,0x9D4D,0,0,0)
    local forward=GetEntityForwardVector(ped)
    local length=math.sqrt(forward.x^2+forward.y^2)
    if length<.01 then return end
    SetIkTarget(ped,4,0,-1,
        shoulder.x+forward.x/length*hand.forward,
        shoulder.y+forward.y/length*hand.forward,
        shoulder.z+hand.rise,0,100,120)
end

local function canCarry(ped)
    return not (IsPedSprinting(ped) or IsPedJumping(ped) or IsPedFalling(ped)
        or IsPedClimbing(ped) or IsPedSwimming(ped) or IsPedGettingIntoAVehicle(ped))
end

local function unequip()
    equipped=false
    mappedAt=nil
    remove(playerKey())
    stopPose()
    if swing and DoesEntityExist(swing.ped) then
        StopAnimTask(swing.ped,swing.anim.dict,swing.anim.clip,3.0)
    end
    swing=nil
end

RegisterNetEvent('bspp_brisevitre:equipped',function(on)
    if source~=65535 then return end
    if on then
        local ped=PlayerPedId()
        if IsEntityDead(ped) or GetSelectedPedWeapon(ped)~=unarmed then
            TriggerServerEvent('bspp_brisevitre:equip',true)
            return
        end
        equipped=true
        RequestAnimDict(Config.carryAnim.dict)
        RequestAnimDict(Config.aimAnim.dict)
        RequestAnimDict(Config.impactInside.dict)
        RequestAnimDict(Config.impactOutside.dict)
        syncProps()
        notice('Brise-vitre en main. Maintiens le clic droit, vise une vitre et appuie sur E.')
    else
        local was=equipped
        unequip()
        if was then notice('Brise-vitre rangé.') end
    end
end)

local function toggleEquip()
    local now=GetGameTimer()
    if now-lastToggle<500 then return end
    lastToggle=now
    if not equipped then
        local ped=PlayerPedId()
        if IsEntityDead(ped) or IsPedRagdoll(ped) then return end
        if GetSelectedPedWeapon(ped)~=unarmed then return notice('Range ton arme avant de sortir le brise-vitre.') end
        if not IsModelInCdimage(model) then return notice('Le modèle du brise-vitre n’est pas chargé.') end
    end
    TriggerServerEvent('bspp_brisevitre:equip',equipped)
end
RegisterCommand(Config.command,toggleEquip,false)
RegisterCommand('+bspp_brisevitre_impact',function()
    if equipped then mappedAt=GetGameTimer() end
end,false)
RegisterCommand('-bspp_brisevitre_impact',function() end,false)
RegisterKeyMapping('+bspp_brisevitre_impact','Brise-vitre : briser la vitre visée','keyboard',Config.impactKey)
exports('utiliser',function(data)
    exports.ox_inventory:useItem(data,function(used) if used then toggleEquip() end end)
end)

CreateThread(function()
    while true do
        syncProps()
        Wait(230)
    end
end)

local function aimScore(point,aspect)
    local ok,x,y=GetScreenCoordFromWorldCoord(point.x,point.y,point.z)
    if not ok then return end
    local dx,dy=(x-.5)*aspect,y-.5
    return dx*dx+dy*dy
end

-- Le siège est la cible à l'intérieur : la caméra en troisième personne
-- est hors de l'habitacle et la carrosserie peut fausser une sonde visuelle.
local function seatedTarget(ped,v)
    if v==0 or not eligible(v) then return end
    for i=0,3 do
        if GetPedInVehicleSeat(v,Config.windows[i].seat,false)==ped then
            return {v=v,i=i,mode='inside'}
        end
    end
end

local function aimedTarget(ped)
    local own=GetVehiclePedIsIn(ped,false)
    if own~=0 then return seatedTarget(ped,own) end

    local pos=GetEntityCoords(ped)
    local reach=pos+vector3(0,0,.60)
    local aspect=math.max(GetAspectRatio(false),1.0)
    local best,cost
    for _,v in ipairs(GetGamePool('CVehicle')) do
        if #(GetEntityCoords(v)-pos)<=Config.outsideServerRadius and eligible(v) then
            local side=GetOffsetFromEntityGivenWorldCoords(v,pos.x,pos.y,pos.z).x
            local first=side<0 and 0 or 1
            if math.abs(side)>.20 then
                local index,nearest,centre
                for i=first,first+2,2 do
                    local point=windowPoint(v,Config.windows[i])
                    local d=point and aimScore(point,aspect)
                    if d and (not nearest or d<nearest) then index,centre,nearest=i,point,d end
                end
                -- Décide d'abord quelle vitre est visée, indépendamment de son
                -- état et de sa portée. Ne rabat jamais le coup sur l'autre.
                if centre and nearest<=Config.aimRadius^2 and #(reach-centre)<=Config.outsideReach
                    and (not cost or nearest<cost) then
                    best,cost={v=v,i=index,point=centre,mode='outside'},nearest
                end
            end
        end
    end
    return best
end

local function markedBroken(v,i)
    local mask=Entity(v).state[Config.glassStateKey]
    return type(mask)=='number' and mask>=0 and mask<=15 and mask%1==0 and (mask & (1 << i))~=0
end

local function same(a,b)
    return a and b and a.v==b.v and a.i==b.i and a.mode==b.mode
end

local feedback,feedbackUntil
local hud=BriseVitreHud

CreateThread(function()
    local probe,pending,clear,queued,focused
    local fresh,nextPick,probeExpiry,blockedUntil,lastHint=0,0,0,0,0

    local function resetAim()
        probe,pending,clear,queued,mappedAt,nextPick,focused=nil,nil,nil,nil,nil,0,nil
        hud('hidden')
    end
    local function hint(state,now)
        if now-lastHint>=650 then feedback,feedbackUntil,lastHint=state,now+650,now end
    end

    while true do
        if not equipped then
            resetAim()
            Wait(100)
        else
            local ped=PlayerPedId()
            if IsEntityDead(ped) or IsPedRagdoll(ped) or GetSelectedPedWeapon(ped)~=unarmed then
                resetAim();unequip()
                TriggerServerEvent('bspp_brisevitre:equip',true)
            elseif not IsPauseMenuActive() and not IsNuiFocused() then
                DisablePlayerFiring(PlayerId(),true)
                DisableControlAction(0,25,true)
                local vehicle=GetVehiclePedIsIn(ped,false)
                local inVehicle=vehicle~=0
                if inVehicle then
                    DisableControlAction(0,68,true) -- conducteur
                    DisableControlAction(0,91,true) -- passager
                end
                local function held(key)
                    return IsDisabledControlPressed(0,key) or IsControlPressed(0,key)
                end
                local aiming=held(25) or (inVehicle and (held(68) or held(91)))
                if aiming then
                    local now=GetGameTimer()
                    sustainPose(ped,now,Config.aimAnim)
                    aimHandAtShoulderHeight(ped,now,inVehicle)
                    DisableControlAction(0,51,true)
                    if inVehicle then DisableControlAction(0,86,true) end
                    local pressed=(mappedAt and now-mappedAt<250) or IsDisabledControlJustPressed(0,51)
                        or IsControlJustPressed(0,51)
                        or (inVehicle and Config.impactKey=='E' and IsDisabledControlJustPressed(0,86))
                    mappedAt=nil
                    if pressed and now-lastTry>=Config.cooldown then
                        local target=aimedTarget(ped)
                        if target then queued={target=target,finish=now+550};nextPick=0
                        else hint('range',now) end
                    end
                    if inVehicle then
                        probe,pending,blockedUntil,nextPick=nil,nil,0,0
                        clear,fresh=seatedTarget(ped,vehicle),now
                        focused=clear
                    elseif clear and clear.mode=='inside' then
                        clear=nil
                    end
                    if probe then
                        local state,hit,_,_,entity=GetShapeTestResult(probe)
                        if state==2 then
                            if (hit~=true and hit~=1) or entity==pending.v then
                                clear,fresh,blockedUntil=pending,now,0
                            else clear,blockedUntil=nil,now+400 end
                            probe,pending=nil,nil
                        elseif state==0 or now>probeExpiry then
                            probe,pending,clear=nil,nil,nil
                        end
                    end
                    if not inVehicle and not probe and now>=nextPick then
                        nextPick=now+Config.aimRefresh
                        local candidate=aimedTarget(ped)
                        focused=candidate
                        if not same(candidate,clear) then clear=nil end
                        if candidate then
                            local point=candidate.point
                            local eye=GetPedBoneCoords(ped,31086,0,0,0)
                            probe=StartShapeTestLosProbe(eye.x,eye.y,eye.z,point.x,point.y,point.z,19,ped,7)
                            if probe~=0 then pending,probeExpiry=candidate,now+280 else probe=nil;clear=nil end
                        end
                    end
                    local canHit,why=false,nil
                    if clear and now-fresh<425 and eligible(clear.v) then
                        local current=focused
                        if same(clear,current) then
                            if GetEntitySpeed(clear.v)>Config.maxSpeed then why='moving'
                            elseif markedBroken(clear.v,clear.i) then why='broken'
                            else canHit=true end
                        end
                    elseif blockedUntil>now then why='blocked'
                    elseif queued then why='checking'
                    end
                    if swing and now<swing.finish then
                        hud('impact',nil,1-(swing.finish-now)/Config.duration)
                    elseif canHit and now-lastTry<Config.cooldown then hud('recover')
                    elseif canHit then hud('ready',clear.i)
                    elseif why then hud(why,clear and clear.i)
                    else hud(feedbackUntil and now<feedbackUntil and feedback or 'seek') end
                    if queued then
                        local target=queued.target
                        if canHit and same(target,clear) then
                            if same(target,aimedTarget(ped)) then
                                lastTry=now
                                TriggerServerEvent('bspp_brisevitre:request',NetworkGetNetworkIdFromEntity(target.v),target.i,target.mode)
                            end
                            queued=nil
                        elseif now>=queued.finish then
                            hint(why and why~='checking' and why or 'range',now)
                            queued=nil
                        end
                    end
                else
                    resetAim()
                    sustainPose(ped,GetGameTimer(),not inVehicle and canCarry(ped) and Config.carryAnim or nil)
                end
            else
                resetAim()
                stopPose()
            end
            Wait(0)
        end
    end
end)

RegisterNetEvent('bspp_brisevitre:cue',function(actor,mode)
    if source~=65535 or actor~=GetPlayerServerId(PlayerId()) or not equipped then return end
    local a=mode=='inside' and Config.impactInside or Config.impactOutside
    local ped=PlayerPedId()
    stopPose()
    local action={anim=a,ped=ped,finish=GetGameTimer()+Config.duration}
    swing=action
    RequestAnimDict(a.dict)
    local deadline=GetGameTimer()+280
    while not HasAnimDictLoaded(a.dict) and GetGameTimer()<deadline and equipped and swing==action do Wait(0) end
    if equipped and swing==action and not IsEntityDead(ped) and HasAnimDictLoaded(a.dict) then
        TaskPlayAnim(ped,a.dict,a.clip,8.0,-6.0,Config.duration,a.flags,0.0,false,false,false)
    end
end)

-- Le moteur n'est pas la source de vérité pour le transport de l'état.
-- Appliquer localement, sans prendre le contrôle du véhicule d'un autre joueur.
local glassKey=Config.glassStateKey
local glass={}
local function applyGlass(v,mask)
    if not DoesEntityExist(v) or not IsEntityAVehicle(v) then return end
    if type(mask)~='number' or mask%1~=0 or mask<0 or mask>15 then mask=0 end
    if mask==0 then glass[v]=nil;return end
    local n=NetworkGetNetworkIdFromEntity(v)
    local entry=glass[v]
    if not entry or entry.net~=n then
        entry={net=n,tries={}}
        glass[v]=entry
    end
    for i=0,3 do
        if (mask & (1 << i))~=0 then
            local tries=entry.tries[i]
            if tries==nil then
                -- Au moins un coup sur cet index, même si GTA signale déjà un dommage.
                SmashVehicleWindow(v,i)
                entry.tries[i]=1
            elseif not IsVehicleWindowIntact(v,i) then
                entry.tries[i]=0
            elseif tries<3 then
                if tries==0 then SmashVehicleWindow(v,i) else RemoveVehicleWindow(v,i) end
                entry.tries[i]=tries+1
            end
        else
            entry.tries[i]=nil
        end
    end
end
AddStateBagChangeHandler(glassKey,nil,function(bag,_,mask)
    local v=GetEntityFromStateBagName(bag)
    if v~=0 then applyGlass(v,mask) end
end)
CreateThread(function()
    while true do
        local present={}
        for _,v in ipairs(GetGamePool('CVehicle')) do
            if NetworkGetEntityIsNetworked(v) then
                present[v]=true
                applyGlass(v,Entity(v).state[glassKey])
            end
        end
        for v in pairs(glass) do if not present[v] then glass[v]=nil end end
        Wait(350)
    end
end)

AddEventHandler('onResourceStop',function(resource)
    if resource~=GetCurrentResourceName() then return end
    unequip()
    for id in pairs(objects) do remove(id) end
    if requestedModel then SetModelAsNoLongerNeeded(model) end
end)
