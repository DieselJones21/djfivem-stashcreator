lib.locale()

Stashes = {}

local function notify(description, ntype)
    lib.notify({
        title = locale('notify_title'),
        description = description,
        type = ntype or 'inform',
    })
end

function NotifyLocale(key, ntype, ...)
    notify(locale(key, ...), ntype)
end

function OpenStash(id)
    local ok, err = lib.callback.await('dj_stashes:open', 400, id)
    if not ok then
        NotifyLocale(err or 'cannot_open', 'error')
    end
end

local function applyList(list)
    Interact.clear()
    Stashes = {}

    if type(list) ~= 'table' then
        return
    end

    for i = 1, #list do
        local stash = list[i]
        Stashes[stash.id] = stash
        Interact.add(stash)
    end
end

RegisterNetEvent('dj_stashes:upsert', function(stash)
    if type(stash) ~= 'table' or not stash.id then
        return
    end

    Stashes[stash.id] = stash
    Interact.add(stash)
end)

RegisterNetEvent('dj_stashes:remove', function(id)
    if not id then
        return
    end

    Stashes[id] = nil
    Interact.remove(id)
end)

CreateThread(function()
    while not NetworkIsPlayerActive(cache.playerId) do
        Wait(200)
    end

    local list = lib.callback.await('dj_stashes:getStashes', false)
    applyList(list)
end)

exports('openStash', OpenStash)
exports('getStashes', function()
    return Stashes
end)
