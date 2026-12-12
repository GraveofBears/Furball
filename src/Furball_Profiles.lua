-- Furball - profile helpers: list / switch / copy / delete, and export / import strings.
-- Export format: "FURBALL1:" .. LibDeflate print-encoded, deflate-compressed data.
-- The data is our own small typed format (never run as code), so importing a string
-- someone pasted can't do anything but set Furball settings.
local ADDON_NAME, ns = ...

local Profiles = {}
ns.Profiles = Profiles

local PREFIX = "FURBALL1:"
local SECTIONS = { "intelligence", "coach", "gear" }

-------------------------------------------------------------------------------
-- Serializer: s<len>:<bytes>  n<number>;  T  F  { key value ... }
-------------------------------------------------------------------------------
local function Write(v, out)
    local t = type(v)
    if t == "string" then
        out[#out + 1] = "s" .. #v .. ":" .. v
    elseif t == "number" then
        out[#out + 1] = "n" .. string.format("%.17g", v) .. ";"
    elseif t == "boolean" then
        out[#out + 1] = v and "T" or "F"
    elseif t == "table" then
        out[#out + 1] = "{"
        for k, val in pairs(v) do
            local kt, vt = type(k), type(val)
            if (kt == "string" or kt == "number") and (vt == "string" or vt == "number" or vt == "boolean" or vt == "table") then
                Write(k, out)
                Write(val, out)
            end
        end
        out[#out + 1] = "}"
    end
end

local function Serialize(v)
    local out = {}
    Write(v, out)
    return table.concat(out)
end

local function Read(s, i, depth)
    if depth > 20 then error("too deep") end
    local c = s:sub(i, i)
    if c == "s" then
        local colon = s:find(":", i + 1, true)
        local len = colon and tonumber(s:sub(i + 1, colon - 1))
        if not len then error("bad string") end
        return s:sub(colon + 1, colon + len), colon + len + 1
    elseif c == "n" then
        local semi = s:find(";", i + 1, true)
        local n = semi and tonumber(s:sub(i + 1, semi - 1))
        if not n then error("bad number") end
        return n, semi + 1
    elseif c == "T" then
        return true, i + 1
    elseif c == "F" then
        return false, i + 1
    elseif c == "{" then
        local t = {}
        i = i + 1
        while s:sub(i, i) ~= "}" do
            if i > #s then error("unfinished table") end
            local k, v
            k, i = Read(s, i, depth + 1)
            v, i = Read(s, i, depth + 1)
            if type(k) == "table" then error("bad key") end
            t[k] = v
        end
        return t, i + 1
    end
    error("unexpected data")
end

local function Deserialize(s)
    local ok, v, nexti = pcall(Read, s, 1, 0)
    if not ok then return nil, v end
    if nexti <= #s then return nil, "extra data" end
    return v
end

-------------------------------------------------------------------------------
-- Profiles
-------------------------------------------------------------------------------
function Profiles.Available() return ns.profiles ~= nil end

function Profiles.Current()
    return ns.profiles and ns.profiles:GetCurrentProfile() or "this character"
end

function Profiles.CharKey()
    return ns.profiles and ns.profiles.keys and ns.profiles.keys.char
end

function Profiles.List(skipCurrent)
    local out = {}
    if not ns.profiles then return out end
    local cur = ns.profiles:GetCurrentProfile()
    local names = ns.profiles:GetProfiles({})
    table.sort(names)
    for _, name in ipairs(names) do
        if not (skipCurrent and name == cur) then out[#out + 1] = { value = name, text = name } end
    end
    return out
end

function Profiles.Switch(name)
    if ns.profiles and name and name ~= "" then ns.profiles:SetProfile(name) end
end

function Profiles.CopyFrom(name)
    if ns.profiles and name and name ~= ns.profiles:GetCurrentProfile() then ns.profiles:CopyProfile(name) end
end

function Profiles.Delete(name)
    if ns.profiles and name and name ~= ns.profiles:GetCurrentProfile() then ns.profiles:DeleteProfile(name, true) end
end

function Profiles.Reset()
    if ns.profiles then ns.profiles:ResetProfile() end
end

local function Deflate() return LibStub and LibStub("LibDeflate", true) end

function Profiles.Export()
    local LD = Deflate()
    if not LD then return nil, "LibDeflate is missing." end
    local data = { v = 1, name = Profiles.Current() }
    for _, k in ipairs(SECTIONS) do data[k] = ns.DeepCopy(ns[k == "intelligence" and "intel" or k]) end
    -- Where the minimap button sits is personal; don't share it.
    if data.intelligence then data.intelligence.minimapIcon = nil end
    local packed = LD:CompressDeflate(Serialize(data), { level = 9 })
    return PREFIX .. LD:EncodeForPrint(packed)
end

-- Reads a string into a settings table. Returns data or nil, reason.
function Profiles.Decode(str)
    local LD = Deflate()
    if not LD then return nil, "LibDeflate is missing." end
    str = tostring(str or ""):gsub("%s", "")
    if str:sub(1, #PREFIX) ~= PREFIX then return nil, "That isn't a Furball profile string." end
    local packed = LD:DecodeForPrint(str:sub(#PREFIX + 1))
    local raw = packed and LD:DecompressDeflate(packed)
    if not raw then return nil, "The string is damaged or incomplete." end
    local data, err = Deserialize(raw)
    if type(data) ~= "table" then return nil, "The string is damaged (" .. tostring(err) .. ")." end
    return data
end

-- Overwrites the current profile with an imported string.
function Profiles.Import(str)
    local data, err = Profiles.Decode(str)
    if not data then return false, err end
    local p = ns.profiles and ns.profiles.profile
    if not p then return false, "Profiles aren't available." end
    local keepMinimap = ns.intel and ns.intel.minimapIcon
    for _, k in ipairs(SECTIONS) do
        if type(data[k]) == "table" then
            wipe(p[k] or {})
            p[k] = ns.DeepCopy(data[k])
        end
    end
    if p.intelligence then p.intelligence.minimapIcon = keepMinimap end
    -- Same path as a profile switch: fill defaults and refresh everything.
    ns.profiles.callbacks:Fire("OnProfileChanged", ns.profiles, Profiles.Current())
    return true, "Imported" .. (data.name and (" \"" .. tostring(data.name) .. "\"") or "") .. " into " .. Profiles.Current() .. "."
end

ns.Serialize, ns.Deserialize = Serialize, Deserialize
