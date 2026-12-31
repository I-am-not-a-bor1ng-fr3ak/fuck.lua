local sampev = require 'lib.samp.events'
local font_flag = require('moonloader').font_flag
local vkeys = require 'vkeys'

local encoding_ok, encoding = pcall(require, 'encoding')
if encoding_ok then encoding.default = 'CP1251' end

local function utf8ToCp1251(s)
    if not s or s == "" then return "" end
    if encoding_ok and encoding.UTF8 then
        local ok, res = pcall(function() return encoding.UTF8:decode(s) end)
        if ok and type(res) == "string" and res ~= "" then return res end
    end
    return s
end

local ffi_ok, ffi = pcall(require, 'ffi')
if ffi_ok then
    pcall(ffi.cdef, [[
        typedef struct _STARTUPINFOA {
            unsigned long cb; char* lpReserved; char* lpDesktop; char* lpTitle;
            unsigned long dwX; unsigned long dwY; unsigned long dwXSize; unsigned long dwYSize;
            unsigned long dwXCountChars; unsigned long dwYCountChars; unsigned long dwFillAttribute;
            unsigned long dwFlags; unsigned short wShowWindow; unsigned short cbReserved2;
            unsigned char* lpReserved2; void* hStdInput; void* hStdOutput; void* hStdError;
        } STARTUPINFOA, *LPSTARTUPINFOA;
        typedef struct _PROCESS_INFORMATION {
            void* hProcess; void* hThread; unsigned long dwProcessId; unsigned long dwThreadId;
        } PROCESS_INFORMATION, *LPPROCESS_INFORMATION;
        int CreateProcessA(const char*, char*, void*, void*, int, unsigned long, void*, const char*, STARTUPINFOA*, PROCESS_INFORMATION*);
        unsigned long WaitForSingleObject(void*, unsigned long);
        int CloseHandle(void*);
    ]])
end

local SCRIPT_VERSION = "2.6.0"

local upd = {
    manifest_url = "https://raw.githubusercontent.com/I-am-not-a-bor1ng-fr3ak/fuck.lua/main/version.json",
    manifest_file = "moonloader/fuck_version.json",
    new_file = "moonloader/fuck.lua.new",
    bak_file = "moonloader/fuck.lua.bak",
    err_file = "moonloader/fuck_update.log",
    ps_script = "moonloader/fuck_dl.ps1",
    running = false
}

local sms = {
    use_random = true,
    custom_text = "твоя душа принадлежит мне",
    last_idx = 0,
    file = "moonloader/fuck_phrases.txt",
    phrases = {
        "твоя душа принадлежит мне",
        "твоя душа теперь в моей коллекции",
        "сними грим, ты не вывозишь",
        "спс за бесплатный фраг, заходи еще",
        "приятного отдыха на койке, брат",
        "ты вообще мышку в руки брал?",
        "минус душа, плюс один в статистику",
        "клоунада закончилась, отдыхай",
        "душа слабая, но для коллекции сойдет",
        "это был разминочный бот или реальный игрок?"
    }
}

local cfg = {
    binds_file = "moonloader/fuck_binds.txt",
    key_drugs = 0x58,
    key_sbiv = 0x56,
    sbiv_mode = 1,
    max_hp_limit = 160,
    hp_per_gram = 10,
    anti_lomka = true,
    death_handled = false,
    waiting_bind = nil,
    last_v_sbiv = 0,
    last_lomka_clear = 0,
    last_cop_tick = 0
}

local mw = {
    file = "moonloader/fuck_most_wanted.txt",
    raw_cache = "moonloader/fbi_mw_api.json",
    ps_script = "moonloader/mw_fetch.ps1",
    err_log = "moonloader/mw_fetch.log",
    url = "https://ru.fbi-evolve.com/api/v1/most-wanted/all/public",
    list = {},
    last_sync = "не синхронизировано",
    last_error = "",
    sync_running = false,
    menu_tab = "info",
    minimized = false,
    selected_info = 1,
    nick_cache = {},
    nick_cache_t = 0,
    sorted_cache = {},
    sorted_cache_t = 0
}

local mdc = {
    enabled = false, debug = false, delay_ms = 1800, min_delay_ms = 1450, max_delay_ms = 4500,
    ok_streak = 0, last_send_t = 0, flood_backoff_until = 0, ttl = 60.0, near_dist = 22.0,
    near_ttl = 8.0, clean_ttl = 12.0, max_dist = 180.0, show_clean_tag = false,
    cops = {}, wanted = {}, wanted_db = {}, clean = {}, announced_wanted = {}, blips = {},
    waiting = false, silent = false, pid = -1, req_seq = 0, req_id = -1, req_sent_at = 0,
    dialog_ttl = 3.5, t = 0
}

local heli = { enabled = true, key = 0x73, active = false, car = 0, x = 0, y = 0, z = 0, heading = 0 }
local cam = {
    enabled = true, flymode = 0, bubble = false, antiwarning = true, speed = 1.0,
    pos = { x = 0, y = 0, z = 0 }, ang_z = 0.0, ang_y = 0.0, radar_hud = 0, f10_pressed = false
}
local cop = {
    enabled = true, su_stars = 2, su_reason = "попытка скрыться от ПО", cmd_delay_ms = 1350,
    tracked_id = -1, tracked_time = 0, arm_delay = 1.05, ax = 0, ay = 0, az = 0,
    last_action_id = -1, last_action_time = 0, running = false, clear_cd = 0, block_notify_t = 0,
    trigger_speed = 5.5, trigger_dist = 9.0, paid_until = {}, paid_grace = 20.0, ejected = {},
    last_cmd_t = 0, pending_kind = nil, pending_tid = -1, pending_sent_at = 0,
    su_ok_tid = -1, cuff_ok_tid = -1, retry = { su = false, cuff = false }
}
local drug = { enabled = true, cooldown = 60.0, timer_end = 0, ready_end = 0, last_cmd_t = 0 }
local state = {
    last_attacker = "", last_int_change = 0, active = true, show_menu = false,
    last_sent_id = -1, last_sent_t = 0, souls = 0, souls_file = "moonloader/fuck_souls.txt",
    streak = 0, last_kill_t = 0, streak_timeout = 18.0, show_welcome = false, welcome_t = 0,
    welcome_dur = 4.0, show_banner = false, banner_t = 0, banner_dur = 3.0,
    killed_nick = "", streak_text = "", streak_w = 0, streak_col = 0xFF00FF00,
    banner_tex = nil, dota_streams = {}, dota_warned = false
}
local ui = { sw = 0, sh = 0, cx = 0, cy = 0, title_w = 0, sub_w = 0, aim_x = 0, aim_y = 0, timer_x = 0, timer_y = 0, fonts = {} }

local weapon_ranges = {
    [22] = 35.0, [23] = 35.0, [24] = 35.0, [25] = 40.0, [26] = 35.0, [27] = 40.0,
    [28] = 35.0, [29] = 45.0, [30] = 70.0, [31] = 90.0, [32] = 35.0, [33] = 100.0, [34] = 300.0
}
local cop_skins = {
    [71]=true,[163]=true,[164]=true,[165]=true,[166]=true,[265]=true,[266]=true,[267]=true,
    [280]=true,[281]=true,[282]=true,[283]=true,[284]=true,[285]=true,[286]=true,[287]=true,
    [288]=true,[300]=true,[301]=true,[302]=true,[306]=true,[307]=true,[309]=true,[310]=true,[311]=true
}
local info_items = {
    { tag = "Fuck [ВКЛ]", title = "/fuck", desc = { "Главный переключатель скрипта.", "", "Авто-SMS, сбор душ, озвучка Dota 2, антифриз инты, Drug Timer и MDC Radar." } },
    { tag = "Most Wanted (/fuckmw)", title = "Most Wanted (/fuckmw)", desc = { "Синхронизирует активных suspects с ru.fbi-evolve.com по /fuckmw sync.", "", "Показывает [ID] или [не в игре] и причину." } },
    { tag = "MDC Radar (/fuckmdc)", title = "MDC Radar (/fuckmdc)", desc = { "Пробивает ближайших (без копов), пишет розыск в чат и рисует метку." } },
    { tag = "Завис вертолёта (F4)", title = "Завис heli (F4)", desc = { "Фиксирует вертолёт в воздухе по F4. Отключить: /fuckheli." } },
    { tag = "CamHack (Z+1 / Z+2)", title = "CamHack (Z+1/Z+2)", desc = { "Включить: Z + 1. Выключить: Z + 2. WASD, Space/Shift, +/-, F10." } },
    { tag = "Cop Auto-Reaction", title = "Cop Auto-Reaction", desc = { "Реакция на попытку уехать при штрафе. Снятие: Alt+ПКМ." } },
    { tag = "Анти-ломка", title = "Анти-ломка", desc = { "Блокирует сообщения и анимации ломки. Команда: /fuckantilomka." } },
    { tag = "Выбор сбива (/piss)", title = "Выбор сбива", desc = { "Два режима: Прогр. и /piss." } }
}
local lomka_anims = { crckdeth1 = true, crckdeth3 = true }
local inactive_statuses = { SUSPECT_CAUGHT=true, CAUGHT=true, CLOSED=true, ARCHIVED=true, DONE=true, COMPLETED=true, RESOLVED=true }
local active_statuses = { ORDER_ASSIGNED=true, ACTIVE=true, WANTED=true, SEARCH=true, OPEN=true }

local function trimStr(s) return (s or ""):match("^%s*(.-)%s*$") end
local function isSampInputBlocked()
    if not isSampAvailable() then return false end
    return sampIsChatInputActive() or sampIsDialogActive() or (isSampfuncsConsoleActive and isSampfuncsConsoleActive())
end
local function isModDown(vk)
    if vk == 0x10 then return isKeyDown(0x10) or isKeyDown(0xA0) or isKeyDown(0xA1) end
    if vk == 0x11 then return isKeyDown(0x11) or isKeyDown(0xA2) or isKeyDown(0xA3) end
    if vk == 0x12 then return isKeyDown(0x12) or isKeyDown(0xA4) or isKeyDown(0xA5) end
    return isKeyDown(vk)
end
local function getMySampIdSafe()
    if not doesCharExist(PLAYER_PED) then return -1 end
    local ok, id = pcall(sampGetPlayerIdByCharHandle, PLAYER_PED)
    return (ok and type(id) == "number" and id >= 0) and id or -1
end
local function getTargetingCharSafe()
    if not PLAYER_HANDLE or not getCharPlayerIsTargeting then return false, nil end
    local ok, valid, tp = pcall(getCharPlayerIsTargeting, PLAYER_HANDLE)
    if ok and valid and tp and tp ~= 0 and doesCharExist(tp) then return true, tp end
    return false, nil
end
local function isCopPlayer(id)
    if type(id) ~= "number" or id < 0 or not sampIsPlayerConnected(id) then return false end
    if mdc.cops[id] then return true end
    if sampGetPlayerColor then
        local ok, col = pcall(sampGetPlayerColor, id)
        if ok and type(col) == "number" then
            local r = bit.band(bit.rshift(col, 16), 0xFF)
            local g = bit.band(bit.rshift(col, 8), 0xFF)
            local b = bit.band(col, 0xFF)
            if b >= 165 and r <= 80 and g <= 170 then mdc.cops[id] = true; return true end
        end
    end
    local ok_ped, ped = pcall(sampGetCharHandleBySampPlayerId, id)
    if ok_ped and ped and doesCharExist(ped) then
        local ok_m, model = pcall(getCharModel, ped)
        if ok_m and cop_skins[model] then mdc.cops[id] = true; return true end
    end
    local nick = (sampGetPlayerNickname(id) or ""):lower()
    if nick:find("fbi") or nick:find("sapd") or nick:find("lspd") or nick:find("sfpd") or nick:find("lvpd") or nick:find("police") then
        mdc.cops[id] = true; return true
    end
    return false
end
local function getAliveEnemyPed(id, my_id)
    if id == my_id or not sampIsPlayerConnected(id) then mdc.cops[id] = nil; return nil end
    if sampIsPlayerNpc and sampIsPlayerNpc(id) then return nil end
    if isCopPlayer(id) then return nil end
    local r, ped = sampGetCharHandleBySampPlayerId(id)
    if not r or not doesCharExist(ped) or ped == PLAYER_PED or isCharDead(ped) then return nil end
    return ped
end
local function getMskDateTimeSafe() return os.date("!%d.%m.%Y %H:%M:%S МСК", os.time() + 3 * 3600) end
local function getGameDirSafe()
    if getGameDirectory then
        local ok, dir = pcall(getGameDirectory)
        if ok and type(dir) == "string" and dir ~= "" then return dir:gsub("[\\/]+$", "") end
    end
    return "."
end
local function getAbsPath(rel)
    local clean, base = rel:gsub("/", "\\"), getGameDirSafe()
    return base == "." and clean or (base .. "\\" .. clean)
end
local function runHiddenCommandWait(cmd_line, timeout_ms)
    if not ffi_ok then return false end
    local si = ffi.new("STARTUPINFOA"); si.cb = ffi.sizeof("STARTUPINFOA")
    local pi = ffi.new("PROCESS_INFORMATION")
    local buf = ffi.new("char[?]", #cmd_line + 1); ffi.copy(buf, cmd_line)
    if ffi.C.CreateProcessA(nil, buf, nil, nil, 0, 0x08000000, nil, nil, si, pi) == 0 then return false end
    ffi.C.WaitForSingleObject(pi.hProcess, timeout_ms or 9000)
    ffi.C.CloseHandle(pi.hThread); ffi.C.CloseHandle(pi.hProcess)
    return true
end
local function getPlayerCarSafe(ped)
    if not doesCharExist(ped) or not isCharInAnyCar(ped) then return 0 end
    local ok, car = pcall(storeCarCharIsInNoSave, ped)
    return (ok and car and car ~= 0 and doesVehicleExist(car)) and car or 0
end
local function isCarDriverPed(ped, car)
    if not ped or ped == 0 or not doesCharExist(ped) or not car or car == 0 or not doesVehicleExist(car) then return false end
    if getDriverOfCar then local ok, d = pcall(getDriverOfCar, car); if ok then return d == ped end end
    return false
end
local function getDistanceToPlayerIdSafe(tid)
    if not doesCharExist(PLAYER_PED) or tid < 0 or not sampIsPlayerConnected(tid) then return math.huge end
    local ok, ped = pcall(sampGetCharHandleBySampPlayerId, tid)
    if not ok or not ped or not doesCharExist(ped) then return math.huge end
    local mx, my, mz = getCharCoordinates(PLAYER_PED); local tx, ty, tz = getCharCoordinates(ped)
    return getDistanceBetweenCoords3d(mx, my, mz, tx, ty, tz)
end
local function setMdcDelayMs(ms)
    mdc.delay_ms = math.max(mdc.min_delay_ms, math.min(mdc.max_delay_ms, math.floor(tonumber(ms) or 1800)))
    mdc.ok_streak = 0
end
local function startDrugTimer(seconds, now)
    if not drug.enabled then return end
    local cd = tonumber(seconds) or drug.cooldown
    if cd <= 0 then return end
    drug.timer_end = (now or os.clock()) + cd; drug.ready_end = 0
end
local function isSelfDrugServerMessage(_, low, now)
    local my_id = getMySampIdSafe(); local msg_id = tonumber(low:match("%[(%d+)%]"))
    if msg_id and my_id >= 0 and msg_id ~= my_id then return false end
    if low:find("вы употребили") or low:find("вы использовали") or low:find("вы приняли")
        or low:find("следующее употребление") or low:find("ограничение на употребление") or low:find("нельзя употреблять") then return true end
    return (now - (drug.last_cmd_t or 0)) <= 3.5 and (low:find("нарко") or low:find("употреб") or low:find("грам"))
end

local function parseVersionTuple(v)
    local a, b, c = tostring(v or "0.0.0"):match("(%d+)%.?(%d*)%.?(%d*)")
    return tonumber(a) or 0, tonumber(b) or 0, tonumber(c) or 0
end
local function isRemoteVersionNewer(rv, lv)
    local ra, rb, rc = parseVersionTuple(rv); local la, lb, lc = parseVersionTuple(lv)
    if ra ~= la then return ra > la end; if rb ~= lb then return rb > lb end; return rc > lc
end
local function psDownloadFile(url, out_rel)
    if not ffi_ok then return false, "FFI недоступен" end
    local err_abs = getAbsPath(upd.err_file):gsub("'", "''")
    local ec = io.open(getAbsPath(upd.err_file), "wb"); if ec then ec:write(""); ec:close() end
    local ps = table.concat({
        "param([string]$Url, [string]$OutFile)",
        "try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12",
        "  $r = Invoke-WebRequest -Uri $Url -Headers @{ 'User-Agent' = 'Mozilla/5.0' } -TimeoutSec 10 -UseBasicParsing",
        "  [System.IO.File]::WriteAllBytes($OutFile, $r.RawContentStream.ToArray())",
        "} catch { [System.IO.File]::WriteAllText('" .. err_abs .. "', $_.Exception.Message, [System.Text.Encoding]::UTF8) }"
    }, "\r\n")
    local pf = io.open(getAbsPath(upd.ps_script), "wb"); if not pf then return false, "не удалось создать ps1" end
    pf:write(ps); pf:close()
    runHiddenCommandWait(string.format('powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "%s" -Url "%s" -OutFile "%s"', getAbsPath(upd.ps_script), url, getAbsPath(out_rel)), 12000)
    wait(60)
    local ef = io.open(getAbsPath(upd.err_file), "r"); local err_txt = ef and trimStr((ef:read("*a") or ""):gsub("[\r\n]+", " ")) or ""; if ef then ef:close() end
    return err_txt == "", err_txt
end
local function rollbackFuckScript()
    local bf = io.open(getAbsPath(upd.bak_file), "rb"); if not bf then sampAddChatMessage("{FF5555}[Fuck.lua UPD] {FFFFFF}Бэкап не найден.", -1); return end
    local data = bf:read("*a") or ""; bf:close()
    if #data < 4096 then sampAddChatMessage("{FF5555}[Fuck.lua UPD] {FFFFFF}Бэкап повреждён.", -1); return end
    local target = doesFileExist(getAbsPath("moonloader/fuck.lua")) and "moonloader/fuck.lua" or "moonloader/fuck_3.lua"
    local wf = io.open(getAbsPath(target), "wb"); if not wf then sampAddChatMessage("{FF5555}[Fuck.lua UPD] {FFFFFF}Не удалось восстановить скрипт.", -1); return end
    wf:write(data); wf:close()
    sampAddChatMessage("{00FF00}[Fuck.lua UPD] {FFFFFF}Откат выполнен, перезагружаю...", -1)
    if thisScript() and thisScript().reload then thisScript():reload() end
end
function checkAndUpdateFuckScript(only_check, silent_if_same)
    if upd.running then if not silent_if_same then sampAddChatMessage("{FFFF00}[Fuck.lua UPD] {FFFFFF}Проверка уже идёт...", -1) end; return end
    if not only_check and (cop.running or mdc.waiting) then sampAddChatMessage("{FFFF00}[Fuck.lua UPD] {FFFFFF}Дождитесь завершения MDC/Cop.", -1); return end
    upd.running = true
    if not silent_if_same then sampAddChatMessage("{00FF00}[Fuck.lua UPD] {FFFFFF}Проверяю обновления...", -1) end
    lua_thread.create(function()
        local ok, err = psDownloadFile(upd.manifest_url, upd.manifest_file)
        if not ok then if not silent_if_same then sampAddChatMessage("{FF5555}[Fuck.lua UPD] {FFFFFF}Ошибка манифеста: " .. err, -1) end; upd.running = false; return end
        local mf = io.open(getAbsPath(upd.manifest_file), "r"); local raw = mf and (mf:read("*a") or "") or ""; if mf then mf:close() end
        local rv, dl = raw:match('"version"%s*:%s*"([^"]+)"'), raw:match('"url"%s*:%s*"([^"]+)"')
        if not rv or not dl or dl == "" then if not silent_if_same then sampAddChatMessage("{FF5555}[Fuck.lua UPD] {FFFFFF}Некорректный version.json.", -1) end; upd.running = false; return end
        if not isRemoteVersionNewer(rv, SCRIPT_VERSION) then
            if not silent_if_same then sampAddChatMessage(string.format("{00FF00}[Fuck.lua UPD] {FFFFFF}Установлена актуальная версия (%s).", SCRIPT_VERSION), -1) end
            upd.running = false; return
        end
        sampAddChatMessage(string.format("{FFFF00}[Fuck.lua UPD] {FFFFFF}Найдена версия {00FF00}%s {FFFFFF}(текущая: %s).", rv, SCRIPT_VERSION), -1)
        if only_check then sampAddChatMessage("{78909C}Для установки введите /fuckupdate", -1); upd.running = false; return end
        local ok_dl, err_dl = psDownloadFile(dl, upd.new_file)
        if not ok_dl then sampAddChatMessage("{FF5555}[Fuck.lua UPD] {FFFFFF}Ошибка скачивания: " .. err_dl, -1); upd.running = false; return end
        local nf = io.open(getAbsPath(upd.new_file), "rb"); local code = nf and (nf:read("*a") or "") or ""; if nf then nf:close() end
        if #code < 4096 or code:match("^%s*<") or code:find("404: Not Found", 1, true) then sampAddChatMessage("{FF5555}[Fuck.lua UPD] {FFFFFF}Скачан некорректный файл.", -1); upd.running = false; return end
        local target = doesFileExist(getAbsPath("moonloader/fuck.lua")) and "moonloader/fuck.lua" or "moonloader/fuck_3.lua"
        local cur = io.open(getAbsPath(target), "rb")
        if cur then local cd = cur:read("*a") or ""; cur:close(); local bak = io.open(getAbsPath(upd.bak_file), "wb"); if bak then bak:write(cd); bak:close() end end
        local out = io.open(getAbsPath(target), "wb"); if not out then sampAddChatMessage("{FF5555}[Fuck.lua UPD] {FFFFFF}Файл занят.", -1); upd.running = false; return end
        out:write(code); out:close(); os.remove(getAbsPath(upd.new_file))
        sampAddChatMessage("{00FF00}[Fuck.lua UPD] {FFFFFF}Обновлено до " .. rv .. ", перезагружаю...", -1)
        upd.running = false
        if thisScript() and thisScript().reload then thisScript():reload() end
    end)
end

local function mdcClearBlip(id) local b = mdc.blips[id]; if b then if doesBlipExist(b) then removeBlip(b) end; mdc.blips[id] = nil end end
local function mdcClearAll() for id in pairs(mdc.blips) do mdcClearBlip(id) end end
local function mdcReset() mdc.waiting, mdc.silent, mdc.pid, mdc.req_id = false, false, -1, -1 end
local function mdcMarkClean(id, now)
    if type(id) ~= "number" or id < 0 then return end
    local nick = sampIsPlayerConnected(id) and (sampGetPlayerNickname(id) or "") or ""
    if nick ~= "" then mdc.wanted_db[nick:lower()] = nil end
    mdc.wanted[id], mdc.announced_wanted[id] = nil, nil; mdc.clean[id] = now or os.clock(); mw.sorted_cache_t = 0
    mdcClearBlip(id); if mdc.waiting and mdc.pid == id then mdcReset() end
end
local function clearCopPendingState() cop.pending_kind, cop.pending_tid, cop.pending_sent_at = nil, -1, 0 end
local function clearCopTarget(reason, mark_paid_id, now)
    now = now or os.clock()
    if mark_paid_id and mark_paid_id >= 0 then cop.paid_until[mark_paid_id] = now + cop.paid_grace end
    if cop.tracked_id == -1 then return end
    local old = cop.tracked_id; cop.tracked_id, cop.tracked_time, cop.ax, cop.ay, cop.az = -1, 0, 0, 0, 0
    if reason then sampAddChatMessage("{FFFF00}[Fuck.lua Cop] {FFFFFF}Цель снята (ID " .. old .. ") — " .. reason, -1) end
end
local function clearWantedForId(id, now, reason)
    if type(id) ~= "number" or id < 0 then return end
    mdcMarkClean(id, now); if cop.tracked_id == id then clearCopTarget(reason, nil, now) end
end
function findPlayerIdByNick(nick)
    if not nick or nick == "" or not isSampAvailable() then return -1 end
    local t = nick:lower()
    for id = 0, 1003 do if sampIsPlayerConnected(id) then local pn = sampGetPlayerNickname(id); if pn and pn:lower() == t then return id end end end
    return -1
end
local function removeArrestedFromWantedDb(nick, pid, now, reason)
    now = now or os.clock(); local rpid = tonumber(pid); local cn = trimStr(nick or "")
    if cn == "" and rpid and rpid >= 0 and sampIsPlayerConnected(rpid) then cn = sampGetPlayerNickname(rpid) or "" end
    if (not rpid or rpid < 0) and cn ~= "" then local f = findPlayerIdByNick(cn); if f >= 0 then rpid = f end end
    local removed = false
    if cn ~= "" then local k = cn:lower(); if mdc.wanted_db[k] then mdc.wanted_db[k] = nil; removed = true end end
    if rpid and rpid >= 0 then
        if mdc.wanted[rpid] or mdc.clean[rpid] or mdc.blips[rpid] or mdc.announced_wanted[rpid] then removed = true end
        clearWantedForId(rpid, now, reason or "арестован")
    end
    if removed then
        mw.sorted_cache_t = 0
        sampAddChatMessage(string.format("{00FF00}[Fuck.lua WD] {FFFFFF}%s удалён из списка (%s).", cn ~= "" and cn or ("ID " .. tostring(rpid)), reason or "арестован"), -1)
    end
end
local function mdcEnsureWantedBlip(id, ped)
    local b = mdc.blips[id]
    if not b or not doesBlipExist(b) then
        local ok, nb = pcall(addBlipForChar, ped)
        if ok and nb and nb ~= 0 then
            pcall(changeBlipColour, nb, 0xFF0000FF); pcall(setBlipAsFriendly, nb, false)
            if changeBlipScale then pcall(changeBlipScale, nb, 2) end; mdc.blips[id] = nb
        end
    end
end
local function mdcNextId(now)
    if not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) then return -1 end
    local mx, my, mz = getCharCoordinates(PLAYER_PED); local best_id, best_score = -1, math.huge
    local my_id = getMySampIdSafe(); local max_sq, near_sq = mdc.max_dist * mdc.max_dist, mdc.near_dist * mdc.near_dist
    for id = 0, 1003 do
        local ped = getAliveEnemyPed(id, my_id)
        if ped then
            local tx, ty, tz = getCharCoordinates(ped); local dx, dy, dz = tx - mx, ty - my, tz - mz; local dsq = dx*dx + dy*dy + dz*dz
            if dsq <= max_sq then
                local w, c = mdc.wanted[id], mdc.clean[id]
                local ttl = (dsq <= near_sq) and mdc.near_ttl or mdc.ttl
                local c_ttl = (dsq <= near_sq) and math.min(mdc.clean_ttl, mdc.near_ttl) or mdc.clean_ttl
                if (not w and not c) or (w and (now - w.t) > ttl) or (c and (now - c) > c_ttl) then
                    local sc = dsq + ((w or c) and 900.0 or 0.0); if sc < best_score then best_score, best_id = sc, id end
                end
            end
        elseif mdc.wanted[id] or mdc.clean[id] or mdc.blips[id] then
            mdc.wanted[id], mdc.clean[id], mdc.announced_wanted[id] = nil, nil, nil; mdcClearBlip(id)
        end
    end
    return best_id
end
local function drawMdcRadar()
    if not state.active or not mdc.enabled or not doesCharExist(PLAYER_PED) then return end
    local mx, my, mz = getCharCoordinates(PLAYER_PED); local my_id = getMySampIdSafe(); local seen = {}
    for id, d in pairs(mdc.wanted) do
        local ped = getAliveEnemyPed(id, my_id)
        if ped then
            seen[id] = true; mdcEnsureWantedBlip(id, ped)
            local car = getPlayerCarSafe(ped); local tx, ty, tz = getCharCoordinates(ped); local z_off, prefix = 1.15, ""
            if car ~= 0 then local vx, vy, vz = getCarCoordinates(car); if vx then tx, ty, tz, z_off = vx, vy, vz, 1.85 end; prefix = "[CAR] " end
            if isPointOnScreen(tx, ty, tz + z_off, 0.5) then
                local sx, sy = convert3DCoordsToScreen(tx, ty, tz + z_off)
                if sx then
                    local nick = sampGetPlayerNickname(id) or ("ID " .. id); local dist = getDistanceBetweenCoords3d(mx, my, mz, tx, ty, tz)
                    local afk = (sampIsPlayerPaused and sampIsPlayerPaused(id)) and " [AFK]" or ""
                    local lbl = string.format("%s[%d*] %s [%d]%s (%.0f м)", prefix, d.stars, nick, id, afk, dist)
                    renderDrawBox(sx - 6, sy - 6, 12, 12, car ~= 0 and 0xFFFF0000 or 0xFFFF2400); renderDrawBox(sx - 3, sy - 3, 6, 6, 0xFFFFFFFF)
                    renderFontDrawText(ui.fonts.dist, lbl, sx - math.floor(renderGetFontDrawTextLength(ui.fonts.dist, lbl) / 2), sy - 25, 0xFFFF2400)
                    renderFontDrawText(ui.fonts.dist, d.crime, sx - math.floor(renderGetFontDrawTextLength(ui.fonts.dist, d.crime) / 2), sy - 39, 0xFFFFD700)
                end
            end
        else mdcClearBlip(id) end
    end
    if mdc.show_clean_tag then
        for id in pairs(mdc.clean) do
            if not seen[id] then
                local ped = getAliveEnemyPed(id, my_id)
                if ped then
                    local tx, ty, tz = getCharCoordinates(ped)
                    if isPointOnScreen(tx, ty, tz + 1.1, 0.5) then
                        local sx, sy = convert3DCoordsToScreen(tx, ty, tz + 1.1)
                        if sx then local lbl = "ID " .. id .. " [ЧИСТ]"; renderFontDrawText(ui.fonts.dist, lbl, sx - math.floor(renderGetFontDrawTextLength(ui.fonts.dist, lbl) / 2), sy - 20, 0xFF66FF66) end
                    end
                end
            end
        end
    end
    for id in pairs(mdc.blips) do if not seen[id] then mdcClearBlip(id) end end
end

local function refreshNickIdCache(now)
    now = now or os.clock(); if (now - mw.nick_cache_t) < 2.5 then return end
    mw.nick_cache_t, mw.nick_cache = now, {}; if not isSampAvailable() then return end
    for id = 0, 1003 do if sampIsPlayerConnected(id) then local pn = sampGetPlayerNickname(id); if pn and pn ~= "" then mw.nick_cache[pn:lower()] = id end end end
end
local function getSortedWantedDb(now)
    now = now or os.clock(); if (now - mw.sorted_cache_t) < 0.5 then return mw.sorted_cache end
    local items = {}; for _, v in pairs(mdc.wanted_db) do items[#items + 1] = v end
    table.sort(items, function(a, b) return a.stars > b.stars end)
    mw.sorted_cache, mw.sorted_cache_t = items, now; return items
end
local function decodeJsonEscapes(str)
    if not str then return "" end
    return (str:gsub("\\u(%x%x%x%x)", function(hex)
        local cp = tonumber(hex, 16); if not cp then return "" end
        if cp < 0x80 then return string.char(cp) end
        if cp < 0x800 then return string.char(0xC0 + math.floor(cp/64), 0x80 + (cp%64)) end
        return string.char(0xE0 + math.floor(cp/4096), 0x80 + (math.floor(cp/64)%64), 0x80 + (cp%64))
    end):gsub('\\"', '"'):gsub("\\\\", "\\"))
end
local function parseMostWantedPayload(raw, is_cache)
    local result, seen = {}, {}; if not raw or raw == "" then return result end
    for line in raw:gmatch("[^\r\n]+") do
        local c = trimStr(line)
        if c ~= "" and not c:match("^#") then
            local nick, reason = c:match("^([^|]+)|%s*(.+)$")
            if nick and nick:find("_") then local k = trimStr(nick):lower(); if not seen[k] then seen[k] = true; result[#result + 1] = { nick = trimStr(nick), reason = trimStr(reason) ~= "" and trimStr(reason) or "Розыск FBI" } end end
        end
    end
    if #result > 0 and is_cache then return result end
    for obj in raw:gmatch("%b{}") do
        if not (obj:match('"rang"%s*:') and obj:match('"agentNo"%s*:')) then
            local st_v = obj:match('"status"%s*:%s*"([^"]*)"')
            local ok_s = (not st_v or st_v == "") or (not inactive_statuses[st_v:upper()] and (active_statuses[st_v:upper()] or st_v:upper():find("ACTIVE") or st_v:upper():find("WANTED")))
            local nick = ok_s and obj:match('"nick"%s*:%s*"([^"]+)"')
            if nick and nick:find("_") then
                nick = trimStr(utf8ToCp1251(decodeJsonEscapes(nick))); local k = nick:lower()
                if not seen[k] then seen[k] = true; local r = trimStr(utf8ToCp1251(decodeJsonEscapes(obj:match('"mainViolation"%s*:%s*"([^"]*)"') or "Розыск FBI"))); result[#result + 1] = { nick = nick, reason = r ~= "" and r or "Розыск FBI" } end
            end
        end
    end
    return result
end
local function loadMostWantedCache()
    local f = io.open(mw.file, "r"); if not f then return false end
    local p = parseMostWantedPayload(f:read("*a") or "", true); f:close()
    if #p > 0 then mw.list = p; if mw.last_sync == "не синхронизировано" then mw.last_sync = "кэш" end; return true end
    return false
end
function syncMostWantedFromSite(silent)
    if mw.sync_running then if not silent then sampAddChatMessage("{FFFF00}[Fuck.lua MW] {FFFFFF}Синхронизация уже идёт...", -1) end; return end
    if not ffi_ok then if not silent then sampAddChatMessage("{FF5555}[Fuck.lua MW] {FFFFFF}FFI недоступен.", -1) end; return end
    mw.sync_running = true
    if not silent then sampAddChatMessage("{00FF00}[Fuck.lua MW] {FFFFFF}Запрашиваю список с сайта...", -1) end
    lua_thread.create(function()
        local err_abs = getAbsPath(mw.err_log):gsub("'", "''")
        local ps = table.concat({
            "param([string]$Url, [string]$OutFile)",
            "try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12",
            "  $r = Invoke-WebRequest -Uri $Url -Headers @{ 'User-Agent' = 'Mozilla/5.0' } -TimeoutSec 8 -UseBasicParsing",
            "  [System.IO.File]::WriteAllText($OutFile, [System.Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()), [System.Text.Encoding]::new($false))",
            "} catch { [System.IO.File]::WriteAllText('" .. err_abs .. "', $_.Exception.Message, [System.Text.Encoding]::new($false)) }"
        }, "\r\n")
        local pf = io.open(mw.ps_script, "wb"); if pf then pf:write(ps); pf:close() end
        runHiddenCommandWait(string.format('powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "%s" -Url "%s" -OutFile "%s"', getAbsPath(mw.ps_script), mw.url, getAbsPath(mw.raw_cache)), 9000)
        wait(60)
        local f = io.open(mw.raw_cache, "rb"); local body = f and f:read("*a") or ""; if f then f:close() end
        local p = parseMostWantedPayload(body, false)
        local ef = io.open(mw.err_log, "r"); mw.last_error = ef and trimStr((ef:read("*a") or ""):gsub("[\r\n]+", " ")) or ""; if ef then ef:close() end
        if #p > 0 then
            mw.list, mw.last_error, mw.last_sync = p, "", getMskDateTimeSafe()
            local sf = io.open(mw.file, "w"); if sf then for _, v in ipairs(mw.list) do sf:write(v.nick, " | ", v.reason, "\n") end; sf:close() end
            if not silent then sampAddChatMessage("{00FF00}[Fuck.lua MW] {FFFFFF}Активных загружено: {00FF00}" .. #mw.list, -1) end
        elseif loadMostWantedCache() then
            if not silent then sampAddChatMessage("{FFFF00}[Fuck.lua MW] {FFFFFF}Взят кэш: {00FF00}" .. #mw.list, -1) end
        elseif not silent then sampAddChatMessage("{FF5555}[Fuck.lua MW] {FFFFFF}Ошибка API: " .. mw.last_error, -1) end
        mw.sync_running = false
    end)
end
function printMostWantedChat()
    if #mw.list == 0 then loadMostWantedCache() end
    if #mw.list == 0 then sampAddChatMessage("{FFFF00}[Fuck.lua MW] {FFFFFF}Список пуст. Команда: {00FF00}/fuckmw sync", -1); return end
    refreshNickIdCache()
    sampAddChatMessage("{00FF00}[Fuck.lua MW] {FFFFFF}Синхр.: {FFFF00}" .. mw.last_sync .. " {FFFFFF}| Активных: {00FF00}" .. #mw.list, -1)
    for i, item in ipairs(mw.list) do
        local pid = mw.nick_cache[item.nick:lower()]
        sampAddChatMessage(string.format("{FFFF00}%d. {FFFFFF}%s %s {FF5555}- %s", i, item.nick, pid and ("{00FF00}[ID " .. pid .. "]") or "{AAAAAA}[не в игре]", item.reason), -1)
    end
end
function printWantedDbChat()
    local items = getSortedWantedDb(os.clock())
    if #items == 0 then sampAddChatMessage("{FFFF00}[Fuck.lua WD] {FFFFFF}Список пойманных в розыске пуст.", -1); return end
    refreshNickIdCache()
    sampAddChatMessage("{00FF00}[Fuck.lua WD] {FFFFFF}Пойманные в розыске: {00FF00}" .. #items, -1)
    for i, item in ipairs(items) do
        local pid = mw.nick_cache[item.nick:lower()]
        sampAddChatMessage(string.format("{FFFF00}%d. {FFFFFF}%s %s {FF2400}[%d*] {FFD700}- %s", i, item.nick, pid and ("{00FF00}[ID " .. pid .. "]") or "{AAAAAA}[не в игре]", item.stars, item.crime), -1)
    end
end

local function releaseHeliHover()
    if heli.active and heli.car ~= 0 and doesVehicleExist(heli.car) then pcall(freezeCarPosition, heli.car, false) end
    heli.active, heli.car = false, 0
end
local function updateHeliHover()
    if not state.active or not heli.enabled or not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) or not isCharInAnyCar(PLAYER_PED) then releaseHeliHover(); return end
    local car = getPlayerCarSafe(PLAYER_PED); if car == 0 then releaseHeliHover(); return end
    local okm, m = pcall(getCarModel, car); if not okm or not isThisModelAHeli(m) then releaseHeliHover(); return end
    if not isSampInputBlocked() and not state.show_menu and isKeyJustPressed(heli.key) then
        if not heli.active then
            heli.x, heli.y, heli.z = getCarCoordinates(car); heli.car, heli.heading, heli.active = car, getCarHeading(car), true
            pcall(setCarForwardSpeed, car, 0.0); pcall(freezeCarPosition, car, true)
            sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Завис вертолёта: {00FF00}ВКЛ", -1)
        else releaseHeliHover(); sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Завис вертолёта: {FF2400}ВЫКЛ", -1) end
    end
    if heli.active and heli.car == car then
        local cxv, cyv, czv = getCarCoordinates(car)
        if getDistanceBetweenCoords3d(cxv, cyv, czv, heli.x, heli.y, heli.z) > 0.08 then
            pcall(setCarCoordinates, car, heli.x, heli.y, heli.z); pcall(setCarHeading, car, heli.heading); pcall(setCarForwardSpeed, car, 0.0)
        end
    end
end
local function enableCamHack()
    if not doesCharExist(PLAYER_PED) or cam.flymode == 1 then return end
    displayRadar(false); displayHud(false); cam.radar_hud, cam.f10_pressed = 0, false
    cam.pos.x, cam.pos.y, cam.pos.z = getCharCoordinates(PLAYER_PED); cam.ang_z, cam.ang_y = -getCharHeading(PLAYER_PED), 0.0
    setFixedCameraPosition(cam.pos.x, cam.pos.y, cam.pos.z, 0, 0, 0)
    if lockPlayerControl then pcall(lockPlayerControl, true) end; freezeCharPosition(PLAYER_PED, true); cam.flymode = 1
end
local function disableCamHack()
    if cam.flymode == 0 then return end
    displayRadar(true); displayHud(true); cam.radar_hud = 0
    if lockPlayerControl then pcall(lockPlayerControl, false) end
    if doesCharExist(PLAYER_PED) then freezeCharPosition(PLAYER_PED, false); setCharHeading(PLAYER_PED, -cam.ang_z) end
    pcall(restoreCameraJumpcut); if setCameraBehindPlayer then pcall(setCameraBehindPlayer) end; cam.flymode = 0
end
local function updateCamHack()
    if not cam.enabled then disableCamHack(); return end
    if not isSampInputBlocked() and not state.show_menu and isKeyDown(0x5A) then
        if cam.flymode == 0 and isKeyJustPressed(0x31) then enableCamHack(); return
        elseif cam.flymode == 1 and isKeyJustPressed(0x32) then disableCamHack(); return end
    end
    if cam.flymode ~= 1 or not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) or isSampInputBlocked() then return end
    local dx, dy = getPcMouseMovement()
    cam.ang_z = (cam.ang_z + (dx or 0) / 4.0) % 360.0; if cam.ang_z < 0 then cam.ang_z = cam.ang_z + 360.0 end
    cam.ang_y = math.max(-89.0, math.min(89.0, cam.ang_y + (dy or 0) / 4.0))
    local rz, ry = math.rad(cam.ang_z), math.rad(cam.ang_y); local cyv = math.cos(ry)
    local dirx, diry, dirz = math.sin(rz)*cyv, math.cos(rz)*cyv, math.sin(ry); local moved = false
    if isKeyDown(0x57) then cam.pos.x, cam.pos.y, cam.pos.z = cam.pos.x + dirx*cam.speed, cam.pos.y + diry*cam.speed, cam.pos.z + dirz*cam.speed; moved = true end
    if isKeyDown(0x53) then cam.pos.x, cam.pos.y, cam.pos.z = cam.pos.x - dirx*cam.speed, cam.pos.y - diry*cam.speed, cam.pos.z - dirz*cam.speed; moved = true end
    if isKeyDown(0x41) then local r = math.rad(cam.ang_z - 90.0); cam.pos.x, cam.pos.y = cam.pos.x + math.sin(r)*cam.speed, cam.pos.y + math.cos(r)*cam.speed; moved = true end
    if isKeyDown(0x44) then local r = math.rad(cam.ang_z + 90.0); cam.pos.x, cam.pos.y = cam.pos.x + math.sin(r)*cam.speed, cam.pos.y + math.cos(r)*cam.speed; moved = true end
    if isKeyDown(0x20) then cam.pos.z = cam.pos.z + cam.speed; moved = true end
    if isKeyDown(0x10) then cam.pos.z = cam.pos.z - cam.speed; moved = true end
    if moved then setFixedCameraPosition(cam.pos.x, cam.pos.y, cam.pos.z, 0, 0, 0) end
    pointCameraAtPoint(cam.pos.x + dirx, cam.pos.y + diry, cam.pos.z + dirz, 2)
    if isKeyDown(0x79) and not cam.f10_pressed then cam.f10_pressed = true; cam.radar_hud = (cam.radar_hud == 0) and 1 or 0; displayRadar(cam.radar_hud == 1); displayHud(cam.radar_hud == 1)
    elseif wasKeyReleased and wasKeyReleased(0x79) then cam.f10_pressed = false end
    if isKeyDown(187) then cam.speed = cam.speed + 0.01 elseif isKeyDown(189) then cam.speed = math.max(0.01, cam.speed - 0.01) end
end
local function updateAntiLomka(now)
    if not state.active or not cfg.anti_lomka or (now - cfg.last_lomka_clear) < 0.25 then return end
    if not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) or isCharInAnyCar(PLAYER_PED) then return end
    if isCharPlayingAnim(PLAYER_PED, "CRACK", "crckdeth1") or isCharPlayingAnim(PLAYER_PED, "CRACK", "crckdeth3") then cfg.last_lomka_clear = now; clearCharTasksImmediately(PLAYER_PED) end
end

local function resetCopTrackingState() cop.tracked_id, cop.tracked_time, cop.ax, cop.ay, cop.az = -1, 0, 0, 0, 0 end
local function isPaidFineGraceActive(id, now) local e = cop.paid_until[id]; return e ~= nil and now < e end
local function isCopTargetValidForAction(tid, max_dist)
    if not state.active or tid < 0 or not sampIsPlayerConnected(tid) or isCopPlayer(tid) then return false end
    return not max_dist or getDistanceToPlayerIdSafe(tid) <= max_dist
end
local function sendCopCommandFast(kind, tid, cmd, max_dist)
    if not isCopTargetValidForAction(tid, max_dist) then return false end
    local left = (cop.last_cmd_t + (cop.cmd_delay_ms / 1000.0)) - os.clock()
    if left > 0.02 then wait(math.floor(left * 1000)) end
    if not isCopTargetValidForAction(tid, max_dist) then return false end
    cop.last_cmd_t, cop.pending_kind, cop.pending_tid = os.clock(), kind, tid; cop.pending_sent_at = cop.last_cmd_t
    sampSendChat(cmd); return true
end
local function runCopReactionChain(tid)
    cop.running, cop.su_ok_tid, cop.cuff_ok_tid, cop.retry.su, cop.retry.cuff = true, -1, -1, false, false
    lua_thread.create(function()
        local now = os.clock(); local ee = cop.ejected[tid]; local ok_p, ped = pcall(sampGetCharHandleBySampPlayerId, tid)
        if ok_p and ped and doesCharExist(ped) and getPlayerCarSafe(ped) ~= 0 and not (ee and now < ee) and getDistanceToPlayerIdSafe(tid) <= 14.0 then
            sendCopCommandFast("deject", tid, "/deject " .. tid, 14.0); wait(cop.cmd_delay_ms)
        end
        if isCopTargetValidForAction(tid, 65.0) then
            sendCopCommandFast("su", tid, "/su " .. tid .. " " .. cop.su_stars .. " " .. cop.su_reason, 65.0); wait(1350)
            if cop.retry.su and cop.su_ok_tid ~= tid and isCopTargetValidForAction(tid, 65.0) then cop.retry.su = false; sendCopCommandFast("su", tid, "/su " .. tid .. " " .. cop.su_stars .. " " .. cop.su_reason, 65.0); wait(1350) end
        end
        if isCopTargetValidForAction(tid, 12.0) and cop.cuff_ok_tid ~= tid then
            sendCopCommandFast("cuff", tid, "/cuff " .. tid, 12.0); wait(1350)
            if cop.retry.cuff and cop.cuff_ok_tid ~= tid and isCopTargetValidForAction(tid, 12.0) then cop.retry.cuff = false; sendCopCommandFast("cuff", tid, "/cuff " .. tid, 12.0) end
        end
        clearCopPendingState(); cop.running = false
    end)
end
function updateCopTargetTracking(now)
    if not state.active or not cop.enabled or (now - cfg.last_cop_tick) < 0.08 then return end
    cfg.last_cop_tick = now
    for pid, e in pairs(cop.paid_until) do if now > e or not sampIsPlayerConnected(pid) then cop.paid_until[pid] = nil end end
    for pid, e in pairs(cop.ejected) do if now > e or not sampIsPlayerConnected(pid) then cop.ejected[pid] = nil end end
    if not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) or isCharInAnyCar(PLAYER_PED) then resetCopTrackingState(); return end
    if cop.tracked_id ~= -1 then
        if not sampIsPlayerConnected(cop.tracked_id) then resetCopTrackingState()
        elseif isCopPlayer(cop.tracked_id) then clearCopTarget("цель — сотрудник ПО", nil, now)
        elseif isPaidFineGraceActive(cop.tracked_id, now) then clearCopTarget("оплачен штраф", nil, now) end
    end
    local rmb = isKeyDown(0x02)
    if isModDown(0x12) and rmb and not isSampInputBlocked() then clearCopTarget("Alt + ПКМ", nil, now); cop.clear_cd = now + 0.45; return end
    if rmb and now >= cop.clear_cd and not isSampInputBlocked() then
        local cid, my_id = -1, getMySampIdSafe(); local valid, tp = getTargetingCharSafe()
        if valid and tp and not isCharDead(tp) then
            local car = getPlayerCarSafe(tp)
            if car ~= 0 and isCarDriverPed(tp, car) then
                local ok, pid = pcall(sampGetPlayerIdByCharHandle, tp)
                if ok and pid and sampIsPlayerConnected(pid) and pid ~= my_id and not isCopPlayer(pid) and not isPaidFineGraceActive(pid, now) then cid = pid end
            end
        end
        if cid == -1 then
            local mx, my, mz = getCharCoordinates(PLAYER_PED); local bd = 8.0
            for id = 0, 1003 do
                local ped = getAliveEnemyPed(id, my_id)
                if ped and not isPaidFineGraceActive(id, now) then
                    local car = getPlayerCarSafe(ped)
                    if car ~= 0 and isCarDriverPed(ped, car) then
                        local tx, ty, tz = getCharCoordinates(ped); local d = getDistanceBetweenCoords3d(mx, my, mz, tx, ty, tz)
                        if d <= bd then bd, cid = d, id end
                    end
                end
            end
        end
        if cid ~= -1 then
            if cop.tracked_id == -1 then
                local r, ped = sampGetCharHandleBySampPlayerId(cid)
                if r and doesCharExist(ped) then cop.ax, cop.ay, cop.az = getCharCoordinates(ped); cop.tracked_id, cop.tracked_time = cid, now; sampAddChatMessage("{00FF00}[Fuck.lua Cop] {FFFFFF}Цель зафиксирована: {FFFF00}ID " .. cid, -1) end
            elseif cop.tracked_id ~= cid and (now - cop.block_notify_t) >= 1.5 then
                cop.block_notify_t = now; sampAddChatMessage("{FFFF00}[Fuck.lua Cop] {FFFFFF}Снимите текущий таргет (ID " .. cop.tracked_id .. ") через {00FF00}Alt + ПКМ{FFFFFF}!", -1)
            end
        end
    end
    if cop.tracked_id == -1 or cop.running or not sampIsPlayerConnected(cop.tracked_id) then return end
    local r, ped = sampGetCharHandleBySampPlayerId(cop.tracked_id); if not r or not doesCharExist(ped) or isCharDead(ped) then return end
    local car = getPlayerCarSafe(ped); if car == 0 or not isCarDriverPed(ped, car) then cop.ax, cop.ay, cop.az = getCharCoordinates(ped); return end
    local tx, ty, tz = getCharCoordinates(ped)
    if (now - cop.tracked_time) >= cop.arm_delay and (getDistanceBetweenCoords3d(cop.ax, cop.ay, cop.az, tx, ty, tz) >= cop.trigger_dist or getCarSpeed(car) >= cop.trigger_speed) then
        if cop.last_action_id == cop.tracked_id and (now - cop.last_action_time) < 7.0 then return end
        local tid = cop.tracked_id; cop.last_action_id, cop.last_action_time = tid, now; resetCopTrackingState(); runCopReactionChain(tid)
    end
end

local function handlePlayerDeath()
    if cfg.death_handled then return end; cfg.death_handled = true
    releaseHeliHover(); mdcReset(); disableCamHack(); resetCopTrackingState(); clearCopPendingState(); cop.running = false
    state.streak, drug.timer_end, drug.ready_end = 0, 0, 0
end
function sampev.onSendDeathNotification() handlePlayerDeath() end
function sampev.onSendSpawn() cfg.death_handled, drug.timer_end, drug.ready_end = false, 0, 0 end
function sampev.onPlayerQuit(playerId)
    mdc.cops[playerId], mdc.wanted[playerId], mdc.clean[playerId], mdc.announced_wanted[playerId], cop.ejected[playerId] = nil, nil, nil, nil, nil
    mdcClearBlip(playerId); if mdc.waiting and mdc.pid == playerId then mdcReset() end; if cop.tracked_id == playerId then resetCopTrackingState() end
end
function executeSbiv()
    if not doesCharExist(PLAYER_PED) then return end
    if cfg.sbiv_mode == 1 then if not isCharDead(PLAYER_PED) then clearCharTasksImmediately(PLAYER_PED) end
    else sampSendChat("/piss"); lua_thread.create(function() wait(150); if doesCharExist(PLAYER_PED) then clearCharTasksImmediately(PLAYER_PED) end end) end
end
function getNextSmsText()
    if not sms.use_random or #sms.phrases == 0 then return sms.custom_text end
    if #sms.phrases == 1 then sms.last_idx = 1; return sms.phrases[1] end
    local idx; repeat idx = math.random(1, #sms.phrases) until idx ~= sms.last_idx; sms.last_idx = idx; return sms.phrases[idx]
end
local function getDotaSoundPath(fname)
    for _, path in ipairs({ "moonloader/resource/dota/" .. fname, "moonloader/resource/" .. fname }) do if doesFileExist(path) then return path end end
    return nil
end
function triggerDotaStreak(streak)
    local names = { "firstblood.mp3", "announcer_kill_double_01.mp3", "announcer_kill_triple_01.mp3", "announcer_kill_ultra_01.mp3", "announcer_kill_rampage_01.mp3", "holyshit_3.mp3" }
    local idx = math.min(streak, 6)
    if streak == 1 then state.streak_text, state.streak_col = "FIRST BLOOD!", 0xFFFF2400
    elseif streak == 2 then state.streak_text, state.streak_col = "DOUBLE KILL!", 0xFFFFA500
    elseif streak == 3 then state.streak_text, state.streak_col = "TRIPLE KILL!", 0xFF00FF00
    elseif streak == 4 then state.streak_text, state.streak_col = "ULTRA KILL!", 0xFF00BFFF
    elseif streak == 5 then state.streak_text, state.streak_col = "RAMPAGE!", 0xFFFF00FF
    else state.streak_text, state.streak_col = "HOLY SHIT! (" .. streak .. "x)", 0xFFFFD700 end
    state.streak_w = math.floor(renderGetFontDrawTextLength(ui.fonts.streak, state.streak_text) / 2)
    local function playStream(s) if not s or s == 0 then return false end; pcall(setAudioStreamState, s, 0); pcall(setAudioStreamVolume, s, 1.0); return pcall(setAudioStreamState, s, 1) end
    if not playStream(state.dota_streams[idx]) then
        if state.dota_streams[idx] then pcall(releaseAudioStream, state.dota_streams[idx]); state.dota_streams[idx] = nil end
        local path = getDotaSoundPath(names[idx])
        if path then local ok, s = pcall(loadAudioStream, path); if ok and s and s ~= 0 then state.dota_streams[idx] = s; if playStream(s) then return end end
        elseif not state.dota_warned then state.dota_warned = true; sampAddChatMessage("{FF5555}[Fuck.lua] {FFFFFF}Не найден файл озвучки: " .. names[idx], -1) end
        playSound(1139)
    end
end
function processKill(playerId)
    local now = os.clock(); if state.last_sent_id == playerId and (now - state.last_sent_t) < 4.0 then return end
    state.last_sent_id, state.last_sent_t = playerId, now; sampSendChat("/sms " .. playerId .. " " .. getNextSmsText())
    state.souls = state.souls + 1; saveSoulsCount(); state.killed_nick = sampGetPlayerNickname(playerId) or ("ID " .. playerId)
    state.streak = ((now - state.last_kill_t) <= state.streak_timeout) and (state.streak + 1) or 1
    state.last_kill_t, state.banner_t, state.show_banner = now, now, true; triggerDotaStreak(state.streak)
end
function sampev.onSendGiveDamage(playerId, damage)
    if not state.active or type(playerId) ~= "number" or not sampIsPlayerConnected(playerId) or type(damage) ~= "number" or damage <= 0 then return end
    local res, ped = sampGetCharHandleBySampPlayerId(playerId); if not res or not doesCharExist(ped) then return end
    if (sampGetPlayerHealth(playerId) + (getCharArmour(ped) or 0) - damage) > 0 then return end
    lua_thread.create(function()
        wait(200)
        if state.active and sampIsPlayerConnected(playerId) then
            local cr, cp = sampGetCharHandleBySampPlayerId(playerId)
            if cr and doesCharExist(cp) and sampGetPlayerHealth(playerId) <= 0 and (getCharArmour(cp) or 0) <= 0 then processKill(playerId) end
        end
    end)
end
function sampev.onPlayerDeathNotification(killerId, killedId) if state.active and killerId == getMySampIdSafe() and sampIsPlayerConnected(killedId) then processKill(killedId) end end
function sampev.onSendTakeDamage(playerId) if type(playerId) == "number" and playerId >= 0 and sampIsPlayerConnected(playerId) then state.last_attacker = sampGetPlayerNickname(playerId) or "" end end
function sampev.onApplyPlayerAnimation(id, _, animName)
    if not state.active or not cfg.anti_lomka or not lomka_anims[animName] then return end
    local my_id = getMySampIdSafe(); if my_id == -1 or id == my_id then return false end
end
function sampev.onSendAimSync() if cam.flymode == 1 and cam.antiwarning then return false end end
function sampev.onPlayerChatBubble(id, col, dist, dur, msg) if cam.flymode == 1 and cam.bubble then return { id, col, 1488, dur, msg } end end
function sampev.onSetInterior() if state.active then state.last_int_change = os.clock() end end
function sampev.onSetPlayerPos() if state.active then state.last_int_change = os.clock() end end
function sampev.onTogglePlayerControllable(c) if state.active and not c and (os.clock() - state.last_int_change) < 3.0 then return false end end

function sampev.onShowDialog(dialogId, _, title, _, _, text)
    local ct, cx_t = (title or ""):gsub("{%x+}", ""), (text or ""):gsub("{%x+}", "")
    if mdc.debug then sampAddChatMessage(string.format("{AAAAAA}[MDC DEBUG] ID=%d | req=%d (pid=%d) | %s", dialogId, mdc.req_seq, mdc.req_id, ct), -1) end
    if not mdc.waiting or not mdc.silent then return end
    local now = os.clock(); if (now - (mdc.req_sent_at or 0)) > mdc.dialog_ttl then mdcReset(); return end
    if ct:find("Полицейский планшет") or cx_t:find("Ур%. розыска:") or cx_t:find("Преступление:") or cx_t:lower():find("не в розыске") then
        local tid, low_t = mdc.req_id, cx_t:lower()
        if (low_t:find("доступ запрещ") or low_t:find("нельзя пробить") or low_t:find("нет доступа")) and tid >= 0 then
            mdc.cops[tid] = true; mdc.wanted[tid], mdc.clean[tid], mdc.announced_wanted[tid] = nil, nil, nil; mdcClearBlip(tid)
            if cop.tracked_id == tid then clearCopTarget("цель — сотрудник ПО", nil, now) end
            mdcReset(); sampSendDialogResponse(dialogId, 0, -1, ""); return false
        end
        local stars = tonumber(cx_t:match("Ур%.%s*розыска:%s*(%d+)")) or 0
        local crime = trimStr((cx_t:match("Преступление:%s*([^\r\n]+)") or ""):gsub("%s+$", ""))
        local is_clean = low_t:find("не в розыске") or low_t:find("розыска нет") or low_t:find("не числится") or low_t:find("уровень розыска:%s*0")
        if tid >= 0 and sampIsPlayerConnected(tid) then
            if stars > 0 and not is_clean and crime ~= "" then
                local prev = mdc.wanted[tid]; local nick = sampGetPlayerNickname(tid) or ("ID " .. tid)
                mdc.wanted[tid], mdc.clean[tid] = { stars = stars, crime = crime, t = now }, nil
                mdc.wanted_db[nick:lower()] = { nick = nick, id = tid, stars = stars, crime = crime, seen_time = getMskDateTimeSafe() }; mw.sorted_cache_t = 0
                local ann = mdc.announced_wanted[tid]
                if not ann or ann.stars ~= stars or ann.crime ~= crime or (now - ann.t) > mdc.ttl or not prev then
                    mdc.announced_wanted[tid] = { stars = stars, crime = crime, t = now }
                    sampAddChatMessage(string.format("{FF5555}[MDC] {FFFFFF}%s {FFFF00}[%d] {FFFFFF}| Звёзд: {FF2400}%d* {FFFFFF}| Статья: {FFD700}%s", nick, tid, stars, crime), -1)
                end
            else mdcMarkClean(tid, now) end
        end
        mdcReset(); mdc.ok_streak = (mdc.ok_streak or 0) + 1; sampSendDialogResponse(dialogId, 0, -1, ""); return false
    end
end

function sampev.onServerMessage(_, text)
    if not state.active or type(text) ~= "string" then return end
    local clean = text:gsub("{%x+}", ""); local low = clean:lower()
    if low:find("мочеиспускан") then return false end
    if cfg.anti_lomka and (text:find("У Вас началась ломка", 1, true) or text:find("Принять зелёную растительность", 1, true) or low:find("ломка")) then return false end
    local now = os.clock()
    if low:find("не флуд") or low:find("слишком часто") then
        cop.last_cmd_t = now
        if cop.pending_kind and (now - cop.pending_sent_at) <= 2.2 then
            if cop.pending_kind == "su" then cop.retry.su = true elseif cop.pending_kind == "cuff" then cop.retry.cuff = true end
        end
        if mdc.enabled then
            mdcReset(); mdc.ok_streak = 0; mdc.delay_ms = math.min(mdc.max_delay_ms, mdc.delay_ms + 450)
            mdc.flood_backoff_until = now + 3.8 + (math.random(0, 120) / 100)
            if (now - (mdc.last_send_t or 0)) < 5.0 then return false end
        end
    end
    local ep = tonumber(clean:match("вытащили из машины[^%d]*(%d+)")) or tonumber(clean:match("%[(%d+)%]"))
    if low:find("вытащили из машины") and ep then cop.ejected[ep] = now + 6.0 end
    if cop.pending_kind == "su" and (now - cop.pending_sent_at) <= 3.0 and (low:find("выдан розыск") or low:find("объявил в розыск") or low:find("уровень розыска")) then
        cop.su_ok_tid, cop.retry.su = cop.pending_tid, false; clearCopPendingState()
    elseif cop.pending_kind == "cuff" and (now - cop.pending_sent_at) <= 3.0 and (low:find("надели наручники") or low:find("надел наручники")) then
        cop.cuff_ok_tid, cop.retry.cuff = cop.pending_tid, false; clearCopPendingState()
    end
    local an, ap, ar
    local n1, p1 = clean:match("([A-Za-z0-9_]+)%[(%d+)%]%s+вышел из игры и был арестован вами")
    if n1 then an, ap, ar = n1, p1, "арест анти-офф"
    elseif low:find("анти%-офф:") then local orig, p2 = clean:match("арестовал%s+([A-Za-z0-9_]+)%[(%d+)%]"); if orig then an, ap, ar = orig, p2, "арест анти-офф" end
    else
        local n3, p3 = clean:match("арестовал%s+([A-Za-z0-9_]+)%[(%d+)%]"); local n4, p4 = clean:match("([A-Za-z0-9_]+)%[(%d+)%]%s+был арестован")
        if n3 then an, ap, ar = n3, p3, "арестован" elseif n4 then an, ap, ar = n4, p4, "арестован" end
    end
    if an or ap then removeArrestedFromWantedDb(an, ap, now, ar); mw.sorted_cache_t = 0 end
    if low:find("снял розыск") or low:find("очистил базу") or low:find("розыск снят") or low:find("уровень розыска:%s*0") then
        local pid = tonumber(low:match("%[(%d+)%]")) or tonumber(low:match("id%s*(%d+)"))
        if not pid then local fid = findPlayerIdByNick(clean:match("([A-Za-z0-9_]+_[A-Za-z0-9_]+)")); if fid >= 0 then pid = fid end end
        if pid then clearWantedForId(pid, now, "снят розыск") end
    end
    if cop.enabled and low:find("оплатил штраф") then
        local pid = tonumber(low:match("%[(%d+)%]"))
        if pid then cop.paid_until[pid] = now + cop.paid_grace; if cop.tracked_id == pid then clearCopTarget("оплатил штраф", pid, now) end end
    end
    if drug.enabled and isSelfDrugServerMessage(clean, low, now) then
        local s = tonumber(clean:match("(%d+)%s*сек") or "")
        startDrugTimer((s and s > 0 and s <= 180) and s or drug.cooldown, now)
    end
end

local function handleFuckCommand(cmd)
    local name, arg = cmd:match("^/(%S+)%s*(.*)$"); if not name then return false end; name = name:lower(); arg = trimStr(arg)
    if name == "fuck" then
        state.active = not state.active; if not state.active then releaseHeliHover(); mdcReset(); mdcClearAll(); disableCamHack(); resetCopTrackingState(); clearCopPendingState() end
        sampAddChatMessage("Fuck.lua: " .. (state.active and "{00FF00}Включен" or "{FF0000}Выключен"), -1); return true
    elseif name == "fuckupdate" then
        local la = arg:lower(); if la == "check" then checkAndUpdateFuckScript(true, false) elseif la == "rollback" then rollbackFuckScript() else checkAndUpdateFuckScript(false, false) end; return true
    elseif name == "fuckinfo" then mw.menu_tab, mw.minimized = "info", false; toggleInfoMenu(not state.show_menu); return true
    elseif name == "fuckmw" then if arg:lower() == "sync" then syncMostWantedFromSite(false) else loadMostWantedCache(); printMostWantedChat() end; return true
    elseif name == "fuckwd" then
        if arg:lower() == "clear" then mdc.wanted_db, mw.sorted_cache, mw.sorted_cache_t = {}, {}, 0; sampAddChatMessage("{00FF00}[Fuck.lua WD] {FFFFFF}Список пойманных очищен.", -1) else printWantedDbChat() end; return true
    elseif name == "fuckmdc" then
        local sub, val = arg:match("^(%S+)%s*(.*)$"); sub = (sub or ""):lower()
        if sub == "clear" then mdc.wanted, mdc.clean, mdc.announced_wanted, mdc.cops = {}, {}, {}, {}; mdcClearAll(); sampAddChatMessage("{00FF00}[MDC] {FFFFFF}Кэш очищен", -1)
        elseif sub == "debug" then mdc.debug = not mdc.debug; sampAddChatMessage("{00FF00}[MDC] {FFFFFF}Debug: " .. (mdc.debug and "ВКЛ" or "ВЫКЛ"), -1)
        elseif sub == "clean" then mdc.show_clean_tag = not mdc.show_clean_tag; sampAddChatMessage("{00FF00}[MDC] {FFFFFF}Метки [ЧИСТ]: " .. (mdc.show_clean_tag and "ВКЛ" or "ВЫКЛ"), -1)
        elseif sub == "delay" or sub == "ms" then local n = tonumber(val); if n then setMdcDelayMs(n); saveBinds(); sampAddChatMessage(string.format("{00FF00}[MDC] {FFFFFF}Задержка: {FFFF00}%d мс", mdc.delay_ms), -1) end
        elseif tonumber(sub) then setMdcDelayMs(tonumber(sub)); saveBinds(); sampAddChatMessage(string.format("{00FF00}[MDC] {FFFFFF}Задержка: {FFFF00}%d мс", mdc.delay_ms), -1)
        elseif sub == "" then mdc.enabled = not mdc.enabled; mdcReset(); if not mdc.enabled then mdcClearAll() end; sampAddChatMessage(string.format("{00FF00}[MDC] {FFFFFF}%s {78909C}| Задержка: {FFFF00}%d мс", mdc.enabled and "{00FF00}ВКЛ" or "{FF2400}ВЫКЛ", mdc.delay_ms), -1) end
        return true
    elseif name == "fuckheli" then heli.enabled = not heli.enabled; if not heli.enabled then releaseHeliHover() end; saveBinds(); return true
    elseif name == "fuckcam" then cam.enabled = not cam.enabled; if not cam.enabled then disableCamHack() end; saveBinds(); return true
    elseif name == "fuckcambubble" then cam.bubble = not cam.bubble; return true
    elseif name == "fuckcop" then cop.enabled = not cop.enabled; if not cop.enabled then resetCopTrackingState(); clearCopPendingState() end; return true
    elseif name == "fuckcopsu" then local st, rs = arg:match("^(%d+)%s+(.+)$"); if st and rs then cop.su_stars, cop.su_reason = math.max(1, math.min(6, tonumber(st))), rs elseif arg ~= "" then cop.su_reason = arg end; return true
    elseif name == "fuckantilomka" then cfg.anti_lomka = not cfg.anti_lomka; saveBinds(); return true
    elseif name == "fucksbiv" then cfg.sbiv_mode = (cfg.sbiv_mode == 1) and 2 or 1; saveBinds(); return true
    elseif name == "fucknick" then
        local nick, tid = "", tonumber(arg); if tid and sampIsPlayerConnected(tid) then nick = sampGetPlayerNickname(tid) elseif arg == "" then nick = state.last_attacker end
        if nick ~= "" and setClipboardText then setClipboardText(nick); sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Ник: {00FF00}" .. nick, -1) end; return true
    elseif name == "fuckcd" then local n = tonumber(arg); if n and n >= 5 and n <= 300 then drug.cooldown = n; saveBinds() end; return true
    elseif name == "fuckmaxhp" then local n = tonumber(arg); if n and n >= 100 and n <= 200 then cfg.max_hp_limit = math.floor(n); saveBinds() end; return true
    elseif name == "fucksms" then
        local la = arg:lower()
        if la == "random" or la == "rand" then sms.use_random = true; sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Режим SMS: {00FF00}Рандом", -1)
        elseif arg ~= "" then sms.use_random, sms.custom_text = false, arg; sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}SMS: {00FF00}" .. sms.custom_text, -1)
        else sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}/fucksms random | /fucksms <текст>", -1) end; return true
    elseif name == "fuckadd" then if arg ~= "" then sms.phrases[#sms.phrases + 1] = arg; savePhrases(); sms.use_random = true; sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Добавлена фраза #" .. #sms.phrases, -1) end; return true
    elseif name == "fucklist" then for i, p in ipairs(sms.phrases) do sampAddChatMessage("{00FF00}" .. i .. ". {FFFFFF}" .. p, -1) end; return true
    elseif name == "fuckdel" then local idx = tonumber(arg); if idx and sms.phrases[idx] and #sms.phrases > 1 then table.remove(sms.phrases, idx); savePhrases(); sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Удалена фраза #" .. idx, -1) end; return true
    elseif name == "fucktest" then
        local now = os.clock(); state.streak = ((now - state.last_kill_t) <= state.streak_timeout) and (state.streak + 1) or 1
        state.last_kill_t, state.killed_nick, state.banner_t, state.show_banner = now, "Test_Victim", now, true
        sampAddChatMessage("{00FF00}[Fuck.lua TEST SMS] {FFFF00}" .. getNextSmsText(), -1); triggerDotaStreak(state.streak); startDrugTimer(10.0, now); return true
    end
    return false
end

function sampev.onSendCommand(cmd)
    if type(cmd) ~= "string" then return end; if handleFuckCommand(cmd) then return false end
    cop.last_cmd_t = os.clock(); local cname, arg = cmd:match("^/(%S+)%s*(.*)$")
    if cname then
        cname = cname:lower(); local now = cop.last_cmd_t
        if cname == "usedrugs" then drug.last_cmd_t = now; startDrugTimer(drug.cooldown, now)
        elseif cname == "clear" or cname == "uncuff" then local pid = tonumber(arg:match("^(%d+)")); if pid then clearWantedForId(pid, now, "снят розыск") end
        elseif cname == "su" then local pid, st = arg:match("^(%d+)%s+(%d+)"); pid, st = tonumber(pid), tonumber(st); if pid and st == 0 then clearWantedForId(pid, now, "розыск снят") end end
    end
end

function onScriptTerminate(script)
    if script == thisScript() then
        releaseHeliHover(); mdcReset(); mdcClearAll(); disableCamHack(); resetCopTrackingState(); clearCopPendingState()
        for k, s in pairs(state.dota_streams) do if s then pcall(releaseAudioStream, s) end; state.dota_streams[k] = nil end
        if state.banner_tex and renderReleaseTexture then pcall(renderReleaseTexture, state.banner_tex); state.banner_tex = nil end
        if renderReleaseFont then for _, f in pairs(ui.fonts) do if f then pcall(renderReleaseFont, f) end end end
    end
end

function onWindowMessage(msg, wparam)
    if cfg.waiting_bind and (msg == 0x0100 or msg == 0x0104) then
        if wparam == 0x1B then cfg.waiting_bind = nil; consumeWindowMessage(true, true); return end
        if wparam == 0x08 then if cfg.waiting_bind == "drugs" then cfg.key_drugs = 0 else cfg.key_sbiv = 0 end; cfg.waiting_bind = nil; saveBinds(); playSound(1052); consumeWindowMessage(true, true); return end
        if wparam > 0x07 then if cfg.waiting_bind == "drugs" then cfg.key_drugs = wparam else cfg.key_sbiv = wparam end; cfg.waiting_bind = nil; saveBinds(); playSound(1058); consumeWindowMessage(true, true); return end
    end
    if state.active and not state.show_menu and not isSampInputBlocked() and cam.flymode == 0 and wparam == 0x56 then
        if (msg == 0x0100 or msg == 0x0104) and (cfg.key_sbiv == 0x56 or cfg.key_sbiv == 0) and (os.clock() - cfg.last_v_sbiv) > 0.12 then cfg.last_v_sbiv = os.clock(); executeSbiv() end
        if msg == 0x0100 or msg == 0x0101 or msg == 0x0104 or msg == 0x0105 then consumeWindowMessage(true, true) end
    end
end

function main()
    while not isSampAvailable() do wait(100) end
    local cmds = { "fuck","fuckupdate","fuckinfo","fuckmw","fuckwd","fuckmdc","fuckheli","fuckcam","fuckcambubble","fuckcop","fuckcopsu","fuckantilomka","fucksbiv","fucknick","fuckcd","fuckmaxhp","fucksms","fuckadd","fucklist","fuckdel","fucktest" }
    for _, c in ipairs(cmds) do sampRegisterChatCommand(c, function(arg) handleFuckCommand("/" .. c .. (arg ~= "" and (" " .. arg) or "")) end) end
    math.randomseed(os.time()); loadSoulsCount(); loadPhrases(); loadBinds(); loadMostWantedCache(); preloadDotaSounds(); loadBannerTexture()
    ui.fonts.big = renderCreateFont("Arial", 30, font_flag.BOLD + font_flag.SHADOW)
    ui.fonts.sub = renderCreateFont("Arial", 15, font_flag.BOLD + font_flag.SHADOW)
    ui.fonts.dist = renderCreateFont("Arial", 11, font_flag.BOLD + font_flag.SHADOW)
    ui.fonts.streak = renderCreateFont("Arial", 22, font_flag.BOLD + font_flag.SHADOW)
    ui.fonts.soul = renderCreateFont("Arial", 13, font_flag.BOLD + font_flag.SHADOW)
    ui.fonts.m_title = renderCreateFont("Arial", 16, font_flag.BOLD + font_flag.SHADOW)
    ui.fonts.m_item = renderCreateFont("Arial", 12, font_flag.BOLD + font_flag.SHADOW)
    ui.fonts.m_desc = renderCreateFont("Arial", 11, font_flag.SHADOW)
    ui.fonts.m_small = renderCreateFont("Arial", 10, font_flag.BOLD + font_flag.SHADOW)
    updateScreenCache()

    lua_thread.create(function()
        while true do
            wait(140); local now = os.clock()
            if mdc.waiting and (now - mdc.req_sent_at) > mdc.dialog_ttl then mdcReset() end
            if state.active and mdc.enabled and sampIsLocalPlayerSpawned() and not mdc.waiting and not cop.running and not upd.running
                and (now - cop.last_cmd_t) >= 1.6 and now >= mdc.flood_backoff_until and not isSampInputBlocked() and not sampIsDialogActive() then
                local nid = mdcNextId(now)
                if nid ~= -1 then
                    mdc.req_seq = mdc.req_seq + 1; mdc.waiting, mdc.silent, mdc.pid, mdc.req_id = true, true, nid, nid
                    mdc.t, mdc.req_sent_at, mdc.last_send_t = now, now, now; sampSendChat("/mdc " .. nid)
                    local wu = now + (mdc.delay_ms / 1000.0); while os.clock() < wu do wait(80) end
                end
            end
        end
    end)

    while not sampIsLocalPlayerSpawned() do wait(100) end
    wait(800)
    sampAddChatMessage("{00FF00}[Fuck.lua v" .. SCRIPT_VERSION .. "] {FFFFFF}Меню: {00FF00}/fuckinfo {FFFFFF}| Обнова: {00FF00}/fuckupdate {FFFFFF}| MDC: {00FF00}/fuckmdc", -1)
    state.welcome_t, state.show_welcome = os.clock(), true
    lua_thread.create(function() wait(4000); if not upd.running then checkAndUpdateFuckScript(true, true) end end)

    while true do
        wait(0); local now = os.clock()
        if doesCharExist(PLAYER_PED) then if isCharDead(PLAYER_PED) then handlePlayerDeath() else cfg.death_handled = false end; updateAntiLomka(now) end
        if state.active then
            updateHeliHover(); updateCopTargetTracking(now); updateCamHack(); drawMdcRadar()
            if not state.show_menu then
                if not isSampInputBlocked() and cam.flymode == 0 then
                    if cfg.key_drugs > 0 and isKeyJustPressed(cfg.key_drugs) then useSmartDrugs() end
                    if cfg.key_sbiv > 0 and cfg.key_sbiv ~= 0x56 and isKeyJustPressed(cfg.key_sbiv) then executeSbiv() end
                end
                if isKeyDown(0x02) and cam.flymode == 0 then drawRangeIndicator() end
            else
                if not sampIsChatInputActive() and not sampIsDialogActive() then sampSetCursorMode(2) end
                drawInfoMenu(now); if isKeyJustPressed(0x1B) and not cfg.waiting_bind then toggleInfoMenu(false) end
            end
            if drug.enabled then drawDrugTimer(now) end
        end
        if state.show_welcome then
            local e = now - state.welcome_t
            if e < state.welcome_dur then drawScreenWelcome((e > (state.welcome_dur - 1.0)) and math.floor(255 * (state.welcome_dur - e)) or 255) else state.show_welcome = false end
        end
        if state.show_banner then
            local e = now - state.banner_t
            if e < state.banner_dur then drawKillBanner((e > (state.banner_dur - 0.7)) and math.floor(255 * ((state.banner_dur - e) / 0.7)) or 255) else state.show_banner = false end
        end
    end
end

function drawFastClown(hx, hy, cr, cw, cg)
    renderDrawBox(hx - 34, hy - 12, 68, 20, cr); renderDrawBox(hx - 22, hy - 20, 44, 44, cw)
    renderDrawBox(hx - 13, hy - 9, 6, 6, cg); renderDrawBox(hx + 7, hy - 9, 6, 6, cg)
    renderDrawBox(hx - 5, hy, 10, 8, cr); renderDrawBox(hx - 12, hy + 12, 24, 4, cr)
end
function drawScreenWelcome(a)
    local cg, cw, cr = bit.bor(bit.lshift(a, 24), 0x00FF00), bit.bor(bit.lshift(a, 24), 0xFFFFFF), bit.bor(bit.lshift(a, 24), 0xFF1E1E)
    renderDrawBox(ui.cx - 310, ui.cy - 110, 620, 225, bit.bor(bit.lshift(math.floor(a * 0.65), 24), 0x050505))
    renderDrawBox(ui.cx - 310, ui.cy - 110, 620, 2, cg); renderDrawBox(ui.cx - 310, ui.cy + 113, 620, 2, cg)
    drawFastClown(ui.cx, ui.cy - 55, cr, cw, cg)
    renderFontDrawText(ui.fonts.big, "WELCOME TO FUCK.LUA", ui.cx - ui.title_w, ui.cy + 5, cg); renderFontDrawText(ui.fonts.sub, "BY ISAAC FISHER", ui.cx - ui.sub_w, ui.cy + 60, cw)
end
function drawKillBanner(a)
    local by = ui.sh - 155
    local cg, cw, cr = bit.bor(bit.lshift(a, 24), 0x00FF00), bit.bor(bit.lshift(a, 24), 0xFFFFFF), bit.bor(bit.lshift(a, 24), 0xFF1E1E)
    renderFontDrawText(ui.fonts.streak, state.streak_text, ui.cx - state.streak_w, by - 36, bit.bor(bit.lshift(a, 24), bit.band(state.streak_col, 0x00FFFFFF)))
    renderDrawBox(ui.cx - 230, by, 460, 48, bit.bor(bit.lshift(math.floor(a * 0.70), 24), 0x080808)); renderDrawBox(ui.cx - 230, by, 460, 2, cg); renderDrawBox(ui.cx - 230, by + 46, 460, 2, cg)
    drawFastClown(ui.cx - 202, by + 24, cr, cw, cg)
    renderFontDrawText(ui.fonts.soul, "ДУША ПОГЛОЩЕНА: " .. state.killed_nick, ui.cx - 172, by + 6, cw)
    renderFontDrawText(ui.fonts.soul, "ВСЕГО ДУШ В КОЛЛЕКЦИИ: " .. state.souls, ui.cx - 172, by + 25, cg)
end
function drawRangeIndicator()
    local md = weapon_ranges[getCurrentCharWeapon(PLAYER_PED)]; if not md then return end
    local valid, tp = getTargetingCharSafe()
    if valid and tp then
        local mx, my, mz = getCharCoordinates(PLAYER_PED); local tx, ty, tz = getCharCoordinates(tp); local d = getDistanceBetweenCoords3d(mx, my, mz, tx, ty, tz)
        local txt = string.format("%.1f / %.0f м [%s]", d, md, d <= md and "ПОПАДЕТ" or "НЕ ДОЛЕТИТ")
        renderFontDrawText(ui.fonts.dist, txt, ui.aim_x - math.floor(renderGetFontDrawTextLength(ui.fonts.dist, txt) / 2), ui.aim_y, d <= md and 0xFF00FF00 or 0xFFFF2400)
    end
end
function drawDrugTimer(now)
    local rem = drug.timer_end - now
    if rem > 0 then
        drug.ready_end = now + 2.2
        renderDrawBox(ui.timer_x, ui.timer_y, 156, 30, 0xC8080808); renderDrawBox(ui.timer_x, ui.timer_y, 156, 1, 0xFF00FF00)
        renderDrawBox(ui.timer_x + 2, ui.timer_y + 26, math.floor(152 * math.max(0.0, math.min(1.0, rem / drug.cooldown))), 2, 0xFFFFA500)
        renderFontDrawText(ui.fonts.dist, string.format("DRUGS CD: %.1f с", rem), ui.timer_x + 12, ui.timer_y + 6, 0xFFFFD700)
    elseif now < drug.ready_end then
        renderDrawBox(ui.timer_x, ui.timer_y, 156, 30, 0xC8080808); renderDrawBox(ui.timer_x, ui.timer_y, 156, 2, 0xFF00FF00)
        renderFontDrawText(ui.fonts.dist, "DRUGS: ГОТОВО!", ui.timer_x + 18, ui.timer_y + 6, 0xFF00FF00)
    end
end
function getKeyNameSafe(vk) if not vk or vk == 0 then return "НЕТ" end; local n = vkeys.id_to_name(vk); return n and n:upper() or ("KEY_" .. vk) end
local function formatNumberCommas(n) local s = tostring(math.floor(tonumber(n) or 0)); local k; repeat s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0; return s end
local function drawRectBorder(x, y, w, h, t, col) renderDrawBox(x, y, w, t, col); renderDrawBox(x, y+h-t, w, t, col); renderDrawBox(x, y, t, h, col); renderDrawBox(x+w-t, y, t, h, col) end
local function drawCornerBrackets(x, y, w, h, len, t, col)
    renderDrawBox(x, y, len, t, col); renderDrawBox(x, y, t, len, col); renderDrawBox(x+w-len, y, len, t, col); renderDrawBox(x+w-t, y, t, len, col)
    renderDrawBox(x, y+h-t, len, t, col); renderDrawBox(x, y+h-len, t, len, col); renderDrawBox(x+w-len, y+h-t, len, t, col); renderDrawBox(x+w-t, y+h-len, t, len, col)
end
local function drawPillToggle(x, y, w, h, title, st, en, cx, cy, click)
    local hov = isCursorInBox(x, y, w, h, cx, cy)
    renderDrawBox(x, y, w, h, en and (hov and 0x5500AA44 or 0x38004422) or (hov and 0x44333333 or 0xCC12191D))
    drawRectBorder(x, y, w, h, 1, en and 0xFF00E676 or (hov and 0xFF607D8B or 0xFF283842))
    renderFontDrawText(ui.fonts.m_small, title, x + 6, y + 3, en and 0xFFE8F5E9 or 0xFFB0BEC5)
    local px, py = x + w - 39, y + h - 16; renderDrawBox(px, py, 34, 13, en and 0xFF00E676 or 0xFF37474F)
    renderDrawBox(en and (px + 25) or (px + 2), py + 2, 7, 9, en and 0xFF06130C or 0xFFCFD8DC)
    renderFontDrawText(ui.fonts.m_small, st, x + 6, y + h - 15, en and 0xFF00FF88 or 0xFF90A4AE)
    return hov and click
end
local function drawMenuToggle(x, y, w, h, lbl, en, ac, cx, cy, click)
    local hov = isCursorInBox(x, y, w, h, cx, cy)
    renderDrawBox(x, y, w, h, en and 0x3300E676 or (hov and 0x33FFFFFF or 0x22FFFFFF)); drawRectBorder(x, y, w, h, 1, en and 0xFF00E676 or 0xFF30444F)
    renderFontDrawText(ui.fonts.m_desc, lbl, x + math.floor((w - renderGetFontDrawTextLength(ui.fonts.m_desc, lbl)) / 2), y + math.floor((h - 14) / 2), en and (ac or 0xFF00FF88) or 0xFFB0BEC5)
    return hov and click
end
local function drawTacticalBanner(x, y, w, h)
    renderDrawBox(x, y, w, h, 0xF0070E13); drawRectBorder(x, y, w, h, 1, 0xFF214A5C); drawCornerBrackets(x+4, y+4, w-8, h-8, 14, 2, 0xFF00E676)
    if state.banner_tex and renderDrawTexture then renderDrawTexture(state.banner_tex, x+2, y+2, w-4, h-4, 0, 0xFFFFFFFF); return end
    renderFontDrawText(ui.fonts.big, "FUCK.LUA", x + 24, y + 22, 0xFFFFFFFF); renderFontDrawText(ui.fonts.m_small, "TACTICAL POLICE & MDC UTILITY", x + 26, y + 62, 0xFF80CBC4); renderFontDrawText(ui.fonts.m_desc, "by Isaac Fisher", x + 26, y + 86, 0xFF00E676)
end
local function drawMetricCard(x, y, w, h, title, val, sub, ac)
    renderDrawBox(x, y, w, h, 0xE60B151B); drawRectBorder(x, y, w, h, 1, 0xFF1F3B47); drawCornerBrackets(x, y, w, h, 10, 2, ac)
    renderFontDrawText(ui.fonts.m_small, title, x + 52, y + 8, 0xFFB0BEC5); renderFontDrawText(ui.fonts.m_title, val, x + 52, y + 22, ac); renderFontDrawText(ui.fonts.m_small, sub, x + 52, y + 45, 0xFF78909C)
    renderDrawBox(x+12, y+14, 32, 32, 0x22FFFFFF); drawRectBorder(x+12, y+14, 32, 32, 1, ac); renderDrawBox(x+20, y+22, 16, 16, ac)
end

function drawInfoMenu(now)
    now = now or os.clock()
    local mw_w, mw_h = 760, mw.minimized and 54 or 548
    local mx, my = math.floor((ui.sw - mw_w) / 2), math.floor((ui.sh - mw_h) / 2)
    local cur_x, cur_y = getCursorPos(); local click = isKeyJustPressed(0x01)
    local cg, cn, cr, cw, cy_c, cyel = 0xFF00E676, 0xFF00FF66, 0xFFFF3D3D, 0xFFFFFFFF, 0xFF90A4AE, 0xFFFFD54F
    renderDrawBox(mx-3, my-3, mw_w+6, mw_h+6, 0x66000000); renderDrawBox(mx, my, mw_w, mw_h, 0xF5070E12)
    drawRectBorder(mx, my, mw_w, mw_h, 1, 0xFF1F3B47); drawCornerBrackets(mx-4, my-4, mw_w+8, mw_h+8, 28, 3, cn)
    renderDrawBox(mx+2, my+2, mw_w-4, 42, 0xFF0B161C)
    renderFontDrawText(ui.fonts.m_title, "FUCK.LUA", mx + 16, my + 11, cw)
    renderDrawBox(mx+122, my+13, 66, 20, 0x3300E676); drawRectBorder(mx+122, my+13, 66, 20, 1, cg)
    renderFontDrawText(ui.fonts.m_small, state.active and "ACTIVE" or "OFF", mx + 132, my + 16, state.active and cg or cr)
    renderFontDrawText(ui.fonts.m_desc, "v" .. SCRIPT_VERSION .. "  |  by Isaac Fisher", mx + 196, my + 14, cy_c)
    local minh = isCursorInBox(mx+mw_w-66, my+11, 24, 22, cur_x, cur_y); renderDrawBox(mx+mw_w-66, my+11, 24, 22, minh and 0x44FFFFFF or 0x22FFFFFF); renderFontDrawText(ui.fonts.m_item, mw.minimized and "+" or "_", mx+mw_w-58, my+13, cw); if minh and click then mw.minimized = not mw.minimized; playSound(1058) end
    local cloh = isCursorInBox(mx+mw_w-36, my+11, 24, 22, cur_x, cur_y); renderDrawBox(mx+mw_w-36, my+11, 24, 22, cloh and cr or 0x44FF3D3D); renderFontDrawText(ui.fonts.m_item, "x", mx+mw_w-28, my+13, cw); if cloh and click then toggleInfoMenu(false); return end
    if mw.minimized then return end

    local tabs = { { id="info", label="[ Справка ]" }, { id="mw", label="[ Most Wanted ]" }, { id="mdc", label="[ MDC Radar ]" }, { id="binds", label="[ Бинды / Настройки ]" } }
    local ty, ctx = my + 48, mx + 16; renderDrawBox(mx+10, ty, mw_w-20, 32, 0xFF0A1318)
    for _, t in ipairs(tabs) do
        local tw = math.floor(renderGetFontDrawTextLength(ui.fonts.m_item, t.label)) + 22; local sel = (mw.menu_tab == t.id); local th = isCursorInBox(ctx, ty+3, tw, 26, cur_x, cur_y)
        if sel then renderDrawBox(ctx, ty+3, tw, 26, 0x3300E676); renderDrawBox(ctx, ty+27, tw, 2, cg) elseif th then renderDrawBox(ctx, ty+3, tw, 26, 0x22FFFFFF) end
        renderFontDrawText(ui.fonts.m_item, t.label, ctx + 11, ty + 8, sel and cg or (th and cw or cy_c))
        if th and click then mw.menu_tab = t.id; if t.id == "mw" then refreshNickIdCache(now) end; playSound(1058) end
        ctx = ctx + tw + 6
    end

    local by, bh = my + 88, 340
    if mw.menu_tab == "info" then
        local lw, rx = 212, mx + 234; local rw = mw_w - rx + mx - 12
        renderDrawBox(mx+12, by, lw, bh, 0xD8091217); drawRectBorder(mx+12, by, lw, bh, 1, 0xFF1A303B)
        for i = 1, #info_items do
            local it = info_items[i]; local iy = by + 8 + (i-1)*40; local hov = isCursorInBox(mx+19, iy, lw-14, 34, cur_x, cur_y); local sel = (mw.selected_info == i)
            renderDrawBox(mx+19, iy, lw-14, 34, sel and 0x3300E676 or (hov and 0x22FFFFFF or 0xAA0D1920)); drawRectBorder(mx+19, iy, lw-14, 34, 1, sel and cg or 0xFF203642)
            renderFontDrawText(ui.fonts.m_item, it.tag, mx + 28, iy + 9, sel and cg or cw); if hov and click then mw.selected_info = i; playSound(1058) end
        end
        drawTacticalBanner(rx, by, rw, 136); local cy_cards = by + 146; local cw_card = math.floor((rw - 16) / 3)
        drawMetricCard(rx, cy_cards, cw_card, 66, "ДУШИ", formatNumberCommas(state.souls), "В КОЛЛЕКЦИИ", cg)
        drawMetricCard(rx+cw_card+8, cy_cards, cw_card, 66, "MDC RADAR", mdc.enabled and "АКТИВЕН" or "ВЫКЛ", "БЛИЖНИЕ ЦЕЛИ", mdc.enabled and cg or cy_c)
        drawMetricCard(rx+(cw_card+8)*2, cy_cards, cw_card, 66, "SMS СПАМ", sms.use_random and "РАНДОМ" or "СВОЁ", "ФРАЗ: " .. #sms.phrases, cg)
        local sy = cy_cards + 76; renderDrawBox(rx, sy, rw, (by+bh)-sy, 0xE60B151B); drawRectBorder(rx, sy, rw, (by+bh)-sy, 1, 0xFF1F3B47)
        local ci = info_items[mw.selected_info] or info_items[1]; renderFontDrawText(ui.fonts.m_small, "СВОДКА МОДУЛЕЙ — " .. ci.title, rx + 14, sy + 9, cg)
        for idx = 1, math.min(3, #ci.desc) do renderFontDrawText(ui.fonts.m_desc, ci.desc[idx], rx + 14, sy + 26 + (idx-1)*18, cw) end
    elseif mw.menu_tab == "mw" then
        refreshNickIdCache(now); renderDrawBox(mx+12, by, mw_w-24, bh, 0xE60A1318); drawRectBorder(mx+12, by, mw_w-24, bh, 1, 0xFF1F3B47)
        renderFontDrawText(ui.fonts.m_title, "MOST WANTED (ru.fbi-evolve.com)", mx + 24, by + 12, cr)
        if drawMenuToggle(mx+mw_w-146, by+10, 122, 28, mw.sync_running and "Обновляю..." or "Обновить", not mw.sync_running, cg, cur_x, cur_y, click) then syncMostWantedFromSite(false); playSound(1058) end
        renderFontDrawText(ui.fonts.m_desc, "Синхр.: " .. mw.last_sync .. "  |  Активных: " .. #mw.list, mx + 24, by + 42, cy_c)
        for i = 1, math.min(10, #mw.list) do
            local it = mw.list[i]; local pid = mw.nick_cache[it.nick:lower()]; local ry = by + 76 + (i-1)*25
            renderFontDrawText(ui.fonts.m_desc, i .. ". " .. it.nick, mx+26, ry, cw); renderFontDrawText(ui.fonts.m_desc, pid and ("[ID " .. pid .. "]") or "[не в игре]", mx+235, ry, pid and cg or cy_c); renderFontDrawText(ui.fonts.m_desc, it.reason, mx+345, ry, cr)
        end
    elseif mw.menu_tab == "mdc" then
        refreshNickIdCache(now); renderDrawBox(mx+12, by, mw_w-24, bh, 0xE60A1318); drawRectBorder(mx+12, by, mw_w-24, bh, 1, 0xFF1F3B47)
        local db = getSortedWantedDb(now); renderFontDrawText(ui.fonts.m_title, "MDC RADAR & WANTED DB (/fuckwd)", mx + 24, by + 12, cg)
        renderFontDrawText(ui.fonts.m_desc, string.format("Задержка: %d мс  |  В базе /fuckwd: %d", mdc.delay_ms, #db), mx + 24, by + 42, cy_c)
        local dx, dy = mx + mw_w - 318, by + 10
        if drawMenuToggle(dx, dy, 66, 28, "-200", false, cyel, cur_x, cur_y, click) then setMdcDelayMs(mdc.delay_ms-200); saveBinds(); playSound(1058) end
        if drawMenuToggle(dx+72, dy, 62, 28, "-50", false, cyel, cur_x, cur_y, click) then setMdcDelayMs(mdc.delay_ms-50); saveBinds(); playSound(1058) end
        if drawMenuToggle(dx+140, dy, 62, 28, "+50", false, cg, cur_x, cur_y, click) then setMdcDelayMs(mdc.delay_ms+50); saveBinds(); playSound(1058) end
        if drawMenuToggle(dx+208, dy, 66, 28, "+200", false, cg, cur_x, cur_y, click) then setMdcDelayMs(mdc.delay_ms+200); saveBinds(); playSound(1058) end
        for i = 1, math.min(10, #db) do
            local it = db[i]; local pid = mw.nick_cache[it.nick:lower()]; local ry = by + 76 + (i-1)*25
            renderFontDrawText(ui.fonts.m_desc, i .. ". " .. it.nick, mx+26, ry, cw); renderFontDrawText(ui.fonts.m_desc, pid and ("[ID " .. pid .. "]") or "[не в игре]", mx+235, ry, pid and cg or cy_c); renderFontDrawText(ui.fonts.m_desc, string.format("[%d*] %s", it.stars, it.crime), mx+345, ry, cyel)
        end
    else
        renderDrawBox(mx+12, by, mw_w-24, bh, 0xE60A1318); drawRectBorder(mx+12, by, mw_w-24, bh, 1, 0xFF1F3B47)
        renderFontDrawText(ui.fonts.m_title, "БИНДЫ И ДОПОЛНИТЕЛЬНЫЕ ПАРАМЕТРЫ", mx + 24, by + 12, cg)
        renderFontDrawText(ui.fonts.m_desc, "Кулдаун наркотиков: " .. math.floor(drug.cooldown) .. " сек (/fuckcd)  |  Причина /su: " .. cop.su_reason, mx + 24, by + 46, cw)
        if drawMenuToggle(mx+24, by+140, 190, 34, "Проверить обнову", not upd.running, cg, cur_x, cur_y, click) then checkAndUpdateFuckScript(false, false); playSound(1058) end
        if drawMenuToggle(mx+226, by+140, 190, 34, "Откат (.bak)", false, cyel, cur_x, cur_y, click) then rollbackFuckScript(); playSound(1052) end
        if drawMenuToggle(mx+24, by+186, 190, 34, "Очистить базу /fuckwd", false, cr, cur_x, cur_y, click) then mdc.wanted_db, mw.sorted_cache, mw.sorted_cache_t = {}, {}, 0; playSound(1052) end
        if drawMenuToggle(mx+226, by+186, 190, 34, "Сброс кэша MDC", false, cyel, cur_x, cur_y, click) then mdc.wanted, mdc.clean, mdc.announced_wanted, mdc.cops = {}, {}, {}, {}; mdcClearAll(); playSound(1052) end
    end

    local bny = my + 436; renderDrawBox(mx+12, bny, mw_w-24, 72, 0xE60A1318); drawRectBorder(mx+12, bny, mw_w-24, 72, 1, 0xFF1F3B47)
    renderFontDrawText(ui.fonts.m_small, "Юз:", mx+20, bny+7, cy_c); local b1 = cfg.waiting_bind == "drugs" and "..." or getKeyNameSafe(cfg.key_drugs)
    renderDrawBox(mx+18, bny+23, 62, 34, cfg.waiting_bind == "drugs" and 0x55FFD54F or 0xCC111C22); drawRectBorder(mx+18, bny+23, 62, 34, 1, 0xFF2B4A58)
    renderFontDrawText(ui.fonts.m_small, b1, mx+18+math.floor((62-renderGetFontDrawTextLength(ui.fonts.m_small, b1))/2), bny+34, cw)
    if isCursorInBox(mx+18, bny+23, 62, 34, cur_x, cur_y) and click then cfg.waiting_bind = "drugs"; playSound(1058) end
    renderFontDrawText(ui.fonts.m_small, "Сбив:", mx+88, bny+7, cy_c); local b2 = cfg.waiting_bind == "sbiv" and "..." or getKeyNameSafe(cfg.key_sbiv)
    renderDrawBox(mx+86, bny+23, 54, 34, cfg.waiting_bind == "sbiv" and 0x55FFD54F or 0xCC111C22); drawRectBorder(mx+86, bny+23, 54, 34, 1, 0xFF2B4A58)
    renderFontDrawText(ui.fonts.m_small, b2, mx+86+math.floor((54-renderGetFontDrawTextLength(ui.fonts.m_small, b2))/2), bny+34, cw)
    if isCursorInBox(mx+86, bny+23, 54, 34, cur_x, cur_y) and click then cfg.waiting_bind = "sbiv"; playSound(1058) end
    if drawMenuToggle(mx+146, bny+23, 74, 34, cfg.sbiv_mode == 1 and "[Прогр.]" or "[/piss]", cfg.sbiv_mode == 1, cyel, cur_x, cur_y, click) then cfg.sbiv_mode = (cfg.sbiv_mode == 1) and 2 or 1; saveBinds(); playSound(1058) end
    renderFontDrawText(ui.fonts.m_small, "ХП до:", mx+232, bny+7, cy_c); renderDrawBox(mx+226, bny+23, 62, 34, 0xCC111C22); drawRectBorder(mx+226, bny+23, 62, 34, 1, 0xFF2B4A58)
    renderFontDrawText(ui.fonts.m_item, tostring(cfg.max_hp_limit), mx+242, bny+32, cw)
    if isCursorInBox(mx+226, bny+23, 62, 34, cur_x, cur_y) and click then cfg.max_hp_limit = (cfg.max_hp_limit == 160) and 100 or ((cfg.max_hp_limit == 100) and 130 or 160); saveBinds(); playSound(1058) end
    local px, pw = mx + 298, 86
    if drawPillToggle(px, bny+16, pw, 42, "CD Таймер", drug.enabled and "ВКЛ" or "ВЫКЛ", drug.enabled, cur_x, cur_y, click) then drug.enabled = not drug.enabled; if not drug.enabled then drug.timer_end = 0 end; saveBinds(); playSound(1058) end
    if drawPillToggle(px+90, bny+16, pw, 42, "Анти-ломка", cfg.anti_lomka and "ВКЛ" or "ВЫКЛ", cfg.anti_lomka, cur_x, cur_y, click) then cfg.anti_lomka = not cfg.anti_lomka; saveBinds(); playSound(1058) end
    if drawPillToggle(px+180, bny+16, pw, 42, "Heli F4", heli.enabled and "ВКЛ" or "ВЫКЛ", heli.enabled, cur_x, cur_y, click) then heli.enabled = not heli.enabled; if not heli.enabled then releaseHeliHover() end; saveBinds(); playSound(1058) end
    if drawPillToggle(px+270, bny+16, pw, 42, "Cam Z+1/2", cam.enabled and "ВКЛ" or "ВЫКЛ", cam.enabled, cur_x, cur_y, click) then cam.enabled = not cam.enabled; if not cam.enabled and cam.flymode == 1 then disableCamHack() end; saveBinds(); playSound(1058) end
    if drawPillToggle(px+360, bny+16, pw-6, 42, "Cop Auto", cop.enabled and "ВКЛ" or "ВЫКЛ", cop.enabled, cur_x, cur_y, click) then cop.enabled = not cop.enabled; if not cop.enabled then resetCopTrackingState(); clearCopPendingState() end; playSound(1058) end
end

function updateScreenCache()
    ui.sw, ui.sh = getScreenResolution(); ui.cx, ui.cy = math.floor(ui.sw/2), math.floor(ui.sh/2 - 30)
    ui.aim_x, ui.aim_y, ui.timer_x, ui.timer_y = math.floor(ui.sw*0.53), math.floor(ui.sh*0.40 + 35), ui.sw - 185, 225
    ui.title_w = math.floor(renderGetFontDrawTextLength(ui.fonts.big, "WELCOME TO FUCK.LUA") / 2)
    ui.sub_w = math.floor(renderGetFontDrawTextLength(ui.fonts.sub, "BY ISAAC FISHER") / 2)
end
function toggleInfoMenu(s) state.show_menu, cfg.waiting_bind = s, nil; if s then updateScreenCache(); playSound(1058) else sampSetCursorMode(0); playSound(1052) end end
function isCursorInBox(x, y, w, h, cx, cy) return cx >= x and cx <= (x+w) and cy >= y and cy <= (y+h) end
function useSmartDrugs()
    local g = math.min(15, math.max(1, math.ceil((cfg.max_hp_limit - getCharHealth(PLAYER_PED)) / cfg.hp_per_gram)))
    if g > 0 then drug.last_cmd_t = os.clock(); startDrugTimer(drug.cooldown, drug.last_cmd_t); sampSendChat("/usedrugs " .. g) end
end
function loadBinds()
    local f = io.open(cfg.binds_file, "r"); if not f then saveBinds(); return end; local c = f:read("*a"); f:close()
    local kd, ks, mhp, ten, tcd, _, sm, _, al, chen, cbub, cwarn, hen, mdc_d = c:match("(%d+)%s+(%d+)%s+(%d+)%s*(%d*)%s*([%d%.]*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)")
    if kd and ks and mhp then
        cfg.key_drugs, cfg.key_sbiv, cfg.max_hp_limit = tonumber(kd), tonumber(ks), tonumber(mhp)
        if ten ~= "" then drug.enabled = tonumber(ten) == 1 end; if tcd ~= "" then drug.cooldown = tonumber(tcd) or 60.0 end
        if sm ~= "" then cfg.sbiv_mode = tonumber(sm) or 1 end; if al ~= "" then cfg.anti_lomka = tonumber(al) == 1 end
        if chen ~= "" then cam.enabled = tonumber(chen) == 1 end; if cbub ~= "" then cam.bubble = tonumber(cbub) == 1 end
        if cwarn ~= "" then cam.antiwarning = tonumber(cwarn) == 1 end; if hen ~= "" then heli.enabled = tonumber(hen) == 1 end
        if mdc_d and mdc_d ~= "" then setMdcDelayMs(tonumber(mdc_d)) end
    end
end
function saveBinds()
    local f = io.open(cfg.binds_file, "w"); if not f then return end
    f:write(string.format("%d %d %d %d %.0f 0 %d 0 %d %d %d %d %d %d", cfg.key_drugs, cfg.key_sbiv, cfg.max_hp_limit, drug.enabled and 1 or 0, drug.cooldown, cfg.sbiv_mode, cfg.anti_lomka and 1 or 0, cam.enabled and 1 or 0, cam.bubble and 1 or 0, cam.antiwarning and 1 or 0, heli.enabled and 1 or 0, mdc.delay_ms)); f:close()
end
function loadPhrases() local f = io.open(sms.file, "r"); if not f then return end; local t = {}; for l in f:lines() do l = l:gsub("\r", ""); if l ~= "" then t[#t+1] = l end end; f:close(); if #t > 0 then sms.phrases = t end end
function savePhrases() local f = io.open(sms.file, "w"); if not f then return end; for _, p in ipairs(sms.phrases) do f:write(p .. "\n") end; f:close() end
function loadSoulsCount() local f = io.open(state.souls_file, "r"); if f then state.souls = tonumber(f:read("*a")) or state.souls; f:close() end end
function saveSoulsCount() local f = io.open(state.souls_file, "w"); if f then f:write(tostring(state.souls)); f:close() end end
function loadBannerTexture()
    if not renderLoadTextureFromFile then return end
    for _, path in ipairs({ getAbsPath("moonloader\\resource\\fuck_banner.png"), "moonloader/resource/fuck_banner.png", "moonloader/resource/fuck_banner.jpg" }) do
        if doesFileExist(path) then local ok, tex = pcall(renderLoadTextureFromFile, path); if ok and tex and tex ~= 0 then state.banner_tex = tex; return end end
    end
end
function preloadDotaSounds()
    local names = { "firstblood.mp3", "announcer_kill_double_01.mp3", "announcer_kill_triple_01.mp3", "announcer_kill_ultra_01.mp3", "announcer_kill_rampage_01.mp3", "holyshit_3.mp3" }
    for k, fn in ipairs(names) do local p = getDotaSoundPath(fn); if p then local ok, s = pcall(loadAudioStream, p); if ok and s and s ~= 0 then pcall(setAudioStreamVolume, s, 1.0); state.dota_streams[k] = s end end end
end
function playSound(id) if doesCharExist(PLAYER_PED) then local x, y, z = getCharCoordinates(PLAYER_PED); addOneOffSound(x, y, z, id) end end
