Framework = {}

local resourceState = GetResourceState
local detected

local function started(name)
    return resourceState(name) == 'started'
end

local function gradeLevel(grade)
    if type(grade) == 'table' then
        return tonumber(grade.level) or tonumber(grade.grade) or 0
    end

    return tonumber(grade) or 0
end

local function lower(value)
    return type(value) == 'string' and value:lower() or value
end

function Framework.detect()
    if detected then
        return detected
    end

    if started('qbx_core') then
        detected = 'qbx'
    elseif started('qb-core') then
        detected = 'qb'
    elseif started('ox_core') then
        detected = 'ox'
    elseif started('es_extended') then
        detected = 'esx'
    else
        detected = 'standalone'
    end

    return detected
end

local qbCore
local esxCore

local function getQbPlayer(source)
    if Framework.detect() == 'qbx' then
        return exports.qbx_core:GetPlayer(source)
    end

    if not qbCore then
        qbCore = exports['qb-core']:GetCoreObject()
    end

    return qbCore.Functions.GetPlayer(source)
end

local function getEsxPlayer(source)
    if not esxCore then
        esxCore = exports.es_extended:getSharedObject()
    end

    return esxCore.GetPlayerFromId(source)
end

local function getOxPlayer(source)
    local ok, player = pcall(function()
        return exports.ox_core:GetPlayer(source)
    end)

    return ok and player or nil
end

local function addUnique(list, value)
    if not value or value == '' then
        return
    end

    value = tostring(value)
    for i = 1, #list do
        if list[i] == value then
            return
        end
    end

    list[#list + 1] = value
end

function Framework.getIdentifiers(source)
    local ids = {}
    local kind = Framework.detect()

    if kind == 'qbx' or kind == 'qb' then
        local player = getQbPlayer(source)
        if player then
            addUnique(ids, player.PlayerData.citizenid)
            addUnique(ids, player.PlayerData.license)
        end
    elseif kind == 'esx' then
        local player = getEsxPlayer(source)
        if player then
            addUnique(ids, player.identifier)
            if player.getIdentifier then
                addUnique(ids, player.getIdentifier())
            end
        end
    elseif kind == 'ox' then
        local player = getOxPlayer(source)
        if player then
            addUnique(ids, player.stateId)
            addUnique(ids, player.charId and tostring(player.charId))
            addUnique(ids, player.userId and tostring(player.userId))
        end
    end

    for _, identifier in ipairs(GetPlayerIdentifiers(source)) do
        if identifier:find('^license') or identifier:find('^char') then
            addUnique(ids, identifier)
        end
    end

    return ids
end

function Framework.getPrimaryId(source)
    return Framework.getIdentifiers(source)[1]
end

function Framework.getJob(source)
    local kind = Framework.detect()

    if kind == 'qbx' or kind == 'qb' then
        local player = getQbPlayer(source)
        local job = player and player.PlayerData.job
        if job then
            return lower(job.name), gradeLevel(job.grade)
        end
    elseif kind == 'esx' then
        local player = getEsxPlayer(source)
        local job = player and player.job
        if job then
            return lower(job.name), gradeLevel(job.grade)
        end
    elseif kind == 'ox' then
        return nil, 0
    end

    return nil, 0
end

function Framework.getGang(source)
    local kind = Framework.detect()

    if kind == 'qbx' or kind == 'qb' then
        local player = getQbPlayer(source)
        local gang = player and player.PlayerData.gang
        if gang then
            return lower(gang.name), gradeLevel(gang.grade)
        end
    elseif kind == 'esx' then
        local player = getEsxPlayer(source)
        if not player then
            return nil, 0
        end

        local gang = player.gang or (player.get and player.get('gang'))
        if type(gang) == 'table' then
            return lower(gang.name), gradeLevel(gang.grade)
        end

        if player.job2 then
            return lower(player.job2.name), gradeLevel(player.job2.grade)
        end
    end

    return nil, 0
end

function Framework.hasGroup(source, name, minGrade)
    name = lower(name)
    minGrade = tonumber(minGrade) or 0

    if Framework.detect() == 'ox' then
        local player = getOxPlayer(source)
        if not player or not player.getGroup then
            return false
        end

        local grade = player.getGroup(name)
        return type(grade) == 'number' and grade >= minGrade
    end

    local jobName, jobGrade = Framework.getJob(source)
    if jobName == name and jobGrade >= minGrade then
        return true
    end

    local gangName, gangGrade = Framework.getGang(source)
    return gangName == name and gangGrade >= minGrade
end

local function groupAllowed(name)
    return name and Config.AllowedGroups[lower(name)] == true
end

function Framework.isAdmin(source)
    if source == 0 then
        return true
    end

    if IsPlayerAceAllowed(source, Config.AcePermission) then
        return true
    end

    local kind = Framework.detect()

    if kind == 'qbx' then
        local ok, allowed = pcall(function()
            return exports.qbx_core:HasPermission(source, Config.QBXPermission)
        end)
        if ok and allowed then
            return true
        end

        local groups = {}
        for name in pairs(Config.AllowedGroups) do
            groups[#groups + 1] = name
        end

        ok, allowed = pcall(function()
            return exports.qbx_core:HasGroup(source, groups)
        end)
        if ok and allowed then
            return true
        end
    end

    if kind == 'qbx' or kind == 'qb' then
        local player = getQbPlayer(source)
        if player then
            if groupAllowed(player.PlayerData.group) then
                return true
            end

            local permissions = player.PlayerData.metadata and player.PlayerData.metadata.permissions
            if type(permissions) == 'table' then
                for name in pairs(permissions) do
                    if groupAllowed(name) then
                        return true
                    end
                end
            end
        end

        if kind == 'qb' then
            if not qbCore then
                qbCore = exports['qb-core']:GetCoreObject()
            end

            local ok, allowed = pcall(qbCore.Functions.HasPermission, source, Config.QBXPermission)
            if ok and allowed then
                return true
            end
        end
    elseif kind == 'esx' then
        local player = getEsxPlayer(source)
        if player and groupAllowed(player.getGroup and player.getGroup()) then
            return true
        end
    elseif kind == 'ox' then
        local player = getOxPlayer(source)
        if player and player.getGroup then
            for name in pairs(Config.AllowedGroups) do
                if player.getGroup(name) then
                    return true
                end
            end
        end
    end

    return false
end

function Framework.matchesPlayerLock(source, players)
    if not players or #players == 0 then
        return false
    end

    local owned = {}
    local identifiers = Framework.getIdentifiers(source)
    for i = 1, #identifiers do
        owned[lower(identifiers[i])] = true
    end

    for i = 1, #players do
        if owned[lower(players[i])] then
            return true
        end
    end

    return false
end

local function matchesLockList(name, grade, locks)
    if not name or not locks or #locks == 0 then
        return false
    end

    grade = grade or 0
    for i = 1, #locks do
        local lock = locks[i]
        if name == lock.name and grade >= (lock.grade or 0) then
            return true
        end
    end

    return false
end

function Framework.matchesJobLocks(source, locks)
    if not locks or #locks == 0 then
        return false
    end

    if Framework.detect() == 'ox' then
        for i = 1, #locks do
            if Framework.hasGroup(source, locks[i].name, locks[i].grade) then
                return true
            end
        end
        return false
    end

    local jobName, jobGrade = Framework.getJob(source)
    return matchesLockList(jobName, jobGrade, locks)
end

function Framework.matchesGangLocks(source, locks)
    if not locks or #locks == 0 then
        return false
    end

    if Framework.detect() == 'ox' then
        for i = 1, #locks do
            if Framework.hasGroup(source, locks[i].name, locks[i].grade) then
                return true
            end
        end
        return false
    end

    local gangName, gangGrade = Framework.getGang(source)
    return matchesLockList(gangName, gangGrade, locks)
end
