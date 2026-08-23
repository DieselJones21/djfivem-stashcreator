local draft

local function weightUnit()
    return Config.WeightUnit == 'kg' and locale('weight_unit_kg') or locale('weight_unit_g')
end

local function hideUi()
    pcall(function()
        lib.hideContext(false)
    end)
end

local function ask(heading, rows)
    hideUi()
    Wait(10)
    return lib.inputDialog(heading, rows)
end

local function confirm(header, content)
    hideUi()
    Wait(10)
    return lib.alertDialog({
        header = header,
        content = content,
        centered = true,
        cancel = true,
    }) == 'confirm'
end

local function lockLabel(entry)
    if type(entry) == 'table' then
        return ('%s  ·  %s+'):format(entry.name, entry.grade or 0)
    end

    return tostring(entry)
end

local function hasLock(list, value)
    for i = 1, #list do
        local entry = list[i]
        if type(entry) == 'table' and type(value) == 'table' then
            if entry.name == value.name then
                return true
            end
        elseif entry == value then
            return true
        end
    end

    return false
end

local function addLock(list, value)
    if hasLock(list, value) then
        NotifyLocale('lock_exists', 'error')
        return false
    end

    list[#list + 1] = value
    NotifyLocale('lock_added', 'success')
    return true
end

local function removeAt(list, index)
    table.remove(list, index)
    NotifyLocale('lock_removed', 'inform')
end

local function stashDistance(stash)
    local coords = StashUtil.vec(stash.coords)
    if not coords then
        return 0
    end

    return #(GetEntityCoords(cache.ped) - coords)
end

local function detailsDescription(stash)
    return locale(
        'edit_details_desc',
        stash.slots,
        StashUtil.fromGrams(stash.weight),
        weightUnit(),
        stash.prompt
    )
end

local function collectStashes(filter)
    local list = {}
    for _, stash in pairs(Stashes) do
        if not filter or filter(stash) then
            list[#list + 1] = stash
        end
    end

    table.sort(list, function(a, b)
        return stashDistance(a) < stashDistance(b)
    end)

    return list
end

local function promptDetails(existing)
    local input = ask(existing and locale('draft_edit') or locale('details_title'), {
        {
            type = 'input',
            label = locale('label'),
            default = existing and existing.label or '',
            required = true,
            min = Config.Limits.label.min,
            max = Config.Limits.label.max,
            icon = 'tag',
        },
        {
            type = 'number',
            label = locale('slots'),
            default = existing and existing.slots or Config.Defaults.slots,
            min = Config.Limits.slots.min,
            max = Config.Limits.slots.max,
            icon = 'table-cells',
            required = true,
        },
        {
            type = 'number',
            label = Config.WeightUnit == 'kg' and locale('weight_kg') or locale('weight_g'),
            default = existing and StashUtil.fromGrams(existing.weight) or Config.Defaults.weight,
            min = 0.1,
            precision = Config.WeightUnit == 'kg' and 2 or 0,
            icon = 'weight-hanging',
            required = true,
        },
        {
            type = 'input',
            label = locale('prompt'),
            description = locale('prompt_desc'),
            default = existing and existing.prompt or Config.Defaults.prompt,
            required = true,
            min = Config.Limits.prompt.min,
            max = Config.Limits.prompt.max,
            icon = 'hand-pointer',
        },
        {
            type = 'checkbox',
            label = locale('personal'),
            description = locale('personal_desc'),
            checked = existing and existing.personal or Config.Defaults.personal,
        },
    })

    if not input then
        return
    end

    return {
        label = StashUtil.trim(input[1], Config.Limits.label.max),
        slots = math.floor(tonumber(input[2]) or 0),
        weight = StashUtil.toGrams(input[3]),
        prompt = StashUtil.trim(input[4], Config.Limits.prompt.max),
        personal = input[5] == true,
    }
end

local function applyDetails(details)
    draft.label = details.label
    draft.slots = details.slots
    draft.weight = details.weight
    draft.prompt = details.prompt
    draft.personal = details.personal
end

local function newDraft(details)
    return {
        label = details.label,
        slots = details.slots,
        weight = details.weight,
        prompt = details.prompt,
        personal = details.personal,
        jobs = {},
        gangs = {},
        players = {},
    }
end

local function editDraftFrom(stash)
    return {
        id = stash.id,
        label = stash.label,
        slots = stash.slots,
        weight = stash.weight,
        prompt = stash.prompt,
        personal = stash.personal,
        jobs = StashUtil.cloneLocks(stash.jobs),
        gangs = StashUtil.cloneLocks(stash.gangs),
        players = StashUtil.cloneLocks(stash.players),
    }
end

local openDraftMenu
local openLockMenu
local openCreatorMenu
local openStashList

local function addNamedLock(kind)
    local isJob = kind == 'jobs'
    local input = ask(isJob and locale('add_job') or locale('add_gang'), {
        {
            type = 'input',
            label = isJob and locale('job_name') or locale('gang_name'),
            required = true,
            max = 32,
            icon = isJob and 'briefcase' or 'users',
        },
        {
            type = 'number',
            label = locale('min_grade'),
            default = 0,
            min = 0,
            icon = 'layer-group',
        },
    })

    if not input then
        openLockMenu(kind)
        return
    end

    addLock(draft[kind], {
        name = StashUtil.trim(input[1], 32):lower(),
        grade = math.floor(tonumber(input[2]) or 0),
    })
    openLockMenu(kind)
end

local function addPlayerIdentifier(value)
    value = StashUtil.trim(value, 80)
    if value == '' then
        openLockMenu('players')
        return
    end

    addLock(draft.players, value)
    openLockMenu('players')
end

openLockMenu = function(kind)
    local titles = {
        jobs = locale('job_locks'),
        gangs = locale('gang_locks'),
        players = locale('player_locks'),
    }
    local list = draft[kind]
    local options = {}

    if kind == 'jobs' then
        options[#options + 1] = {
            title = locale('add_job'),
            icon = 'plus',
            onSelect = function()
                addNamedLock('jobs')
            end,
        }
    elseif kind == 'gangs' then
        options[#options + 1] = {
            title = locale('add_gang'),
            icon = 'plus',
            onSelect = function()
                addNamedLock('gangs')
            end,
        }
    else
        options[#options + 1] = {
            title = locale('add_player'),
            icon = 'plus',
            onSelect = function()
                local input = ask(locale('add_player'), {
                    {
                        type = 'input',
                        label = locale('player_identifier'),
                        description = locale('player_identifier_desc'),
                        required = true,
                        icon = 'id-card',
                    },
                })
                addPlayerIdentifier(input and input[1])
            end,
        }
        options[#options + 1] = {
            title = locale('add_self'),
            icon = 'user',
            onSelect = function()
                addPlayerIdentifier(lib.callback.await('dj_stashes:getIdentifier', false))
            end,
        }
        options[#options + 1] = {
            title = locale('add_closest'),
            icon = 'user-group',
            onSelect = function()
                local player = lib.getClosestPlayer(GetEntityCoords(cache.ped), 3.0, false)
                if not player then
                    NotifyLocale('no_closest', 'error')
                    openLockMenu('players')
                    return
                end

                addPlayerIdentifier(lib.callback.await('dj_stashes:getIdentifier', false, GetPlayerServerId(player)))
            end,
        }
    end

    for i = 1, #list do
        local index = i
        options[#options + 1] = {
            title = lockLabel(list[i]),
            icon = 'xmark',
            description = locale('remove_lock'),
            onSelect = function()
                if confirm(locale('remove_lock'), locale('remove_lock_content', lockLabel(list[index]))) then
                    removeAt(list, index)
                end
                openLockMenu(kind)
            end,
        }
    end

    lib.registerContext({
        id = 'dj_stashes_locks',
        title = titles[kind],
        menu = 'dj_stashes_draft',
        options = options,
    })
    lib.showContext('dj_stashes_locks')
end

local function saveDraft(moveHere)
    local ok, message, stash = lib.callback.await('dj_stashes:save', false, {
        id = draft.id,
        label = draft.label,
        slots = draft.slots,
        weight = draft.weight,
        prompt = draft.prompt,
        personal = draft.personal,
        jobs = draft.jobs,
        gangs = draft.gangs,
        players = draft.players,
        moveHere = moveHere,
    })

    if not ok then
        NotifyLocale(message or 'invalid_data', 'error')
        openDraftMenu()
        return
    end

    NotifyLocale(message or 'updated', 'success')
    if stash then
        draft = editDraftFrom(stash)
        if message == 'created' then
            return
        end
        openDraftMenu()
    end
end

openDraftMenu = function()
    if not draft then
        return
    end

    local jobCount = StashUtil.count(draft.jobs)
    local gangCount = StashUtil.count(draft.gangs)
    local playerCount = StashUtil.count(draft.players)
    local lockDesc = (jobCount + gangCount + playerCount) == 0
        and locale('lock_none')
        or locale('lock_summary', jobCount, gangCount, playerCount)

    local options = {
        {
            title = draft.label,
            description = detailsDescription(draft),
            icon = draft.personal and 'lock' or 'box-open',
            metadata = {
                { label = locale('personal_tag'), value = draft.personal and 'Yes' or 'No' },
                { label = locale('job_locks'), value = jobCount },
                { label = locale('gang_locks'), value = gangCount },
                { label = locale('player_locks'), value = playerCount },
            },
        },
        {
            title = locale('edit_details'),
            description = locale('prompt_desc'),
            icon = 'pen',
            onSelect = function()
                local details = promptDetails(draft)
                if details then
                    applyDetails(details)
                end
                openDraftMenu()
            end,
        },
        {
            title = locale('job_locks'),
            description = jobCount > 0 and locale('lock_count', jobCount) or locale('lock_none'),
            icon = 'briefcase',
            arrow = true,
            onSelect = function()
                openLockMenu('jobs')
            end,
        },
        {
            title = locale('gang_locks'),
            description = gangCount > 0 and locale('lock_count', gangCount) or locale('lock_none'),
            icon = 'users',
            arrow = true,
            onSelect = function()
                openLockMenu('gangs')
            end,
        },
        {
            title = locale('player_locks'),
            description = playerCount > 0 and locale('lock_count', playerCount) or locale('lock_none'),
            icon = 'id-card',
            arrow = true,
            onSelect = function()
                openLockMenu('players')
            end,
        },
        {
            title = locale('save_stash'),
            description = lockDesc,
            icon = 'floppy-disk',
            onSelect = function()
                saveDraft(false)
            end,
        },
    }

    if draft.id then
        options[#options + 1] = {
            title = locale('move_here'),
            icon = 'location-arrow',
            onSelect = function()
                saveDraft(true)
            end,
        }
        options[#options + 1] = {
            title = locale('teleport'),
            icon = 'location-dot',
            onSelect = function()
                local ok, message = lib.callback.await('dj_stashes:teleport', false, draft.id)
                NotifyLocale(message or 'cannot_open', ok and 'success' or 'error')
            end,
        }
        options[#options + 1] = {
            title = locale('delete_stash'),
            icon = 'trash',
            iconColor = '#c0392b',
            onSelect = function()
                if not confirm(locale('delete_title'), locale('delete_content', draft.label)) then
                    openDraftMenu()
                    return
                end

                local ok, message = lib.callback.await('dj_stashes:delete', false, draft.id)
                NotifyLocale(message or 'cannot_open', ok and 'success' or 'error')
            end,
        }
    end

    lib.registerContext({
        id = 'dj_stashes_draft',
        title = draft.id and locale('draft_edit') or locale('draft_create'),
        menu = 'dj_stashes_root',
        options = options,
    })
    lib.showContext('dj_stashes_draft')
end

local function startCreate()
    local details = promptDetails()
    if not details then
        openCreatorMenu()
        return
    end

    draft = newDraft(details)
    openDraftMenu()
end

openStashList = function(title, list, page, back)
    page = page or 1
    local pageSize = Config.MenuPageSize
    local pages = math.max(1, math.ceil(#list / pageSize))
    page = math.min(page, pages)

    local options = {}
    local startIndex = (page - 1) * pageSize + 1
    local stopIndex = math.min(#list, startIndex + pageSize - 1)

    for i = startIndex, stopIndex do
        local stash = list[i]
        local distance = stashDistance(stash)
        options[#options + 1] = {
            title = stash.label,
            description = detailsDescription(stash),
            icon = stash.personal and 'lock' or 'box-open',
            metadata = {
                { label = locale('distance_meta', ('%.1f'):format(distance)), value = stash.id },
                { label = locale('lock_summary', StashUtil.count(stash.jobs), StashUtil.count(stash.gangs), StashUtil.count(stash.players)) },
            },
            onSelect = function()
                draft = editDraftFrom(stash)
                openDraftMenu()
            end,
        }
    end

    if page > 1 then
        table.insert(options, 1, {
            title = locale('prev_page'),
            icon = 'arrow-left',
            onSelect = function()
                openStashList(title, list, page - 1, back)
            end,
        })
    end

    if page < pages then
        options[#options + 1] = {
            title = locale('next_page'),
            description = locale('page', page, pages),
            icon = 'arrow-right',
            onSelect = function()
                openStashList(title, list, page + 1, back)
            end,
        }
    end

    lib.registerContext({
        id = 'dj_stashes_list',
        title = title,
        menu = back or 'dj_stashes_root',
        options = options,
    })
    lib.showContext('dj_stashes_list')
end

local function openNearby()
    local list = collectStashes(function(stash)
        return stashDistance(stash) <= Config.NearbyRadius
    end)

    if #list == 0 then
        NotifyLocale('no_nearby', 'error')
        openCreatorMenu()
        return
    end

    openStashList(locale('nearby_stashes'), list, 1)
end

local function openAll()
    local all = collectStashes()
    if #all == 0 then
        NotifyLocale('no_stashes', 'error')
        openCreatorMenu()
        return
    end

    local input = ask(locale('search_stashes'), {
        {
            type = 'input',
            label = locale('search_placeholder'),
            icon = 'magnifying-glass',
        },
    })

    if input == nil then
        openCreatorMenu()
        return
    end

    local query = StashUtil.trim(input[1] or ''):lower()
    local list = all
    if query ~= '' then
        list = {}
        for i = 1, #all do
            local stash = all[i]
            if stash.label:lower():find(query, 1, true) or stash.id:lower():find(query, 1, true) then
                list[#list + 1] = stash
            end
        end
    end

    if #list == 0 then
        NotifyLocale('no_results', 'error')
        openCreatorMenu()
        return
    end

    openStashList(locale('all_stashes'), list, 1)
end

openCreatorMenu = function()
    if not lib.callback.await('dj_stashes:isAdmin', false) then
        NotifyLocale('no_permission', 'error')
        return
    end

    lib.registerContext({
        id = 'dj_stashes_root',
        title = locale('menu_title'),
        options = {
            {
                title = locale('create_stash'),
                description = locale('create_stash_desc'),
                icon = 'plus',
                onSelect = startCreate,
            },
            {
                title = locale('nearby_stashes'),
                description = locale('nearby_stashes_desc', Config.NearbyRadius),
                icon = 'location-dot',
                onSelect = openNearby,
            },
            {
                title = locale('all_stashes'),
                description = locale('all_stashes_desc'),
                icon = 'boxes-stacked',
                onSelect = openAll,
            },
        },
    })
    lib.showContext('dj_stashes_root')
end

if Config.Command and Config.Command ~= '' then
    RegisterCommand(Config.Command, openCreatorMenu, false)
end

if Config.Keybind and Config.Keybind ~= '' then
    lib.addKeybind({
        name = 'dj_stashes_menu',
        description = 'Open stash creator',
        defaultKey = Config.Keybind,
        onPressed = openCreatorMenu,
    })
end

exports('openCreator', openCreatorMenu)
