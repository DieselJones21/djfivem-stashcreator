lib.locale()

local ox_inventory = exports.ox_inventory

---@type table<string, table>
local stashes = {}
local hookId
local opening = {}

local function decodeJson(value, fallback)
    if type(value) == 'table' then
        return value
    end

    if type(value) ~= 'string' or value == '' then
        return fallback
    end

    local ok, decoded = pcall(json.decode, value)
    if ok and decoded then
        return decoded
    end

    return fallback
end

local function publicStash(stash)
    return {
        id = stash.id,
        label = stash.label,
        slots = stash.slots,
        weight = stash.weight,
        coords = stash.coords,
        heading = stash.heading,
        prompt = stash.prompt,
        personal = stash.personal,
        jobs = stash.jobs,
        gangs = stash.gangs,
        players = stash.players,
    }
end

local function allPublic()
    local list = {}
    for _, stash in pairs(stashes) do
        list[#list + 1] = publicStash(stash)
    end
    return list
end

local function playerCoords(source)
    local ped = GetPlayerPed(source)
    if ped == 0 then
        return nil
    end

    return GetEntityCoords(ped)
end

local function headingOf(source)
    local ped = GetPlayerPed(source)
    if ped == 0 then
        return 0.0
    end

    return GetEntityHeading(ped)
end

local function withinDistance(source, coords, maxDistance)
    local current = playerCoords(source)
    if not current or not coords then
        return false
    end

    return #(current - StashUtil.vec(coords)) <= maxDistance
end

local function hasConfiguredLocks(stash)
    return StashUtil.count(stash.jobs) > 0
        or StashUtil.count(stash.gangs) > 0
        or StashUtil.count(stash.players) > 0
end

local function canAccess(source, stash)
    if Config.AdminBypassLocks and Framework.isAdmin(source) then
        return true
    end

    if not hasConfiguredLocks(stash) then
        return true
    end

    local jobOk = StashUtil.count(stash.jobs) > 0 and Framework.matchesJobLocks(source, stash.jobs)
    local gangOk = StashUtil.count(stash.gangs) > 0 and Framework.matchesGangLocks(source, stash.gangs)
    local playerOk = StashUtil.count(stash.players) > 0 and Framework.matchesPlayerLock(source, stash.players)

    if Config.LockMode == 'all' then
        if StashUtil.count(stash.jobs) > 0 and not jobOk then
            return false
        end
        if StashUtil.count(stash.gangs) > 0 and not gangOk then
            return false
        end
        if StashUtil.count(stash.players) > 0 and not playerOk then
            return false
        end
        return true
    end

    return jobOk or gangOk or playerOk
end

local function registerInventory(stash)
    if GetResourceState('ox_inventory') ~= 'started' then
        return
    end

    ox_inventory:RegisterStash(
        stash.id,
        stash.label,
        stash.slots,
        stash.weight,
        stash.personal and true or nil,
        nil,
        StashUtil.vec(stash.coords)
    )
end

local function registerAll()
    for _, stash in pairs(stashes) do
        registerInventory(stash)
    end
end

local function normalizeGroupLocks(list, max)
    if type(list) ~= 'table' then
        return {}
    end

    local seen = {}
    local locks = {}

    for i = 1, #list do
        if #locks >= max then
            break
        end

        local entry = list[i]
        local name = StashUtil.trim(entry and entry.name, 32):lower()
        local grade = math.floor(tonumber(entry and entry.grade) or 0)

        if name ~= '' and not seen[name] then
            seen[name] = true
            locks[#locks + 1] = {
                name = name,
                grade = math.max(0, grade),
            }
        end
    end

    return locks
end

local function normalizePlayers(list)
    if type(list) ~= 'table' then
        return {}
    end

    local seen = {}
    local players = {}

    for i = 1, #list do
        if #players >= Config.Limits.players then
            break
        end

        local identifier = StashUtil.trim(list[i], 80)
        local key = identifier:lower()
        if identifier ~= '' and not seen[key] then
            seen[key] = true
            players[#players + 1] = identifier
        end
    end

    return players
end

local function sanitizePayload(data)
    if type(data) ~= 'table' then
        return nil
    end

    local label = StashUtil.trim(data.label, Config.Limits.label.max)
    local prompt = StashUtil.trim(data.prompt, Config.Limits.prompt.max)
    local slots = math.floor(tonumber(data.slots) or 0)
    local weight = math.floor(tonumber(data.weight) or 0)

    if #label < Config.Limits.label.min or #prompt < Config.Limits.prompt.min then
        return nil
    end

    if slots < Config.Limits.slots.min or slots > Config.Limits.slots.max then
        return nil
    end

    if weight < Config.Limits.weightGrams.min or weight > Config.Limits.weightGrams.max then
        return nil
    end

    return {
        label = label,
        prompt = prompt,
        slots = slots,
        weight = weight,
        personal = data.personal == true,
        jobs = normalizeGroupLocks(data.jobs, Config.Limits.jobs),
        gangs = normalizeGroupLocks(data.gangs, Config.Limits.gangs),
        players = normalizePlayers(data.players),
    }
end

local function persistInsert(stash)
    MySQL.insert.await(([[
        INSERT INTO dj_stashes
            (id, label, slots, weight, coords, heading, prompt, personal, jobs, gangs, players, created_by)
        VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    ]]), {
        stash.id,
        stash.label,
        stash.slots,
        stash.weight,
        json.encode(stash.coords),
        stash.heading,
        stash.prompt,
        stash.personal and 1 or 0,
        json.encode(stash.jobs),
        json.encode(stash.gangs),
        json.encode(stash.players),
        stash.created_by,
    })
end

local function persistUpdate(stash)
    MySQL.update.await(([[
        UPDATE dj_stashes
        SET label = ?, slots = ?, weight = ?, coords = ?, heading = ?, prompt = ?, personal = ?, jobs = ?, gangs = ?, players = ?
        WHERE id = ?
    ]]), {
        stash.label,
        stash.slots,
        stash.weight,
        json.encode(stash.coords),
        stash.heading,
        stash.prompt,
        stash.personal and 1 or 0,
        json.encode(stash.jobs),
        json.encode(stash.gangs),
        json.encode(stash.players),
        stash.id,
    })
end

local function hydrate(row)
    return {
        id = row.id,
        label = row.label,
        slots = tonumber(row.slots) or Config.Defaults.slots,
        weight = tonumber(row.weight) or StashUtil.toGrams(Config.Defaults.weight),
        coords = decodeJson(row.coords, { x = 0.0, y = 0.0, z = 0.0 }),
        heading = tonumber(row.heading) or 0.0,
        prompt = row.prompt or Config.Defaults.prompt,
        personal = row.personal == true or row.personal == 1 or row.personal == '1',
        jobs = decodeJson(row.jobs, {}),
        gangs = decodeJson(row.gangs, {}),
        players = decodeJson(row.players, {}),
        created_by = row.created_by,
    }
end

local function generateId()
    for _ = 1, 8 do
        local id = ('%s%s'):format(StashUtil.prefix(), lib.string.random('........'))
        if not stashes[id] then
            return id
        end
    end

    return ('%s%s'):format(StashUtil.prefix(), tostring(os.time()))
end

local function loadStashes()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `dj_stashes` (
            `id` VARCHAR(64) NOT NULL,
            `label` VARCHAR(64) NOT NULL,
            `slots` INT NOT NULL DEFAULT 50,
            `weight` INT NOT NULL DEFAULT 100000,
            `coords` LONGTEXT NOT NULL,
            `heading` FLOAT NOT NULL DEFAULT 0,
            `prompt` VARCHAR(64) NOT NULL DEFAULT 'Open Stash',
            `personal` TINYINT(1) NOT NULL DEFAULT 0,
            `jobs` LONGTEXT NULL,
            `gangs` LONGTEXT NULL,
            `players` LONGTEXT NULL,
            `created_by` VARCHAR(64) NULL,
            `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`)
        )
    ]])

    local rows = MySQL.query.await('SELECT * FROM dj_stashes') or {}
    stashes = {}

    for i = 1, #rows do
        local stash = hydrate(rows[i])
        stashes[stash.id] = stash
    end

    registerAll()
    lib.print.info(('Loaded %s stashes'):format(#rows))
end

local function registerHook()
    if GetResourceState('ox_inventory') ~= 'started' then
        return
    end

    if hookId then
        pcall(function()
            ox_inventory:removeHooks(hookId)
        end)
        hookId = nil
    end

    hookId = ox_inventory:registerHook('openInventory', function(payload)
        local stash = stashes[payload.inventoryId]
        if not stash then
            return
        end

        if not canAccess(payload.source, stash) then
            return false
        end

        if not withinDistance(payload.source, stash.coords, Config.OpenDistance) then
            return false
        end
    end, {
        inventoryFilter = { ('^%s'):format(StashUtil.prefix()) },
        typeFilter = { stash = true },
    })
end

lib.callback.register('dj_stashes:isAdmin', function(source)
    return Framework.isAdmin(source)
end)

lib.callback.register('dj_stashes:getStashes', function()
    return allPublic()
end)

lib.callback.register('dj_stashes:getIdentifier', function(source, target)
    if not Framework.isAdmin(source) then
        return
    end

    target = tonumber(target) or source
    if target ~= source then
        local targetPed = GetPlayerPed(target)
        if targetPed == 0 or not withinDistance(source, GetEntityCoords(targetPed), 5.0) then
            return
        end
    end

    return Framework.getPrimaryId(target)
end)

lib.callback.register('dj_stashes:save', function(source, data)
    if not Framework.isAdmin(source) then
        return false, 'no_permission'
    end

    local payload = sanitizePayload(data)
    if not payload then
        return false, 'invalid_data'
    end

    local coords = playerCoords(source)
    if not coords then
        return false, 'invalid_data'
    end

    local existing = data.id and stashes[data.id] or nil
    if data.id and not existing then
        return false, 'invalid_data'
    end

    local moveHere = data.moveHere == true or not existing
    local stash = existing or {
        id = generateId(),
        created_by = Framework.getPrimaryId(source),
    }

    stash.label = payload.label
    stash.slots = payload.slots
    stash.weight = payload.weight
    stash.prompt = payload.prompt
    stash.personal = payload.personal
    stash.jobs = payload.jobs
    stash.gangs = payload.gangs
    stash.players = payload.players

    if moveHere then
        stash.coords = StashUtil.packCoords(coords)
        stash.heading = headingOf(source)
    end

    stashes[stash.id] = stash
    registerInventory(stash)

    if existing then
        persistUpdate(stash)
    else
        persistInsert(stash)
    end

    TriggerClientEvent('dj_stashes:upsert', -1, publicStash(stash))
    return true, existing and (moveHere and 'moved' or 'updated') or 'created', publicStash(stash)
end)

lib.callback.register('dj_stashes:delete', function(source, id)
    if not Framework.isAdmin(source) then
        return false, 'no_permission'
    end

    if not id or not stashes[id] then
        return false, 'invalid_data'
    end

    stashes[id] = nil
    MySQL.update.await('DELETE FROM dj_stashes WHERE id = ?', { id })
    TriggerClientEvent('dj_stashes:remove', -1, id)
    return true, 'deleted'
end)

lib.callback.register('dj_stashes:teleport', function(source, id)
    if not Framework.isAdmin(source) then
        return false, 'no_permission'
    end

    local stash = stashes[id]
    if not stash then
        return false, 'invalid_data'
    end

    local ped = GetPlayerPed(source)
    if ped == 0 then
        return false, 'invalid_data'
    end

    SetEntityCoords(ped, stash.coords.x, stash.coords.y, stash.coords.z, false, false, false, false)
    SetEntityHeading(ped, stash.heading or 0.0)
    return true, 'teleported'
end)

lib.callback.register('dj_stashes:open', function(source, id)
    local now = GetGameTimer()
    if opening[source] and now - opening[source] < 400 then
        return false, 'cannot_open'
    end
    opening[source] = now

    local stash = stashes[id]
    if not stash then
        return false, 'cannot_open'
    end

    if not withinDistance(source, stash.coords, Config.OpenDistance) then
        return false, 'too_far'
    end

    if not canAccess(source, stash) then
        return false, 'locked'
    end

    if GetResourceState('ox_inventory') ~= 'started' then
        return false, 'cannot_open'
    end

    registerInventory(stash)

    if stash.personal then
        ox_inventory:forceOpenInventory(source, 'stash', {
            id = stash.id,
            owner = Framework.getPrimaryId(source),
        })
    else
        ox_inventory:forceOpenInventory(source, 'stash', stash.id)
    end

    return true
end)

AddEventHandler('onServerResourceStart', function(resource)
    if resource == 'ox_inventory' then
        registerAll()
        registerHook()
    end
end)

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() and hookId then
        pcall(function()
            ox_inventory:removeHooks(hookId)
        end)
    end
end)

AddEventHandler('playerDropped', function()
    opening[source] = nil
end)

exports('GetStash', function(id)
    local stash = stashes[id]
    return stash and publicStash(stash) or nil
end)

exports('GetStashes', function()
    return allPublic()
end)

exports('CreateStash', function(data)
    local payload = sanitizePayload(data)
    if not payload or not data.coords then
        return nil
    end

    local stash = {
        id = generateId(),
        label = payload.label,
        slots = payload.slots,
        weight = payload.weight,
        prompt = payload.prompt,
        personal = payload.personal,
        jobs = payload.jobs,
        gangs = payload.gangs,
        players = payload.players,
        coords = StashUtil.packCoords(data.coords),
        heading = tonumber(data.heading) or 0.0,
        created_by = data.created_by,
    }

    stashes[stash.id] = stash
    persistInsert(stash)
    registerInventory(stash)
    TriggerClientEvent('dj_stashes:upsert', -1, publicStash(stash))
    return publicStash(stash)
end)

exports('DeleteStash', function(id)
    if not stashes[id] then
        return false
    end

    stashes[id] = nil
    MySQL.update.await('DELETE FROM dj_stashes WHERE id = ?', { id })
    TriggerClientEvent('dj_stashes:remove', -1, id)
    return true
end)

MySQL.ready(function()
    loadStashes()
    registerHook()
end)
