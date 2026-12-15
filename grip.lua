-- Centre réel du manche, mesuré dans le repère du modèle.
local hand, index, middle, pinky = 0xDEAD, 0xE5F3, 0xE5F4, 0xE5F6
local function dot(a,b) return a.x*b.x+a.y*b.y+a.z*b.z end
local function cross(a,b)
    return vector3(a.y*b.z-a.z*b.y,a.z*b.x-a.x*b.z,a.x*b.y-a.y*b.x)
end
local function unit(v)
    local n=#v
    if n>.00001 then return v*(1/n) end
end

function BriseVitreGrip(ped,pose)
    local g=Config.grip
    local profile=g[pose] or g.carry
    local bone=GetPedBoneIndex(ped,hand)
    if bone<0 then return end
    local function fallback()
        local a=math.rad(g.fallbackRz)
        return bone,g.fallbackX-g.handleX*math.cos(a),g.fallbackY-g.handleX*math.sin(a),
            g.fallbackZ,0,0,g.fallbackRz
    end
    for _,id in ipairs({index,middle,pinky}) do
        if GetPedBoneIndex(ped,id)<0 then return fallback() end
    end
    local root=GetPedBoneCoords(ped,hand,0,0,0)
    local bx=unit(GetPedBoneCoords(ped,hand,.1,0,0)-root)
    local by=unit(GetPedBoneCoords(ped,hand,0,.1,0)-root)
    local bz=unit(GetPedBoneCoords(ped,hand,0,0,.1)-root)
    if not bx or not by or not bz or dot(cross(bx,by),bz)<.98 then return fallback() end

    local i=GetPedBoneCoords(ped,index,0,0,0)
    local m=GetPedBoneCoords(ped,middle,0,0,0)
    local p=GetPedBoneCoords(ped,pinky,0,0,0)
    local distal=i*.24+m*.52+p*.24-root
    local spread=i-p
    if #distal<.035 or #distal>.15 or #spread<.023 or #spread>.12 then return fallback() end
    local forward=unit(distal)
    local across=unit(spread-forward*dot(spread,forward))
    if not across then return fallback() end
    local normal=unit(cross(across,forward))
    if not normal then return fallback() end

    -- +X vers le pouce ; -Z (embout du modèle) vers l'avant des doigts.
    local origin=distal*profile.depth+normal*profile.lift+across*(profile.side-g.handleX)
    local c,s=math.cos(math.rad(profile.tilt)),math.sin(math.rad(profile.tilt))
    local function localize(v) return vector3(dot(v,bx),dot(v,by),dot(v,bz)) end
    local x,y,z=localize(across),localize(normal*c-forward*s),localize(forward*(-c)-normal*s)
    local pos=localize(origin)
    -- Rotation ZXY (2), y compris le cas où le pitch vaut ±90 degrés.
    local sx=math.max(-1,math.min(1,y.z))
    local rx,ry,rz=math.asin(sx)
    if math.abs(sx)>.999999 then
        ry,rz=0,math.atan(x.y,x.x)
    else
        ry,rz=math.atan(-x.z,z.z),math.atan(-y.x,y.y)
    end
    return bone,pos.x,pos.y,pos.z,math.deg(rx),math.deg(ry),math.deg(rz)
end
