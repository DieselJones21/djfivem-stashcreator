Config = {}

--- Command used to open the in-game creator. Leave empty to disable.
Config.Command = 'stash'

--- Optional keybind for the creator menu. Empty string disables it.
Config.Keybind = ''

--- ACE permission checked first. Example: add_ace group.admin djstashes.admin allow
Config.AcePermission = 'djstashes.admin'

--- Framework staff groups that can use the creator (qb / qbx / esx / ox_core).
Config.AllowedGroups = {
    admin = true,
    god = true,
    superadmin = true,
}

--- qbx_core permission name used with HasPermission.
Config.QBXPermission = 'admin'

--- 'any' = match one configured lock type. 'all' = satisfy every configured lock type.
Config.LockMode = 'any'

--- Staff can open locked stashes they do not otherwise have access to.
Config.AdminBypassLocks = true

--- Weight shown and typed in the creator. Stored as grams for ox_inventory.
--- 'kg' converts 100 -> 100000 grams. 'g' stores the typed number as-is.
Config.WeightUnit = 'kg'

Config.Defaults = {
    slots = 50,
    weight = 100, -- in Config.WeightUnit
    prompt = 'Open Stash',
    personal = false,
}

Config.Limits = {
    label = { min = 1, max = 48 },
    prompt = { min = 1, max = 48 },
    slots = { min = 1, max = 500 },
    weightGrams = { min = 1, max = 10000000 },
    jobs = 25,
    gangs = 25,
    players = 50,
}

--- Preferred interaction resource, or 'auto' to pick the first started one.
--- Supported: interact, sleepless_interact, ox_target, ox_lib
Config.Interact = 'auto'

Config.InteractOptions = {
    --- How far the 3D / target prompt is visible.
    drawDistance = 6.0,
    --- How close the player must be to use the prompt.
    interactDistance = 1.6,
    --- Raised slightly so interact / target sit at usable height.
    zOffset = 0.35,
    icon = 'fas fa-box-open',
    --- ox_lib fallback control (E).
    control = 38,
    controlLabel = 'E',
}

--- Hard cap used by the server when a player tries to open a stash.
Config.OpenDistance = 2.5

--- Radius used by the nearby-stashes admin list.
Config.NearbyRadius = 30.0

Config.MenuPageSize = 12
