StashUtil = {}

local ID_PREFIX = 'djstash_'

function StashUtil.prefix()
    return ID_PREFIX
end

function StashUtil.isOwnedId(id)
    return type(id) == 'string' and id:sub(1, #ID_PREFIX) == ID_PREFIX
end

function StashUtil.vec(coords)
    if not coords then
        return nil
    end

    return vec3(coords.x + 0.0, coords.y + 0.0, coords.z + 0.0)
end

function StashUtil.packCoords(coords)
    return {
        x = math.floor(coords.x * 1000 + 0.5) / 1000,
        y = math.floor(coords.y * 1000 + 0.5) / 1000,
        z = math.floor(coords.z * 1000 + 0.5) / 1000,
    }
end

function StashUtil.trim(value, max)
    value = tostring(value or ''):gsub('^%s+', ''):gsub('%s+$', '')
    if max and #value > max then
        value = value:sub(1, max)
    end
    return value
end

function StashUtil.toGrams(value)
    value = tonumber(value) or 0
    if Config.WeightUnit == 'kg' then
        return math.floor(value * 1000 + 0.5)
    end
    return math.floor(value)
end

function StashUtil.fromGrams(grams)
    grams = tonumber(grams) or 0
    if Config.WeightUnit == 'kg' then
        return grams / 1000
    end
    return grams
end

function StashUtil.count(list)
    return list and #list or 0
end

function StashUtil.cloneLocks(list)
    if not list then
        return {}
    end

    local copy = {}
    for i = 1, #list do
        local entry = list[i]
        if type(entry) == 'table' then
            copy[i] = {
                name = entry.name,
                grade = entry.grade,
            }
        else
            copy[i] = entry
        end
    end
    return copy
end
