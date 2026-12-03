-- =====================================================================
--  NRHelper.lua  -  News Reporters Helper
--  Conversie din CLEO (NRHelper.cs) in Lua / MoonLoader, cu mimgui + fAwesome6
--  Autori script original: allecsei
--
--  Necesita (in moonloader\lib): mimgui, fAwesome6.lua   |   SAMPFUNCS + MoonLoader
--  Setari: moonloader\config\NRHelper.ini (la prima rulare se copiaza cleo\NRHelper.ini, daca exista)
--          [SALUT] Chat1..Chat6, [BuyGun] <arma>, [Pachet] Pachet
-- =====================================================================
script_name('NRHelper')
script_author('allecsei')
local VERSION = '1.0a'   -- <-- la fiecare update nou cresti DOAR aici (ex: '1.0b', '1.1')
script_version(VERSION)
script_description('News Reporters Helper - mimgui + fAwesome6 (conversie din CLEO)')

local imgui = require 'mimgui'
local ffi   = require 'ffi'
local bit   = require 'bit'
local okfa, fa = pcall(require, 'fAwesome6')
local okev, sampev = pcall(require, 'samp.events')

local new  = imgui.new
local V2   = imgui.ImVec2
local V4   = imgui.ImVec4

local TIMER_SECONDS     = 180   -- timer dupa ce publici TU un news (3 minute)
local COLLEAGUE_SECONDS = 60    -- timer dupa ce publica un COLEG un news (1 minut)

-- ---------------------------------------------------------------------
--  Culori
-- ---------------------------------------------------------------------
local function hexcol(rgb, a)
    return V4(bit.band(bit.rshift(rgb, 16), 255) / 255,
              bit.band(bit.rshift(rgb, 8), 255) / 255,
              bit.band(rgb, 255) / 255, a or 1)
end

local C = {
    accent      = hexcol(0x66FF99),
    lilac       = hexcol(0xC2A2DA),
    yellow      = hexcol(0xFFE945),
    red         = hexcol(0xFF5E5E),
    orange      = hexcol(0xFF9F43),
    text        = hexcol(0xEAEEF2),
    dim         = hexcol(0x8B95A3),
    transparent = V4(0, 0, 0, 0),
    navActive   = hexcol(0x1F7A4A, 0.85),
    navHover    = hexcol(0x2A3341, 0.90),
}

local BTN = {
    normal  = { hexcol(0x252C39), hexcol(0x303A4B), hexcol(0x3B4860) },
    primary = { hexcol(0x1F7A4A), hexcol(0x28A062), hexcol(0x2FBF74) },
    danger  = { hexcol(0x8A2E3A), hexcol(0xB03A49), hexcol(0xCC4757) },
    lilac   = { hexcol(0x5B4A78), hexcol(0x735E96), hexcol(0x8D75B5) },
}

-- ---------------------------------------------------------------------
--  Teme (culoare principala + fundal)
-- ---------------------------------------------------------------------
local THEMES = {
    { name = 'Mint',   accent = 0x66FF99, accent2 = 0x2FD6C8 },
    { name = 'Cherry', accent = 0xFF5C7A, accent2 = 0xFF8A5C },
    { name = 'Ocean',  accent = 0x5CC8FF, accent2 = 0x6C7BFF },
    { name = 'Violet', accent = 0xB48CFF, accent2 = 0xFF7AD9 },
    { name = 'Amber',  accent = 0xFFB84D, accent2 = 0xFF6A4D },
    { name = 'Mono',   accent = 0xD0D4DA, accent2 = 0x7E8794 },
}
local BGS = {
    { name = 'Midnight', win = 0x0F1218, child = 0x141922, frame = 0x1B2230, frameH = 0x242E40, frameA = 0x2B374C, border = 0x232B38, btn = 0x252C39, btnH = 0x303A4B, btnA = 0x3B4860, hover = 0x2A3341 },
    { name = 'Grafit',   win = 0x16171A, child = 0x1D1F23, frame = 0x26282D, frameH = 0x2F3238, frameA = 0x383B42, border = 0x2E3036, btn = 0x2C2E34, btnH = 0x383B42, btnA = 0x444852, hover = 0x2F3238 },
    { name = 'AMOLED',   win = 0x000000, child = 0x0A0A0C, frame = 0x131316, frameH = 0x1B1B20, frameA = 0x24242B, border = 0x1F1F25, btn = 0x17171B, btnH = 0x222228, btnA = 0x2D2D35, hover = 0x1B1B20 },
}
local GRADS = {
    { name = 'Aurora', accent = 0x43E97B, accent2 = 0x38D9F9 },
    { name = 'Sunset', accent = 0xFF7E5F, accent2 = 0xFEB47B },
    { name = 'Neon',   accent = 0xF857A6, accent2 = 0x5B6CFF },
    { name = 'Galaxy', accent = 0x8E54E9, accent2 = 0x4776E6 },
    { name = 'Lava',   accent = 0xFF416C, accent2 = 0xFF9F43 },
}
local PAL = { bg = BGS[1] }
local TH = { grad = {}, ok = true }   -- setarile avansate de tema
local themeDirty = true

local function mul(r, g, b, f, a)
    return V4(math.min(1, r * f), math.min(1, g * f), math.min(1, b * f), a or 1)
end

-- ---------------------------------------------------------------------
--  Iconite fAwesome6  (ic('HOUSE') -> caracterul iconitei, sau '' daca lipseste)
-- ---------------------------------------------------------------------
local function utf8char(cp)
    if cp < 0x80 then return string.char(cp) end
    if cp < 0x800 then return string.char(0xC0 + math.floor(cp / 64), 0x80 + cp % 64) end
    if cp < 0x10000 then
        return string.char(0xE0 + math.floor(cp / 4096), 0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
    end
    return string.char(0xF0 + math.floor(cp / 262144), 0x80 + math.floor(cp / 4096) % 64,
                       0x80 + math.floor(cp / 64) % 64, 0x80 + cp % 64)
end

local iconCache = {}
local function ic(name)
    if not okfa then return '' end
    local cached = iconCache[name]
    if cached ~= nil then return cached end
    local res
    local ok, r = pcall(function() return fa[name] end)
    if ok and (type(r) == 'string' or type(r) == 'number') then
        res = r
    else
        ok, r = pcall(fa, name)
        if ok and (type(r) == 'string' or type(r) == 'number') then res = r end
    end
    if type(res) == 'number' then res = utf8char(res) end
    if type(res) ~= 'string' then res = '' end
    iconCache[name] = res
    return res
end

-- icon + text pentru butoane / titluri
local function I(icon, text)
    local i = ic(icon)
    if i ~= '' then return i .. '  ' .. text end
    return text
end

-- ---------------------------------------------------------------------
--  Text: scriptul lucreaza doar cu ASCII (ca in CLEO) -> scoatem diacriticele
-- ---------------------------------------------------------------------
local DEACC = {
    ['\xC4\x83'] = 'a', ['\xC4\x82'] = 'A', ['\xC3\xA2'] = 'a', ['\xC3\x82'] = 'A',
    ['\xC3\xAE'] = 'i', ['\xC3\x8E'] = 'I', ['\xC8\x99'] = 's', ['\xC8\x98'] = 'S',
    ['\xC5\x9F'] = 's', ['\xC5\x9E'] = 'S', ['\xC8\x9B'] = 't', ['\xC8\x9A'] = 'T',
    ['\xC5\xA3'] = 't', ['\xC5\xA2'] = 'T',
}

local function ascii(s)
    s = tostring(s or '')
    s = s:gsub('[\xC3-\xC8][\x80-\xBF]', function(c) return DEACC[c] or '?' end)
    s = s:gsub('[\x80-\xFF]+', '?')
    return s
end

local function trim(s)
    s = tostring(s or '')
    s = s:gsub('^%s+', '')
    s = s:gsub('%s+$', '')
    return s
end

-- ---------------------------------------------------------------------
--  INI (aceleasi apeluri Windows ca in CLEO: GetPrivateProfileString / WritePrivateProfileString)
-- ---------------------------------------------------------------------
pcall(ffi.cdef, [[
    unsigned long GetPrivateProfileStringA(const char* app, const char* key, const char* def, char* out, unsigned long size, const char* file);
    int WritePrivateProfileStringA(const char* app, const char* key, const char* val, const char* file);
]])

local function resolveIni()
    local cdir = getWorkingDirectory() .. '\\config'
    if not doesDirectoryExist(cdir) then createDirectory(cdir) end
    local path = cdir .. '\\NRHelper.ini'
    -- prima rulare: daca exista setarile vechi din CLEO (cleo\NRHelper.ini), le copiem
    if not doesFileExist(path) then
        local old = getGameDirectory() .. '\\cleo\\NRHelper.ini'
        if doesFileExist(old) then
            local fi = io.open(old, 'rb')
            if fi then
                local data = fi:read('*a')
                fi:close()
                local fo = io.open(path, 'wb')
                if fo then
                    fo:write(data)
                    fo:close()
                end
            end
        end
    end
    return path
end

local INI_PATH = resolveIni()

local function iniGet(sec, key, def)
    local ok, res = pcall(function()
        local buf = ffi.new('char[1024]')
        local n = ffi.C.GetPrivateProfileStringA(sec, key, def or '', buf, 1024, INI_PATH)
        return ffi.string(buf, n)
    end)
    if ok then return res end
    return def or ''
end

local function iniSet(sec, key, val)
    pcall(function() ffi.C.WritePrivateProfileStringA(sec, key, tostring(val), INI_PATH) end)
end

local function iniInt(sec, key, def)
    return tonumber(iniGet(sec, key, tostring(def))) or def
end

-- ---------------------------------------------------------------------
--  Setari
-- ---------------------------------------------------------------------
local cfg = {
    show_timer    = new.bool(true),
    last_ad       = new.bool(true),      -- timerul 'ultimul anunt publicat' (/lio)
    timer_x       = new.int(992),        -- pozitia timerului pe ecran (0..1000 = % x10 din ecran)
    timer_y       = new.int(985),
    line_delay    = new.int(0),
    deliver_price = new.int(1000),
    deliver_dist  = new.int(15),
    theme         = new.int(1),          -- 1..6 = preset, 0 = culoare personalizata
    bg            = new.int(0),          -- 0..2 = fundal
    accent        = new.float[3](0.4, 1.0, 0.6),
}

-- culori editabile: { camp, cheie in ini, valoare implicita, eticheta }
local THCOL = {
    { 'accent2', 'Accent2',    0x2FD6C8, 'A doua culoare (gradient)' },
    { 'text',    'TextColor',  0xEAEEF2, 'Text' },
    { 'dim',     'DimColor',   0x8B95A3, 'Text secundar' },
    { 'title',   'TitleColor', 0xFFE945, 'Titluri de sectiune' },
    { 'stop',    'StopColor',  0x8A2E3A, 'Butoane Stop' },
    { 'night',   'NightColor', 0x5B4A78, 'Butoane Noapte' },
}
local THNUM = {
    { 'btnPower', 'BtnPower', 55, 30, 90, 'Luminozitate butoane' },
    { 'bgPower',  'BgPower',  18,  0, 45, 'Intensitate gradient fundal' },
    { 'round',    'Rounding',  6,  0, 14, 'Rotunjire colturi' },
}
local THBOOL = {
    { 'gradBtn',  'GradButtons', true,  'Gradient pe butoane si meniu' },
    { 'gradBg',   'GradWindow',  true,  'Gradient pe fundalul ferestrei' },
    { 'gradLine', 'GradLine',    true,  'Linie gradient sub titlul paginii' },
    { 'gradVert', 'GradVertical', false, 'Gradient vertical pe butoane' },
}
for _, c in ipairs(THCOL) do TH[c[1]] = new.float[3]() end
for _, n in ipairs(THNUM) do TH[n[1]] = new.int(n[3]) end
for _, b in ipairs(THBOOL) do TH[b[1]] = new.bool(b[3]) end

local function setRGB(buf, rgb)
    local v = hexcol(rgb)
    buf[0], buf[1], buf[2] = v.x, v.y, v.z
end

local function rgbHex(buf)
    return string.format('%02X%02X%02X',
        math.floor(buf[0] * 255 + 0.5), math.floor(buf[1] * 255 + 0.5), math.floor(buf[2] * 255 + 0.5))
end

local function loadThemeExtra()
    for _, c in ipairs(THCOL) do
        setRGB(TH[c[1]], tonumber(iniGet('NRHelper', c[2], ''), 16) or c[3])
    end
    for _, n in ipairs(THNUM) do
        TH[n[1]][0] = math.max(n[4], math.min(n[5], iniInt('NRHelper', n[2], n[3])))
    end
    for _, b in ipairs(THBOOL) do
        TH[b[1]][0] = iniInt('NRHelper', b[2], b[3] and 1 or 0) ~= 0
    end
end

local function buildTheme()
    local r, g, b = cfg.accent[0], cfg.accent[1], cfg.accent[2]
    local bgd = BGS[cfg.bg[0] + 1] or BGS[1]
    PAL.bg = bgd
    C.accent    = V4(r, g, b, 1)
    C.navActive = mul(r, g, b, 0.48, 0.85)
    C.navHover  = hexcol(bgd.hover, 0.9)
    BTN.normal  = { hexcol(bgd.btn), hexcol(bgd.btnH), hexcol(bgd.btnA) }
    local function v(buf) return V4(buf[0], buf[1], buf[2], 1) end
    C.accent2 = v(TH.accent2)
    C.text    = v(TH.text)
    C.dim     = v(TH.dim)
    C.yellow  = v(TH.title)
    -- fiecare buton: 3 stari (normal, hover, click), fiecare cu doua capete de gradient
    local p = TH.btnPower[0] / 100
    local function states(a, b2, k)
        local solid, grad = {}, {}
        for i, f in ipairs({ 1, 1.25, 1.45 }) do
            solid[i] = mul(a[0], a[1], a[2], k * f)
            grad[i] = { solid[i], mul(b2[0], b2[1], b2[2], k * f) }
        end
        return solid, grad
    end
    local function shade(buf) return { [0] = buf[0] * 0.65, buf[1] * 0.65, buf[2] * 0.65 } end
    BTN.primary, TH.grad.primary = states(cfg.accent, TH.accent2, p)
    BTN.danger,  TH.grad.danger  = states(TH.stop, shade(TH.stop), 1)
    BTN.lilac,   TH.grad.lilac   = states(TH.night, shade(TH.night), 1)
    C.navActive = BTN.primary[1]
end

-- taste rapide (cod VK; 0 = nesetata)
local KEYS = { ziare = 0, rr = 0 }
local okvk, vkeys = pcall(require, 'vkeys')

local function keyName(code)
    if not code or code == 0 then return 'Nesetata' end
    if okvk and vkeys and vkeys.id_to_name then
        local ok, n = pcall(vkeys.id_to_name, code)
        if ok and n then return n end
    end
    return 'VK ' .. code
end

local function loadCfg()
    KEYS.ziare = math.max(0, math.min(254, iniInt('Keys', 'Ziare', 0)))
    KEYS.rr    = math.max(0, math.min(254, iniInt('Keys', 'RepairRefill', 0)))
    cfg.show_timer[0]    = iniInt('NRHelper', 'ShowTimer', 1) ~= 0
    cfg.last_ad[0]       = iniInt('NRHelper', 'LastAd', 1) ~= 0
    cfg.timer_x[0]       = math.max(0, math.min(1000, iniInt('NRHelper', 'TimerX', 992)))
    cfg.timer_y[0]       = math.max(0, math.min(1000, iniInt('NRHelper', 'TimerY', 985)))
    cfg.line_delay[0]    = iniInt('NRHelper', 'LineDelay', 0)
    cfg.deliver_price[0] = math.max(1000, math.min(5000, iniInt('NRHelper', 'DeliverPrice', 1000)))
    cfg.deliver_dist[0]  = iniInt('NRHelper', 'DeliverDist', 15)
    cfg.theme[0] = math.max(0, math.min(#THEMES, iniInt('NRHelper', 'Theme', 1)))
    cfg.bg[0]    = math.max(0, math.min(#BGS - 1, iniInt('NRHelper', 'Background', 0)))
    local hx = tonumber(iniGet('NRHelper', 'Accent', '66FF99'), 16) or 0x66FF99
    cfg.accent[0] = bit.band(bit.rshift(hx, 16), 255) / 255
    cfg.accent[1] = bit.band(bit.rshift(hx, 8), 255) / 255
    cfg.accent[2] = bit.band(hx, 255) / 255
    loadThemeExtra()
    themeDirty = true
end

local function saveCfg()
    iniSet('NRHelper', 'ShowTimer', cfg.show_timer[0] and 1 or 0)
    iniSet('NRHelper', 'LastAd', cfg.last_ad[0] and 1 or 0)
    iniSet('NRHelper', 'TimerX', cfg.timer_x[0])
    iniSet('NRHelper', 'TimerY', cfg.timer_y[0])
    iniSet('NRHelper', 'LineDelay', cfg.line_delay[0])
    iniSet('NRHelper', 'DeliverPrice', cfg.deliver_price[0])
    iniSet('NRHelper', 'DeliverDist', cfg.deliver_dist[0])
    iniSet('Keys', 'Ziare', KEYS.ziare)
    iniSet('Keys', 'RepairRefill', KEYS.rr)
end

-- /bg  (ordinea si pauzele sunt exact ca in varianta CLEO)
local WEAPONS = {
    { key = 'Deagle',   cmd = 'deagle',   wait = 0   },
    { key = 'M4',       cmd = 'm4',       wait = 500 },
    { key = 'MP5',      cmd = 'mp5',      wait = 800 },
    { key = 'AK47',     cmd = 'ak47',     wait = 800 },
    { key = 'Rifle',    cmd = 'rifle',    wait = 800 },
    { key = 'Shotgun',  cmd = 'shotgun',  wait = 800 },
    { key = 'SDPistol', cmd = 'sdpistol', wait = 0   },
}
local WEAPON_BY_NAME = {}
for _, w in ipairs(WEAPONS) do WEAPON_BY_NAME[w.key:lower()] = w end

local ammo = {}
for _, w in ipairs(WEAPONS) do ammo[w.key] = new.int(0) end

local function loadAmmo()
    for _, w in ipairs(WEAPONS) do
        ammo[w.key][0] = math.max(0, math.min(999, iniInt('BuyGun', w.key, 0)))
    end
end

-- /sal  (pauzele dintre mesaje: dupa Chat1..Chat5)
local SAL_WAITS = { 850, 1000, 900, 900, 850 }
local salBuf = {}
for i = 1, 6 do salBuf[i] = new.char[256]('') end

local function loadSal()
    for i = 1, 6 do
        local t = ascii(iniGet('SALUT', 'Chat' .. i, '')):sub(1, 250)
        ffi.copy(salBuf[i], t)
    end
end

-- pachet (/setnews /shownews /givenews)
local pachetBuf   = new.char[256]('')
local pachetCache = 'None'

local function isNone(p)
    p = trim(p):lower()
    return p == '' or p == 'none'
end

local function loadPachet()
    pachetCache = iniGet('Pachet', 'Pachet', 'None')
end

-- =====================================================================
--  DATE (extrase din scriptul CLEO original)
-- =====================================================================
local ADS = {
    recrutari = {
        { name = "Paramedics", color = 0xF29D9D, lines = { "/news Paramedics recruteaza noi medici dornici sa salveze vietile jucatorilor si sa-i vindece de", "/news dependenta, puteti aplica pe website-ul rpg.b-zone.ro, mult succes candidatilor!" } },
        { name = "News Reporters", color = 0xC2A2DA, lines = { "/news News Reporters recruteaza noi reporteri dornici sa creeze propria poveste de succes in cadrul", "/news redactiei News Reporters. Puteti aplica pe website-ul rpg.b-zone.ro, succes candidatilor!" } },
        { name = "Tow Truck Company", color = 0xD7CE96, lines = { "/news Tow Truck Company recruteaza noi mecanici pasionati de automobile, dornici sa le repare", "/news si sa tracteze vehiculele parcate ilegal. Puteti aplica pe rpg.b-zone.ro, mult succes!" } },
        { name = "LS Taxi", color = 0xECD450, lines = { "/news Compania de taximetrie din Los Santos este in plin proces de angajari. Daca sunteti pasionati", "/news de soferie si cunoasteti locatiile, puteti aplica pe website-ul rpg.b-zone.ro. Succes!" } },
        { name = "LV Taxi", color = 0xECD450, lines = { "/news Compania de taximetrie din Las Venturas este in plin proces de angajari. Daca sunteti pasionati", "/news de soferie si cunoasteti locatiile, puteti aplica pe website-ul rpg.b-zone.ro. Succes!" } },
        { name = "SF Taxi", color = 0xECD450, lines = { "/news Compania de taximetrie din San Fierro este in plin proces de angajari. Daca sunteti pasionati", "/news de soferie si cunoasteti locatiile, puteti aplica pe website-ul rpg.b-zone.ro. Succes!" } },
        { name = "LS School Instructors", color = 0x00FF78, lines = { "/news LS School Instructors recruteaza noi instructori cu nervi de otel si cu multa ingaduinta,", "/news puteti aplica pe website-ul rpg.b-zone.ro, mult succes viitorilor instructori." } },
        { name = "LV School Instructors", color = 0x00FF78, lines = { "/news LV School Instructors recruteaza noi instructori cu nervi de otel si cu multa ingaduinta,", "/news puteti aplica pe website-ul rpg.b-zone.ro, mult succes viitorilor instructori." } },
        { name = "SF School Instructors", color = 0x00FF78, lines = { "/news SF School Instructors recruteaza noi instructori cu nervi de otel si cu multa ingaduinta,", "/news puteti aplica pe website-ul rpg.b-zone.ro, mult succes viitorilor instructori." } },
        { name = "Green Street Bloods", color = 0x33AA33, lines = { "/news Green Street Bloods recruteaza noi mafioti cu AIM-ul in sange si o dexteritate in arme,", "/news Puteti aplica pe website-ul rpg.b-zone.ro, mult succes la cucerirea teritoriilor!" } },
        { name = "Verdant Family", color = 0x656565, lines = { "/news Verdant Family recruteaza noi mafioti cu AIM-ul in sange si o dexteritate in arme.", "/news Puteti aplica pe website-ul rpg.b-zone.ro, mult succes la cucerirea teritoriilor!" } },
        { name = "Vietnamese Boys", color = 0x739A98, lines = { "/news Vietnamese Boys recruteaza noi mafioti cu AIM-ul in sange si o dexteritate in arme.", "/news Puteti aplica pe website-ul rpg.b-zone.ro, mult succes la cucerirea teritoriilor!" } },
        { name = "The Tsar Bratva", color = 0x75553D, lines = { "/news The Tsar Bratva recruteaza noi mafioti cu AIM-ul in sange si o dexteritate in arme.", "/news Puteti aplica pe website-ul rpg.b-zone.ro, mult succes la cucerirea teritoriilor!" } },
        { name = "Red Dragon Triad", color = 0xBD2609, lines = { "/news Red Dragon Triad recruteaza noi mafioti cu AIM-ul in sange si o dexteritate in arme.", "/news Puteti aplica pe website-ul rpg.b-zone.ro, mult succes la cucerirea teritoriilor!" } },
        { name = "Southern Pimps", color = 0xA02CEE, lines = { "/news Southern Pimps recruteaza noi mafioti cu AIM-ul in sange si o dexteritate in arme.", "/news Puteti aplica pe website-ul rpg.b-zone.ro, mult succes la cucerirea teritoriilor!" } },
        { name = "Avispa Rifa", color = 0x36420A, lines = { "/news Avispa Rifa recruteaza noi mafioti cu AIM-ul in sange si o dexteritate in arme.", "/news Puteti aplica pe website-ul rpg.b-zone.ro, mult succes la cucerirea teritoriilor!" } },
        { name = "69 Pier Mobs", color = 0x2BBAE9, lines = { "/news 69 Pier Mobs recruteaza noi mafioti cu AIM-ul in sange si o dexteritate in arme.", "/news Puteti aplica pe website-ul rpg.b-zone.ro, mult succes la cucerirea teritoriilor!" } },
        { name = "El Loco Cartel", color = 0xEE7304, lines = { "/news El Loco Cartel recruteaza noi mafioti cu AIM-ul in sange si o dexteritate in arme.", "/news Puteti aplica pe website-ul rpg.b-zone.ro, mult succes la cucerirea teritoriilor!" } },
        { name = "Los Santos Police Department", color = 0x1E518E, lines = { "/news Cand se lasa seara, strazile orasului Los Santos nu sunt chiar atat de sigure. Aplica si ajuta-i", "/news pe politistii din departamentul de politie al orasului Los Santos sa previna orice conflict." } },
        { name = "Las Venturas Police Department", color = 0x1E518E, lines = { "/news Cand se lasa seara, strazile orasului Las Venturas nu sunt chiar atat de sigure. Aplica si ajuta-i", "/news pe politistii din departamentul de politie al orasului Las Venturas sa previna orice conflict." } },
        { name = "San Fierro Police Department", color = 0x1E518E, lines = { "/news Cand se lasa seara, strazile orasului San Fierro nu sunt chiar atat de sigure. Aplica si ajuta-i", "/news pe politistii din departamentul de politie al orasului San Fierro sa previna orice conflict." } },
        { name = "Federal Bureau of Investigations", color = 0x1E518E, lines = { "/news Prin tot orasul circula zvonul cum ca ar exista multe substante stupefiante in circulatie. Ajuta factiunea", "/news FBI sa le inlature si sa scape de consumul acestora cu o aplicatie pe website-ul serverului." } },
        { name = "National Guard", color = 0x1E518E, lines = { "/news Criminalii, hotii si teroristii impanzesc strazile din San Andreas, iar armata abia daca le mai face fata.", "/news Aplica in National Guard si fi unul dintre soldatii care lupta direct impotriva nedreptatillor!" } },
        { name = "Hitman Agency", color = 0xA72F29, lines = { "/news Te-ai saturat de o viata monotona? Vrei sa devii un mercenar platit? Consideri ca esti apt sa iti iei viata", "/news in propriile maini? Aplica in Hitmen Agency pe site-ul serverului nostru, rpg.b-zone.ro." } },
        { name = "Sons of Anarchy", color = 0x0C181E, lines = { "/news Sons of Anarchy recruteaza noi motociclisti dedicati si pasionati de furt, va asteptam", "/news cu o aplicatie pe website-ul rpg.b-zone.ro, mult succes candidatilor!" } },
        { name = "Mayor", color = 0x9ACD32, lines = { "/news Factiunea Mayor si-a deschis aplicatiile pentru un viitor primar dedicat, puteti aplica pe website!" } },
    },
    promovari = {
        { name = "Nu ai aflat inca despre serviciile pe care le ofera factiu...", lines = { "/news Nu ai aflat inca despre serviciile pe care le ofera factiunea News Reporters? Atunci le poti [...]", "/news [...] verifica chiar tu pe forumul factiunii noastre, forumul este forum.b-zone.ro, mult succes!" } },
        { name = "Doresti sa te faci cunoscut intr-un mod mult mai usor? Pot...", lines = { "/news Doresti sa te faci cunoscut intr-un mod mult mai usor? Poti sustine un interviu cu un reporter [...]", "/news [...] chiar acum, dar nu inainte sa depui o cerere de interviu pe forum.b-zone.ro." } },
        { name = "Ti se pare ca este mult prea scump sa pui un anunt la un b...", lines = { "/news Ti se pare ca este mult prea scump sa pui un anunt la un business de tip Cable News Network?", "/news Atunci poti trimite un [/sms] unui reporter cand se sustine o sesiune de anunturi gratuite." } },
        { name = "Iti doresti sa iti faci reclama la factiune mai usor si nu...", lines = { "/news Iti doresti sa iti faci reclama la factiune mai usor si nu stii cum? Contacteaza un reporter si [...]", "/news [...] roaga-l sa te ajute cu acest lucru, nu cred ca te va refuza niciunul!" } },
        { name = "Doresti sa iti faci reclama la un bun personal, la o casa,...", lines = { "/news Doresti sa iti faci reclama la un bun personal, la o casa, la un business sau la orice altceva?", "/news Atunci poti face o cerere pentru un pachet de anunturi pe forum.b-zone.ro contra unei sume mici." } },
    },
    aiuri = {
        { name = "Esti uituc? Nu mai stii daca contul tau e premium sau nu?...", lines = { "/news Esti uituc? Nu mai stii daca contul tau e premium sau nu? N-ai habar cate ore ai jucat in [...]", "/news [...] luna aceasta sau nu cunosti cantitatea de gold pe care o detii? Comanda [/stats] este solutia." } },
        { name = "Ai respect points necesare cumpararii unui nivel, insa ai...", lines = { "/news Ai respect points necesare cumpararii unui nivel, insa ai strans asa de multe incat nu mai [...]", "/news [...] stii nici comanda cu care avansezi nivelul? Utilizeaza [/buylevel] cu mare incredere." } },
        { name = "Esti in fata calculatorului cu un amic si tocmai ce te-ai...", lines = { "/news Esti in fata calculatorului cu un amic si tocmai ce te-ai logat, prietenul tau vazandu-ti parola?", "/news Rezolva problema tastand chiar acum [/changepass]. Asigura-te ca de data aceasta nu o mai vede." } },
        { name = "Doresti sa iti transferi contul pe un alt e-mail, insa nu...", lines = { "/news Doresti sa iti transferi contul pe un alt e-mail, insa nu stii cum? Ei bine, acum afli de [...]", "/news [...] existenta comenzii [/changeemail], cu ajutorul careia iti poti duce la bun sfarsit dorinta." } },
        { name = "Ti-ai cumparat un business din banii facuti la jocurile de...", lines = { "/news Ti-ai cumparat un business din banii facuti la jocurile de noroc si nu stii comenzile [...]", "/news [...] acestuia? Foloseste chiar acum [/businesshelp] pentru a afla ceea ce cautai." } },
        { name = "Ai un grup bine organizat de doritori de senzatii puternic...", lines = { "/news Ai un grup bine organizat de doritori de senzatii puternice insa nu stii daca este un loc [...]", "/news [...] liber pentru voi? Tasteaza chiar acum [/arenas] si verifica statusul fiecarei arene." } },
        { name = "Te-a contactat prin telefon ([/sms] sau [/call]) un jucato...", lines = { "/news Te-a contactat prin telefon ([/sms] sau [/call]) un jucator de care n-ai auzit in viata ta?", "/news Utilizand comanda [/id] vei vedea informatii despre nivelul acestuia si din ce factiune este." } },
        { name = "Ai chef de senzatii extreme si nu stii ce sa faci? Ucigand...", lines = { "/news Ai chef de senzatii extreme si nu stii ce sa faci? Ucigand politistii vei creste in wanted.", "/news Daca faci acest lucru cu un prieten, va recomand sa folositi [/givekey] pentru o evadare usoara." } },
        { name = "Esti mafiot sau vrei sa vezi care sunt influentele si zone...", lines = { "/news Esti mafiot sau vrei sa vezi care sunt influentele si zonele de interes din orasul tau?", "/news Utilizeaza comanda [/turfs] si afla cine este seful peste fiecare patratel din oras." } },
        { name = "Ai ramas fara licente? Cum?! Raspunsul este nu? De unde st...", lines = { "/news Ai ramas fara licente? Cum?! Raspunsul este nu? De unde stii acest lucru? Daca ai raspuns [...]", "/news [...] in necunostinta de cauza, iti recomand sa arunci o privire acum utilizand [/licenses]!" } },
        { name = "Intotdeauna te-ai crezut indemanatic in treburile de zi cu...", lines = { "/news Intotdeauna te-ai crezut indemanatic in treburile de zi cu zi? Daca da, cum ramane cu [...]", "/news [...] experienta dobandita la locul de munca? Tasteaza chiar acum [/skills] si vezi cum stai." } },
        { name = "Ai muncit din greu astazi pentru a castiga un ban in plus...", lines = { "/news Ai muncit din greu astazi pentru a castiga un ban in plus si esti extenuat de la atata lucru?", "/news Foloseste comanda [/sleep] intr-o casa sau in interiorul sediului factiunii si dormi linistit." } },
        { name = "Te crezi norocos si nu stii cum sa te afirmi? Utilizeaza [...", lines = { "/news Te crezi norocos si nu stii cum sa te afirmi? Utilizeaza [/lotto] intr-un 24/7 si alege-ti [...]", "/news [...] numerele care tu consideri ca iti vor aduce un profit considerabil in viitorul apropiat." } },
        { name = "Inca iesi din joc prin tiparul clasic de Esc > Quit Game >...", lines = { "/news Inca iesi din joc prin tiparul clasic de Esc > Quit Game > Yes? Poti iesi mult mai rapid [...]", "/news [...] folosind simpla comanda [/q] sau [/quit] care te ajuta sa economisesti din pretiosul timp." } },
        { name = "Esti un fumator asa de inrait incat un pachet pe ora este...", lines = { "/news Esti un fumator asa de inrait incat un pachet pe ora este putin spus? Nu stii cum stai cu [...]", "/news [...] inventarul tigarilor, astfel avand un factor de stres? Utilizeaza chiar acum [/cigarettes]." } },
        { name = "Ai murit de destule ori incat sa-ti dai seama ca te-ai sat...", lines = { "/news Ai murit de destule ori incat sa-ti dai seama ca te-ai saturat de acelasi loc de respawn? Cu [...]", "/news [...] ajutorul comenzii [/spawnchange] vei alunga monotonia care te-a urmarit de atata timp." } },
        { name = "Ai luat un jucator la ocazie si acesta te enerveaza chiar...", lines = { "/news Ai luat un jucator la ocazie si acesta te enerveaza chiar in masina ta? Da-l afara si [...]", "/news [...] scapa de stresul provocat de acesta utilizand cu incredere comanda [/eject]." } },
        { name = "Te-ai intrebat vreodata cum de altii o duc asa de bine si...", lines = { "/news Te-ai intrebat vreodata cum de altii o duc asa de bine si au asa multi bani? Poate acestia [...]", "/news [...] au recurs la ilegalitati sa faca bani. Utilizand [/rob] poti pregati chiar si tu un jaf." } },
        { name = "Ai vazut un jucator care mergea pe apa cu Tampa sau care n...", lines = { "/news Ai vazut un jucator care mergea pe apa cu Tampa sau care naviga strazile Los Santosului cu [...]", "/news [...] barca? Foloseste comanda [/cheater], deoarece te asigur ca este un codat ce merita banat." } },
        { name = "Ai intrebari pe care nici [/help] nu ti le poate raspunde?...", lines = { "/news Ai intrebari pe care nici [/help] nu ti le poate raspunde? Le poti pune chiar acum [...]", "/news [...] helperilor folosind comanda [/n], iar acestia vor raspunde in cel mai scurt timp posibil." } },
        { name = "Doresti sa te recreezi, iar hobby-ul tau este pescuitul? D...", lines = { "/news Doresti sa te recreezi, iar hobby-ul tau este pescuitul? Daca ai licenta de pescuit [...]", "/news [...] poti incepe sa-ti practici pasiunea venind chiar acum la locul de pescuit din Las Venturas." } },
        { name = "O pauza de la job este perfecta. Fa-o mai frumoasa vizitan...", lines = { "/news O pauza de la job este perfecta. Fa-o mai frumoasa vizitand chiar acum Bayside, [...]", "/news [...] un sat cu cele mai frumoase privelisti catre ocean si catre orasul San Fierro." } },
        { name = "Nimic nu este mai frumos in timpul liber decat o plimbare...", lines = { "/news Nimic nu este mai frumos in timpul liber decat o plimbare pe plaja. Santa Maria [...]", "/news [...] Beach este perfecta pentru plimbarile lungi cu prietenii pe nisipul fierbinte." } },
        { name = "Pershing Square, zona din fata primariei Los Santos, dispu...", lines = { "/news Pershing Square, zona din fata primariei Los Santos, dispune de bancute pentru jucatorii [...]", "/news [...] extenuati in urma muncii. Ia o pauza chiar acum de la job si vino sa te odihnesti aici." } },
        { name = "In San Andreas exista trei mari orase frumoase: Los Santos...", lines = { "/news In San Andreas exista trei mari orase frumoase: Los Santos, Las Venturas si [...]", "/news [...] San Fierro, acestea constituind majoritatea punctelor de interes din joc." } },
        { name = "Te-ai plictisit de aglomeratia din oras si de zgomotul pro...", lines = { "/news Te-ai plictisit de aglomeratia din oras si de zgomotul produs de vehiculele [...]", "/news [...] jucatorilor? Iti propun sa te retragi in Dillimore, un loc placut si linistit." } },
        { name = "Vino la sediul News Reporters din zona The Big Ear pentru...", lines = { "/news Vino la sediul News Reporters din zona The Big Ear pentru a vedea cea mai mare [...]", "/news [...] antena din San Andreas. Aici si doar aici reporterii iau interviuri jucatorilor." } },
        { name = "Octane Springs, zona din apropierea Las Venturasului, iti...", lines = { "/news Octane Springs, zona din apropierea Las Venturasului, iti ofera un peisaj minunat [...]", "/news [...] avand cele mai multe sonde de foraj din joc. Fotografiaza-l cu un aparat foto." } },
        { name = "Yellow Bell Golf Course este printre putinele locuri, daca...", lines = { "/news Yellow Bell Golf Course este printre putinele locuri, daca nu chiar unicul, din San [...]", "/news [...] Andreas care ne ofera un peisaj minunat cu palmierii din zona. Admira-i si tu acum." } },
        { name = "Strazile sunt pline, la fel si parcarile de pe acestea? Pa...", lines = { "/news Strazile sunt pline, la fel si parcarile de pe acestea? Parcarea din zona Starfish [...]", "/news [...] Casino te asteapta cu un numar foarte mare de locuri de parcare pentru tine." } },
        { name = "Vrei sa faci o excursie cu prietenii, dar nu stii unde? It...", lines = { "/news Vrei sa faci o excursie cu prietenii, dar nu stii unde? Iti sugerez sa organizezi [...]", "/news [...] o drumetie pana pe cel mai mare munte din joc, adica pana pe masivul Chiliad." } },
    },
}

local QUIZ = {
    masini = {
        { cmd = "a1", q = "Cine detine modelul 'E46' ?", a = "BMW" },
        { cmd = "a2", q = "Cine detine modelul 'A6' ?", a = "Audi" },
        { cmd = "a3", q = "Cine detine modelul 'X-Trail' ?", a = "Nissan" },
        { cmd = "a4", q = "Cine detine modelul 'Golf' ?", a = "Volkswagen" },
        { cmd = "a5", q = "Cine detine modelul 'C-HR' ?", a = "Toyota" },
        { cmd = "a6", q = "Cine detine modelul 'Focus' ?", a = "Ford" },
        { cmd = "a7", q = "Cine detine modelul 'XC60' ?", a = "Volvo" },
        { cmd = "a8", q = "Cine detine modelul 'Tucson' ?", a = "Hyundai" },
        { cmd = "a9", q = "Cine detine modelul 'Kadjar' ?", a = "Renault" },
        { cmd = "a10", q = "Cine detine modelul 'Fabia' ?", a = "Skoda" },
        { cmd = "a11", q = "Cine detine modelul 'Shamal' ?", a = "Maserati" },
        { cmd = "a12", q = "Cine detine modelul 'LFA' ?", a = "Lexus" },
        { cmd = "a13", q = "Cine detine modelul 'GLC' ?", a = "Mercedes" },
        { cmd = "a14", q = "Cine detine modelul 'Q5' ?", a = "Audi" },
        { cmd = "a15", q = "Cine detine modelul 'Grandland X' ?", a = "Opel" },
        { cmd = "a16", q = "Cine detine modelul 'Tuareg' ?", a = "Volkswagen" },
        { cmd = "a17", q = "Cine detine modelul 'Duster' ?", a = "Dacia" },
        { cmd = "a18", q = "Cine detine modelul 'Camry' ?", a = "Toyota" },
        { cmd = "a19", q = "Cine detine modelul 'Karoq' ?", a = "Skoda" },
        { cmd = "a20", q = "Cine detine modelul 'Favorit' ?", a = "Skoda" },
    },
    capitale = {
        { cmd = "c1", q = "Care este capitala tarii 'Iordaniei' ?", a = "Amman" },
        { cmd = "c2", q = "Care este capitala 'Olandei' ?", a = "Amsterdam" },
        { cmd = "c3", q = "Care este capitala 'Turciei' ?", a = "Ankara" },
        { cmd = "c4", q = "Care este capitala 'Irakului' ?", a = "Bagdad" },
        { cmd = "c5", q = "Care este capitala 'Serbiei' ?", a = "Belgrad" },
        { cmd = "c6", q = "Care este capitala 'Elvetiei' ?", a = "Berna" },
        { cmd = "c7", q = "Care este capitala 'Slovaciei' ?", a = "Bratislava" },
        { cmd = "c8", q = "Care este capitala 'Argentinei' ?", a = "Buenos Aires" },
        { cmd = "c9", q = "Care este capitala 'Venezuelei' ?", a = "Caracas" },
        { cmd = "c10", q = "Care este capitala 'Republicii Moldova' ?", a = "Chisinau" },
        { cmd = "c11", q = "Care este capitala 'Guineeiei' ?", a = "Conakry" },
        { cmd = "c12", q = "Care este capitala 'Senegalei' ?", a = "Dakar" },
        { cmd = "c13", q = "Care este capitala 'Qatarei' ?", a = "Doha" },
        { cmd = "c14", q = "Care este capitala 'Armeniei' ?", a = "Erevan" },
        { cmd = "c15", q = "Care este capitala 'Botswaniei' ?", a = "Gaborone" },
        { cmd = "c16", q = "Care este capitala 'Vietnamului' ?", a = "Hanoi" },
        { cmd = "c17", q = "Care este capitala 'Cubei' ?", a = "Havana" },
        { cmd = "c18", q = "Care este capitala 'Ucrainei' ?", a = "Kiev" },
        { cmd = "c19", q = "Care este capitala 'Sloveniei' ?", a = "Ljubljana" },
        { cmd = "c20", q = "Care este capitala 'Monacului' ?", a = "Monaco" },
    },
    chimie = {
        { cmd = "d1", q = "Care este formula chimica la 'Acid clorhidric' ?", a = "HCl" },
        { cmd = "d2", q = "Care este formula chimica la 'Acid azotic' ?", a = "HNO3" },
        { cmd = "d3", q = "Care este formula chimica la 'Acid carbonic' ?", a = "H2CO3" },
        { cmd = "d4", q = "Care este formula chimica la 'Oxid de sodiu' ?", a = "Na2O" },
        { cmd = "d5", q = "Care este formula chimica la 'Clorura de sodiu' ?", a = "NaCl" },
        { cmd = "d6", q = "Care este formula chimica la 'Clorura de magneziu' ?", a = "MgCl2" },
        { cmd = "d7", q = "Care este formula chimica la 'Sulfura de calciu' ?", a = "CaS" },
        { cmd = "d8", q = "Care este formula chimica la 'Azotat de potasiu' ?", a = "KNO3" },
        { cmd = "d9", q = "Care este formula chimica la 'Amoniac' ?", a = "NH3" },
        { cmd = "d10", q = "Care este formula chimica la 'Hidroxil' ?", a = "HO" },
        { cmd = "d11", q = "Care este formula chimica la 'Sulf' ?", a = "SO4" },
        { cmd = "d12", q = "Care este formula chimica la 'Carbonat' ?", a = "CO3" },
        { cmd = "d13", q = "Care este formula chimica la 'Oxid feroferic' ?", a = "Fe3O4" },
        { cmd = "d14", q = "Care este formula chimica la 'Hidroxid de sodiu' ?", a = "NaOH" },
        { cmd = "d15", q = "Care este formula chimica la 'Florura de calciu' ?", a = "CaF2" },
        { cmd = "d16", q = "Care este formula chimica la 'Solfura de zinc' ?", a = "ZnS" },
        { cmd = "d17", q = "Care este formula chimica la 'Disulfura de fier' ?", a = "FeS2" },
        { cmd = "d18", q = "Care este formula chimica la 'Peroxid de hidrogen' ?", a = "H2O2" },
        { cmd = "d19", q = "Care este formula chimica la 'Sulfura de mercur' ?", a = "HgS" },
        { cmd = "d20", q = "Care este formula chimica la 'Oxid de fier hidratat' ?", a = "FeO(OH)" },
    },
}

local INTV = {
    { cmd = "int1", say = "/l Vom incepe cu cateva intrebari personale. Cum te numesti, ce varsta ai si unde locuiesti?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int1{ffffff}." } },
    { cmd = "int2", say = "/l Ce studii urmezi in prezent?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int2{ffffff}." } },
    { cmd = "int3", say = "/l Cu ce doresti sa te ocupi pe viitor?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int3{ffffff}." } },
    { cmd = "int4", say = "/l Care este ultimul film sau serial vazut? Poti recomanda unul urmaritorilor?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int4{ffffff}." } },
    { cmd = "int5", say = "/l Esti microbist? Daca da, care este echipa ta favorita?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int5{ffffff}." } },
    { cmd = "int6", say = "/l Ai o relatie la momentul actual? Cum crezi ca va evolua pe viitor?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int6{ffffff}." } },
    { cmd = "int7", say = "/l Ce site-uri sau aplicatii preferi pentru a comunica cu prietenii?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int7{ffffff}." } },
    { cmd = "int8", say = "/l Acum vom trece la cateva intrebari legate de jocul nostru. Esti de acord?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int8{ffffff}." } },
    { cmd = "int9", say = "/l Ce level detii si in cate ore l-ai dobandit?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int9{ffffff}." } },
    { cmd = "int10", say = "/l Care este factiunea ta actuala? Ce parere ai despre aceasta?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int10{ffffff}." } },
    { cmd = "int11", say = "/l Care crezi ca este cea mai importanta factiune de pe server, dar cea mai dorita?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int11{ffffff}." } },
    { cmd = "int12", say = "/l Folosesti moduri pentru a imbunatati calitatea acestui joc? Daca da, ce moduri recomanzi jucatorilor?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int12{ffffff}." } },
    { cmd = "int13", say = "/l Care sunt prietenii cu care iti petreci majoritatea timpului pe server?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int13{ffffff}." } },
    { cmd = "int14", say = "/l Ce avere detii in acest moment?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int14{ffffff}." } },
    { cmd = "int15", say = "/l Care a fost primul tau vehicul si ce te-a determinat sa il cumperi?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int15{ffffff}." } },
    { cmd = "int16", say = "/l Pe viitor, ce functie ti-ai dori sa ai pe acest server?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int16{ffffff}." } },
    { cmd = "int17", say = "/l Cu permisiunea ta, vom trece la cateva intrebari si curiozitati ale publicului.", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int17{ffffff}.", "{ff6600}Daca raspunsul este 'DA' tastati [/int18], in caz contrar, tastati [/int20]{ffffff}." } },
    { cmd = "int18", say = "/l Ii puteti adresa intrebari invitatului meu printr-un mesaj catre ID-ul %d.", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat /int18{ffffff}.{ff6600} Pentru a prelungi sesiunea de intrebari -> [/int19].", "{00ffff}NewsBOT{ffffff}:{ff6600} Pentru a incheia sesiunea de intrebari tasteaza [/int20]{ffffff}." } },
    { cmd = "int19", say = "/l Sesiunea de intrebari continua. Puteti trimite intrebari prin comanda [/sms %d].", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int19{ffffff}." } },
    { cmd = "int20", say = "/l Ne apropiem de finalul acestui interviu. Doresti sa adresezi cateva cuvinte ascultatorilor?", chats = { "{00ffff}NewsBOT{ffffff}:{ff6600} Ai tastat comanda /int20{ffffff}.", "{00ffff}NewsBOT{ffffff}:{ff6600} Pentru a incheia interviul -> [/stopzi] sau [/stopnoapte] si apoi [/endlive]{ffffff}." } },
}

local RULES = {
    { cmd = "reg1", lines = { "Am sa iti prezint cateva reguli pentru interviu:", "Este interzis limbajul de tip messenger, skype (prescurtari, emoticoane). Puncte penalizare: 3/3", "Raspunsurile trebuie sa fie la subiect, nu bateti campii! Puncte penalizare: 1/3" } },
    { cmd = "reg2", lines = { "Anunta-ma daca doresti sa scrii 2 randuri si foloseste [...] corespunzator. Puncte penalizare: 0.5/3", "Daca interviul este in grup, respectati ordinea. Puncte penalizare: 0.5/3", "Nu raspunde la telefon in timpul live-ului. Puncte penalizare: 0.5/3" } },
    { cmd = "reg3", lines = { "Este interzisa 'atacarea' (verbala) unui jucator sau a unei factiuni pe live. Puncte penalizare: 3/3", "Nu ai voie sa folositi limbaj obscen sau cu caracter jignitor. Puncte penalizare: 3/3", "Pe live trebuie sa scrii cat mai corect gramatical. Puncte penalizare: 0.5/3" } },
    { cmd = "reg4", lines = { "Foloseste semnele de punctuatie corespunzator si nu abuza de ele. Puncte penalizare: 0.5/3", "Nu sta AFK (ESC) in exces. Puncte penalizare: 0.5/3", "Propozitia incepe cu majuscula si se incheie cu un punct (.) sau semnul exclamarii (!). Puncte penalizare 0.5/3" } },
}

local HELP = {
    ro = {
        { title = "COMENZI ANUNTURI GRATUITE", rows = {
            { "/agask", "Intrebi pe /f cine doreste sa participe la sesiunea de anunturi gratuite." },
            { "/aglist", "Salvezi ID-urile participantilor pentru AG (ID-ul tau se salveaza automat)." },
            { "/agf", "Anunti startul Anunturilor Gratuite pe chat-ul [/f]." },
            { "/agverify  /agclear", "Vezi / stergi ID-urile salvate pentru AG." },
            { "/startn", "Anunti startul Anunturilor Gratuite pe chat-ul [/news]." },
            { "/continuare", "Anunti continuarea Anunturilor Gratuite pe chat-ul [/news]." },
            { "/stopf", "Anunti sfarsitul Anunturilor Gratuite pe chat-ul [/f]." },
            { "/stopn", "Anunti sfarsitul Anunturilor Gratuite pe chat-ul [/news]." },
            { "/nag", "Trimiti anuntul jucatorului pe [/news]." },
            { "EXEMPLU:", "/nag [id] vinde ziare, <-> allecsei vinde ziare, [/sms id]." },
        } },
        { title = "COMENZI RESTUL ANUNTURILOR", rows = {
            { "/promovari", "Lista de anunturi pentru promovarea factiunii (se publica pe [/news])." },
            { "/recrutari", "Lista de anunturi de recrutare pentru factiuni (se publica pe [/news])." },
            { "/aiuri", "Lista de anunturi roleplay (se publica pe [/news])." },
        } },
        { title = "COMENZI ANUNTURI PACHET", rows = {
            { "/setnews", "Setezi anuntul pentru pachet." },
            { "/shownews", "Afisezi pachetul setat in chat." },
            { "/givenews", "Publici pachetul pe [/news] (porneste timerul)." },
        } },
        { title = "COMENZI PRESCURTATE", rows = {
            { "/shc", "comenzi prescurtate!" },
            { "/ziare", "vinzi ziare automat!" },
        } },
        { title = "ALTE COMENZI", rows = {
            { "/nr", "Deschide / inchide meniul News Reporters Helper." },
            { "/nrtimer", "Opresti timerul de 3 minute dintre doua anunturi (si timerul ultimului anunt)." },
            { "/li", "Spui pe /f cand a fost publicat ultimul anunt si de la cine." },
            { "/lio", "Pornesti / opresti timerul 'ultimul anunt publicat' de pe ecran." },
            { "/reloadnr", "Reincarci scriptul." },
            { "/nrhelp", "Deschide meniul pe tab-ul Acasa." },
            { "/cocmd  /shc  /updates", "Deschid paginile de ajutor din meniu." },
        } },
    },
    en = {
        { title = "FREE ANNOUNCEMENT COMMANDS", rows = {
            { "/agask", "You ask on /f who wants to participate at the Free Announcements Session." },
            { "/aglist", "Save ID of participants (Your ID is added automaticaly)." },
            { "/agf", "You give an example of Free Announcements beginning on [/f] to see if the members' IDs are correct." },
            { "/agverify  /agclear", "Show / delete the saved IDs of the Free Announcements list." },
            { "/startn", "You announce the beggining of the Free Announcements session on [/news]." },
            { "/continuare", "You announce that the Free Announcements session continues on [/news]." },
            { "/stopf", "You give an example of Free Announcements ending on [/f] to inform the members to stop sending [/news]." },
            { "/stopn", "You announce the ending of the Free Announcements session on [/news]." },
            { "/nag", "Give an announcement for the player on [/news] with the announcement he wants." },
            { "EXAMPLE:", "/nag [id] sell papers, <-> allecsei sell papers, [/sms id]." },
        } },
        { title = "OTHER ANNOUNCEMENT COMMANDS", rows = {
            { "/promovari", "List of promotion announcements (published on [/news])." },
            { "/recrutari", "List of faction recruitment announcements (published on [/news])." },
            { "/aiuri", "List of roleplay announcements (published on [/news])." },
        } },
        { title = "PACKAGE ANNOUNCEMENT COMMANDS", rows = {
            { "/setnews", "Set the package announcement." },
            { "/shownews", "Show the saved package in chat." },
            { "/givenews", "Publish the package on [/news] (starts the timer)." },
        } },
        { title = "SHORTCUT COMMANDS", rows = {
            { "/shc", "abbreviated commands!" },
            { "/ziare", "automat sell papers!" },
        } },
        { title = "OTHER COMMANDS", rows = {
            { "/nr", "Open / close the News Reporters Helper menu." },
            { "/nrtimer", "Stop the 3 minute timer between two announcements (and the last ad timer)." },
            { "/li", "Tell on /f when the last ad was published and by whom." },
            { "/lio", "Turn the 'last published ad' on-screen timer on / off." },
            { "/reloadnr", "Reload the script." },
            { "/nrhelp", "Open the menu on the Home tab." },
            { "/cocmd  /shc  /updates", "Open the help pages of the menu." },
        } },
    },
    co = {
        { title = "COMENZI PENTRU LIVE", rows = {
            { "/int1 & /int20", "Intrebarile numerotate pentru live!" },
            { "/stopzi & /stopnoapte", "Sfarsit la live cu buna seara / ziua!" },
            { "/zi & /noapte", "Dai start la live cu buna seara / ziua!" },
            { "/lsgr", "Anunti ca s-a incheiat live-ul din cauza greselilor!" },
        } },
        { title = "COMENZI PENTRU CONCURSURI", rows = {
            { "/concurs (tema)", "1. Primul pas pentru a incepe un concurs!" },
            { "/participanti", "2. Creezi lista cu participanti care participa la concurs!" },
            { "/revenire", "3. [ATENTIE]. Dai comanda cand esti cu participantii alaturi, nu o dai instant." },
            { "/reguli", "Anunti regulile pentru concurs!" },
            { "/castigator", "Anunti castigatorul acestui concurs!" },
            { "/castigatorn", "Anunti castigatorul acestui concurs pe timp de noapte!" },
            { "/part3", "Anunti concursul cu 3 participanti!" },
        } },
        { title = "COMENZI PRESCURTATE - CONCURS", rows = {
            { "/a1 & /a20", "Intrebari cu masini pentru concurs!" },
            { "/c1 & /c20", "Intrebari cu capitale pentru concurs!" },
            { "/d1 & /d20", "Intrebari cu formule chimice pentru concurs!" },
            { "/cn & /an", "/cn - intrebi o capitala | /an - intrebi o marca la dorinta!" },
        } },
    },
    shc = {
        { title = "COMENZI PRESCURTATE", rows = {
            { "/sal", "saluti pe chaturile setate de tine in \"NRHelper.ini\"" },
            { "/sc", "/spawnchange." },
            { "/sb", "/safebox" },
            { "/throw(/th) <G/K/D/M>", "<Guns/Keys/Drugs/Materials>" },
            { "/sj", "/switchjob" },
            { "/kp", "/killcp" },
            { "/bk | /cb", "/bunker | /cancel bunker" },
            { "/ha", "/heal" },
            { "/gj", "/getjob" },
            { "/wk", "/work" },
            { "/en", "/engine" },
            { "/dt", "/duty" },
            { "/sk", "/skins" },
            { "/cf", "/cancel find" },
            { "/rev", "/requestevent" },
            { "/ev", "/event" },
            { "/cev", "/cancel requestevent" },
            { "/lm | /lpb", "/leavemission | /leavepaintball" },
            { "/not", "/notifications" },
            { "/service(/sv) <Ta/Med/Mec/L/Tow>", "<Taxi/Medic/Mechanic/Towtruck>" },
            { "/csv <Ta/Med/Mec/L/Tow>", "/cancel <Taxi/Medic/Mechanic/Towtruck>" },
            { "/svc", "/servicecalls" },
            { "/acf <id>", "/accept free id" },
            { "/acr <id>", "/accept rob id" },
            { "/acm <id>", "/accept repair id | /accept refill id" },
            { "/ej <id>", "/eject id" },
            { "/rr | /mec <id>", "/repair & /refill | /repair <ID> 1, /refill <ID> 1" },
            { "/rr <id> <price>", "/repair <ID> <price>, /refill <ID> <price>" },
            { "/bg", "/buygun la armele setate de tine in \"NRHelper.ini\" folosind [/setbg]" },
            { "/setbg", "iti setezi armele dorite la folosirea comenzii [/bg]" },
        } },
    },
    upd = {
        { title = "Next Updates: / Info Regulamente", rows = {
            { "allecsei e cel mai smeker :P", "" },
        } },
    },
}
-- =====================================================================
--  STARE + UTILITARE
-- =====================================================================
local TAB = { home = 1, ads = 2, ag = 3, pachet = 4, live = 5, concurs = 6, sc = 7, help = 8, set = 9 }

local S = {
    win        = new.bool(false),
    tab        = TAB.home,
    timer      = -1,          -- secunde ramase (-1 = inactiv)
    timerTotal = TIMER_SECONDS,   -- durata totala a timerului curent (180 = tu, 60 = coleg)
    timerSrc   = 'me',        -- 'me' / 'coleg'
    bindWait   = nil,         -- 'ziare' / 'rr' cand asteptam o tasta noua
    bindSkip   = false,
    timerNext  = 0,
    adsTab     = 1,
    adSel      = { 1, 1, 1 },
    helpLang   = 'ro',
    helpPage   = 1,
    scTab      = 1,
    quizTab    = 1,
    focusPachet = false,
    ids        = nil,         -- ID-urile salvate cu /aglist
    lastAt     = nil,         -- os.clock() la ultimul anunt NR vazut in chat
    lastNick   = '',
    moveTimer  = false,       -- mod mutare timer cu mouse-ul
    editQ      = nil,         -- indexul intrebarii de interviu aflata in editare
    editQuiz   = nil,         -- comanda intrebarii de concurs aflata in editare
}

-- culorile mesajelor din chat
local CH = {
    brand = '{A78BFA}', hi = '{38BDF8}', text = '{E5E7EB}', dim = '{94A3B8}',
    ok = '{34D399}', warn = '{FBBF24}', err = '{FB7185}',
}
-- culorile vechi din mesaje -> culorile noi
local CH_MAP = {
    ffffff = CH.text, ffffcc = CH.text, ['66ff99'] = CH.hi, ['9fff80'] = CH.hi, ['00ffff'] = CH.hi,
    ['00ff00'] = CH.ok, ff0000 = CH.err, ff0800 = CH.warn, ff6600 = CH.text,
    c2a2da = CH.brand, b8dbff = CH.text,
}
-- inceputul vechi al mesajului -> eticheta noua { model, eticheta, culoare }
local CH_TAGS = {
    { '^%(NR Timer%) INFO: ',     'TIMER', CH.ok },
    { '^%(NRHelper INFO%) Eroare: ', 'EROARE', CH.err },
    { '^%(NRHelper INFO%) ',      'INFO',  CH.hi },
    { '^%(NR ?Helper%) ',         'INFO',  CH.hi },
    { '^NewsBOT: ',               'BOT',   CH.brand },
    { '^USAGE: ',                 'FOLOSIRE', CH.warn },
    { '^Syntax: ',                'FOLOSIRE', CH.warn },
    { '^Eroare: ',                'EROARE', CH.err },
    { '^INFO: ',                  'INFO',  CH.hi },
    { '^Shortcuts: ',             'SCURTATURI', CH.ok },
}

-- sterge primele n caractere vizibile, sarind peste codurile de culoare
local function dropVisible(s, n)
    local i = 1
    while n > 0 and i <= #s do
        local code = s:match('^{%x%x%x%x%x%x}', i)
        if code then i = i + 8 else i, n = i + 1, n - 1 end
    end
    return (s:sub(i):gsub('^{%x%x%x%x%x%x}%s*', ''))
end

local function msg(text)
    local plain = text:gsub('{%x%x%x%x%x%x}', '')
    local label, col = nil, CH.brand
    for _, t in ipairs(CH_TAGS) do
        local a, b = plain:find(t[1])
        if a then
            label, col = t[2], t[3]
            text = dropVisible(text, b)
            break
        end
    end
    text = text:gsub('{(%x%x%x%x%x%x)}', function(h) return CH_MAP[h:lower()] end)
    local out = CH.brand .. 'NR ' .. CH.dim .. '>> '
    if label then out = out .. col .. label .. CH.dim .. ' | ' end
    out = out .. CH.text .. text
    -- chat-ul taie liniile lungi: le impartim la spatiu si pastram culoarea
    while #out > 143 do
        local head = out:sub(1, 140)
        local cut = head:match('^.*() ') or 141
        if cut < 40 then cut = 141 end
        local first = out:sub(1, cut - 1):gsub('{%x*$', '')
        local last = CH.text
        for code in first:gmatch('{%x%x%x%x%x%x}') do last = code end
        sampAddChatMessage(first, -1)
        out = last .. (out:sub(#first + 1):gsub('^ +', ''))
    end
    sampAddChatMessage(out, -1)
end

local function myId()
    local ok, id = sampGetPlayerIdByCharHandle(PLAYER_PED)
    if ok then return id end
    return -1
end

local function myNick()
    local id = myId()
    if id >= 0 then return sampGetPlayerNickname(id) end
    return 'Reporter'
end

-- nickname-ul unui ID (doar daca jucatorul e conectat), altfel nil
local function nickOf(id)
    id = tonumber(id)
    if not id or id < 0 or id > 999 then return nil end
    if id == myId() or sampIsPlayerConnected(id) then
        return sampGetPlayerNickname(id)
    end
    return nil
end

-- ---------------------------------------------------------------------
--  Coada de mesaje (inlocuieste `say` + `wait` din CLEO)
--  element: "text"  sau  { t = "text", wait = ms_inainte_de_trimitere }
-- ---------------------------------------------------------------------
local outbox, nextAt = {}, 0

local function enqueue(list)
    local wasEmpty = (#outbox == 0)
    for _, it in ipairs(list) do
        if type(it) == 'string' then it = { t = it } end
        outbox[#outbox + 1] = it
    end
    if wasEmpty and outbox[1] then
        nextAt = math.max(nextAt, os.clock() + (outbox[1].wait or 0) / 1000)
    end
end

local function say(text)
    enqueue({ text })
end

local function pumpOutbox()
    if #outbox > 0 and os.clock() >= nextAt then
        local it = table.remove(outbox, 1)
        sampSendChat(it.t)
        local nx = outbox[1]
        nextAt = os.clock() + ((nx and nx.wait) or cfg.line_delay[0]) / 1000
    end
end

-- ---------------------------------------------------------------------
--  Timer (3 minute intre doua anunturi /news)
-- ---------------------------------------------------------------------
local function timerText(t)
    local m, s = math.floor(t / 60), t % 60
    if m > 0 then return string.format('%dm:%02ds', m, s) end
    return string.format('%02ds', s)
end

local function startTimer()
    S.timer = TIMER_SECONDS
    S.timerTotal = TIMER_SECONDS
    S.timerSrc = 'me'
    S.timerNext = os.clock() + 1
end

-- un coleg a publicat un news -> blocam publicarea 1 minut (nu scurtam un timer mai lung deja pornit)
local function startColleagueTimer()
    if S.timer < COLLEAGUE_SECONDS then
        S.timer = COLLEAGUE_SECONDS
        S.timerTotal = COLLEAGUE_SECONDS
        S.timerSrc = 'coleg'
        S.timerNext = os.clock() + 1
    end
end

-- timerul 'ultimul anunt publicat' (din ESHelper): creste pana la 20 minute
local LAST_MAX = 1200

local function lastElapsed()
    if not S.lastAt then return nil end
    return math.floor(os.clock() - S.lastAt)
end

local function lastActive()
    local e = lastElapsed()
    return e ~= nil and e < LAST_MAX
end

local function lastClock()
    local e = lastElapsed() or 0
    return string.format('%02dm:%02ds', math.floor(e / 60), e % 60)
end

local function tickTimer()
    if S.lastAt and not lastActive() then S.lastAt = nil end
    if S.timer > -1 and os.clock() >= S.timerNext then
        S.timerNext = os.clock() + 1
        S.timer = S.timer - 1
        if S.timer <= 0 then
            S.timer = -1
            msg('({66ff99}NR Timer{FFFFFF}) {66ff99}INFO: {FFFFFF}Now, you can publish a new news if you want.')
        end
    end
end

-- =====================================================================
--  UPDATE de pe GitHub  (Ajutor -> Updates)
--  - la pornire (si din 30 in 30 min) descarca NRHelper.lua de pe GitHub intr-un fisier temporar
--  - citeste variabila VERSION de la inceputul fisierului descarcat; daca e mai mare decat cea instalata -> apare butonul Update
--  - butonul Update inlocuieste scriptul (cu backup .bak) si il reincarca
--  Link-ul se poate schimba si din NRHelper.ini:  [Update]  Url=https://raw.githubusercontent.com/...
-- =====================================================================
local UPDATE_USER     = 'allecsei'
local UPDATE_REPO     = 'NRHelper'
local UPDATE_BRANCH   = 'main'
local UPDATE_FILE     = 'NRHelper.lua'
local UPDATE_INTERVAL = 1800   -- secunde intre verificarile automate

local okml, mlib = pcall(require, 'moonloader')
local dlstatus = okml and mlib.download_status or nil

local U = { state = 'idle', remote = nil, err = nil, checkedAt = nil, done = false,
            startedAt = 0, manual = false, notified = nil, nextAuto = nil }

local function updateUrl()
    local u = trim(iniGet('Update', 'Url', ''))
    if u ~= '' then return u end
    return string.format('https://raw.githubusercontent.com/%s/%s/%s/%s', UPDATE_USER, UPDATE_REPO, UPDATE_BRANCH, UPDATE_FILE)
end

local function updateTmp()
    local dir = INI_PATH:match('^(.*)[\\/][^\\/]+$') or '.'
    return dir .. '\\NRHelper_update.tmp'
end

local function readAll(path)
    local f = io.open(path, 'rb')
    if not f then return nil end
    local d = f:read('*a')
    f:close()
    return d
end

local function remoteVersion(src)
    return src and src:match("local%s+VERSION%s*=%s*['\"]([^'\"]+)['\"]")
end

local function validScript(src)
    return src and #src > 5000 and src:find("script_name('NRHelper')", 1, true) and src:find('function main()', 1, true)
        and remoteVersion(src) ~= nil
end

-- compara versiuni gen 1.0a < 1.0b < 1.1 < 2.0  (-1 / 0 / 1)
local function verCmp(a, b)
    local function parts(v)
        local t = {}
        for n, l in tostring(v):gmatch('(%d+)(%a*)') do t[#t + 1] = { tonumber(n), l:lower() } end
        return t
    end
    local pa, pb = parts(a), parts(b)
    for i = 1, math.max(#pa, #pb) do
        local x, y = pa[i] or { 0, '' }, pb[i] or { 0, '' }
        if x[1] ~= y[1] then return x[1] < y[1] and -1 or 1 end
        if x[2] ~= y[2] then return x[2] < y[2] and -1 or 1 end
    end
    return 0
end

local function checkUpdate(manual)
    if U.state == 'checking' or U.state == 'applied' then return end
    if not dlstatus or type(downloadUrlToFile) ~= 'function' then
        U.state, U.err = 'error', 'MoonLoader-ul tau nu are downloadUrlToFile (versiune prea veche).'
        return
    end
    local tmp = updateTmp()
    pcall(os.remove, tmp)
    U.state, U.err, U.done, U.manual = 'checking', nil, false, manual and true or false
    U.startedAt = os.clock()
    local ok, e = pcall(downloadUrlToFile, updateUrl() .. '?t=' .. os.time(), tmp, function(id, status)
        if status == dlstatus.STATUS_ENDDOWNLOADDATA then U.done = true end
    end)
    if not ok then U.state, U.err = 'error', tostring(e) end
end

local function processCheck()
    U.done = false
    U.checkedAt = os.date('%H:%M')
    local src = readAll(updateTmp())
    if not validScript(src) then
        pcall(os.remove, updateTmp())
        U.state, U.err = 'error', 'Nu am putut citi versiunea de pe GitHub (link gresit, repo privat sau fisier invalid).'
        return
    end
    local rv = remoteVersion(src)
    if verCmp(VERSION, rv) < 0 then
        U.state, U.remote = 'available', rv
        if not U.manual and U.notified ~= rv then
            U.notified = rv
            msg('({66ff99}NR Helper{FFFFFF}) A aparut versiunea noua {C2A2DA}v' .. rv .. '{FFFFFF}! Scrie {66ff99}/updates{FFFFFF} si apasa Update.')
        end
    else
        pcall(os.remove, updateTmp())
        U.state, U.remote = 'uptodate', rv
    end
end

local function applyUpdate()
    if U.state ~= 'available' then return end
    local new = readAll(updateTmp())
    if not validScript(new) then
        U.state, U.err = 'error', 'Fisierul descarcat nu mai exista sau e invalid. Apasa "Verifica acum".'
        return
    end
    local path = thisScript().path
    local cur = readAll(path)
    if cur then
        local fb = io.open(path .. '.bak', 'wb')
        if fb then fb:write(cur) fb:close() end
    end
    local fo = io.open(path, 'wb')
    if not fo then
        U.state, U.err = 'error', 'Nu pot scrie in ' .. path
        return
    end
    fo:write(new)
    fo:close()
    pcall(os.remove, updateTmp())
    U.state = 'applied'
    msg('({66ff99}NR Helper{FFFFFF}) Actualizat la {C2A2DA}v' .. tostring(U.remote) .. '{FFFFFF}. Se reincarca scriptul...')
    lua_thread.create(function()
        wait(600)
        thisScript():reload()
    end)
end

local function tickUpdate()
    local now = os.clock()
    if U.state == 'checking' then
        if U.done then
            processCheck()
        elseif now - U.startedAt > 25 then
            U.state, U.err = 'error', 'Timeout - nu am putut contacta GitHub.'
        end
        return
    end
    if U.nextAuto and now >= U.nextAuto and U.state ~= 'applied' then
        U.nextAuto = now + UPDATE_INTERVAL
        if U.state ~= 'available' then checkUpdate(false) end
    end
end

-- =====================================================================
--  COMENZI  (aceleasi nume ca in CLEO)
-- =====================================================================
local CMD = {}

local function usage(t) msg('{FF0000}USAGE: {FFFFFF}' .. t) end
local function bot(text, hex) msg('{' .. (hex or '00ffff') .. '}NewsBOT{ffffff}:{ff6600} ' .. text .. '{ffffff}.') end
local function info(text) msg('({ff0000}NRHelper INFO{FFFFFF}) ' .. text) end

-- ---------------------------------------------------------------------
--  Ajutor / meniu
-- ---------------------------------------------------------------------
local function openHelp(page)
    S.tab = TAB.help
    S.helpPage = page
    S.win[0] = true
end

CMD.nrhelp  = function() S.tab = TAB.home; S.win[0] = true end
CMD.cocmd   = function() openHelp(2) end
CMD.shc     = function() openHelp(3) end
CMD.updates = function()
    openHelp(4)
    if U.state == 'idle' or U.state == 'error' then checkUpdate(true) end
end
CMD.nr      = function() S.win[0] = not S.win[0] end

CMD.reloadnr = function()
    lua_thread.create(function()
        wait(0)
        thisScript():reload()
    end)
end

-- ---------------------------------------------------------------------
--  Scurtaturi simple
-- ---------------------------------------------------------------------
local ALIAS = {
    sc = '/spawnchange', sb = '/safebox', sj = '/switchjob', kp = '/killcp', cf = '/cancel find',
    svc = '/servicecalls', rev = '/requestevent', ev = '/event', cev = '/cancel requestevent',
    lm = '/leavemission', lpb = '/leavepaintball', ['not'] = '/notifications',
    bk = '/bunker', cb = '/cancel bunker', ha = '/heal', gj = '/getjob', wk = '/work',
    en = '/engine', dt = '/duty', sk = '/skins',
}
for k, v in pairs(ALIAS) do
    CMD[k] = function() say(v) end
end

local function argId(a)
    return tonumber((tostring(a or ''):match('^%s*(%d+)')))
end

CMD.ej = function(a)
    local id = argId(a)
    if id then say('/eject ' .. id) else msg('{B8DBFF}Syntax: /ej <ID>') end
end
CMD.acf = function(a)
    local id = argId(a)
    if id then say('/accept free ' .. id) else msg('{B8DBFF}Syntax: /acf <ID>') end
end
CMD.acr = function(a)
    local id = argId(a)
    if id then say('/accept rob ' .. id) else msg('{B8DBFF}Syntax: /acr <ID>') end
end
CMD.acm = function(a)
    local id = argId(a)
    if id then
        say('/accept refill ' .. id)
        say('/accept repair ' .. id)
    else
        msg('{B8DBFF}Syntax: /acm <ID>')
    end
end

CMD.rr = function(a)
    a = tostring(a or '')
    local id, price = a:match('^%s*(%d+)%s+(%d+)')
    if id then
        say('/repair ' .. id .. ' ' .. price)
        say('/refill ' .. id .. ' ' .. price)
        return
    end
    id = a:match('^%s*(%d+)')
    if id then
        say('/repair ' .. id .. ' 1')
        say('/refill ' .. id .. ' 1')
    else
        say('/repair')
        say('/refill')
    end
end

-- /throw  (/th)
local THROW = { g = 'Guns', k = 'Keys', d = 'Drugs', m = 'Materials' }
local function throwCmd(a)
    local c = tostring(a or ''):match('^%s*(%a)')
    local what = c and THROW[c:lower()]
    if what then
        say('/throw ' .. what)
    else
        msg('{B8DBFF}Syntax: /throw(/th) <thing>')
        msg('{B8DBFF}Available things to throw: Guns(G), Keys(K), Drugs(D), Materials(M)')
    end
end
CMD.th = throwCmd
CMD.throw = throwCmd

-- /sv  si  /csv   (acelasi mod de potrivire ca in CLEO: ordinea tx, ta, med, mec, l, tow)
local SERVICE_MAP = {
    { 'tx', 'taxi' }, { 'ta', 'taxi' }, { 'med', 'medic' }, { 'mec', 'mechanic' },
    { 'l', 'lawyer' }, { 'tow', 'towtruck' },
}
local function serviceCmd(prefix, syntax)
    return function(a)
        a = tostring(a or ''):lower()
        if a:match('%S') then
            for _, p in ipairs(SERVICE_MAP) do
                if a:find(p[1], 1, true) then
                    say(prefix .. p[2])
                    return
                end
            end
        end
        msg(syntax)
    end
end
CMD.sv  = serviceCmd('/service ', '{B8DBFF}Syntax: /service(/sv) <Taxi(Tx)/Medic(Med)/Mechanic(Mec)/Lawyer(L)/Towtruck(Tow)>')
CMD.csv = serviceCmd('/cancel ',  '{B8DBFF}Syntax: /csv <Taxi(Tx)/Medic(Med)/Mechanic(Mec)/Lawyer(L)/Towtruck(Tow)>')

-- ---------------------------------------------------------------------
--  /setbg  /bg  /sal  /ziare
-- ---------------------------------------------------------------------
local function setAmmo(w, n)
    iniSet('BuyGun', w.key, n)
    ammo[w.key][0] = n
end

CMD.setbg = function(a)
    local function syntax()
        msg('{B8DBFF}Syntax: /setbg <Weapon> <Ammo>')
        msg('{B8DBFF}Weapons: SDPistol | Deagle | Shotgun | MP5 | AK47 | M4 | Rifle')
    end
    local name, n = tostring(a or ''):match('^%s*(%S+)%s+(%-?%d+)')
    local w = name and WEAPON_BY_NAME[name:lower()]
    if not w then syntax() return end
    n = tonumber(n)
    if n >= 1000 then
        msg('{FFFFCC}Eroare: Nu poti cumpara arme cu mai mult de 999 gloante.')
    elseif n == 0 then
        setAmmo(w, 0)
        msg('{9fff80}Shortcuts{FFFFFF}: La folosirea comenzii [/bg] nu o sa cumperi ' .. w.key .. '.')
    elseif n >= 1 then
        setAmmo(w, n)
        msg(string.format('{9fff80}Shortcuts{FFFFFF}: La folosirea comenzii [/bg] o sa cumperi %s cu %d gloante.', w.key, n))
    else
        msg('{FFFFCC}Eroare: Nu poti cumpara arme cu mai putin de 1 glont.')
    end
end

CMD.bg = function()
    local list = {}
    for _, w in ipairs(WEAPONS) do
        local n = iniInt('BuyGun', w.key, 0)
        if n > 0 then
            list[#list + 1] = { t = string.format('/buygun %s %d', w.cmd, n), wait = w.wait }
        end
    end
    enqueue(list)
end

CMD.sal = function()
    local list = {}
    for i = 1, 6 do
        local t = iniGet('SALUT', 'Chat' .. i, '')
        if trim(t) ~= '' then
            list[#list + 1] = { t = t, wait = (#list == 0) and 0 or (SAL_WAITS[i - 1] or 850) }
        end
    end
    enqueue(list)
end

CMD.ziare = function()
    local me = myId()
    local px, py, pz = getCharCoordinates(PLAYER_PED)
    local list = {}
    for id = 0, 999 do
        if id ~= me and sampIsPlayerConnected(id) then
            local ok, ped = sampGetCharHandleBySampPlayerId(id)
            if ok and doesCharExist(ped) then
                local x, y, z = getCharCoordinates(ped)
                local d = getDistanceBetweenCoords3d(px, py, pz, x, y, z)
                -- se sar jucatorii cu culoarea 0xAA3333 (ca in CLEO: -5622989)
                if d <= cfg.deliver_dist[0] and bit.band(sampGetPlayerColor(id), 0xFFFFFF) ~= 0xAA3333 then
                    list[#list + 1] = string.format('/deliver %d %d', id, cfg.deliver_price[0])
                end
            end
        end
    end
    if #list == 0 then
        msg(string.format('({66ff99}NR Helper{FFFFFF}) Niciun jucator eligibil in raza de %d m.', cfg.deliver_dist[0]))
    else
        enqueue(list)
    end
end

-- ---------------------------------------------------------------------
--  Anunturi gratuite (AG)
-- ---------------------------------------------------------------------
local function idsString()
    local list = S.ids or { myId() }
    local parts = {}
    for _, id in ipairs(list) do parts[#parts + 1] = '[/sms ' .. id .. ']' end
    return table.concat(parts, ', ')
end

CMD.agask = function()
    say('/f Cine doreste sa participe la aceasta sesiune de anunturi gratuite, [/f <id>]!')
    msg('{ff0000}INFO: {ffffff}Foloseste comanda [{ff0000}/aglist{ffffff}] pentru a salva ID-urile participantilor.')
end

CMD.aglist = function(a)
    local list = { myId() }
    for n in tostring(a or ''):gmatch('%d+') do
        if #list < 5 then list[#list + 1] = tonumber(n) end
    end
    S.ids = list
    info('ID-urile salvate sunt (' .. table.concat(list, ', ') .. ').')
end

CMD.agverify = function()
    if not S.ids then
        info('{FF0000}Eroare{FFFFFF}: Nu exista niciun ID salvat in lista de A.G.')
        return
    end
    info('ID-urile salvate in lista de A.G sunt: ' .. table.concat(S.ids, ', ') .. '.')
end

CMD.agclear = function()
    if not S.ids then
        info('{FF0000}Eroare{FFFFFF}: Nu exista niciun ID salvat in lista de A.G.')
        return
    end
    S.ids = nil
    info('ID-urile din lista de A.G au fost sterse cu succes.')
end

CMD.agf = function()
    say('/f Salut tuturor! Au inceput anunturile gratuite alaturi de gazda dumneavoastra ' .. myNick() .. '!')
    say('/f Cei ce doresc o pot face usor prin ' .. idsString() .. '.')
end

CMD.startn = function()
    say('/news Salut tuturor! Au inceput anunturile gratuite alaturi de gazda dumneavoastra ' .. myNick() .. '!')
    say('/news Cei ce doresc o pot face usor prin ' .. idsString() .. '.')
end

CMD.continuare = function()
    say('/news Anunturi gratuite continua, ' .. idsString() .. '.')
end

CMD.stopf = function()
    say('/f ATENTIE! - Stop Anunturi gratuite!')
end

CMD.stopn = function()
    say('/news Aceasta sesiune de anunturi gratuite alaturi de gazda dumneavoastra ' .. myNick() .. ' [...]')
    say('/news [...] se sfarseste acum. Factiunea News Reporters va multumeste pentru atentia acordata.')
end

CMD.nag = function(a)
    local id, text = tostring(a or ''):match('^%s*(%d+)%s+(.-)%s*$')
    if not id or text == '' then
        info('Comanda nu este completa.')
        return
    end
    id = tonumber(id)
    local nick = nickOf(id)
    if not nick then
        info('Jucatorul nu este conectat.')
        return
    end
    local news = string.format('%s %s, [/sms %d].', nick, text, id)
    local len = #news
    if len > 109 or len < 24 then
        info(string.format('Anuntul are %d caractere. (Limita 24-109 caractere)', len))
        return
    end
    print(news)
    print(len .. ' caractere')
    print('----------------------')
    say('/news ' .. news)
end

-- ---------------------------------------------------------------------
--  Pachet de anunturi
-- ---------------------------------------------------------------------
CMD.setnews = function()
    S.tab = TAB.pachet
    S.focusPachet = true
    S.win[0] = true
end

CMD.shownews = function()
    local p = iniGet('Pachet', 'Pachet', 'None')
    if isNone(p) then
        msg('{C2A2DA}Nu ai nici un anunt setat.')
    else
        msg('{C2A2DA}Pachetul tau: {FFFFFF}' .. p)
    end
end

CMD.givenews = function()
    if S.timer == -1 then
        local p = iniGet('Pachet', 'Pachet', 'None')
        if isNone(p) then
            msg('{C2A2DA}Nu ai setat nici un pachet!')
        else
            say('/news ' .. p)
            startTimer()
            msg('Tasteaza [/nrtimer] pentru a opri timerul.')
        end
    else
        msg('Eroare: Nu poti posta un nou pachet cand timerul este PORNIT. Foloseste [/nrtimer] pentru a-l opri.')
    end
end

CMD.nrtimer = function()
    local did = false
    if S.timer >= 0 then
        S.timer = -1
        did = true
        msg('({66ff99}NR Timer{FFFFFF}) {66ff99}INFO: {FFFFFF}Now, you can publish a new news if you want.')
    end
    if S.lastAt then
        S.lastAt = nil
        did = true
        msg('({66ff99}NR Timer{FFFFFF}) {66ff99}INFO: {FFFFFF}Timerul pentru ultimul anunt publicat a fost oprit.')
    end
    if not did then msg('Nu ai un timer activ') end
end

-- /li  - anunti pe /f cand a fost publicat ultimul anunt si de cine
CMD.li = function()
    if not cfg.last_ad[0] then
        info('{FF0000}Eroare{FFFFFF}: Activeaza mai intai optiunea pentru ultimul anunt publicat (/lio).')
        return
    end
    if lastActive() then
        say('/f Ultimul anunt a fost publicat acum ' .. lastClock() .. ' de la ' .. S.lastNick .. '!')
    else
        say('/f Nu exista niciun anunt publicat recent in momentul asta. Este liber la dat anunt!')
    end
end

-- /lio - porneste / opreste timerul 'ultimul anunt publicat'
CMD.lio = function()
    cfg.last_ad[0] = not cfg.last_ad[0]
    if cfg.last_ad[0] then
        info('Timerul pentru ultimul anunt publicat a fost {00FF00}activat{FFFFFF} si va putea fi afisat pe ecran.')
    else
        S.lastAt = nil
        info('Timerul pentru ultimul anunt publicat a fost {FF0000}dezactivat{FFFFFF} si nu va mai fi afisat pe ecran.')
    end
    saveCfg()
end

-- ---------------------------------------------------------------------
--  Liste de anunturi (recrutari / promovari / aiuri)
-- ---------------------------------------------------------------------
local function timerBusyMsg()
    msg('({66ff99}NR Helper{FFFFFF}) {FFFFFF}News Timer is now active, looks in right bottom corner.')
    msg('({66ff99}NR Helper{FFFFFF}) {FFFFFF}IF you want to stop it, type [{66ff99}/nrtimer{FFFFFF}].')
end

local function openAds(idx)
    if S.timer == -1 then
        S.tab = TAB.ads
        S.adsTab = idx
        S.win[0] = true
        local c = (idx == 1) and 'C2A2DA' or '66ff99'
        msg("({66ff99}NR Helper{FFFFFF}) Odata ce apesi pe butonul '{" .. c .. "}NEWS{FFFFFF}' ...")
        msg('({66ff99}NR Helper{FFFFFF}) ... se publica pe chatul [/news]!')
    else
        timerBusyMsg()
    end
end

CMD.recrutari = function() openAds(1) end
CMD.promovari = function() openAds(2) end
CMD.aiuri     = function() openAds(3) end

-- publica un anunt din lista (butonul "NEWS" din dialogurile CLEO)
local function sendAd(entry)
    if S.timer ~= -1 then return end
    for _, l in ipairs(entry.lines) do say(l) end
    startTimer()
    S.win[0] = false
end

-- ---------------------------------------------------------------------
--  Live / interviuri
-- ---------------------------------------------------------------------
local function liveStart(kind)
    return function(a)
        local a1, a2 = tostring(a or ''):match('^%s*(%d+)%s+(%d+)')
        if not a1 then
            usage('/' .. kind .. ' <id-ul tau> <id-ul invitatului>')
            return
        end
        local n1, n2 = nickOf(a1), nickOf(a2)
        if not n1 or not n2 then
            bot('Unul dintre ID-uri nu este conectat', 'ff0000')
            return
        end
        if kind == 'zi' then
            msg('{ff0000}NewsBOT{ffffff}:{ff6600} Ai inceput live-ul simplu (Model 1) cu formula de zi.{ff0800} Nu uita de ss-uri!')
            say('/l Buna ziua, B-zone! Eu sunt reporterul ' .. n1 .. ', iar alaturi de mine se afla ' .. n2 .. '.')
        else
            msg('{00ffff}NewsBOT{ffffff}:{ff6600} Ai inceput live-ul simplu (Model 1) cu formula de seara.{ff0800} Nu uita de ss-uri!')
            say('/l Buna seara, B-zone! Eu sunt reporterul ' .. n1 .. ', iar alaturi de mine se afla ' .. n2 .. '.')
        end
        say('/livemembers')
    end
end
CMD.zi     = liveStart('zi')
CMD.noapte = liveStart('noapte')

CMD.stopzi = function()
    bot('Ai tastat comanda /stopzi')
    say('/l Interviul alaturi de invitatul meu a luat sfarsit. Echipa News Reporters va doreste o zi buna!')
end

CMD.stopnoapte = function()
    bot('Ai tastat comanda /stopnoapte')
    say('/l Interviul alaturi de invitatul meu a luat sfarsit. Echipa News Reporters va doreste o seara buna!')
end

CMD.lsgr = function(a)
    local id = argId(a)
    if not id then usage('/lsgr <id-ul jucatorului>') return end
    local nick = nickOf(id)
    if not nick then bot('Jucatorul nu este conectat', 'ff0000') return end
    bot('Ai tastat comanda /lsgr')
    say('/l Din cauza greselilor multiple, ' .. nick .. ' ne-a parasit. Va doresc un joc placut in continuare!')
end

-- intrebarile de interviu sunt editabile: se salveaza in NRHelper.ini, sectiunea [Interviu]
for _, q in ipairs(INTV) do q.def = (q.say:gsub('^/l ', '')) end

local function loadIntv()
    for _, q in ipairs(INTV) do
        local v = trim(ascii(iniGet('Interviu', q.cmd, '')))
        if v ~= '' then q.say = '/l ' .. v end
    end
end

-- /int1 .. /int20
for _, q in ipairs(INTV) do
    CMD[q.cmd] = function()
        for _, c in ipairs(q.chats) do msg(c) end
        say((q.say:gsub('%%d', tostring(myId()))))
    end
end

-- /reg1 .. /reg4  (regulile interviului - mesaje simple in chat, fara /l)
for _, r in ipairs(RULES) do
    CMD[r.cmd] = function()
        for _, l in ipairs(r.lines) do say(l) end
    end
end

-- ---------------------------------------------------------------------
--  Concursuri
-- ---------------------------------------------------------------------
-- /a1../a20 (masini)  /c1../c20 (capitale)  /d1../d20 (chimie)
-- intrebarile si raspunsurile sunt editabile: se salveaza in NRHelper.ini, sectiunea [Concurs]
for _, bank in pairs(QUIZ) do
    for _, q in ipairs(bank) do q.defq, q.defa = q.q, q.a end
end

local function loadQuiz()
    for _, bank in pairs(QUIZ) do
        for _, q in ipairs(bank) do
            local v = trim(ascii(iniGet('Concurs', q.cmd, '')))
            if v ~= '' then q.q = v end
            v = trim(ascii(iniGet('Concurs', q.cmd .. '_r', '')))
            if v ~= '' then q.a = v end
        end
    end
end

for _, bank in pairs(QUIZ) do
    for _, q in ipairs(bank) do
        CMD[q.cmd] = function()
            bot('Ai tastat comanda /' .. q.cmd .. ' - Raspuns: ' .. q.a)
            say('/l ' .. q.q)
        end
    end
end

CMD.an = function(a)
    a = trim(a)
    if a == '' then usage('/an <model>') return end
    say("/l Cine detine modelul '" .. a .. "' ?")
end

CMD.cn = function(a)
    a = trim(a)
    if a == '' then usage('/cn <tara>') return end
    say("/l Care este capitala tarii '" .. a .. "' ?")
end

CMD.concurs = function(a)
    a = trim(a)
    if a == '' then usage('/concurs <tema>') return end
    say('/l Salutare, B-zone! Astazi v-am pregatit un concurs de ' .. a .. '. Premiul consta in 50.000$.')
    say('/l Pentru a participa aveti nevoie de minim nivel 7, 20.000$, sa nu aveti wanted [...].')
    say('/l [...] si sa raspundeti corect la urmatoarea intrebare printr-un mesaj catre ID-ul ' .. myId() .. '.')
end

CMD.participanti = function(a)
    local ids = {}
    for n in tostring(a or ''):gmatch('%d+') do
        if #ids < 5 then ids[#ids + 1] = tonumber(n) end
    end
    if #ids < 3 then usage('/participanti <ID-uri>') return end
    local nicks = {}
    for i, id in ipairs(ids) do
        nicks[i] = nickOf(id)
        if not nicks[i] then
            bot('Jucatorul cu ID ' .. id .. ' nu este conectat', 'ff0000')
            return
        end
    end
    if #ids == 3 then
        say(string.format('/l Participantii sunt %s, %s si %s.', nicks[1], nicks[2], nicks[3]))
        say('/l Va astept la HQ News Reporters.')
    elseif #ids == 4 then
        say('/l Urmatorii jucatori au fost alesi pentru concurs:')
        say(string.format('/l %s, %s, %s si %s.', nicks[1], nicks[2], nicks[3], nicks[4]))
        say('/l Va rog sa veniti la HQ News Reporters.')
    else
        say('/l Urmatorii jucatori au fost selectati pentru concurs:')
        say(string.format('/l %s, %s, %s, %s si %s.', nicks[1], nicks[2], nicks[3], nicks[4], nicks[5]))
        say('/l Va rog sa veniti la HQ News Reporters.')
    end
end

CMD.part3 = function()
    say('/l Avand in vedere faptul ca au fost alesi doar 3 participanti la concurs, [...]')
    say('/l [...] premiul a fost schimbat la suma de 30.000$. Mult succes participantilor!')
end

CMD.revenire = function()
    say('/l Am revenit alaturi de concurenti. Salut!')
    say('/livemembers')
end

CMD.reguli = function()
    say('/l Regulile sunt simple. Va voi adresa niste intrebari.')
    say('/l Primul care raspunde corect va primi 1 punct. Nu puteti da mai multe raspunsuri.')
    say('/l Cine acumuleaza primul 5 puncte castiga. Sunteti pregatiti?')
end

local function winnerCmd(partOfDay)
    return function(a)
        local id = argId(a)
        if not id then usage('/castigator' .. (partOfDay == 'seara' and 'n' or '') .. ' <id>') return end
        local nick = nickOf(id)
        if not nick then bot('Jucatorul nu este conectat', 'ff0000') return end
        say('/l ' .. nick .. ' este castigatorul acestui concurs. Felicitari!')
        say('/l Multumesc tuturor pentru participare, va doresc o ' .. partOfDay .. ' buna in continuare!')
    end
end
CMD.castigator  = winnerCmd('zi')
CMD.castigatorn = winnerCmd('seara')

-- ---------------------------------------------------------------------
--  Inregistrare comenzi
-- ---------------------------------------------------------------------
local function registerAll()
    for name, fn in pairs(CMD) do
        sampRegisterChatCommand(name, function(arg)
            local ok, err = pcall(fn, arg or '')
            if not ok then print('[NRHelper] eroare in /' .. name .. ': ' .. tostring(err)) end
        end)
    end
end

-- =====================================================================
--  INTERFATA  (mimgui + fAwesome6)
-- =====================================================================
local fonts = {}

local function colText(col, text)
    imgui.PushStyleColor(imgui.Col.Text, col)
    imgui.TextUnformatted(text)
    imgui.PopStyleColor()
end

local function wrapText(col, text)
    imgui.PushStyleColor(imgui.Col.Text, col or C.text)
    imgui.PushTextWrapPos(0.0)
    imgui.TextUnformatted(text)
    imgui.PopTextWrapPos()
    imgui.PopStyleColor()
end

local function tip(text)
    if imgui.IsItemHovered() then
        imgui.BeginTooltip()
        imgui.PushTextWrapPos(380.0)
        imgui.TextUnformatted(text)
        imgui.PopTextWrapPos()
        imgui.EndTooltip()
    end
end

-- muta cursorul astfel incat un rand de n butoane de latime w sa fie centrat
local function centerX(total)
    local aw = imgui.GetContentRegionAvail().x
    imgui.SetCursorPosX(imgui.GetCursorPosX() + math.max(0, math.floor((aw - total) / 2)))
end

local function centerRow(n, w)
    centerX(n * w + (n - 1) * imgui.GetStyle().ItemSpacing.x)
end

-- dreptunghi cu gradient si colturi rotunjite (capete rotunde + mijloc in gradient)
local function paintGrad(x1, y1, x2, y2, a, b, rounding, vertical)
    local dl = imgui.GetWindowDrawList()
    local ca, cb = imgui.ColorConvertFloat4ToU32(a), imgui.ColorConvertFloat4ToU32(b)
    local r = math.floor(math.max(0, math.min(rounding, (x2 - x1) / 2, (y2 - y1) / 2)))
    if vertical then
        if r > 0 then
            dl:AddRectFilled(V2(x1, y1), V2(x2, y1 + 2 * r), ca, r)
            dl:AddRectFilled(V2(x1, y2 - 2 * r), V2(x2, y2), cb, r)
        end
        dl:AddRectFilledMultiColor(V2(x1, y1 + r), V2(x2, y2 - r), ca, ca, cb, cb)
    else
        if r > 0 then
            dl:AddRectFilled(V2(x1, y1), V2(x1 + 2 * r, y2), ca, r)
            dl:AddRectFilled(V2(x2 - 2 * r, y1), V2(x2, y2), cb, r)
        end
        dl:AddRectFilledMultiColor(V2(x1 + r, y1), V2(x2 - r, y2), ca, cb, cb, ca)
    end
end

-- daca versiunea de mimgui nu stie sa deseneze gradientul, ramanem pe culori simple
local function gradient(...)
    if not TH.ok then return false end
    TH.ok = pcall(paintGrad, ...)
    return TH.ok
end

-- deseneaza fundalul unui buton care urmeaza sa fie creat la pozitia curenta
local function gradButton(label, w, h, states, disabled)
    local pos = imgui.GetCursorScreenPos()
    local st = imgui.GetStyle()
    if not w or w == 0 then
        w = imgui.CalcTextSize((label:gsub('##.*', ''))).x + 2 * st.FramePadding.x
    elseif w < 0 then
        w = imgui.GetContentRegionAvail().x
    end
    if not h or h == 0 then h = imgui.GetFrameHeight() end
    local x2, y2 = pos.x + w, pos.y + h
    local i = 1
    if not disabled and imgui.IsWindowHovered() and imgui.IsMouseHoveringRect(pos, V2(x2, y2)) then
        i = imgui.IsMouseDown(0) and 3 or 2
    end
    local a, b = states[i][1], states[i][2]
    if disabled then
        a, b = mul(a.x, a.y, a.z, 0.55), mul(b.x, b.y, b.z, 0.55)
    end
    return gradient(pos.x, pos.y, x2, y2, a, b, TH.round[0], TH.gradVert[0])
end

local function btn(label, w, h, kind, disabled, why)
    local cols = BTN[kind or 'normal']
    imgui.PushStyleColor(imgui.Col.Button, cols[1])
    -- buton inactiv: nu se coloreaza la hover/click, ca sa se vada clar ca nu merge
    imgui.PushStyleColor(imgui.Col.ButtonHovered, disabled and cols[1] or cols[2])
    imgui.PushStyleColor(imgui.Col.ButtonActive, disabled and cols[1] or cols[3])
    if disabled then imgui.PushStyleVarFloat(imgui.StyleVar.Alpha, 0.6) end
    -- un buton mai scund decat o casuta ar impinge textul in jos
    if h and h > 0 then h = math.max(h, imgui.GetFrameHeight()) end
    local states = TH.gradBtn[0] and TH.grad[kind or 'normal']
    local painted = states and gradButton(label, w, h, states, disabled)
    if painted then
        imgui.PushStyleColor(imgui.Col.Button, C.transparent)
        imgui.PushStyleColor(imgui.Col.ButtonHovered, C.transparent)
        imgui.PushStyleColor(imgui.Col.ButtonActive, C.transparent)
    end
    local pressed = imgui.Button(label, V2(w or 0, h or 0))
    if painted then imgui.PopStyleColor(3) end
    if disabled then imgui.PopStyleVar() end
    imgui.PopStyleColor(3)
    if disabled and why and imgui.IsItemHovered() then
        imgui.BeginTooltip()
        imgui.PushTextWrapPos(380.0)
        imgui.TextUnformatted(why)
        imgui.PopTextWrapPos()
        imgui.EndTooltip()
    end
    return pressed and not disabled
end

local function sectionTitle(icon, text, col)
    if fonts.h2 then imgui.PushFont(fonts.h2) end
    colText(col or C.accent, I(icon, text))
    if fonts.h2 then imgui.PopFont() end
end

local function pageHeader(icon, title, sub)
    if fonts.title then imgui.PushFont(fonts.title) end
    colText(C.text, I(icon, title))
    if fonts.title then imgui.PopFont() end
    if sub and sub ~= '' then wrapText(C.dim, sub) end
    local p = imgui.GetCursorScreenPos()
    local painted = TH.gradLine[0] and gradient(p.x, p.y, p.x + imgui.GetContentRegionAvail().x, p.y + 2,
        C.accent, C.accent2, 0, false)
    if painted then imgui.Dummy(V2(0, 2)) else imgui.Separator() end
    imgui.Spacing()
end

-- returneaza indexul tab-ului apasat (sau nil)
local function subTabs(items, current, prefix)
    local clicked
    for i, name in ipairs(items) do
        if i > 1 then imgui.SameLine() end
        if btn(name .. '##' .. prefix .. i, 0, 30, (i == current) and 'primary' or 'normal') then clicked = i end
    end
    return clicked
end

local function idInput(id, buf, w)
    imgui.PushItemWidth(w or 80)
    if imgui.InputInt('##' .. id, buf, 0, 0) then
        if buf[0] < -1 then buf[0] = -1 end
        if buf[0] > 999 then buf[0] = 999 end
    end
    imgui.PopItemWidth()
end

local function textInput(id, buf, w, hint)
    imgui.PushItemWidth(w or -1)
    local ch = imgui.InputTextWithHint('##' .. id, hint or '', buf, ffi.sizeof(buf))
    imgui.PopItemWidth()
    return ch
end

local function setupStyle()
    local st = imgui.GetStyle()
    st.WindowPadding    = V2(14, 14)
    st.FramePadding     = V2(10, 6)
    st.ItemSpacing      = V2(8, 8)
    st.ItemInnerSpacing = V2(6, 6)
    st.ScrollbarSize    = 10
    st.WindowRounding   = 10
    st.ChildRounding    = 8
    st.FrameRounding    = TH.round[0]
    st.PopupRounding    = 8
    st.ScrollbarRounding = 8
    st.GrabRounding     = TH.round[0]
    st.WindowBorderSize = 1
    st.ChildBorderSize  = 1
    st.FrameBorderSize  = 0
    st.WindowTitleAlign = V2(0.5, 0.5)
    local c, K = st.Colors, imgui.Col
    local B = PAL.bg
    local ar, ag, ab = C.accent.x, C.accent.y, C.accent.z
    c[K.Text]                 = C.text
    c[K.TextDisabled]         = C.dim
    c[K.WindowBg]             = hexcol(B.win, 0.98)
    c[K.ChildBg]              = hexcol(B.child, TH.gradBg[0] and 0.55 or 1)
    c[K.PopupBg]              = hexcol(B.child, 0.98)
    c[K.Border]               = hexcol(B.border, 1)
    c[K.FrameBg]              = hexcol(B.frame, 1)
    c[K.FrameBgHovered]       = hexcol(B.frameH, 1)
    c[K.FrameBgActive]        = hexcol(B.frameA, 1)
    c[K.TitleBg]              = hexcol(B.win, 1)
    c[K.TitleBgActive]        = mul(ar, ag, ab, 0.16, 1)
    c[K.TitleBgCollapsed]     = hexcol(B.win, 1)
    c[K.ScrollbarBg]          = C.transparent
    c[K.ScrollbarGrab]        = mul(ar, ag, ab, 0.56, 0.8)
    c[K.ScrollbarGrabHovered] = mul(ar, ag, ab, 0.78, 1)
    c[K.ScrollbarGrabActive]  = C.accent
    c[K.CheckMark]            = C.accent
    c[K.SliderGrab]           = mul(ar, ag, ab, 0.75, 1)
    c[K.SliderGrabActive]     = C.accent
    c[K.Button]               = BTN.normal[1]
    c[K.ButtonHovered]        = BTN.normal[2]
    c[K.ButtonActive]         = BTN.normal[3]
    c[K.Header]               = mul(ar, ag, ab, 0.48, 0.55)
    c[K.HeaderHovered]        = mul(ar, ag, ab, 0.64, 0.65)
    c[K.HeaderActive]         = mul(ar, ag, ab, 0.78, 0.75)
    c[K.Separator]            = hexcol(B.border, 1)
    c[K.PlotHistogram]        = C.accent
    c[K.TextSelectedBg]       = mul(ar, ag, ab, 0.75, 0.35)
end

local PAGES = {}

-- ---------------------------------------------------------------- ACASA
PAGES[TAB.home] = function()
    pageHeader('HOUSE', 'Acasa', 'News Reporters Helper - anunturi, anunturi gratuite, live-uri, concursuri si scurtaturi.')
    local haw = imgui.GetContentRegionAvail().x
    local hgap = imgui.GetStyle().ItemSpacing.x
    local hbw = math.floor((haw - hgap) / 2)

    -- timerul de 3 minute dintre anunturi
    imgui.BeginChild('##home_timer', V2(hbw, 96), true)
    if S.timer > -1 then
        if fonts.title then imgui.PushFont(fonts.title) end
        colText(C.text, timerText(S.timer))
        if fonts.title then imgui.PopFont() end
        imgui.SameLine(0, 12)
        colText(C.accent, (S.timerSrc == 'coleg') and 'pana la urmatorul NEWS  (a publicat un coleg)' or 'pana la urmatorul NEWS')
        imgui.ProgressBar(S.timer / math.max(1, S.timerTotal), V2(-1, 8), '')
        if btn(I('STOP', 'Opreste timer  (/nrtimer)') .. '##hstop', 0, 26, 'danger') then CMD.nrtimer('') end
    else
        colText(C.accent, I('CIRCLE_CHECK', 'Timer liber'))
        wrapText(C.dim, 'Poti publica un anunt nou pe /news.')
    end
    imgui.EndChild()

    imgui.SameLine()

    -- timerul ultimului anunt NR (/li, /lio)
    imgui.BeginChild('##home_last', V2(0, 96), true)
    if not cfg.last_ad[0] then
        colText(C.dim, I('CIRCLE', 'Timer ultim anunt oprit'))
        wrapText(C.dim, 'Activeaza-l pentru a vedea cand s-a publicat ultimul anunt.')
        if btn(I('PLAY', 'Porneste  (/lio)') .. '##hlio', 0, 26, 'normal') then CMD.lio('') end
    elseif lastActive() then
        if fonts.title then imgui.PushFont(fonts.title) end
        colText(C.text, lastClock())
        if fonts.title then imgui.PopFont() end
        imgui.SameLine(0, 12)
        colText(C.dim, 'de la')
        imgui.SameLine(0, 6)
        colText(C.yellow, S.lastNick)
        imgui.ProgressBar((lastElapsed() or 0) / LAST_MAX, V2(-1, 8), '')
        if btn(I('COMMENT_DOTS', 'Spune pe /f  (/li)') .. '##hli', 0, 26, 'normal') then CMD.li('') end
    else
        colText(C.accent, I('CIRCLE_CHECK', 'Niciun anunt NR recent'))
        wrapText(C.dim, 'Apare cand un reporter publica pe /news.  (/li, /lio)')
    end
    imgui.EndChild()

    imgui.Spacing()
    sectionTitle('BOLT', 'Acces rapid')
    local cards = {
        { TAB.ads,     'NEWSPAPER',   'Anunturi',          'Recrutari, promovari, RP' },
        { TAB.ag,      'BULLHORN',    'Anunturi gratuite', 'Sesiune AG + /nag' },
        { TAB.pachet,  'BOX_ARCHIVE', 'Pachet',            'Anuntul tau salvat' },
        { TAB.live,    'MICROPHONE',  'Live & Interviuri', 'Zi / noapte, intrebari' },
        { TAB.concurs, 'TROPHY',      'Concursuri',        'Intrebari si castigatori' },
        { TAB.sc,      'BOLT',        'Scurtaturi',        '/bg, /sal, /ziare, servicii' },
    }
    local aw = imgui.GetContentRegionAvail().x
    local gap = imgui.GetStyle().ItemSpacing.x
    local cols = 3
    local w = math.floor((aw - gap * (cols - 1)) / cols)
    for i, c in ipairs(cards) do
        if (i - 1) % cols ~= 0 then imgui.SameLine() end
        if btn(I(c[2], c[3]) .. '\n' .. c[4] .. '##tile' .. i, w, 66, 'normal') then S.tab = c[1] end
    end

    imgui.Spacing()
    sectionTitle('TERMINAL', 'Comenzi utile', C.yellow)
    wrapText(C.text, '/nr - deschide / inchide meniul     /nrhelp - meniu (Acasa)     /cocmd - concursuri si interviuri     /shc - scurtaturi     /nrtimer - opreste timerul     /reloadnr - reincarca scriptul')
end

-- ---------------------------------------------------------------- ANUNTURI
local ADS_TABS = {
    { key = 'recrutari', icon = 'USER_PLUS', name = 'Recrutari' },
    { key = 'promovari', icon = 'BULLHORN',  name = 'Promovari' },
    { key = 'aiuri',     icon = 'COMMENTS',  name = 'Anunturi RP' },
}

PAGES[TAB.ads] = function()
    pageHeader('NEWSPAPER', 'Anunturi', 'Alege un anunt si publica-l pe /news. Dupa publicare porneste timerul de 3 minute.')
    local names = {}
    for i, t in ipairs(ADS_TABS) do names[i] = I(t.icon, t.name) end
    local clicked = subTabs(names, S.adsTab, 'adst')
    if clicked then S.adsTab = clicked end
    imgui.Spacing()

    local list = ADS[ADS_TABS[S.adsTab].key]
    local sel = S.adSel[S.adsTab]
    if sel > #list then sel = 1 end
    local locked = S.timer > -1
    local avail = imgui.GetContentRegionAvail()
    local lw = math.max(300, avail.x * 0.46)

    imgui.BeginChild('##ads_list', V2(lw, avail.y), true)
    local dot = ic('CIRCLE')
    if dot == '' then dot = '*' end
    for i, e in ipairs(list) do
        if e.color then
            colText(hexcol(e.color), dot)
            imgui.SameLine()
        end
        if imgui.Selectable(string.format('%02d  %s##ad%d', i, e.name, i), sel == i) then
            sel = i
        end
    end
    S.adSel[S.adsTab] = sel
    imgui.EndChild()

    imgui.SameLine()
    imgui.BeginChild('##ads_prev', V2(0, avail.y), true)
    local e = list[sel]
    if e then
        if e.color then colText(hexcol(e.color), e.name) else colText(C.accent, 'Anunt ' .. sel) end
        imgui.Separator()
        for i, l in ipairs(e.lines) do
            colText(C.dim, string.format('Linia %d  -  %d caractere', i, #l))
            wrapText(C.text, l)
            imgui.Spacing()
        end
        imgui.SetCursorPosY(imgui.GetWindowHeight() - 76)
        if locked then
            colText(C.orange, 'Timer activ: ' .. timerText(S.timer) .. '  (opreste cu /nrtimer)')
        else
            colText(C.dim, 'Se publica pe chatul /news')
        end
        if btn(I('PAPER_PLANE', 'NEWS') .. '##sendad', -1, 30, 'primary', locked) then sendAd(e) end
    end
    imgui.EndChild()
end

-- ---------------------------------------------------------------- ANUNTURI GRATUITE
local agIds = { new.int(-1), new.int(-1), new.int(-1), new.int(-1) }
local nagId, nagText = new.int(-1), new.char[256]('')

local function lenColor(len, lo, hi)
    if len >= lo and len <= hi then return C.accent end
    return C.red
end

PAGES[TAB.ag] = function()
    pageHeader('BULLHORN', 'Anunturi gratuite', 'Organizezi o sesiune de anunturi gratuite (AG) pe /f si /news.')

    sectionTitle('LIST_OL', '1. Pregatire')
    local agap = imgui.GetStyle().ItemSpacing.x
    centerRow(1, 260)
    if btn(I('COMMENT_DOTS', 'Intreaba pe /f  (/agask)') .. '##ag1', 260, 28, 'normal') then CMD.agask('') end
    tip('Intrebi pe /f cine doreste sa participe la sesiune.')
    imgui.Spacing()
    local hint = 'Participanti (max. 4, -1 = gol). ID-ul tau se adauga automat:'
    centerX(imgui.CalcTextSize(hint).x)
    colText(C.dim, hint)
    centerX(4 * 66 + 190 + 4 * agap)
    for i = 1, 4 do
        idInput('agid' .. i, agIds[i], 66)
        imgui.SameLine()
    end
    if btn(I('FLOPPY_DISK', 'Salveaza  (/aglist)') .. '##ag2', 190, 28, 'primary') then
        local t = {}
        for i = 1, 4 do if agIds[i][0] >= 0 then t[#t + 1] = agIds[i][0] end end
        CMD.aglist(table.concat(t, ' '))
    end
    local lbl, ids = 'ID-uri salvate:', idsString()
    centerX(imgui.CalcTextSize(lbl).x + agap + imgui.CalcTextSize(ids).x)
    colText(C.dim, lbl)
    imgui.SameLine()
    colText(C.accent, ids)

    imgui.Spacing()
    imgui.Separator()
    sectionTitle('PLAY', '2. Sesiunea')
    do
        local bw, bh = 196, 26
        centerRow(3, bw)
        if btn(I('PLAY', 'Start pe /f  (/agf)') .. '##ag3', bw, bh, 'primary') then CMD.agf('') end
        tip('Anunti startul Anunturilor Gratuite pe /f.')
        imgui.SameLine()
        if btn(I('PLAY', 'Start pe /news  (/startn)') .. '##ag4', bw, bh, 'primary') then CMD.startn('') end
        tip('Anunti startul Anunturilor Gratuite pe /news.')
        imgui.SameLine()
        if btn(I('FORWARD', 'Continuare  (/continuare)') .. '##ag5', bw, bh, 'normal') then CMD.continuare('') end
        tip('Anunti continuarea sesiunii pe /news.')
        centerRow(2, bw)
        if btn(I('STOP', 'Stop pe /f  (/stopf)') .. '##ag6', bw, bh, 'danger') then CMD.stopf('') end
        tip('Anunti pe /f ca s-au oprit anunturile gratuite.')
        imgui.SameLine()
        if btn(I('STOP', 'Stop pe /news  (/stopn)') .. '##ag7', bw, bh, 'danger') then CMD.stopn('') end
        tip('Anunti sfarsitul sesiunii pe /news.')
    end

    imgui.Spacing()
    imgui.Separator()
    sectionTitle('PEN', '3. Anunt pentru un jucator  (/nag)', C.lilac)
    colText(C.dim, 'ID jucator:')
    imgui.SameLine()
    idInput('nagid', nagId, 70)
    colText(C.dim, 'Text anunt:')
    textInput('nagtext', nagText, -1, 'ex: vinde ziare')
    local text = trim(ascii(ffi.string(nagText)))
    local nick = nickOf(nagId[0])
    if nick and text ~= '' then
        local news = string.format('%s %s, [/sms %d].', nick, text, nagId[0])
        colText(lenColor(#news, 24, 109), string.format('%d / 109 caractere (minim 24)', #news))
        wrapText(C.text, '/news ' .. news)
    else
        colText(C.dim, nick and 'Scrie textul anuntului.' or 'Alege un ID de jucator conectat.')
    end
    if btn(I('PAPER_PLANE', 'Trimite pe /news') .. '##nagsend', 0, 30, 'primary', not (nick and text ~= '')) then
        CMD.nag(nagId[0] .. ' ' .. text)
    end
end

-- ---------------------------------------------------------------- PACHET
PAGES[TAB.pachet] = function()
    pageHeader('BOX_ARCHIVE', 'Pachet News', 'Salvezi un anunt si il publici rapid pe /news (max. 109 caractere).')
    local locked = S.timer > -1
    colText(C.dim, 'Pachet curent:')
    if isNone(pachetCache) then
        colText(C.orange, 'Niciun pachet setat.')
    else
        wrapText(C.lilac, pachetCache)
    end
    imgui.Spacing()
    imgui.Separator()
    colText(C.dim, 'Anunt nou pentru pachet:')
    if S.focusPachet then
        imgui.SetKeyboardFocusHere()
        S.focusPachet = false
    end
    textInput('pachet', pachetBuf, -1, 'Scrie anuntul care vrei sa fie dat pentru pachet')
    local txt = trim(ascii(ffi.string(pachetBuf)))
    colText(lenColor(#txt, 1, 109), string.format('%d / 109 caractere', #txt))
    imgui.Spacing()
    centerRow(2, 230)
    if btn(I('FLOPPY_DISK', 'Seteaza  (/setnews)') .. '##pk1', 230, 30, 'primary', not (#txt >= 1 and #txt <= 109)) then
        iniSet('Pachet', 'Pachet', txt)
        pachetCache = txt
        printStringNow('~g~Pachetul a fost setat cu succes!', 2000)
    end
    imgui.SameLine()
    if btn(I('TRASH', 'Sterge pachetul') .. '##pk2', 230, 30, 'danger') then
        iniSet('Pachet', 'Pachet', 'None')
        pachetCache = 'None'
    end
    imgui.Spacing()
    imgui.Separator()
    centerRow(2, 230)
    if btn(I('EYE', 'Arata in chat  (/shownews)') .. '##pk3', 230, 30, 'normal') then CMD.shownews('') end
    imgui.SameLine()
    if btn(I('PAPER_PLANE', 'Publica pe /news  (/givenews)') .. '##pk4', 230, 30, 'primary', locked or isNone(pachetCache)) then
        CMD.givenews('')
    end
    if locked then colText(C.orange, 'Timer activ: ' .. timerText(S.timer) .. '  (opreste cu /nrtimer)') end
end

-- ---------------------------------------------------------------- LIVE
local liveMe, liveGuest, lsgrId = new.int(-1), new.int(-1), new.int(-1)

local intvBuf = new.char[256]('')

PAGES[TAB.live] = function()
    pageHeader('MICROPHONE', 'Live & Interviuri', 'Porneste live-ul, pune intrebarile si incheie interviul.')
    if liveMe[0] < 0 then liveMe[0] = myId() end

    local lgap = imgui.GetStyle().ItemSpacing.x
    local lbl1, lbl2 = 'ID-ul tau:', 'ID invitat:'
    centerX(imgui.CalcTextSize(lbl1).x + imgui.CalcTextSize(lbl2).x + 2 * 66 + 3 * lgap)
    imgui.AlignTextToFramePadding()
    colText(C.dim, lbl1)
    imgui.SameLine()
    idInput('liveme', liveMe, 66)
    imgui.SameLine()
    colText(C.dim, lbl2)
    imgui.SameLine()
    idInput('liveguest', liveGuest, 66)
    local okIds = liveMe[0] >= 0 and liveGuest[0] >= 0
    local why = 'Completeaza ID-ul tau si ID-ul invitatului (0 - 999) ca sa pornesti live-ul.'

    imgui.Spacing()
    -- toate cele 4 butoane pe un singur rand, latimea se calculeaza dupa spatiul disponibil
    local lw = math.floor((imgui.GetContentRegionAvail().x - 3 * lgap) / 4)
    local lh = 32
    if btn(I('SUN', 'Start ZI  (/zi)') .. '##lv1', lw, lh, 'primary', not okIds, why) then
        CMD.zi(liveMe[0] .. ' ' .. liveGuest[0])
    end
    imgui.SameLine()
    if btn(I('MOON', 'Start NOAPTE  (/noapte)') .. '##lv2', lw, lh, 'lilac', not okIds, why) then
        CMD.noapte(liveMe[0] .. ' ' .. liveGuest[0])
    end
    imgui.SameLine()
    if btn(I('STOP', 'Stop ZI  (/stopzi)') .. '##lv3', lw, lh, 'danger') then CMD.stopzi('') end
    imgui.SameLine()
    if btn(I('STOP', 'Stop NOAPTE  (/stopnoapte)') .. '##lv4', lw, lh, 'danger') then CMD.stopnoapte('') end
    if not okIds then
        local hint = 'Butoanele Start sunt inactive: completeaza ID-ul invitatului (-1 = gol).'
        centerX(imgui.CalcTextSize(hint).x)
        colText(C.orange, hint)
    end

    imgui.Spacing()
    local rl1, rl2 = 'Reguli interviu:', 'Live oprit din greseli, ID:'
    centerX(imgui.CalcTextSize(rl1).x + 4 * 64 + 4 * lgap + 24 + imgui.CalcTextSize(rl2).x + 60 + 60 + 2 * lgap)
    imgui.AlignTextToFramePadding()
    colText(C.dim, rl1)
    for i = 1, 4 do
        imgui.SameLine()
        if btn('/reg' .. i .. '##rg' .. i, 64, 26, 'normal') then CMD['reg' .. i]('') end
        tip(table.concat(RULES[i].lines, '\n'))
    end
    imgui.SameLine(0, 24)
    imgui.AlignTextToFramePadding()
    colText(C.dim, rl2)
    imgui.SameLine()
    idInput('lsgr', lsgrId, 60)
    imgui.SameLine()
    if btn('/lsgr##lsgrb', 60, 26, 'danger', lsgrId[0] < 0, 'Completeaza ID-ul jucatorului care a gresit.') then CMD.lsgr(tostring(lsgrId[0])) end

    imgui.Spacing()
    sectionTitle('COMMENTS', 'Intrebari interviu', C.yellow)
    colText(C.dim, 'Apasa creionul ca sa modifici o intrebare - se salveaza automat in NRHelper.ini.')
    imgui.BeginChild('##intv_list', V2(0, 0), true)
    for i, q in ipairs(INTV) do
        if btn(I('PAPER_PLANE', '') .. '##iq' .. i, 40, 0, 'primary') then CMD[q.cmd]('') end
        tip('Trimite intrebarea')
        imgui.SameLine()
        if btn(I('PEN', '') .. '##ie' .. i, 34, 0, 'normal') then
            S.editQ = i
            ffi.fill(intvBuf, 256, 0)
            ffi.copy(intvBuf, (q.say:gsub('^/l ', '')))
        end
        tip('Modifica intrebarea')
        imgui.SameLine()
        imgui.AlignTextToFramePadding()
        colText(C.accent, '/' .. q.cmd)
        imgui.SameLine(150)
        imgui.BeginGroup()
        if S.editQ == i then
            textInput('iqe' .. i, intvBuf, imgui.GetContentRegionAvail().x - 8, 'Textul intrebarii')
            local txt = trim(ascii(ffi.string(intvBuf)))
            if btn(I('FLOPPY_DISK', 'Salveaza') .. '##isv' .. i, 130, 0, 'primary', not (#txt >= 1 and #txt <= 140)) then
                q.say = '/l ' .. txt
                iniSet('Interviu', q.cmd, (txt == q.def) and '' or txt)
                S.editQ = nil
                printStringNow('~g~Intrebarea a fost salvata!', 1500)
            end
            imgui.SameLine()
            if btn(I('XMARK', 'Anuleaza') .. '##ian' .. i, 130, 0, 'normal') then S.editQ = nil end
            imgui.SameLine()
            if btn(I('ROTATE_LEFT', 'Textul original') .. '##irs' .. i, 160, 0, 'danger', q.say == '/l ' .. q.def) then
                q.say = '/l ' .. q.def
                iniSet('Interviu', q.cmd, '')
                S.editQ = nil
            end
            imgui.SameLine()
            imgui.AlignTextToFramePadding()
            colText(lenColor(#txt, 1, 140), string.format('%d / 140 caractere', #txt))
            colText(C.dim, '%d = ID-ul tau (se inlocuieste automat)')
        else
            imgui.AlignTextToFramePadding()
            wrapText(C.text, (q.say:gsub('^/l ', ''):gsub('%%d', '<ID-ul tau>')))
        end
        imgui.EndGroup()
    end
    imgui.EndChild()
end

-- ---------------------------------------------------------------- CONCURSURI
local contTema = new.char[128]('')
local contIds  = { new.int(-1), new.int(-1), new.int(-1), new.int(-1), new.int(-1) }
local contWin  = new.int(-1)
local anBuf, cnBuf = new.char[64](''), new.char[64]('')
local qzqBuf, qzaBuf = new.char[256](''), new.char[128]('')
local QUIZ_TABS = { { 'masini', 'CAR', 'Masini (a1-a20)' }, { 'capitale', 'GLOBE', 'Capitale (c1-c20)' }, { 'chimie', 'FLASK', 'Chimie (d1-d20)' } }

PAGES[TAB.concurs] = function()
    pageHeader('TROPHY', 'Concursuri', 'Pasii unui concurs + intrebari rapide cu raspunsul afisat doar tie in chat.')

    -- coloana fixa pentru etichete: toate controalele pornesc de la acelasi x,
    -- iar butoanele au aceeasi inaltime ca si casutele
    local h = imgui.GetFrameHeight()
    local col = imgui.GetCursorPosX() + imgui.CalcTextSize('2. Participanti (3-5 ID-uri):').x + 16
    local function row(label)
        imgui.AlignTextToFramePadding()
        colText(C.dim, label)
        imgui.SameLine(col)
    end

    row('1. Tema:')
    textInput('contema', contTema, 260, 'ex: masini')
    imgui.SameLine()
    local tema = trim(ascii(ffi.string(contTema)))
    if btn(I('PLAY', 'Start concurs  (/concurs)') .. '##ct1', 0, h, 'primary', tema == '') then CMD.concurs(tema) end

    row('2. Participanti (3-5 ID-uri):')
    for i = 1, 5 do
        if i > 1 then imgui.SameLine() end
        idInput('ctid' .. i, contIds[i], 56)
    end
    imgui.SameLine()
    if btn(I('USERS', 'Anunta  (/participanti)') .. '##ct2', 0, h, 'primary') then
        local t = {}
        for i = 1, 5 do if contIds[i][0] >= 0 then t[#t + 1] = contIds[i][0] end end
        CMD.participanti(table.concat(t, ' '))
    end

    row('3. Optiuni:')
    if btn(I('HAND', 'Revenire  (/revenire)') .. '##ct3', 0, h, 'normal') then CMD.revenire('') end
    tip('Da comanda cand esti cu participantii alaturi, nu o da instant.')
    imgui.SameLine()
    if btn(I('BOOK', 'Reguli  (/reguli)') .. '##ct4', 0, h, 'normal') then CMD.reguli('') end
    imgui.SameLine()
    if btn(I('USER_MINUS', '3 participanti  (/part3)') .. '##ct5', 0, h, 'normal') then CMD.part3('') end

    row('4. Castigator, ID:')
    idInput('ctwin', contWin, 60)
    imgui.SameLine()
    if btn(I('SUN', 'Zi  (/castigator)') .. '##ct6', 0, h, 'primary', contWin[0] < 0) then CMD.castigator(tostring(contWin[0])) end
    imgui.SameLine()
    if btn(I('MOON', 'Noapte  (/castigatorn)') .. '##ct7', 0, h, 'lilac', contWin[0] < 0) then CMD.castigatorn(tostring(contWin[0])) end

    row('Intrebare libera:')
    colText(C.dim, 'marca')
    imgui.SameLine()
    textInput('an', anBuf, 140, 'Toyota')
    imgui.SameLine()
    if btn('/an##anb', 0, h, 'normal') then CMD.an(trim(ascii(ffi.string(anBuf)))) end
    imgui.SameLine(0, 20)
    colText(C.dim, 'tara')
    imgui.SameLine()
    textInput('cn', cnBuf, 140, 'Franta')
    imgui.SameLine()
    if btn('/cn##cnb', 0, h, 'normal') then CMD.cn(trim(ascii(ffi.string(cnBuf)))) end

    imgui.Spacing()
    imgui.Separator()
    local names = {}
    for i, t in ipairs(QUIZ_TABS) do names[i] = I(t[2], t[3]) end
    local st = imgui.GetStyle()
    local total = (#names - 1) * st.ItemSpacing.x
    for _, n in ipairs(names) do total = total + imgui.CalcTextSize(n).x + 2 * st.FramePadding.x end
    centerX(total)
    local clicked = subTabs(names, S.quizTab, 'qzt')
    if clicked then S.quizTab = clicked end
    local bank = QUIZ[QUIZ_TABS[S.quizTab][1]]
    imgui.BeginChild('##quiz_list', V2(0, 0), true)
    local aw = imgui.GetWindowWidth()
    for i, q in ipairs(bank) do
        if btn(I('PAPER_PLANE', '') .. '##qz' .. q.cmd, 40, 0, 'primary') then CMD[q.cmd]('') end
        tip('Trimite intrebarea')
        imgui.SameLine()
        if btn(I('PEN', '') .. '##qe' .. q.cmd, 34, 0, 'normal') then
            S.editQuiz = q.cmd
            ffi.copy(qzqBuf, q.q:sub(1, 140))
            ffi.copy(qzaBuf, q.a:sub(1, 60))
        end
        tip('Modifica intrebarea si raspunsul')
        imgui.SameLine()
        imgui.AlignTextToFramePadding()
        colText(C.accent, '/' .. q.cmd)
        imgui.SameLine(150)
        if S.editQuiz == q.cmd then
            imgui.BeginGroup()
            local fx = imgui.GetCursorPosX() + imgui.CalcTextSize('Intrebare:').x + 12
            imgui.AlignTextToFramePadding()
            colText(C.dim, 'Intrebare:')
            imgui.SameLine(fx)
            textInput('qzq' .. q.cmd, qzqBuf, imgui.GetContentRegionAvail().x - 8, 'Textul intrebarii')
            imgui.AlignTextToFramePadding()
            colText(C.dim, 'Raspuns:')
            imgui.SameLine(fx)
            textInput('qza' .. q.cmd, qzaBuf, 220, 'Raspunsul')
            local txt = trim(ascii(ffi.string(qzqBuf)))
            local ans = trim(ascii(ffi.string(qzaBuf)))
            local ok = #txt >= 1 and #txt <= 140 and #ans >= 1 and #ans <= 60
            if btn(I('FLOPPY_DISK', 'Salveaza') .. '##qsv' .. q.cmd, 130, 0, 'primary', not ok) then
                q.q, q.a = txt, ans
                iniSet('Concurs', q.cmd, (txt == q.defq) and '' or txt)
                iniSet('Concurs', q.cmd .. '_r', (ans == q.defa) and '' or ans)
                S.editQuiz = nil
                printStringNow('~g~Intrebarea a fost salvata!', 1500)
            end
            imgui.SameLine()
            if btn(I('XMARK', 'Anuleaza') .. '##qan' .. q.cmd, 130, 0, 'normal') then S.editQuiz = nil end
            imgui.SameLine()
            if btn(I('ROTATE_LEFT', 'Textul original') .. '##qrs' .. q.cmd, 160, 0, 'danger', q.q == q.defq and q.a == q.defa) then
                q.q, q.a = q.defq, q.defa
                iniSet('Concurs', q.cmd, '')
                iniSet('Concurs', q.cmd .. '_r', '')
                S.editQuiz = nil
            end
            imgui.SameLine()
            imgui.AlignTextToFramePadding()
            colText(lenColor(#txt, 1, 140), string.format('%d / 140 caractere', #txt))
            imgui.EndGroup()
        else
            imgui.AlignTextToFramePadding()
            colText(C.text, q.q)
            imgui.SameLine(math.max(376, aw * 0.68))
            imgui.AlignTextToFramePadding()
            colText(C.lilac, q.a)
        end
    end
    imgui.EndChild()
end

-- ---------------------------------------------------------------- SCURTATURI
local scId, scPrice = new.int(-1), new.int(1)
local SC_TABS = { 'Actiuni rapide', '/bg  Armament', '/sal  Salut', '/ziare' }

local function quickRow(title)
    imgui.AlignTextToFramePadding()
    colText(C.dim, title)
    imgui.SameLine(130)
end

PAGES[TAB.sc] = function()
    pageHeader('BOLT', 'Scurtaturi', 'Comenzi prescurtate, armament, salut automat si vanzare de ziare.')
    local names = {}
    for i, n in ipairs(SC_TABS) do names[i] = n end
    local clicked = subTabs(names, S.scTab, 'sct')
    if clicked then S.scTab = clicked end
    imgui.Spacing()

    if S.scTab == 1 then
        quickRow('/throw (/th)')
        for i, k in ipairs({ 'g', 'k', 'd', 'm' }) do
            if i > 1 then imgui.SameLine() end
            if btn(THROW[k] .. '##th' .. k, 100, 28, 'normal') then CMD.th(k) end
        end
        local svc = { { 'tx', 'Taxi' }, { 'med', 'Medic' }, { 'mec', 'Mechanic' }, { 'l', 'Lawyer' }, { 'tow', 'Towtruck' } }
        quickRow('/service (/sv)')
        for i, s in ipairs(svc) do
            if i > 1 then imgui.SameLine() end
            if btn(s[2] .. '##sv' .. s[1], 100, 28, 'normal') then CMD.sv(s[1]) end
        end
        quickRow('/csv  (anulare)')
        for i, s in ipairs(svc) do
            if i > 1 then imgui.SameLine() end
            if btn(s[2] .. '##csv' .. s[1], 100, 28, 'danger') then CMD.csv(s[1]) end
        end
        imgui.Spacing()
        imgui.Separator()
        quickRow('ID jucator')
        idInput('scid', scId, 70)
        imgui.SameLine()
        local noId = scId[0] < 0
        if btn('/acf##acf', 90, 28, 'primary', noId) then CMD.acf(tostring(scId[0])) end
        tip('/accept free <id>')
        imgui.SameLine()
        if btn('/acr##acr', 90, 28, 'primary', noId) then CMD.acr(tostring(scId[0])) end
        tip('/accept rob <id>')
        imgui.SameLine()
        if btn('/acm##acm', 90, 28, 'primary', noId) then CMD.acm(tostring(scId[0])) end
        tip('/accept refill <id> + /accept repair <id>')
        imgui.SameLine()
        if btn('/ej##ej', 90, 28, 'danger', noId) then CMD.ej(tostring(scId[0])) end
        tip('/eject <id>')
        quickRow('/rr (mecanic)')
        imgui.AlignTextToFramePadding()
        colText(C.dim, 'pret:')
        imgui.SameLine()
        imgui.PushItemWidth(90)
        if imgui.InputInt('##scprice', scPrice, 0, 0) and scPrice[0] < 1 then scPrice[0] = 1 end
        imgui.PopItemWidth()
        imgui.SameLine()
        if btn('/rr  (repair + refill)##rr1', 0, 28, 'normal', noId) then CMD.rr(scId[0] .. ' ' .. scPrice[0]) end
        imgui.SameLine()
        if btn('/rr  fara ID##rr2', 0, 28, 'normal') then CMD.rr('') end
        imgui.Spacing()
        imgui.Separator()
        quickRow('Comenzi simple')
        local simple = {
            { 'sc', '/spawnchange' }, { 'sb', '/safebox' }, { 'sj', '/switchjob' }, { 'kp', '/killcp' },
            { 'cf', '/cancel find' }, { 'svc', '/servicecalls' }, { 'rev', '/requestevent' }, { 'ev', '/event' },
            { 'cev', '/cancel requestevent' }, { 'lm', '/leavemission' }, { 'lpb', '/leavepaintball' }, { 'not', '/notifications' },
            { 'bk', '/bunker' }, { 'cb', '/cancel bunker' }, { 'ha', '/heal' }, { 'gj', '/getjob' },
            { 'wk', '/work' }, { 'en', '/engine' }, { 'dt', '/duty' }, { 'sk', '/skins' },
        }
        imgui.NewLine()
        for i, s in ipairs(simple) do
            if (i - 1) % 4 ~= 0 then imgui.SameLine() end
            if btn('/' .. s[1] .. '##sim' .. s[1], 150, 28, 'normal') then CMD[s[1]]('') end
            tip(s[2])
        end
    elseif S.scTab == 2 then
        wrapText(C.dim, 'Cate gloante cumperi cu /bg pentru fiecare arma (0 = nu cumperi). Se salveaza automat in NRHelper.ini.')
        imgui.Spacing()
        for _, w in ipairs(WEAPONS) do
            imgui.AlignTextToFramePadding()
            colText(C.accent, w.key)
            imgui.SameLine(130)
            imgui.PushItemWidth(120)
            if imgui.InputInt('##ammo' .. w.key, ammo[w.key], 10, 50) then
                local v = math.max(0, math.min(999, ammo[w.key][0]))
                ammo[w.key][0] = v
                iniSet('BuyGun', w.key, v)
            end
            imgui.PopItemWidth()
        end
        imgui.Spacing()
        if btn(I('GUN', 'Cumpara acum  (/bg)') .. '##bgrun', 0, 30, 'primary') then CMD.bg('') end
    elseif S.scTab == 3 then
        wrapText(C.dim, 'Pana la 6 mesaje trimise la rand cu /sal (de ex. /r Salut sau /f Salutare). Lasa gol ce nu vrei sa trimiti.')
        imgui.Spacing()
        for i = 1, 6 do
            colText(C.accent, 'Chat' .. i)
            textInput('sal' .. i, salBuf[i], -1, i == 1 and '/r Salut tuturor!' or '')
        end
        imgui.Spacing()
        if btn(I('FLOPPY_DISK', 'Salveaza') .. '##salsave', 0, 30, 'primary') then
            for i = 1, 6 do iniSet('SALUT', 'Chat' .. i, trim(ascii(ffi.string(salBuf[i])))) end
            printStringNow('~g~Salutul a fost salvat!', 1500)
        end
        imgui.SameLine()
        if btn(I('HAND', 'Trimite acum  (/sal)') .. '##salrun', 0, 30, 'normal') then CMD.sal('') end
    else
        wrapText(C.dim, 'Vinde ziare automat: trimite /deliver <id> <pret> fiecarui jucator din apropiere.')
        imgui.Spacing()
        colText(C.dim, 'Pret / ziar')
        imgui.PushItemWidth(200)
        if imgui.SliderInt('##dprice', cfg.deliver_price, 1000, 5000, '%d$') then saveCfg() end
        colText(C.dim, 'Raza (metri)')
        if imgui.SliderInt('##ddist', cfg.deliver_dist, 3, 50) then saveCfg() end
        imgui.PopItemWidth()
        imgui.Spacing()
        if btn(I('NEWSPAPER', 'Vinde ziare  (/ziare)') .. '##zrun', 0, 30, 'primary') then CMD.ziare('') end
    end
end

-- ---------------------------------------------------------------- AJUTOR
local HELP_PAGES = { 'Comenzi principale', 'Concursuri & Interviuri', 'Scurtaturi', 'Updates' }

local function helpSection(sec, cw)
    if sec.title ~= '' then
        imgui.Spacing()
        colText(C.yellow, sec.title)
        imgui.Separator()
    end
    for _, r in ipairs(sec.rows) do
        local wide = imgui.CalcTextSize(r[1]).x + 14 > cw
        colText(C.accent, r[1])
        if r[2] ~= '' then
            if wide then
                imgui.Indent(14)
                wrapText(C.text, r[2])
                imgui.Unindent(14)
            else
                imgui.SameLine(cw)
                imgui.BeginGroup()
                wrapText(C.text, r[2])
                imgui.EndGroup()
            end
        end
    end
end

PAGES[TAB.help] = function()
    pageHeader('CIRCLE_INFO', 'Ajutor', 'Informatiile despre comenzi, /cocmd, /shc si /updates.')
    -- centrare: latimea tab-urilor + (pe prima pagina) butoanele RO / EN
    local st = imgui.GetStyle()
    local helpNames = {}
    for i, n in ipairs(HELP_PAGES) do helpNames[i] = n end
    if U.state == 'available' then helpNames[4] = 'Updates  (NOU)' end
    local total = (#helpNames - 1) * st.ItemSpacing.x
    for _, n in ipairs(helpNames) do total = total + imgui.CalcTextSize(n).x + 2 * st.FramePadding.x end
    if S.helpPage == 1 then total = total + 24 + 44 + st.ItemSpacing.x + 44 end
    centerX(total)
    local clicked = subTabs(helpNames, S.helpPage, 'hlp')
    if clicked then S.helpPage = clicked end
    if S.helpPage == 1 then
        imgui.SameLine(0, 24)
        if btn('RO##hro', 44, 30, S.helpLang == 'ro' and 'primary' or 'normal') then S.helpLang = 'ro' end
        imgui.SameLine()
        if btn('EN##hen', 44, 30, S.helpLang == 'en' and 'primary' or 'normal') then S.helpLang = 'en' end
    end
    imgui.Spacing()
    local data
    if S.helpPage == 1 then data = HELP[S.helpLang]
    elseif S.helpPage == 2 then data = HELP.co
    elseif S.helpPage == 3 then data = HELP.shc
    else data = HELP.upd end
    local cw = 230
    if S.helpPage == 4 then
        imgui.Spacing()
        colText(C.yellow, I('CLOUD_ARROW_DOWN', 'Actualizare automata (GitHub)'))
        imgui.Separator()
        imgui.Spacing()
        colText(C.dim, 'Versiune instalata:')
        imgui.SameLine()
        colText(C.text, 'v' .. VERSION)
        if U.state == 'checking' then
            colText(C.accent, I('ROTATE', 'Se verifica pe GitHub...'))
        elseif U.state == 'uptodate' then
            colText(C.accent, I('CIRCLE_CHECK', 'Ai ultima versiune (v' .. tostring(U.remote) .. ').'))
            if U.checkedAt then colText(C.dim, 'Ultima verificare: ' .. U.checkedAt) end
        elseif U.state == 'available' then
            colText(C.yellow, I('CIRCLE_ARROW_UP', 'Versiune noua disponibila: v' .. tostring(U.remote)))
        elseif U.state == 'applied' then
            colText(C.accent, I('CIRCLE_CHECK', 'Actualizat! Se reincarca scriptul...'))
        elseif U.state == 'error' then
            colText(C.red, I('TRIANGLE_EXCLAMATION', 'Eroare'))
            wrapText(C.dim, tostring(U.err or ''))
        else
            colText(C.dim, 'Nu s-a verificat inca.')
        end
        imgui.Spacing()
        if U.state == 'available' then
            if btn(I('DOWNLOAD', 'Update la v' .. tostring(U.remote)) .. '##updgo', 230, 32, 'primary') then applyUpdate() end
            imgui.SameLine()
        end
        local busy = (U.state == 'checking' or U.state == 'applied')
        if btn(I('ARROW_ROTATE_RIGHT', 'Verifica acum') .. '##updchk', 170, 32, 'normal', busy) then checkUpdate(true) end
        imgui.Spacing()
        colText(C.dim, 'Sursa:')
        wrapText(C.dim, updateUrl())
        imgui.Spacing()
    end
    for _, sec in ipairs(data) do helpSection(sec, cw) end
    imgui.Spacing()
    colText(C.yellow, 'CONTRIBUTII: allecsei')
end

-- ---------------------------------------------------------------- SETARI
local function saveTheme()
    iniSet('NRHelper', 'Theme', cfg.theme[0])
    iniSet('NRHelper', 'Background', cfg.bg[0])
    iniSet('NRHelper', 'Accent', rgbHex(cfg.accent))
    for _, c in ipairs(THCOL) do iniSet('NRHelper', c[2], rgbHex(TH[c[1]])) end
    for _, n in ipairs(THNUM) do iniSet('NRHelper', n[2], TH[n[1]][0]) end
    for _, b in ipairs(THBOOL) do iniSet('NRHelper', b[2], TH[b[1]][0] and 1 or 0) end
    themeDirty = true
end

-- ajutoare pentru centrarea paginii de setari
local function textW(label)
    return imgui.CalcTextSize((label:gsub('##.*', ''))).x
end
local function centerText(col, text)
    centerX(textW(text))
    colText(col, text)
end
-- latimea unui bloc de controale cu eticheta in dreapta (toate pornesc de la acelasi x)
local function blockW(control, labels)
    local widest = 0
    for _, l in ipairs(labels) do widest = math.max(widest, textW(l)) end
    return control + imgui.GetStyle().ItemInnerSpacing.x + widest
end

local function drawThemeSettings()
    if fonts.h2 then imgui.PushFont(fonts.h2) end
    centerText(C.accent, I('PALETTE', 'Tema'))
    if fonts.h2 then imgui.PopFont() end
    centerText(C.dim, 'Culoare principala')
    centerRow(#THEMES, 96)
    for i, t in ipairs(THEMES) do
        if i > 1 then imgui.SameLine() end
        local col = hexcol(t.accent)
        imgui.PushStyleColor(imgui.Col.Button, mul(col.x, col.y, col.z, 0.48))
        imgui.PushStyleColor(imgui.Col.ButtonHovered, mul(col.x, col.y, col.z, 0.64))
        imgui.PushStyleColor(imgui.Col.ButtonActive, mul(col.x, col.y, col.z, 0.78))
        local label = (cfg.theme[0] == i) and I('CHECK', t.name) or t.name
        if imgui.Button(label .. '##theme' .. i, V2(96, 30)) then
            cfg.accent[0], cfg.accent[1], cfg.accent[2] = col.x, col.y, col.z
            cfg.theme[0] = i
            setRGB(TH.accent2, t.accent2)
            saveTheme()
        end
        imgui.PopStyleColor(3)
    end
    imgui.Spacing()
    centerText(C.dim, 'Gradiente predefinite')
    centerRow(#GRADS, 96)
    for i, g in ipairs(GRADS) do
        if i > 1 then imgui.SameLine() end
        local x, y = hexcol(g.accent), hexcol(g.accent2)
        local states = {}
        for j, f in ipairs({ 0.55, 0.7, 0.85 }) do
            states[j] = { mul(x.x, x.y, x.z, f), mul(y.x, y.y, y.z, f) }
        end
        local painted = gradButton(g.name, 96, 30, states)
        if painted then
            imgui.PushStyleColor(imgui.Col.Button, C.transparent)
            imgui.PushStyleColor(imgui.Col.ButtonHovered, C.transparent)
            imgui.PushStyleColor(imgui.Col.ButtonActive, C.transparent)
        end
        if imgui.Button(g.name .. '##grad' .. i, V2(96, 30)) then
            setRGB(cfg.accent, g.accent)
            setRGB(TH.accent2, g.accent2)
            cfg.theme[0] = 0
            TH.gradBtn[0] = true
            saveTheme()
        end
        if painted then imgui.PopStyleColor(3) end
    end

    -- culorile se aplica pe loc si se salveaza cand dai drumul la mouse
    local function changed()
        themeDirty = true
        S.themePending = true
    end
    imgui.Spacing()
    -- doua coloane alaturate: culorile in stanga, efectele in dreapta
    local colorW, sliderW, gap = 220, 160, 32
    local labels = { 'Culoare principala' }
    for _, c in ipairs(THCOL) do labels[#labels + 1] = c[4] end
    local leftW = blockW(colorW, labels)
    labels = {}
    for _, n in ipairs(THNUM) do labels[#labels + 1] = n[6] end
    local rightW = blockW(sliderW, labels)
    for _, o in ipairs(THBOOL) do
        rightW = math.max(rightW, blockW(imgui.GetFrameHeight(), { o[4] }))
    end
    local function columnTitle(text, width)
        imgui.SetCursorPosX(imgui.GetCursorPosX() + math.max(0, math.floor((width - textW(text)) / 2)))
        colText(C.dim, text)
    end

    centerX(leftW + gap + rightW)
    imgui.BeginGroup()
    columnTitle('Culori personalizate', leftW)
    imgui.PushItemWidth(colorW)
    if imgui.ColorEdit3('Culoare principala##accentpick', cfg.accent) then
        cfg.theme[0] = 0
        changed()
    end
    for _, c in ipairs(THCOL) do
        if imgui.ColorEdit3(c[4] .. '##th' .. c[1], TH[c[1]]) then
            if c[1] == 'accent2' then cfg.theme[0] = 0 end
            changed()
        end
    end
    imgui.PopItemWidth()
    imgui.EndGroup()

    imgui.SameLine(0, gap)
    imgui.BeginGroup()
    columnTitle('Efecte', rightW)
    for _, o in ipairs(THBOOL) do
        if imgui.Checkbox(o[4] .. '##th' .. o[1], TH[o[1]]) then saveTheme() end
    end
    imgui.PushItemWidth(sliderW)
    for _, n in ipairs(THNUM) do
        if imgui.SliderInt(n[6] .. '##th' .. n[1], TH[n[1]], n[4], n[5]) then changed() end
    end
    imgui.PopItemWidth()
    imgui.EndGroup()
    if S.themePending and not imgui.IsMouseDown(0) then
        S.themePending = false
        saveTheme()
    end
    imgui.Spacing()
    centerText(C.dim, 'Fundal')
    centerRow(#BGS, 110)
    for i, bgd in ipairs(BGS) do
        if i > 1 then imgui.SameLine() end
        local label = (cfg.bg[0] == i - 1) and I('CHECK', bgd.name) or bgd.name
        if btn(label .. '##bgsel' .. i, 110, 30, (cfg.bg[0] == i - 1) and 'primary' or 'normal') then
            cfg.bg[0] = i - 1
            saveTheme()
        end
    end
    imgui.Spacing()
    centerRow(1, 220)
    if btn(I('ARROW_ROTATE_RIGHT', 'Reseteaza tema') .. '##themereset', 220, 28, 'normal') then
        local t = THEMES[1]
        local col = hexcol(t.accent)
        cfg.accent[0], cfg.accent[1], cfg.accent[2] = col.x, col.y, col.z
        cfg.theme[0] = 1
        cfg.bg[0] = 0
        for _, c in ipairs(THCOL) do setRGB(TH[c[1]], c[3]) end
        for _, n in ipairs(THNUM) do TH[n[1]][0] = n[3] end
        for _, o in ipairs(THBOOL) do TH[o[1]][0] = o[3] end
        saveTheme()
    end
end

local function keyBindRow(label, field)
    imgui.AlignTextToFramePadding()
    colText(C.text, label)
    imgui.SameLine(230)
    local waiting = (S.bindWait == field)
    local txt = waiting and 'Apasa o tasta...' or keyName(KEYS[field])
    if btn(txt .. '##kb_' .. field, 190, 28, waiting and 'primary' or 'normal') then
        S.bindWait = (not waiting) and field or nil
        S.bindSkip = true
    end
    imgui.SameLine()
    if btn('Sterge##kbc_' .. field, 70, 28, 'danger', KEYS[field] == 0) then
        KEYS[field] = 0
        saveCfg()
    end
end

PAGES[TAB.set] = function()
    pageHeader('GEAR', 'Setari', 'Setarile se salveaza automat in NRHelper.ini.')
    colText(C.accent, I('STOPWATCH', 'Timere & afisare'))
    wrapText(C.dim, 'Timerul de 3 minute (anunturile tale) si cel de 1 minut (anunturile colegilor).')
    imgui.Spacing()
    if imgui.Checkbox('Afiseaza timerul pe ecran', cfg.show_timer) then saveCfg() end
    if imgui.Checkbox('Timer pentru ultimul anunt publicat  (/lio)', cfg.last_ad) then
        if not cfg.last_ad[0] then S.lastAt = nil end
        saveCfg()
    end
    imgui.Spacing()
    imgui.Separator()
    imgui.Spacing()
    colText(C.accent, I('KEYBOARD', 'Taste rapide'))
    wrapText(C.dim, 'Click pe buton, apoi apasa tasta dorita (Esc = anuleaza). Tastele merg doar cand meniul, chatul si dialogurile sunt inchise.')
    keyBindRow('Vinde ziare  (/ziare)', 'ziare')
    keyBindRow('/repair + /refill  (/rr)', 'rr')
    imgui.Spacing()
    imgui.Separator()
    imgui.Spacing()
    colText(C.accent, I('UP_DOWN_LEFT_RIGHT', 'Pozitia timerului pe ecran'))
    local presets = {
        { 'Dreapta-jos', 992, 985 }, { 'Dreapta-sus', 992, 15 }, { 'Stanga-jos', 8, 985 },
        { 'Stanga-sus', 8, 15 }, { 'Centru-sus', 500, 15 }, { 'Centru-jos', 500, 985 },
    }
    for i, pr in ipairs(presets) do
        if i > 1 then imgui.SameLine() end
        if btn(pr[1] .. '##tpre' .. i, 128, 26, 'normal') then
            cfg.timer_x[0], cfg.timer_y[0] = pr[2], pr[3]
            saveCfg()
        end
    end
    -- X si Y: acelasi latime totala ca randul de butoane (3 butoane + 3 butoane)
    local sp = 10
    pcall(function() sp = imgui.GetStyle().ItemSpacing.x end)
    local sliderW = (6 * 128 + 5 * sp - sp) / 2
    imgui.PushItemWidth(sliderW)
    if imgui.SliderInt('##tx', cfg.timer_x, 0, 1000, 'Orizontal (X):  %d') then saveCfg() end
    imgui.SameLine()
    if imgui.SliderInt('##ty', cfg.timer_y, 0, 1000, 'Vertical (Y):  %d') then saveCfg() end
    imgui.PopItemWidth()
    imgui.Spacing()
    imgui.SetCursorPosX(math.max(0, (imgui.GetWindowWidth() - 220) / 2))
    if S.moveTimer then
        if btn(I('CHECK', 'Gata - salveaza pozitia') .. '##tmove', 220, 28, 'primary') then
            S.moveTimer = false
            saveCfg()
        end
        imgui.SetCursorPosX(math.max(0, (imgui.GetWindowWidth() - 220) / 2))
        colText(C.dim, 'Trage timerul cu mouse-ul.')
    else
        if btn(I('HAND', 'Muta timerul cu mouse-ul') .. '##tmove', 220, 28, 'normal') then S.moveTimer = true end
    end
    imgui.Spacing()
    imgui.Separator()
    imgui.Spacing()
    colText(C.dim, 'Pauza intre mesajele trimise (ms)  -  0 = ca in varianta CLEO')
    imgui.PushItemWidth(260)
    if imgui.SliderInt('##linedelay', cfg.line_delay, 0, 1500) then saveCfg() end
    imgui.PopItemWidth()
    imgui.Spacing()
    imgui.Separator()
    drawThemeSettings()
    imgui.Spacing()
    imgui.Separator()
    colText(C.dim, 'Fisier setari:')
    wrapText(C.text, INI_PATH)
    imgui.Spacing()
    if btn(I('ARROW_ROTATE_RIGHT', 'Reincarca scriptul  (/reloadnr)') .. '##reload', 0, 30, 'normal') then CMD.reloadnr('') end
    imgui.Spacing()
    imgui.Separator()
    colText(C.accent, 'News Reporters Helper  v' .. VERSION)
    colText(C.dim, 'Script original (CLEO): allecsei')
    colText(C.dim, 'Conversie Lua: mimgui + fAwesome6')
end

-- ---------------------------------------------------------------- FEREASTRA PRINCIPALA
local TABS = {
    { 'HOUSE',       'Acasa' },
    { 'NEWSPAPER',   'Anunturi' },
    { 'BULLHORN',    'Anunturi gratuite' },
    { 'BOX_ARCHIVE', 'Pachet' },
    { 'MICROPHONE',  'Live & Interviuri' },
    { 'TROPHY',      'Concursuri' },
    { 'BOLT',        'Scurtaturi' },
    { 'CIRCLE_INFO', 'Ajutor' },
    { 'GEAR',        'Setari' },
}

local function navButton(idx, t)
    local active = S.tab == idx
    local painted = active and TH.gradBtn[0] and gradButton('', -1, 36, TH.grad.primary)
    imgui.PushStyleColor(imgui.Col.Button, (active and not painted) and C.navActive or C.transparent)
    imgui.PushStyleColor(imgui.Col.ButtonHovered, painted and C.transparent or C.navHover)
    imgui.PushStyleColor(imgui.Col.ButtonActive, painted and C.transparent or C.navActive)
    imgui.PushStyleVarVec2(imgui.StyleVar.ButtonTextAlign, V2(0, 0.5))
    if imgui.Button(I(t[1], t[2]) .. '##nav' .. idx, V2(-1, 36)) then S.tab = idx end
    imgui.PopStyleVar()
    imgui.PopStyleColor(3)
end

local function drawSidebar()
    if fonts.h2 then imgui.PushFont(fonts.h2) end
    colText(C.accent, I('NEWSPAPER', 'NR Helper'))
    if fonts.h2 then imgui.PopFont() end
    colText(C.dim, 'News Reporters  v' .. VERSION)
    imgui.Separator()
    imgui.Spacing()
    for i, t in ipairs(TABS) do navButton(i, t) end
    imgui.SetCursorPosY(imgui.GetWindowHeight() - 62)
    imgui.Separator()
    if S.timer > -1 then
        colText(C.orange, I('STOPWATCH', timerText(S.timer)))
    else
        colText(C.accent, I('CIRCLE_CHECK', 'Timer liber'))
    end
    if U.state == 'available' then
        colText(C.yellow, I('CIRCLE_ARROW_UP', 'Update v' .. tostring(U.remote)))
    else
        colText(C.dim, 'allecsei')
    end
end

local function drawMain()
    local avail = imgui.GetContentRegionAvail()
    imgui.BeginChild('##nr_side', V2(210, avail.y), true,
        imgui.WindowFlags.NoScrollbar + imgui.WindowFlags.NoScrollWithMouse)
    drawSidebar()
    imgui.EndChild()
    imgui.SameLine()
    imgui.BeginChild('##nr_content', V2(0, avail.y), false)
    local page = PAGES[S.tab]
    if page then page() end
    imgui.EndChild()
end

local TIMER_FLAGS = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize
    + imgui.WindowFlags.AlwaysAutoResize + imgui.WindowFlags.NoScrollbar
    + imgui.WindowFlags.NoMove + imgui.WindowFlags.NoSavedSettings
    + (imgui.WindowFlags.NoFocusOnAppearing or 0) + (imgui.WindowFlags.NoInputs or 0)

imgui.OnInitialize(function()
    local imio = imgui.GetIO()
    imio.IniFilename = nil
    local fontPath = getFolderPath(0x14) .. '\\segoeui.ttf'
    local hasFont = doesFileExist(fontPath)
    local iconRanges
    local function addFont(size)
        local f
        if hasFont then f = imio.Fonts:AddFontFromFileTTF(fontPath, size)
        else f = imio.Fonts:AddFontDefault() end
        if okfa then
            pcall(function()
                local fcfg = imgui.ImFontConfig()
                fcfg.MergeMode = true
                fcfg.PixelSnapH = true
                iconRanges = iconRanges or new.ImWchar[3](fa.min_range, fa.max_range, 0)
                imio.Fonts:AddFontFromMemoryCompressedBase85TTF(fa.get_font_data_base85('solid'), size - 1, fcfg, iconRanges)
            end)
        end
        return f
    end
    fonts.base  = addFont(16)
    fonts.h2    = addFont(20)
    fonts.title = addFont(26)
    fonts.iconRanges = iconRanges
    buildTheme()
    setupStyle()
    themeDirty = false
end)

imgui.OnFrame(function() return S.win[0] end, function()
    if themeDirty then
        buildTheme()
        setupStyle()
        themeDirty = false
    end
    local sw, sh = getScreenResolution()
    imgui.SetNextWindowPos(V2(sw / 2, sh / 2), imgui.Cond.FirstUseEver, V2(0.5, 0.5))
    imgui.SetNextWindowSize(V2(1120, 740), imgui.Cond.Always)
    if fonts.base then imgui.PushFont(fonts.base) end
    if imgui.Begin(I('NEWSPAPER', 'News Reporters Helper') .. '  v' .. VERSION .. '###nrmain', S.win, imgui.WindowFlags.NoCollapse + imgui.WindowFlags.NoResize) then
        if TH.gradBg[0] then
            -- de sus (culoare) spre jos (fundalul normal), sub bara de titlu
            local p, size = imgui.GetWindowPos(), imgui.GetWindowSize()
            local B, k = hexcol(PAL.bg.win), TH.bgPower[0] / 100
            local function mix(r, g, b) return V4(B.x + (r - B.x) * k, B.y + (g - B.y) * k, B.z + (b - B.z) * k, 1) end
            local left = mix(cfg.accent[0], cfg.accent[1], cfg.accent[2])
            local right = mix(TH.accent2[0], TH.accent2[1], TH.accent2[2])
            if TH.ok then
                TH.ok = pcall(function()
                    local u = imgui.ColorConvertFloat4ToU32
                    imgui.GetWindowDrawList():AddRectFilledMultiColor(
                        V2(p.x + 1, p.y + imgui.GetFrameHeight()), V2(p.x + size.x - 1, p.y + size.y - 10),
                        u(left), u(right), u(B), u(B))
                end)
            end
        end
        drawMain()
    end
    imgui.End()
    if fonts.base then imgui.PopFont() end
end)

-- timerul de pe ecran (inlocuieste textdraw-ul "3m:00s for next NEWS")
local TIMER_FLAGS_MOVE = imgui.WindowFlags.NoTitleBar + imgui.WindowFlags.NoResize
    + imgui.WindowFlags.AlwaysAutoResize + imgui.WindowFlags.NoScrollbar
    + imgui.WindowFlags.NoSavedSettings

local timerDragging = false

imgui.OnFrame(function()
    if S.moveTimer and not S.win[0] then S.moveTimer = false end
    return S.moveTimer or (cfg.show_timer[0] and (S.timer > -1 or (cfg.last_ad[0] and lastActive())))
end, function(self)
    self.HideCursor = not S.moveTimer
    local sw, sh = getScreenResolution()
    local fx, fy = cfg.timer_x[0] / 1000, cfg.timer_y[0] / 1000
    imgui.SetNextWindowPos(V2(fx * sw, fy * sh), imgui.Cond.Always, V2(fx, fy))
    if fonts.base then imgui.PushFont(fonts.base) end
    imgui.PushStyleVarFloat(imgui.StyleVar.WindowRounding, 10)
    imgui.PushStyleColor(imgui.Col.WindowBg, hexcol(PAL.bg.win, 0.85))
    imgui.Begin('##nr_timer', nil, S.moveTimer and TIMER_FLAGS_MOVE or TIMER_FLAGS)
    local shown = false
    if cfg.last_ad[0] and lastActive() then
        colText(C.dim, 'Ultimul anunt acum')
        imgui.SameLine()
        colText(C.text, lastClock())
        imgui.SameLine()
        colText(C.dim, 'de la')
        imgui.SameLine()
        colText(C.yellow, S.lastNick)
        shown = true
    elseif S.moveTimer and cfg.last_ad[0] then
        -- in modul de mutare aratam si randul 'ultimul anunt', chiar daca nu exista inca unul
        colText(C.dim, 'Ultimul anunt acum')
        imgui.SameLine()
        colText(C.text, '00:00')
        imgui.SameLine()
        colText(C.dim, 'de la')
        imgui.SameLine()
        colText(C.yellow, 'Nume_Reporter')
        imgui.SameLine()
        colText(C.dim, '(previzualizare)')
    end
    if S.timer > -1 then
        colText(C.text, timerText(S.timer))
        imgui.SameLine()
        colText(C.accent, (S.timerSrc == 'coleg') and 'for next NEWS  (coleg)' or 'for next NEWS')
        imgui.ProgressBar(S.timer / math.max(1, S.timerTotal), V2(200, 5), '')
        shown = true
    end
    if S.timer <= -1 and (S.moveTimer or not shown) then
        colText(C.text, '03m:00s')
        imgui.SameLine()
        colText(C.accent, 'for next NEWS  (previzualizare)')
        imgui.ProgressBar(0.6, V2(200, 5), '')
    end
    if S.moveTimer then
        -- fereastra e repozitionata in fiecare cadru din cfg, asa ca tragerea o calculam din mouse
        local pos, size, m = imgui.GetWindowPos(), imgui.GetWindowSize(), imgui.GetMousePos()
        if not timerDragging and imgui.IsMouseClicked(0) and imgui.IsWindowHovered() then
            timerDragging = { x = m.x - pos.x, y = m.y - pos.y }
        end
        if timerDragging then
            if imgui.IsMouseDown(0) then
                local rx, ry = sw - size.x, sh - size.y
                if rx > 1 then cfg.timer_x[0] = math.max(0, math.min(1000, math.floor((m.x - timerDragging.x) / rx * 1000 + 0.5))) end
                if ry > 1 then cfg.timer_y[0] = math.max(0, math.min(1000, math.floor((m.y - timerDragging.y) / ry * 1000 + 0.5))) end
            else
                timerDragging = false
                saveCfg()
            end
        end
    else
        timerDragging = false
    end
    imgui.End()
    imgui.PopStyleColor(1)
    imgui.PopStyleVar(1)
    if fonts.base then imgui.PopFont() end
end)

-- ---------------------------------------------------------------------
--  Chat: detectam anunturile NR ("NR Nick: ...") pentru timerul ultimului anunt
-- ---------------------------------------------------------------------
if okev then
    function sampev.onServerMessage(color, text)
        if type(text) == 'string' then
            local clean = text:gsub('{%x%x%x%x%x%x}', '')
            local nick = clean:match('^NR%s+([^%s:%(]+)%s*[:%(]')
            if nick then
                if cfg.last_ad[0] then
                    S.lastAt = os.clock()
                    S.lastNick = nick
                end
                -- news publicat de un coleg (nu de mine) -> timer de 1 minut
                if nick:lower() ~= tostring(myNick() or ''):lower() then
                    startColleagueTimer()
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------
--  Taste rapide (/ziare si /rr) + captarea tastei noi din Setari
-- ---------------------------------------------------------------------
local function try(f)
    local ok, r = pcall(f)
    return ok and r
end

local function hotkeysAllowed()
    if S.win[0] or S.bindWait then return false end
    return not (try(sampIsChatInputActive) or try(sampIsDialogActive)
        or try(isPauseMenuActive) or try(sampIsCursorActive))
end

local function handleKeys()
    if S.bindWait then
        if S.bindSkip then S.bindSkip = false return end
        if not S.win[0] then S.bindWait = nil return end
        for code = 3, 254 do   -- 1 si 2 = click stanga/dreapta (le ignoram)
            if wasKeyPressed(code) then
                if code == 27 then
                    S.bindWait = nil           -- Esc = anuleaza
                else
                    for k, v in pairs(KEYS) do  -- o tasta nu poate face doua lucruri
                        if v == code and k ~= S.bindWait then KEYS[k] = 0 end
                    end
                    KEYS[S.bindWait] = code
                    S.bindWait = nil
                    saveCfg()
                end
                return
            end
        end
        return
    end
    if not hotkeysAllowed() then return end
    if KEYS.ziare ~= 0 and wasKeyPressed(KEYS.ziare) then CMD.ziare('') end
    if KEYS.rr ~= 0 and wasKeyPressed(KEYS.rr) then CMD.rr('') end
end

-- =====================================================================
--  MAIN
-- =====================================================================
function main()
    if not isSampLoaded() or not isSampfuncsLoaded() then return end
    while not isSampAvailable() do wait(100) end

    loadCfg()
    loadIntv()
    loadQuiz()
    loadAmmo()
    loadSal()
    loadPachet()
    registerAll()
    U.nextAuto = os.clock() + 8   -- prima verificare de update la cateva secunde dupa pornire

    if not okev then
        msg('({ff0000}NRHelper{FFFFFF}) Lipseste libraria samp.events (SAMP.Lua): timerul ultimului anunt nu va functiona.')
    end

    -- mesajul de intrare
    -- 17 semne pe titlu si 15 pe ultimul rand, ca sa iasa de aceeasi lungime
    local line = CH.brand .. '================='
    sampAddChatMessage(line .. CH.hi .. ' NEWS REPORTERS HELPER ' .. line, -1)
    sampAddChatMessage(CH.ok .. '  + ' .. CH.text .. 'Modul s-a incarcat cu succes. Spor la stiri!', -1)
    sampAddChatMessage(CH.hi .. '  > ' .. CH.warn .. '/nrhelp ' .. CH.text .. '- meniu   ' .. CH.dim .. '|   '
        .. CH.warn .. '/cocmd ' .. CH.text .. '- concursuri si interviuri', -1)
    sampAddChatMessage(CH.brand .. '=============== ' .. CH.text .. 'Creat de ' .. CH.hi .. 'allecsei ' .. CH.dim .. '| '
        .. CH.text .. 'Discord: ' .. CH.hi .. 'allecsei ' .. CH.brand .. '===============', -1)

    while true do
        wait(0)
        pumpOutbox()
        tickTimer()
        tickUpdate()
        handleKeys()
    end
end
