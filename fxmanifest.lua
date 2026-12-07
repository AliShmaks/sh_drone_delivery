fx_version 'cerulean'
game 'gta5'
lua54 'yes'

name 'sh_drone_delivery'
author 'SHARARAH RP'
description 'Drone delivery shop for Qbox with physical drone, rope-lowered parcel and ox_target collection'
version '1.0.0'

shared_scripts {
    '@ox_lib/init.lua',
    'config.lua'
}

client_scripts {
    'client/main.lua',
    'client/drone.lua',
    'client/phone.lua'
}

server_scripts {
    'server/main.lua'
}

files {
    'web/index.html',
    'web/style.css',
    'web/app.js',
    'web/icon.png'
}

dependencies {
    'ox_lib',
    'qbx_core',
    'ox_inventory',
    'ox_target'
}