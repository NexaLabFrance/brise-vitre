-- HUD natif : aucun navigateur, image de fond ni focus.
local panes={[0]='Vitre avant gauche','Vitre avant droite','Vitre arrière gauche','Vitre arrière droite'}
local white={239,244,249}
local gray={183,201,216}
local mint={116,233,193}
local amber={255,192,132}
local states={
    seek={'REPÉRAGE','Vise une vitre latérale',gray},
    checking={'VÉRIFICATION','Contrôle de la cible',gray},
    ready={'CIBLE VALIDÉE','Vitre latérale',mint},
    range={'HORS DE PORTÉE','Rapproche-toi de la vitre',amber},
    blocked={'ACCÈS OBSTRUÉ','Dégage la ligne de visée',amber},
    moving={'VÉHICULE EN MOUVEMENT','Attends l’arrêt du véhicule',amber},
    broken={'DÉJÀ BRISÉE','Vitre latérale',amber},
    impact={'COUP EN COURS','Brise-vitre',mint},
    recover={'REPRISE','Garde la vitre en vue',gray}
}

local function label(value,x,y,scale,color,center)
    SetTextFont(0)
    SetTextScale(0.0,scale)
    SetTextColour(color[1],color[2],color[3],255)
    SetTextCentre(center)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(value)
    EndTextCommandDisplayText(x,y)
end

function BriseVitreHud(state,index,progress)
    local mode=states[state]
    if not mode or not Config.showHud then return end
    local aspect=math.max(GetAspectRatio(false),1.0)
    local c=mode[3]
    local function fill(x,y,w,h,r,g,b,a)
        DrawRect(.5+x/aspect,.5+y,w/aspect,h,r,g,b,a)
    end
    local function tone(x,y,w,h,a)
        fill(x,y,w,h,c[1],c[2],c[3],a)
    end
    local radius=state=='ready' and .0070 or .0100
    local length=state=='ready' and .0060 or .0050
    for sx=-1,1,2 do
        for sy=-1,1,2 do
            local x,y=sx*radius,sy*radius
            local dx,dy=x-sx*length*.43,y-sy*length*.43
            fill(dx,y,length+.0014,.0030,4,9,13,170)
            fill(x,dy,.0030,length+.0014,4,9,13,170)
            tone(dx,y,length,.00135,245)
            tone(x,dy,.00135,length,245)
        end
    end
    tone(0,0,.0020,.0020,245)

    -- Une seule ligne de lecture : état et vitre à gauche, raccourci à droite.
    local left=-.134
    fill(0,.053,.270,.0495,8,14,22,233)
    fill(0,.0281,.270,.0009,198,219,235,91)
    fill(0,.0778,.270,.0009,126,150,169,100)
    tone(left+.002,.0529,.0038,.0480,230)

    local name=((state=='ready' or state=='broken' or state=='impact') and panes[index]) or mode[2]
    local x=.5-.121/aspect
    label(mode[1],x,.532,.244,c,false)
    label(name,x,.548,.345,white,false)

    if state=='ready' then
        local binding=(Config.impactKey or ''):upper()
        if binding:match('^[A-Z0-9]+$') and #binding<=8 then
            local keyX=#binding>3 and .054 or .066
            local keyW=#binding>3 and .058 or .025
            if #binding<=3 then tone(.040,.052,.0009,.025,72) end
            tone(keyX,.052,keyW,.023,226)
            label(binding,.5+keyX/aspect,.542,#binding>3 and .200 or .303,{9,24,24},true)
            if #binding<=3 then label('BRISER',.5+.109/aspect,.542,.263,c,true) end
        end
    elseif state=='impact' and type(progress)=='number' and progress>0 then
        local width=.263*math.min(progress,1)
        tone(-.132+width/2,.0778,width,.0016,210)
    end
end
