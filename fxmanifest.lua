fx_version 'cerulean'
game 'gta5'
lua54 'yes'
use_experimental_fxv2_oal 'yes'

name 'dj-stashcreator'
author 'DieselJones'
description 'In-game ox_inventory stash creator with locks and interact prompts'
version '1.0.0'
repository 'https://github.com/DieselJones21/djfivem-stashcreator'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua',
    'shared/stash.lua',
}

client_scripts {
    'client/interact.lua',
    'client/main.lua',
    'client/menu.lua',
}

server_scripts {
    '@oxmysql/lib/MySQL.lua',
    'server/framework.lua',
    'server/main.lua',
}

files {
    'locales/*.json',
}

dependencies {
    'ox_lib',
    'ox_inventory',
    'oxmysql',
}
