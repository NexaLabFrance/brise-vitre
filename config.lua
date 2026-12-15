Config = {
    model = 'prop_cs_brisevitre',
    item = 'brise_vitre',
    requireItem = false, -- true : exiger l’item via ox_inventory
    ace = nil,          -- facultatif : 'bspp.brisevitre', suivi d'un add_ace dans server.cfg
    command = 'brisevitre',
    aimRadius = .105,   -- tolérance du viseur, en fraction de hauteur d’écran
    aimRefresh = 95,   -- recherche de cibles sur la visée uniquement
    outsideReach = 1.55,
    outsideServerRadius = 4.0,
    maxSpeed = 1.5,     -- m/s, pour le jeu uniquement
    impactDelay = 500,
    duration = 1100,
    cooldown = 1700,
    carryAnim = {dict = 'weapons@misc@jerrycan@mp_male', clip = 'idle', flags = 49},
    aimAnim = {dict = 'weapons@misc@digi_scanner', clip = 'aim_med_loop', flags = 49}, -- prise à une main, poignet plus droit
    aimHand = {forward = .58, rise = .06}, -- main au-dessus de l'épaule
    impactOutside = {dict = 'melee@large_wpn@streamed_core', clip = 'car_side_attack_a', flags = 48},
    impactInside = {dict = 'anim@veh@driveby@std_high_narrow@ps', clip = 'smash_window', flags = 48},
    impactKey = 'E',
    showHud = true,     -- indications natives, aucun écran NUI
    glassStateKey = 'bsppBrisevitre:brokenWindows',
    grip = {
        carry = {depth = .77, lift = .024, side = -.003, tilt = -12.0},
        aim = {depth = .83, lift = .021, side = -.004, tilt = 6.0},
        swing = {depth = .83, lift = .021, side = -.004, tilt = 0.0},
        handleX = -.024, -- centre du manche dans le YDR d'origine
        -- Repli pour les peds sans les trois os de doigts.
        fallbackX = .044, fallbackY = .009, fallbackZ = -.010, fallbackRz = 78.0
    },
    windows = {
        [0] = {seat = -1, side = -1, bone = 'window_lf', door = 'door_dside_f', seatBone = 'seat_dside_f'},
        [1] = {seat =  0, side =  1, bone = 'window_rf', door = 'door_pside_f', seatBone = 'seat_pside_f'},
        [2] = {seat =  1, side = -1, bone = 'window_lr', door = 'door_dside_r', seatBone = 'seat_dside_r'},
        [3] = {seat =  2, side =  1, bone = 'window_rr', door = 'door_pside_r', seatBone = 'seat_pside_r'}
    },
    deniedClasses = {[8]=true,[13]=true,[14]=true,[15]=true,[16]=true,[21]=true,[22]=true},
    -- Liste blanche facultative des véhicules compatibles. Vide = tous les modèles,
    -- sauf ceux exclus par deniedClasses ou deniedModels.
    -- Exemple : allowedModels = {[joaat('police')] = true, [joaat('police2')] = true},
    allowedModels = {},
    -- Ajout local possible : {[joaat('spawn_model_du_serveur')] = true}.
    deniedModels = {}
}
