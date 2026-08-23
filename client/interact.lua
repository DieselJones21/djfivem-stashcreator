Interact = {}

local handles = {}
local textPoint

local function started(name)
    return GetResourceState(name) == 'started'
end

local function resolveSystem()
    local preferred = Config.Interact
    if preferred and preferred ~= 'auto' and preferred ~= 'ox_lib' and started(preferred) then
        return preferred
    end

    if preferred == 'ox_lib' then
        return 'ox_lib'
    end

    if started('interact') then
        return 'interact'
    end

    if started('sleepless_interact') then
        return 'sleepless_interact'
    end

    if started('ox_target') then
        return 'ox_target'
    end

    return 'ox_lib'
end

local system = resolveSystem()

local function coordsOf(stash)
    local coords = StashUtil.vec(stash.coords)
    return vec3(coords.x, coords.y, coords.z + Config.InteractOptions.zOffset)
end

local function hideTextIfCurrent(id)
    if textPoint == id then
        lib.hideTextUI()
        textPoint = nil
    end
end

local function removeHandle(id)
    local handle = handles[id]
    if not handle then
        return
    end

    if handle.kind == 'interact' then
        pcall(function()
            exports.interact:RemoveInteraction(handle.ref)
        end)
    elseif handle.kind == 'sleepless_interact' then
        pcall(function()
            exports.sleepless_interact:removeCoords(handle.ref, nil, true)
        end)
    elseif handle.kind == 'ox_target' then
        pcall(function()
            exports.ox_target:removeZone(handle.ref)
        end)
    elseif handle.kind == 'ox_lib' then
        hideTextIfCurrent(id)
        if handle.ref and handle.ref.remove then
            handle.ref:remove()
        end
    end

    handles[id] = nil
end

local function addInteract(stash)
    local id = ('dj_stash_%s'):format(stash.id)
    exports.interact:AddInteraction({
        coords = coordsOf(stash),
        distance = Config.InteractOptions.drawDistance,
        interactDst = Config.InteractOptions.interactDistance,
        id = id,
        name = stash.id,
        options = {
            {
                label = stash.prompt,
                action = function()
                    OpenStash(stash.id)
                end,
            },
        },
    })
    handles[stash.id] = { kind = 'interact', ref = id }
end

local function addSleepless(stash)
    local ref = exports.sleepless_interact:addCoords(coordsOf(stash), {
        label = stash.prompt,
        name = stash.id,
        icon = 'box-open',
        distance = Config.InteractOptions.interactDistance,
        onSelect = function()
            OpenStash(stash.id)
        end,
    })
    handles[stash.id] = { kind = 'sleepless_interact', ref = ref }
end

local function addTarget(stash)
    local ref = exports.ox_target:addSphereZone({
        coords = coordsOf(stash),
        radius = Config.InteractOptions.interactDistance,
        name = stash.id,
        options = {
            {
                name = stash.id,
                icon = Config.InteractOptions.icon,
                label = stash.prompt,
                distance = Config.InteractOptions.interactDistance,
                onSelect = function()
                    OpenStash(stash.id)
                end,
            },
        },
    })
    handles[stash.id] = { kind = 'ox_target', ref = ref }
end

local function addPoint(stash)
    local point = lib.points.new({
        coords = coordsOf(stash),
        distance = Config.InteractOptions.drawDistance,
        stashId = stash.id,
        prompt = stash.prompt,
    })

    function point:onEnter()
        textPoint = self.stashId
        lib.showTextUI(('[%s] %s'):format(Config.InteractOptions.controlLabel, self.prompt))
    end

    function point:onExit()
        hideTextIfCurrent(self.stashId)
    end

    function point:nearby()
        if self.currentDistance <= Config.InteractOptions.interactDistance and IsControlJustReleased(0, Config.InteractOptions.control) then
            OpenStash(self.stashId)
        end
    end

    handles[stash.id] = { kind = 'ox_lib', ref = point }
end

function Interact.add(stash)
    removeHandle(stash.id)

    if system == 'interact' then
        addInteract(stash)
    elseif system == 'sleepless_interact' then
        addSleepless(stash)
    elseif system == 'ox_target' then
        addTarget(stash)
    else
        addPoint(stash)
    end
end

function Interact.remove(id)
    removeHandle(id)
end

function Interact.clear()
    for id in pairs(handles) do
        removeHandle(id)
    end
end

function Interact.system()
    return system
end

AddEventHandler('onResourceStop', function(resource)
    if resource == GetCurrentResourceName() then
        Interact.clear()
    end
end)

AddEventHandler('onClientResourceStart', function(resource)
    if resource == 'interact' or resource == 'sleepless_interact' or resource == 'ox_target' then
        local nextSystem = resolveSystem()
        if nextSystem ~= system then
            Interact.clear()
            system = nextSystem
            for _, stash in pairs(Stashes or {}) do
                Interact.add(stash)
            end
        end
    end
end)
