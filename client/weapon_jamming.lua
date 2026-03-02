if not JF.Jamming["Enabled"] then return end

local utils = require 'utils'

local jammedWeapons = {}

local jamAnim = JF.Jamming["Animation"]
local currentWeapon = nil

local isDoingFix = false
local waitingForInput = false

local function getWeaponJamChance(weaponName, durability)
    if not weaponName or not durability then return nil end
    
    weaponName = string.upper(weaponName)
    
    local weaponConfig = JF.Jamming["Weapons"][weaponName]
    
    if not weaponConfig then return nil end
    
    local closestDur = nil
    local minDiff = math.huge
    
    for dur, _ in pairs(weaponConfig) do
        local diff = math.abs(durability - dur)
        if diff < minDiff then
            minDiff = diff
            closestDur = dur
        end
    end
    
    return weaponConfig[closestDur]
end

local function shouldWeaponJam(weaponName, durability)
    local jamChance = getWeaponJamChance(weaponName, durability)

    if not jamChance then return false end
    
    local roll = math.random(1, 100)
    return roll <= jamChance
end

local function showFixNotification()
    lib.showTextUI(
        "[E] Fixa vapen",
        { position = "right-center" }
    )
    waitingForInput = true
end

local function clearFixNotification()
    lib.hideTextUI()
end

AddEventHandler("ox_inventory:currentWeapon", function(data)
    currentWeapon = data

    clearFixNotification()
    waitingForInput = false

    if currentWeapon and currentWeapon.metadata and currentWeapon.metadata.serial then
        local serial = currentWeapon.metadata.serial
        if jammedWeapons[serial] then
            showFixNotification()
        end
    end
end)

CreateThread(function()
    while true do
        Wait(0)
        if currentWeapon and currentWeapon.metadata and currentWeapon.metadata.serial then
            local serial = currentWeapon.metadata.serial
            if jammedWeapons[serial] then
                local ped = cache.ped
                
                DisablePlayerFiring(cache.playerId, true)
                DisableControlAction(0, 25, false)
                
                if IsPedInAnyVehicle(ped, false) then
                    DisableControlAction(0, 69, true) 
                    DisableControlAction(0, 92, true)  
                    DisableControlAction(0, 114, true) 
                    DisableControlAction(0, 331, true) 
                    
                    SetPlayerCanDoDriveBy(cache.playerId, false)
                end
            else
                if IsPedInAnyVehicle(cache.ped, false) then
                    SetPlayerCanDoDriveBy(cache.playerId, true)
                end
            end
        end
    end
end)

local function showCancelNotification()
    lib.showTextUI(
        "[X] Avbryt",
        { position = "right-center" }
    )
end

local function doProgressCircle()
    if isDoingFix then return end
    isDoingFix = true
    waitingForInput = false

    clearFixNotification()
    
    showCancelNotification()

    local blockThread = CreateThread(function()
        while isDoingFix do
            DisableControlAction(0, 21, true)  
            DisableControlAction(0, 22, true)  
            DisableControlAction(0, 24, true)  
            DisableControlAction(0, 25, true)  
            DisableControlAction(0, 140, true) 
            DisableControlAction(0, 141, true) 
            DisableControlAction(0, 142, true) 
            Wait(0)
        end
    end)

    if lib.progressCircle({
        duration = 5000,
        position = 'bottom',
        label = 'Fixar vapen...',
        useWhileDead = false,
        canCancel = true,
        disable = {
            car = true,
            move = false,
            combat = true,
        },
        anim = {
            dict = jamAnim.Dict,
            clip = jamAnim.Anim
        },
    }) then
        if currentWeapon and currentWeapon.metadata and currentWeapon.metadata.serial then
            local serial = currentWeapon.metadata.serial
            jammedWeapons[serial] = false
            
            SetPlayerCanDoDriveBy(cache.playerId, true)
            
            lib.notify({
                title = 'Vapen',
                description = 'Vapnet är fixat!',
                type = 'success'
            })
        end
        
        clearFixNotification()
    else
        lib.notify({
            title = 'Avbrutet',
            description = 'Du avbröt fixningen.',
            type = 'error'
        })
        
        if currentWeapon and currentWeapon.metadata and currentWeapon.metadata.serial then
            local serial = currentWeapon.metadata.serial
            if jammedWeapons[serial] then
                showFixNotification()
            end
        end
    end

    isDoingFix = false
end

CreateThread(function()
    while true do
        Wait(0)

        if currentWeapon and currentWeapon.metadata and currentWeapon.metadata.serial then
            local serial = currentWeapon.metadata.serial
            if waitingForInput and jammedWeapons[serial] and IsControlJustPressed(0, 38) then -- E
                waitingForInput = false
                doProgressCircle()
            end
        end
    end
end)

local lastAmmoCount = nil
local checkCooldown = false

CreateThread(function()
    while true do
        Wait(0)
        
        if currentWeapon and currentWeapon.metadata and currentWeapon.metadata.serial then
            local serial = currentWeapon.metadata.serial
            
            if jammedWeapons[serial] then 
                lastAmmoCount = nil
                goto continue 
            end
            
            local ped = cache.ped
            local weaponHash = GetSelectedPedWeapon(ped)
            
            if IsControlPressed(0, 24) and not checkCooldown then
                local _, currentAmmo = GetAmmoInClip(ped, weaponHash)
                
                if lastAmmoCount and currentAmmo < lastAmmoCount then
                    local weaponName = currentWeapon.name
                    local dur = currentWeapon.metadata.durability
                    
                    if dur and shouldWeaponJam(weaponName, dur) then
                        jammedWeapons[serial] = true
                        
                        SetPlayerCanDoDriveBy(cache.playerId, false)
                        
                        JF.Notification(JF.Labels["has_jammed"])

                        if not isDoingFix then
                            showFixNotification()
                        end
                        
                        checkCooldown = true
                        SetTimeout(JF.Jamming["Cooldown"] * 1000, function()
                            checkCooldown = false
                        end)
                    end
                end
                
                lastAmmoCount = currentAmmo
            else
                local _, currentAmmo = GetAmmoInClip(ped, weaponHash)
                lastAmmoCount = currentAmmo
            end
        else
            lastAmmoCount = nil
        end
        
        ::continue::
    end
end)