fx_version 'cerulean'
game 'gta5'
author 'NexaLab'
description 'Brise-vitre'
version '1.1.0'

dependency '/onesync'
shared_script 'config.lua'
client_scripts {
    'grip.lua', 
    'hud.lua', 
    'client.lua'
}
server_script 'server.lua'

files { 'stream/cs_brisevitre.ytyp' }
data_file 'DLC_ITYP_REQUEST' 'stream/cs_brisevitre.ytyp'
