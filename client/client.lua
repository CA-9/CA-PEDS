local spawnedPeds = {} -- Store all spawned peds here

-- Function to load models
function loadModel(model)
    local modelHash
    
    if type(model) == "string" then
        modelHash = GetHashKey(model)
    else
        modelHash = model
    end
    
    if not IsModelValid(modelHash) then
        print("^1[ERROR] Invalid model: " .. tostring(model))
        return false
    end
    
    RequestModel(modelHash)
    while not HasModelLoaded(modelHash) do
        Wait(0)
    end
    
    return true
end

-- Function to clean up ALL peds
function cleanupAllPeds()
    print("^1[CLEANUP] Cleaning up all peds...^7")
    
    for i = #spawnedPeds, 1, -1 do
        local ped = spawnedPeds[i]
        
        if ped and DoesEntityExist(ped) then
            DeleteEntity(ped)
            print("^3[CLEANUP] Deleted ped #" .. i .. "^7")
        end
        
        spawnedPeds[i] = nil
    end
    
    print("^2[CLEANUP] All peds cleaned up!^7")
end

-- Function to create a single ped
function createPed(pedConfig, coord)
    local model = pedConfig.model
    
    -- Load model
    if not loadModel(model) then return nil end
    
    -- Create ped
    local ped = CreatePed(
        4, -- Ped type
        GetHashKey(model),
        coord.x,
        coord.y,
        coord.z,
        coord.w or 0.0,
        false, -- Not networked (networked causes issues on restart)
        false -- Don't warp
    )
    
    if not ped or not DoesEntityExist(ped) then
        print("^1[ERROR] Failed to create ped!^7")
        SetModelAsNoLongerNeeded(GetHashKey(model))
        return nil
    end
    
    -- Store ped for cleanup
    table.insert(spawnedPeds, ped)
    
    -- Basic setup
    SetEntityAsMissionEntity(ped, true, true)
    
    -- Freeze if configured
    if pedConfig.frozen then
        FreezeEntityPosition(ped, true)
    end
    
    -- Make invincible if configured
    if pedConfig.invincible then
        SetEntityInvincible(ped, true)
    end
    
    -- Block temporary events
    SetBlockingOfNonTemporaryEvents(ped, true)
    
    -- Give weapon if specified
    if pedConfig.weapon then
        local weaponHash
        if type(pedConfig.weapon) == "string" then
            weaponHash = GetHashKey(pedConfig.weapon)
        else
            weaponHash = pedConfig.weapon
        end
        
        GiveWeaponToPed(ped, weaponHash, 999, false, true)
        SetCurrentPedWeapon(ped, weaponHash, true)
    end
    
    -- Set scenario if specified
    if pedConfig.scenario then
        TaskStartScenarioInPlace(ped, pedConfig.scenario, 0, true)
    else
        -- Default guard stance
        TaskStartScenarioInPlace(ped, "WORLD_HUMAN_GUARD_STAND", 0, true)
    end
    
    -- Clean up model
    SetModelAsNoLongerNeeded(GetHashKey(model))
    
    return ped
end

-- Main thread to spawn all peds
CreateThread(function()
    Wait(1000) -- Wait for resources to load
    
    print("^2[PED SPAWNER] Starting to spawn peds...^7")
    
    -- Loop through all ped configurations
    for i, pedConfig in ipairs(Config.Peds) do
        -- Check if coords is a table or single coord
        local coordsList = {}
        
        if pedConfig.coords.x then -- Single vector4
            coordsList = {pedConfig.coords}
        else -- Array of vector4
            coordsList = pedConfig.coords
        end
        
        -- Spawn at each location
        for j, coord in ipairs(coordsList) do
            local pedId = #spawnedPeds + 1
            print("^3[PED SPAWNER] Creating ped #" .. pedId .. " at " .. coord.x .. ", " .. coord.y .. "^7")
            
            local ped = createPed(pedConfig, coord)
            
            if ped then
                print("^2[PED SPAWNER] Successfully spawned ped #" .. pedId .. "^7")
            else
                print("^1[PED SPAWNER] Failed to spawn ped #" .. pedId .. "^7")
            end
            
            Wait(100) -- Small delay between spawns
        end
    end
    
    print("^2[PED SPAWNER] All peds spawned! Total: " .. #spawnedPeds .. "^7")
end)

-- CLEANUP HANDLERS
-- Cleanup on resource stop
AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() == resourceName then
        cleanupAllPeds()
    end
end)

-- Cleanup when script stops
AddEventHandler('onClientResourceStop', function(resourceName)
    if GetCurrentResourceName() == resourceName then
        cleanupAllPeds()
    end
end)

-- Optional: Cleanup on game shutdown
RegisterNetEvent('onClientGameTypeStop', function()
    cleanupAllPeds()
end)

-- Debug command to manually clean peds
RegisterCommand('cleanpeds', function()
    cleanupAllPeds()
    print("^2Manually cleaned all peds^7")
end, false)

-- Debug command to respawn peds
RegisterCommand('respawnpeds', function()
    print("^2Respawn peds...^7")
    cleanupAllPeds()
    Wait(500)
    
    -- Trigger respawn by restarting thread
    CreateThread(function()
        Wait(1000)
        
        for i, pedConfig in ipairs(Config.Peds) do
            local coordsList = {}
            
            if pedConfig.coords.x then
                coordsList = {pedConfig.coords}
            else
                coordsList = pedConfig.coords
            end
            
            for j, coord in ipairs(coordsList) do
                createPed(pedConfig, coord)
                Wait(100)
            end
        end
        
        print("^2All peds respawned!^7")
    end)
end, false)

-- Debug command to count peds
RegisterCommand('countpeds', function()
    local alive = 0
    for _, ped in ipairs(spawnedPeds) do
        if DoesEntityExist(ped) then
            alive = alive + 1
        end
    end
    print("^3Total spawned peds: " .. #spawnedPeds .. "^7")
    print("^3Currently alive peds: " .. alive .. "^7")
end, false)