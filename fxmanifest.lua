fx_version 'cerulean'
game 'gta5'

description 'qbx_radialmenu'
repository 'https://github.com/Qbox-project/qbx_radialmenu'
version '0.2.0'
ox_lib 'locale'


shared_scripts {
    '@ox_lib/init.lua',
    '@qbx_core/modules/lib.lua',
}

client_scripts {
    '@qbx_core/modules/playerdata.lua',
    'client/*.lua',
}

server_scripts {
    'server/*.lua',
}

files {
    'config/client.lua',
    'locales/*.json',
}

provide 'qb-radialmenu'
lua54 'yes'
use_experimental_fxv2_oal 'yes'
