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

-- === НАСТРОЙКИ SMS ===
local use_random_sms = true
local custom_sms_text = "твоя душа принадлежит мне"
local last_phrase_index = 0
local phrases_file = "moonloader/fuck_phrases.txt"
local random_phrases = {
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

-- === НАСТРОЙКИ БИНДОВ, СБИВА, ЛОМКИ ===
local binds_file = "moonloader/fuck_binds.txt"
local key_drugs = 0x58         -- X
local key_sbiv  = 0x56         -- V
local sbiv_mode = 1            -- 1 = Программный, 2 = Серверный (/piss)
local max_hp_limit = 160
local hp_per_gram = 10
local anti_lomka_enabled = true
local death_handled_flag = false
local waiting_bind_for = nil
local last_v_sbiv_time = 0
local last_lomka_clear_time = 0
local last_cop_tick_time = 0

-- === MOST WANTED ===
local mw_file = "moonloader/fuck_most_wanted.txt"
local mw_raw_cache = "moonloader/fbi_mw_api.json"
local mw_ps_script = "moonloader/mw_fetch.ps1"
local mw_err_log = "moonloader/mw_fetch.log"
local mw_url = "https://ru.fbi-evolve.com/api/v1/most-wanted/all/public"
local mw_list, mw_last_sync, mw_last_error, mw_sync_running = {}, "не синхронизировано", "", false
local mw_menu_tab = "info" -- "info" | "mw" | "mdc" | "binds"
local menu_minimized = false
local selected_info_idx = 1
local nick_id_cache, nick_id_cache_time = {}, 0
local mdc_sorted_cache, mdc_sorted_cache_time = {}, 0

-- === MDC RADAR ===
local mdc = {
    enabled = false,
    debug = false,
    delay_ms = 1800,
    min_delay_ms = 1450,
    max_delay_ms = 4500,
    ok_streak = 0,
    last_send_t = 0,
    flood_backoff_until = 0,
    ttl = 60.0,
    near_dist = 22.0,
    near_ttl = 8.0,
    clean_ttl = 12.0,
    max_dist = 180.0,
    show_clean_tag = false,
    cops = {},
    wanted = {},
    wanted_db = {},
    clean = {},
    announced_wanted = {},
    blips = {},
    waiting = false,
    silent = false,
    pid = -1,
    req_seq = 0,
    req_id = -1,
    req_sent_at = 0,
    dialog_ttl = 3.5,
    t = 0
}

-- === HELI & CAMHACK ===
local heli_hover_enabled, heli_hover_key, heli_hover_active, heli_hover_car = true, 0x73, false, 0
local heli_hover_x, heli_hover_y, heli_hover_z, heli_hover_heading = 0, 0, 0, 0

local camhack_enabled, camhack_flymode, camhack_bubble, camhack_antiwarning = true, 0, false, true
local camhack_speed, camhack_pos, camhack_ang_z, camhack_ang_y = 1.0, { x = 0, y = 0, z = 0 }, 0.0, 0.0
local camhack_radar_hud, camhack_f10_pressed = 0, false

-- === COP AUTO-REACTION ===
local cop_reaction_enabled = true
local cop_su_stars, cop_su_reason, cop_cmd_delay_ms = 2, "попытка скрыться от ПО", 1350
local cop_tracked_id, cop_tracked_time, cop_arm_delay_sec = -1, 0, 1.05
local cop_anchor_x, cop_anchor_y, cop_anchor_z = 0, 0, 0
local cop_last_action_id, cop_last_action_time, cop_reaction_running = -1, 0, false
local cop_clear_cooldown, cop_target_block_notify_time = 0, 0
local cop_trigger_speed, cop_trigger_dist = 5.5, 9.0
local cop_paid_fine_until, cop_paid_grace_sec = {}, 20.0
local cop_recently_ejected = {}

local cop_last_cmd_sent_time = 0
local cop_pending_cmd_kind = nil -- "deject" | "su" | "cuff"
local cop_pending_tid = -1
local cop_pending_sent_at = 0
local cop_su_ok_for_tid = -1
local cop_cuff_ok_for_tid = -1
local cop_retry_used = { su = false, cuff = false }

-- === DRUG TIMER / НИКИ / СОСТОЯНИЕ ===
local drug_timer_enabled, drug_cooldown_sec, drug_timer_end, drug_ready_notify_end = true, 60.0, 0, 0
local last_drug_cmd_time = 0
local last_attacker_nick = ""

local last_interior_change, active, show_info_menu = 0, true, false
local last_sent_id, last_sent_time = -1, 0
local total_souls, souls_file = 0, "moonloader/fuck_souls.txt"
local kill_streak, last_kill_time, streak_timeout = 0, 0, 18.0
local show_welcome, welcome_start_time, welcome_duration = false, 0, 4.0
local show_kill_banner, kill_banner_time, kill_banner_duration = false, 0, 3.0
local killed_nick, streak_text, streak_text_w, streak_color = "", "", 0, 0xFF00FF00

local sw, sh, cx, cy, title_w, sub_w, aim_x, aim_y, timer_x, timer_y
local font_big, font_sub, font_dist, font_streak, font_soul, font_menu_title, font_menu_item, font_menu_desc, font_menu_small
local banner_tex = nil
local dota_streams = {}
local dota_warned = false

local weapon_ranges = {
    [22] = 35.0, [23] = 35.0, [24] = 35.0, [25] = 40.0, [26] = 35.0, [27] = 40.0,
    [28] = 35.0, [29] = 45.0, [30] = 70.0, [31] = 90.0, [32] = 35.0, [33] = 100.0, [34] = 300.0
}

local cop_skins = {
    [71] = true, [163] = true, [164] = true, [165] = true, [166] = true,
    [265] = true, [266] = true, [267] = true, [280] = true, [281] = true,
    [282] = true, [283] = true, [284] = true, [285] = true, [286] = true,
    [287] = true, [288] = true, [300] = true, [301] = true, [302] = true,
    [306] = true, [307] = true, [309] = true, [310] = true, [311] = true
}

local info_items = {
    { tag = "Fuck [ВКЛ]", title = "/fuck", desc = { "Главный переключатель скрипта.", "", "Авто-SMS, сбор душ, озвучка Dota 2,", "антифриз инты, Drug Timer и MDC Radar." } },
    { tag = "Most Wanted (/fuckmw)", title = "Most Wanted (/fuckmw)", desc = { "Синхронизирует активных suspects с", "ru.fbi-evolve.com по /fuckmw sync.", "", "Показывает [ID] или [не в игре] и причину." } },
    { tag = "MDC Radar (/fuckmdc)", title = "MDC Radar (/fuckmdc)", desc = { "Пробивает ближайших (без копов),", "пишет розыск в чат, добавляет в /fuckwd", "и рисует метку над игроком и его авто." } },
    { tag = "Завис вертолёта (F4)", title = "Завис heli (F4)", desc = { "Фиксирует вертолёт в воздухе по F4.", "", "Повторное нажатие отпускает.", "Отключить: /fuckheli." } },
    { tag = "CamHack (Z+1 / Z+2)", title = "CamHack (Z+1/Z+2)", desc = { "Включить: Z + 1. Выключить: Z + 2.", "", "WASD, Space/Shift, +/- скорость, F10 худ." } },
    { tag = "Cop Auto-Reaction", title = "Cop Auto-Reaction", desc = { "Реакция на попытку уехать при штрафе.", "", "Только водитель (без копов), снятие Alt+ПКМ." } },
    { tag = "Анти-ломка", title = "Анти-ломка", desc = { "Блокирует сообщения и анимации ломки", "crckdeth1 / crckdeth3.", "", "Команда: /fuckantilomka." } },
    { tag = "Выбор сбива (/piss)", title = "Выбор сбива", desc = { "Два режима: Прогр. и /piss", "(скрывает спам про мочеиспускание)." } }
}

local lomka_anim_names = { crckdeth1 = true, crckdeth3 = true }
local inactive_statuses = { SUSPECT_CAUGHT = true, CAUGHT = true, CLOSED = true, ARCHIVED = true, DONE = true, COMPLETED = true, RESOLVED = true }
local active_statuses = { ORDER_ASSIGNED = true, ACTIVE = true, WANTED = true, SEARCH = true, OPEN = true }

local function trimStr(s) return (s or ""):match("^%s*(.-)%s*$") end
local function isSampInputBlocked()
    if not isSampAvailable() then return false end
    return sampIsChatInputActive() or sampIsDialogActive() or (isSampfuncsConsoleActive and isSampfuncsConsoleActive())
end
local function isModDown(mod_vk)
    if mod_vk == 0x10 then return isKeyDown(0x10) or isKeyDown(0xA0) or isKeyDown(0xA1) end
    if mod_vk == 0x11 then return isKeyDown(0x11) or isKeyDown(0xA2) or isKeyDown(0xA3) end
    if mod_vk == 0x12 then return isKeyDown(0x12) or isKeyDown(0xA4) or isKeyDown(0xA5) end
    return isKeyDown(mod_vk)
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
    if getDriverOfCar then
        local ok, driver = pcall(getDriverOfCar, car)
        if ok then return driver == ped end
    end
    return false
end
local function getDistanceToPlayerIdSafe(tid)
    if not doesCharExist(PLAYER_PED) or tid < 0 or not sampIsPlayerConnected(tid) then return math.huge end
    local ok, ped = pcall(sampGetCharHandleBySampPlayerId, tid)
    if not ok or not ped or not doesCharExist(ped) then return math.huge end
    local mx, my, mz = getCharCoordinates(PLAYER_PED)
    local tx, ty, tz = getCharCoordinates(ped)
    return getDistanceBetweenCoords3d(mx, my, mz, tx, ty, tz)
end

local function setMdcDelayMs(ms)
    local val = math.max(mdc.min_delay_ms, math.min(mdc.max_delay_ms, math.floor(tonumber(ms) or 1800)))
    mdc.delay_ms = val
    mdc.ok_streak = 0
end

local function startDrugTimer(seconds, now)
    if not drug_timer_enabled then return end
    now = now or os.clock()
    local cd = tonumber(seconds) or drug_cooldown_sec
    if cd <= 0 then return end
    drug_timer_end = now + cd
    drug_ready_notify_end = 0
end

local function isSelfDrugServerMessage(_, low, now)
    local my_id = getMySampIdSafe()
    local msg_id = tonumber(low:match("%[(%d+)%]"))
    if msg_id and my_id >= 0 and msg_id ~= my_id then return false end
    if low:find("вы употребили") or low:find("вы использовали") or low:find("вы приняли")
        or low:find("следующее употребление") or low:find("ограничение на употребление")
        or low:find("нельзя употреблять") then
        return true
    end
    if (now - (last_drug_cmd_time or 0)) <= 3.5 and (low:find("нарко") or low:find("употреб") or low:find("грам")) then
        return true
    end
    return false
end

-- === MDC RADAR ===
local function mdcClearBlip(id)
    local b = mdc.blips[id]
    if b then
        if doesBlipExist(b) then removeBlip(b) end
        mdc.blips[id] = nil
    end
end
local function mdcClearAll() for id in pairs(mdc.blips) do mdcClearBlip(id) end end
local function mdcReset()
    mdc.waiting, mdc.silent, mdc.pid = false, false, -1
    mdc.req_id = -1
end

local function mdcMarkClean(id, now)
    if type(id) ~= "number" or id < 0 then return end
    local nick = sampIsPlayerConnected(id) and (sampGetPlayerNickname(id) or "") or ""
    if nick ~= "" then mdc.wanted_db[nick:lower()] = nil end
    mdc.wanted[id], mdc.announced_wanted[id] = nil, nil
    mdc.clean[id] = now or os.clock()
    mdc_sorted_cache_time = 0
    mdcClearBlip(id)
    if mdc.waiting and mdc.pid == id then mdcReset() end
end

local function clearCopPendingState()
    cop_pending_cmd_kind = nil
    cop_pending_tid = -1
    cop_pending_sent_at = 0
end

local function clearCopTarget(reason, mark_paid_id, now)
    now = now or os.clock()
    if mark_paid_id and mark_paid_id >= 0 then cop_paid_fine_until[mark_paid_id] = now + cop_paid_grace_sec end
    if cop_tracked_id == -1 then return end
    local old_id = cop_tracked_id
    cop_tracked_id, cop_tracked_time = -1, 0
    cop_anchor_x, cop_anchor_y, cop_anchor_z = 0, 0, 0
    if reason then sampAddChatMessage("{FFFF00}[Fuck.lua Cop] {FFFFFF}Цель снята (ID " .. old_id .. ") — " .. reason, -1) end
end

local function clearWantedForId(id, now, reason)
    if type(id) ~= "number" or id < 0 then return end
    mdcMarkClean(id, now)
    if cop_tracked_id == id then clearCopTarget(reason, nil, now) end
end

function findPlayerIdByNick(nick)
    if not nick or nick == "" or not isSampAvailable() then return -1 end
    local target = nick:lower()
    for id = 0, 1003 do
        if sampIsPlayerConnected(id) then
            local pnick = sampGetPlayerNickname(id)
            if pnick and pnick:lower() == target then return id end
        end
    end
    return -1
end

local function removeArrestedFromWantedDb(nick, pid, now, reason)
    now = now or os.clock()
    local resolved_pid = tonumber(pid)
    local clean_nick = trimStr(nick or "")
    if clean_nick == "" and resolved_pid and resolved_pid >= 0 and sampIsPlayerConnected(resolved_pid) then
        clean_nick = sampGetPlayerNickname(resolved_pid) or ""
    end
    if (not resolved_pid or resolved_pid < 0) and clean_nick ~= "" then
        local found = findPlayerIdByNick(clean_nick)
        if found >= 0 then resolved_pid = found end
    end
    local removed = false
    if clean_nick ~= "" then
        local key = clean_nick:lower()
        if mdc.wanted_db[key] then mdc.wanted_db[key] = nil; removed = true end
    end
    if resolved_pid and resolved_pid >= 0 then
        if mdc.wanted[resolved_pid] or mdc.clean[resolved_pid] or mdc.blips[resolved_pid] or mdc.announced_wanted[resolved_pid] then removed = true end
        clearWantedForId(resolved_pid, now, reason or "арестован")
    end
    if removed then
        mdc_sorted_cache_time = 0
        local label = clean_nick ~= "" and clean_nick or ("ID " .. tostring(resolved_pid))
        sampAddChatMessage(string.format("{00FF00}[Fuck.lua WD] {FFFFFF}%s удалён из списка (%s).", label, reason or "арестован"), -1)
    end
end

local function mdcEnsureWantedBlip(id, ped)
    local b = mdc.blips[id]
    if not b or not doesBlipExist(b) then
        local ok, nb = pcall(addBlipForChar, ped)
        if ok and nb and nb ~= 0 then
            pcall(changeBlipColour, nb, 0xFF0000FF)
            pcall(setBlipAsFriendly, nb, false)
            if changeBlipScale then pcall(changeBlipScale, nb, 2) end
            mdc.blips[id] = nb
        end
    end
end

local function mdcNextId(now)
    if not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) then return -1 end
    local mx, my, mz = getCharCoordinates(PLAYER_PED)
    local best_id, best_score = -1, math.huge
    local my_id = getMySampIdSafe()
    local max_sq = mdc.max_dist * mdc.max_dist
    local near_sq = mdc.near_dist * mdc.near_dist
    for id = 0, 1003 do
        local ped = getAliveEnemyPed(id, my_id)
        if ped then
            local tx, ty, tz = getCharCoordinates(ped)
            local dx, dy, dz = tx - mx, ty - my, tz - mz
            local dsq = dx * dx + dy * dy + dz * dz
            if dsq <= max_sq then
                local w, c = mdc.wanted[id], mdc.clean[id]
                local ttl = (dsq <= near_sq) and mdc.near_ttl or mdc.ttl
                local c_ttl = (dsq <= near_sq) and math.min(mdc.clean_ttl, mdc.near_ttl) or mdc.clean_ttl
                if (not w and not c) or (w and (now - w.t) > ttl) or (c and (now - c) > c_ttl) then
                    local score = dsq + ((w or c) and 900.0 or 0.0)
                    if score < best_score then best_score, best_id = score, id end
                end
            end
        elseif mdc.wanted[id] or mdc.clean[id] or mdc.blips[id] then
            mdc.wanted[id], mdc.clean[id], mdc.announced_wanted[id] = nil, nil, nil
            mdcClearBlip(id)
        end
    end
    return best_id
end

local function drawMdcRadar()
    if not active or not mdc.enabled or not doesCharExist(PLAYER_PED) then return end
    local mx, my, mz = getCharCoordinates(PLAYER_PED)
    local my_id = getMySampIdSafe()
    local seen = {}
    for id, d in pairs(mdc.wanted) do
        local ped = getAliveEnemyPed(id, my_id)
        if ped then
            seen[id] = true
            mdcEnsureWantedBlip(id, ped)
            local car = getPlayerCarSafe(ped)
            local tx, ty, tz = getCharCoordinates(ped)
            local z_offset, tag_prefix = 1.15, ""
            if car ~= 0 then
                local vx, vy, vz = getCarCoordinates(car)
                if vx and vy and vz then tx, ty, tz, z_offset = vx, vy, vz, 1.85 end
                tag_prefix = "[CAR] "
            end
            if isPointOnScreen(tx, ty, tz + z_offset, 0.5) then
                local sx, sy = convert3DCoordsToScreen(tx, ty, tz + z_offset)
                if sx and sy then
                    local nick = sampGetPlayerNickname(id) or ("ID " .. id)
                    local dist = getDistanceBetweenCoords3d(mx, my, mz, tx, ty, tz)
                    local afk = (sampIsPlayerPaused and sampIsPlayerPaused(id)) and " [AFK]" or ""
                    local lbl = string.format("%s[%d*] %s [%d]%s (%.0f м)", tag_prefix, d.stars, nick, id, afk, dist)
                    local tw = renderGetFontDrawTextLength(font_dist, lbl)
                    local cw = renderGetFontDrawTextLength(font_dist, d.crime)
                    renderDrawBox(sx - 6, sy - 6, 12, 12, car ~= 0 and 0xFFFF0000 or 0xFFFF2400)
                    renderDrawBox(sx - 3, sy - 3, 6, 6, 0xFFFFFFFF)
                    renderFontDrawText(font_dist, lbl, sx - math.floor(tw / 2), sy - 25, 0xFFFF2400)
                    renderFontDrawText(font_dist, d.crime, sx - math.floor(cw / 2), sy - 39, 0xFFFFD700)
                end
            end
        else
            mdcClearBlip(id)
        end
    end
    if mdc.show_clean_tag then
        for id in pairs(mdc.clean) do
            if not seen[id] then
                local ped = getAliveEnemyPed(id, my_id)
                if ped then
                    local tx, ty, tz = getCharCoordinates(ped)
                    if isPointOnScreen(tx, ty, tz + 1.1, 0.5) then
                        local sx, sy = convert3DCoordsToScreen(tx, ty, tz + 1.1)
                        if sx and sy then
                            local lbl = string.format("ID %d [ЧИСТ]", id)
                            local tw = renderGetFontDrawTextLength(font_dist, lbl)
                            renderFontDrawText(font_dist, lbl, sx - math.floor(tw / 2), sy - 20, 0xFF66FF66)
                        end
                    end
                end
            end
        end
    end
    for id in pairs(mdc.blips) do if not seen[id] then mdcClearBlip(id) end end
end

-- === MOST WANTED / WANTED DB ===
local function refreshNickIdCache(now)
    now = now or os.clock()
    if (now - nick_id_cache_time) < 2.5 then return end
    nick_id_cache_time, nick_id_cache = now, {}
    if not isSampAvailable() then return end
    for id = 0, 1003 do
        if sampIsPlayerConnected(id) then
            local pnick = sampGetPlayerNickname(id)
            if pnick and pnick ~= "" then nick_id_cache[pnick:lower()] = id end
        end
    end
end
local function getSortedWantedDb(now)
    now = now or os.clock()
    if (now - mdc_sorted_cache_time) < 0.5 then return mdc_sorted_cache end
    local items = {}
    for _, v in pairs(mdc.wanted_db) do items[#items + 1] = v end
    table.sort(items, function(a, b) return a.stars > b.stars end)
    mdc_sorted_cache, mdc_sorted_cache_time = items, now
    return items
end
local function decodeJsonEscapes(str)
    if not str then return "" end
    return (str:gsub("\\u(%x%x%x%x)", function(hex)
        local cp = tonumber(hex, 16); if not cp then return "" end
        if cp < 0x80 then return string.char(cp) end
        if cp < 0x800 then return string.char(0xC0 + math.floor(cp / 64), 0x80 + (cp % 64)) end
        return string.char(0xE0 + math.floor(cp / 4096), 0x80 + (math.floor(cp / 64) % 64), 0x80 + (cp % 64))
    end):gsub('\\"', '"'):gsub("\\\\", "\\"))
end
local function parseMostWantedPayload(raw, is_cache)
    local result, seen = {}, {}
    if not raw or raw == "" then return result end
    for line in raw:gmatch("[^\r\n]+") do
        local clean = trimStr(line)
        if clean ~= "" and not clean:match("^#") then
            local nick, reason = clean:match("^([^|]+)|%s*(.+)$")
            if nick and nick:find("_") then
                local k = trimStr(nick):lower()
                if not seen[k] then seen[k] = true; result[#result + 1] = { nick = trimStr(nick), reason = trimStr(reason) ~= "" and trimStr(reason) or "Розыск FBI" } end
            end
        end
    end
    if #result > 0 and is_cache then return result end
    for obj in raw:gmatch("%b{}") do
        if not (obj:match('"rang"%s*:') and obj:match('"agentNo"%s*:')) then
            local st_v = obj:match('"status"%s*:%s*"([^"]*)"')
            local ok_s = (not st_v or st_v == "") or (not inactive_statuses[st_v:upper()] and (active_statuses[st_v:upper()] or st_v:upper():find("ACTIVE") or st_v:upper():find("WANTED")))
            local nick = ok_s and obj:match('"nick"%s*:%s*"([^"]+)"')
            if nick and nick:find("_") then
                nick = trimStr(utf8ToCp1251(decodeJsonEscapes(nick)))
                local k = nick:lower()
                if not seen[k] then
                    seen[k] = true
                    local r = trimStr(utf8ToCp1251(decodeJsonEscapes(obj:match('"mainViolation"%s*:%s*"([^"]*)"') or "Розыск FBI")))
                    result[#result + 1] = { nick = nick, reason = r ~= "" and r or "Розыск FBI" }
                end
            end
        end
    end
    return result
end
local function loadMostWantedCache()
    local f = io.open(mw_file, "r"); if not f then return false end
    local parsed = parseMostWantedPayload(f:read("*a") or "", true); f:close()
    if #parsed > 0 then mw_list = parsed; if mw_last_sync == "не синхронизировано" then mw_last_sync = "кэш" end; return true end
    return false
end
function syncMostWantedFromSite(silent)
    if mw_sync_running then
        if not silent then sampAddChatMessage("{FFFF00}[Fuck.lua MW] {FFFFFF}Синхронизация уже идёт...", -1) end
        return
    end
    if not ffi_ok then
        if not silent then sampAddChatMessage("{FF5555}[Fuck.lua MW] {FFFFFF}FFI недоступен, используется кэш.", -1) end
        return
    end
    mw_sync_running = true
    if not silent then sampAddChatMessage("{00FF00}[Fuck.lua MW] {FFFFFF}Запрашиваю список с сайта...", -1) end
    lua_thread.create(function()
        local err_abs = getAbsPath(mw_err_log):gsub("'", "''")
        local ps = table.concat({
            "param([string]$Url, [string]$OutFile)",
            "try {",
            "  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12",
            "  $r = Invoke-WebRequest -Uri $Url -Headers @{ 'User-Agent' = 'Mozilla/5.0' } -TimeoutSec 8 -UseBasicParsing",
            "  [System.IO.File]::WriteAllText($OutFile, [System.Text.Encoding]::UTF8.GetString($r.RawContentStream.ToArray()), [System.Text.Encoding]::new($false))",
            "} catch { [System.IO.File]::WriteAllText('" .. err_abs .. "', $_.Exception.Message, [System.Text.Encoding]::new($false)) }"
        }, "\r\n")
        local pf = io.open(mw_ps_script, "wb"); if pf then pf:write(ps); pf:close() end
        local cmd = string.format('powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "%s" -Url "%s" -OutFile "%s"',
            getAbsPath(mw_ps_script), mw_url, getAbsPath(mw_raw_cache))
        runHiddenCommandWait(cmd, 9000); wait(60)
        local f = io.open(mw_raw_cache, "rb"); local body = f and f:read("*a") or ""; if f then f:close() end
        local parsed = parseMostWantedPayload(body, false)
        local ef = io.open(mw_err_log, "r"); mw_last_error = ef and trimStr((ef:read("*a") or ""):gsub("[\r\n]+", " ")) or ""; if ef then ef:close() end
        if #parsed > 0 then
            mw_list, mw_last_error, mw_last_sync = parsed, "", getMskDateTimeSafe()
            local sf = io.open(mw_file, "w")
            if sf then for _, v in ipairs(mw_list) do sf:write(v.nick, " | ", v.reason, "\n") end; sf:close() end
            if not silent then sampAddChatMessage("{00FF00}[Fuck.lua MW] {FFFFFF}Активных загружено: {00FF00}" .. #mw_list, -1) end
        elseif loadMostWantedCache() then
            if not silent then sampAddChatMessage("{FFFF00}[Fuck.lua MW] {FFFFFF}Взят кэш: {00FF00}" .. #mw_list, -1) end
        elseif not silent then
            sampAddChatMessage("{FF5555}[Fuck.lua MW] {FFFFFF}Ошибка API: " .. mw_last_error, -1)
        end
        mw_sync_running = false
    end)
end
function printMostWantedChat()
    if #mw_list == 0 then loadMostWantedCache() end
    if #mw_list == 0 then sampAddChatMessage("{FFFF00}[Fuck.lua MW] {FFFFFF}Список пуст. Команда: {00FF00}/fuckmw sync", -1); return end
    refreshNickIdCache()
    sampAddChatMessage("{00FF00}[Fuck.lua MW] {FFFFFF}Синхр.: {FFFF00}" .. mw_last_sync .. " {FFFFFF}| Активных: {00FF00}" .. #mw_list, -1)
    for i, item in ipairs(mw_list) do
        local pid = nick_id_cache[item.nick:lower()]
        local st_s = pid and ("{00FF00}[ID " .. pid .. "]") or "{AAAAAA}[не в игре]"
        sampAddChatMessage(string.format("{FFFF00}%d. {FFFFFF}%s %s {FF5555}- %s", i, item.nick, st_s, item.reason), -1)
    end
end
function printWantedDbChat()
    local items = getSortedWantedDb(os.clock())
    if #items == 0 then sampAddChatMessage("{FFFF00}[Fuck.lua WD] {FFFFFF}Список пойманных в розыске пуст.", -1); return end
    refreshNickIdCache()
    sampAddChatMessage("{00FF00}[Fuck.lua WD] {FFFFFF}Пойманные в розыске: {00FF00}" .. #items, -1)
    for i, item in ipairs(items) do
        local pid = nick_id_cache[item.nick:lower()]
        local st_s = pid and ("{00FF00}[ID " .. pid .. "]") or "{AAAAAA}[не в игре]"
        sampAddChatMessage(string.format("{FFFF00}%d. {FFFFFF}%s %s {FF2400}[%d*] {FFD700}- %s", i, item.nick, st_s, item.stars, item.crime), -1)
    end
end

-- === HELI & CAMHACK ===
local function releaseHeliHover()
    if heli_hover_active and heli_hover_car ~= 0 and doesVehicleExist(heli_hover_car) then pcall(freezeCarPosition, heli_hover_car, false) end
    heli_hover_active, heli_hover_car = false, 0
end
local function updateHeliHover()
    if not active or not heli_hover_enabled or not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) or not isCharInAnyCar(PLAYER_PED) then releaseHeliHover(); return end
    local car = getPlayerCarSafe(PLAYER_PED); if car == 0 then releaseHeliHover(); return end
    local okm, m = pcall(getCarModel, car); if not okm or not isThisModelAHeli(m) then releaseHeliHover(); return end
    if not isSampInputBlocked() and not show_info_menu and isKeyJustPressed(heli_hover_key) then
        if not heli_hover_active then
            heli_hover_x, heli_hover_y, heli_hover_z = getCarCoordinates(car)
            heli_hover_car, heli_hover_heading, heli_hover_active = car, getCarHeading(car), true
            pcall(setCarForwardSpeed, car, 0.0); pcall(freezeCarPosition, car, true)
            sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Завис вертолёта: {00FF00}ВКЛ", -1)
        else releaseHeliHover(); sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Завис вертолёта: {FF2400}ВЫКЛ", -1) end
    end
    if heli_hover_active and heli_hover_car == car then
        local cxv, cyv, czv = getCarCoordinates(car)
        if getDistanceBetweenCoords3d(cxv, cyv, czv, heli_hover_x, heli_hover_y, heli_hover_z) > 0.08 then
            pcall(setCarCoordinates, car, heli_hover_x, heli_hover_y, heli_hover_z)
            pcall(setCarHeading, car, heli_hover_heading); pcall(setCarForwardSpeed, car, 0.0)
        end
    end
end
local function enableCamHack()
    if not doesCharExist(PLAYER_PED) or camhack_flymode == 1 then return end
    displayRadar(false); displayHud(false); camhack_radar_hud, camhack_f10_pressed = 0, false
    camhack_pos.x, camhack_pos.y, camhack_pos.z = getCharCoordinates(PLAYER_PED)
    camhack_ang_z, camhack_ang_y = -getCharHeading(PLAYER_PED), 0.0
    setFixedCameraPosition(camhack_pos.x, camhack_pos.y, camhack_pos.z, 0, 0, 0)
    if lockPlayerControl then pcall(lockPlayerControl, true) end; freezeCharPosition(PLAYER_PED, true); camhack_flymode = 1
end
local function disableCamHack()
    if camhack_flymode == 0 then return end
    displayRadar(true); displayHud(true); camhack_radar_hud = 0
    if lockPlayerControl then pcall(lockPlayerControl, false) end
    if doesCharExist(PLAYER_PED) then freezeCharPosition(PLAYER_PED, false); setCharHeading(PLAYER_PED, -camhack_ang_z) end
    pcall(restoreCameraJumpcut); if setCameraBehindPlayer then pcall(setCameraBehindPlayer) end; camhack_flymode = 0
end
local function updateCamHack()
    if not camhack_enabled then disableCamHack(); return end
    if not isSampInputBlocked() and not show_info_menu and isKeyDown(0x5A) then
        if camhack_flymode == 0 and isKeyJustPressed(0x31) then enableCamHack(); return
        elseif camhack_flymode == 1 and isKeyJustPressed(0x32) then disableCamHack(); return end
    end
    if camhack_flymode ~= 1 or not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) or isSampInputBlocked() then return end
    local dx, dy = getPcMouseMovement()
    camhack_ang_z = (camhack_ang_z + (dx or 0) / 4.0) % 360.0; if camhack_ang_z < 0 then camhack_ang_z = camhack_ang_z + 360.0 end
    camhack_ang_y = math.max(-89.0, math.min(89.0, camhack_ang_y + (dy or 0) / 4.0))
    local rz, ry = math.rad(camhack_ang_z), math.rad(camhack_ang_y); local cyv = math.cos(ry)
    local dirx, diry, dirz = math.sin(rz) * cyv, math.cos(rz) * cyv, math.sin(ry); local moved = false
    if isKeyDown(0x57) then camhack_pos.x, camhack_pos.y, camhack_pos.z = camhack_pos.x + dirx * camhack_speed, camhack_pos.y + diry * camhack_speed, camhack_pos.z + dirz * camhack_speed; moved = true end
    if isKeyDown(0x53) then camhack_pos.x, camhack_pos.y, camhack_pos.z = camhack_pos.x - dirx * camhack_speed, camhack_pos.y - diry * camhack_speed, camhack_pos.z - dirz * camhack_speed; moved = true end
    if isKeyDown(0x41) then local r = math.rad(camhack_ang_z - 90.0); camhack_pos.x, camhack_pos.y = camhack_pos.x + math.sin(r) * camhack_speed, camhack_pos.y + math.cos(r) * camhack_speed; moved = true end
    if isKeyDown(0x44) then local r = math.rad(camhack_ang_z + 90.0); camhack_pos.x, camhack_pos.y = camhack_pos.x + math.sin(r) * camhack_speed, camhack_pos.y + math.cos(r) * camhack_speed; moved = true end
    if isKeyDown(0x20) then camhack_pos.z = camhack_pos.z + camhack_speed; moved = true end
    if isKeyDown(0x10) then camhack_pos.z = camhack_pos.z - camhack_speed; moved = true end
    if moved then setFixedCameraPosition(camhack_pos.x, camhack_pos.y, camhack_pos.z, 0, 0, 0) end
    pointCameraAtPoint(camhack_pos.x + dirx, camhack_pos.y + diry, camhack_pos.z + dirz, 2)
    if isKeyDown(0x79) and not camhack_f10_pressed then
        camhack_f10_pressed = true; camhack_radar_hud = (camhack_radar_hud == 0) and 1 or 0
        displayRadar(camhack_radar_hud == 1); displayHud(camhack_radar_hud == 1)
    elseif wasKeyReleased and wasKeyReleased(0x79) then camhack_f10_pressed = false end
    if isKeyDown(187) then camhack_speed = camhack_speed + 0.01 elseif isKeyDown(189) then camhack_speed = math.max(0.01, camhack_speed - 0.01) end
end

-- === АНТИ-ЛОМКА ===
local function updateAntiLomka(now)
    if not active or not anti_lomka_enabled or (now - last_lomka_clear_time) < 0.25 then return end
    if not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) or isCharInAnyCar(PLAYER_PED) then return end
    if isCharPlayingAnim(PLAYER_PED, "CRACK", "crckdeth1") or isCharPlayingAnim(PLAYER_PED, "CRACK", "crckdeth3") then
        last_lomka_clear_time = now; clearCharTasksImmediately(PLAYER_PED)
    end
end

-- === COP AUTO-REACTION ===
local function resetCopTrackingState() cop_tracked_id, cop_tracked_time = -1, 0; cop_anchor_x, cop_anchor_y, cop_anchor_z = 0, 0, 0 end
local function isPaidFineGraceActive(id, now)
    local exp = cop_paid_fine_until[id]
    return exp ~= nil and now < exp
end
local function isCopTargetValidForAction(tid, max_dist)
    if not active or tid < 0 or not sampIsPlayerConnected(tid) or isCopPlayer(tid) then return false end
    if max_dist and getDistanceToPlayerIdSafe(tid) > max_dist then return false end
    return true
end

local function waitCopSlot(min_gap_ms)
    local gap = (min_gap_ms or cop_cmd_delay_ms) / 1000.0
    local left = (cop_last_cmd_sent_time + gap) - os.clock()
    if left > 0.02 then wait(math.floor(left * 1000)) end
end

local function sendCopCommandFast(kind, tid, cmd, max_dist)
    if not isCopTargetValidForAction(tid, max_dist) then return false end
    waitCopSlot(cop_cmd_delay_ms)
    if not isCopTargetValidForAction(tid, max_dist) then return false end
    cop_last_cmd_sent_time = os.clock()
    cop_pending_cmd_kind = kind
    cop_pending_tid = tid
    cop_pending_sent_at = cop_last_cmd_sent_time
    sampSendChat(cmd)
    return true
end

local function runCopReactionChain(tid)
    cop_reaction_running = true
    cop_su_ok_for_tid = -1
    cop_cuff_ok_for_tid = -1
    cop_retry_used.su, cop_retry_used.cuff = false, false

    lua_thread.create(function()
        local now = os.clock()
        local eject_exp = cop_recently_ejected[tid]
        local already_ejected = eject_exp ~= nil and now < eject_exp

        local ok_ped, ped = pcall(sampGetCharHandleBySampPlayerId, tid)
        local in_car = (ok_ped and ped and doesCharExist(ped) and getPlayerCarSafe(ped) ~= 0)

        if in_car and not already_ejected and getDistanceToPlayerIdSafe(tid) <= 14.0 then
            sendCopCommandFast("deject", tid, "/deject " .. tid, 14.0)
            wait(cop_cmd_delay_ms)
        end

        if isCopTargetValidForAction(tid, 65.0) then
            sendCopCommandFast("su", tid, "/su " .. tid .. " " .. cop_su_stars .. " " .. cop_su_reason, 65.0)
            wait(1350)
            if cop_retry_used.su and cop_su_ok_for_tid ~= tid and isCopTargetValidForAction(tid, 65.0) then
                cop_retry_used.su = false
                sendCopCommandFast("su", tid, "/su " .. tid .. " " .. cop_su_stars .. " " .. cop_su_reason, 65.0)
                wait(1350)
            end
        end

        if isCopTargetValidForAction(tid, 12.0) and cop_cuff_ok_for_tid ~= tid then
            sendCopCommandFast("cuff", tid, "/cuff " .. tid, 12.0)
            wait(1350)
            if cop_retry_used.cuff and cop_cuff_ok_for_tid ~= tid and isCopTargetValidForAction(tid, 12.0) then
                cop_retry_used.cuff = false
                sendCopCommandFast("cuff", tid, "/cuff " .. tid, 12.0)
            end
        end

        clearCopPendingState()
        cop_reaction_running = false
    end)
end

function updateCopTargetTracking(now)
    if not active or not cop_reaction_enabled or (now - last_cop_tick_time) < 0.08 then return end
    last_cop_tick_time = now
    for pid, exp in pairs(cop_paid_fine_until) do if now > exp or not sampIsPlayerConnected(pid) then cop_paid_fine_until[pid] = nil end end
    for pid, exp in pairs(cop_recently_ejected) do if now > exp or not sampIsPlayerConnected(pid) then cop_recently_ejected[pid] = nil end end
    if not doesCharExist(PLAYER_PED) or isCharDead(PLAYER_PED) or isCharInAnyCar(PLAYER_PED) then resetCopTrackingState(); return end
    if cop_tracked_id ~= -1 then
        if not sampIsPlayerConnected(cop_tracked_id) then resetCopTrackingState()
        elseif isCopPlayer(cop_tracked_id) then clearCopTarget("цель — сотрудник ПО", nil, now)
        elseif isPaidFineGraceActive(cop_tracked_id, now) then clearCopTarget("оплачен штраф", nil, now) end
    end
    local rmb_down = isKeyDown(0x02)
    if isModDown(0x12) and rmb_down and not isSampInputBlocked() then clearCopTarget("Alt + ПКМ", nil, now); cop_clear_cooldown = now + 0.45; return end
    if rmb_down and now >= cop_clear_cooldown and not isSampInputBlocked() then
        local cid, my_id = -1, getMySampIdSafe()
        local valid, tp = getTargetingCharSafe()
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
            if cop_tracked_id == -1 then
                local r, ped = sampGetCharHandleBySampPlayerId(cid)
                if r and doesCharExist(ped) then
                    cop_anchor_x, cop_anchor_y, cop_anchor_z = getCharCoordinates(ped)
                    cop_tracked_id, cop_tracked_time = cid, now
                    sampAddChatMessage("{00FF00}[Fuck.lua Cop] {FFFFFF}Цель зафиксирована: {FFFF00}ID " .. cid, -1)
                end
            elseif cop_tracked_id ~= cid and (now - cop_target_block_notify_time) >= 1.5 then
                cop_target_block_notify_time = now
                sampAddChatMessage("{FFFF00}[Fuck.lua Cop] {FFFFFF}Снимите текущий таргет (ID " .. cop_tracked_id .. ") через {00FF00}Alt + ПКМ{FFFFFF}!", -1)
            end
        end
    end
    if cop_tracked_id == -1 or cop_reaction_running or not sampIsPlayerConnected(cop_tracked_id) then return end
    local r, ped = sampGetCharHandleBySampPlayerId(cop_tracked_id); if not r or not doesCharExist(ped) or isCharDead(ped) then return end
    local car = getPlayerCarSafe(ped); if car == 0 or not isCarDriverPed(ped, car) then cop_anchor_x, cop_anchor_y, cop_anchor_z = getCharCoordinates(ped); return end
    local tx, ty, tz = getCharCoordinates(ped); local spd = getCarSpeed(car)
    local dist_moved = getDistanceBetweenCoords3d(cop_anchor_x, cop_anchor_y, cop_anchor_z, tx, ty, tz)
    if (now - cop_tracked_time) >= cop_arm_delay_sec and (dist_moved >= cop_trigger_dist or spd >= cop_trigger_speed) then
        if cop_last_action_id == cop_tracked_id and (now - cop_last_action_time) < 7.0 then return end
        local tid = cop_tracked_id; cop_last_action_id, cop_last_action_time = tid, now; resetCopTrackingState()
        runCopReactionChain(tid)
    end
end

-- === СМЕРТЬ / СБИВ / ЗВУКИ ===
local function handlePlayerDeath()
    if death_handled_flag then return end; death_handled_flag = true
    releaseHeliHover(); mdcReset(); disableCamHack(); resetCopTrackingState(); clearCopPendingState(); cop_reaction_running = false
    kill_streak = 0; drug_timer_end, drug_ready_notify_end = 0, 0
end
function sampev.onSendDeathNotification() handlePlayerDeath() end
function sampev.onSendSpawn() death_handled_flag, drug_timer_end, drug_ready_notify_end = false, 0, 0 end
function sampev.onPlayerQuit(playerId)
    mdc.cops[playerId], mdc.wanted[playerId], mdc.clean[playerId], mdc.announced_wanted[playerId] = nil, nil, nil, nil
    cop_recently_ejected[playerId] = nil
    mdcClearBlip(playerId)
    if mdc.waiting and mdc.pid == playerId then mdcReset() end
    if cop_tracked_id == playerId then resetCopTrackingState() end
end
function executeSbiv()
    if not doesCharExist(PLAYER_PED) then return end
    if sbiv_mode == 1 then if not isCharDead(PLAYER_PED) then clearCharTasksImmediately(PLAYER_PED) end
    else sampSendChat("/piss"); lua_thread.create(function() wait(150); if doesCharExist(PLAYER_PED) then clearCharTasksImmediately(PLAYER_PED) end end) end
end
function getNextSmsText()
    if not use_random_sms or #random_phrases == 0 then return custom_sms_text end
    if #random_phrases == 1 then last_phrase_index = 1; return random_phrases[1] end
    local idx; repeat idx = math.random(1, #random_phrases) until idx ~= last_phrase_index; last_phrase_index = idx; return random_phrases[idx]
end
local function getDotaSoundPath(fname)
    for _, path in ipairs({ "moonloader/resource/dota/" .. fname, "moonloader/resource/" .. fname }) do
        if doesFileExist(path) then return path end
    end
    return nil
end
function triggerDotaStreak(streak)
    local names = {
        [1] = "firstblood.mp3",
        [2] = "announcer_kill_double_01.mp3",
        [3] = "announcer_kill_triple_01.mp3",
        [4] = "announcer_kill_ultra_01.mp3",
        [5] = "announcer_kill_rampage_01.mp3",
        [6] = "holyshit_3.mp3"
    }
    local idx = math.min(streak, 6)
    if streak == 1 then streak_text, streak_color = "FIRST BLOOD!", 0xFFFF2400
    elseif streak == 2 then streak_text, streak_color = "DOUBLE KILL!", 0xFFFFA500
    elseif streak == 3 then streak_text, streak_color = "TRIPLE KILL!", 0xFF00FF00
    elseif streak == 4 then streak_text, streak_color = "ULTRA KILL!", 0xFF00BFFF
    elseif streak == 5 then streak_text, streak_color = "RAMPAGE!", 0xFFFF00FF
    else streak_text, streak_color = "HOLY SHIT! (" .. streak .. "x)", 0xFFFFD700 end
    streak_text_w = math.floor(renderGetFontDrawTextLength(font_streak, streak_text) / 2)
    local function playStream(s)
        if not s or s == 0 then return false end
        pcall(setAudioStreamState, s, 0); pcall(setAudioStreamVolume, s, 1.0)
        return pcall(setAudioStreamState, s, 1)
    end
    if not playStream(dota_streams[idx]) then
        if dota_streams[idx] then pcall(releaseAudioStream, dota_streams[idx]); dota_streams[idx] = nil end
        local path = getDotaSoundPath(names[idx])
        if path then
            local ok, s = pcall(loadAudioStream, path)
            if ok and s and s ~= 0 then dota_streams[idx] = s; if playStream(s) then return end end
        elseif not dota_warned then
            dota_warned = true; sampAddChatMessage("{FF5555}[Fuck.lua] {FFFFFF}Не найден файл озвучки: " .. names[idx], -1)
        end
        playSound(1139)
    end
end
function processKill(playerId)
    local now = os.clock(); if last_sent_id == playerId and (now - last_sent_time) < 4.0 then return end
    last_sent_id, last_sent_time = playerId, now; sampSendChat("/sms " .. playerId .. " " .. getNextSmsText())
    total_souls = total_souls + 1; saveSoulsCount(); killed_nick = sampGetPlayerNickname(playerId) or ("ID " .. playerId)
    kill_streak = ((now - last_kill_time) <= streak_timeout) and (kill_streak + 1) or 1
    last_kill_time, kill_banner_time, show_kill_banner = now, now, true; triggerDotaStreak(kill_streak)
end
function sampev.onSendGiveDamage(playerId, damage)
    if not active or type(playerId) ~= "number" or not sampIsPlayerConnected(playerId) then return end
    if type(damage) ~= "number" or damage <= 0 then return end
    local res, ped = sampGetCharHandleBySampPlayerId(playerId); if not res or not doesCharExist(ped) then return end
    if (sampGetPlayerHealth(playerId) + (getCharArmour(ped) or 0) - damage) > 0 then return end
    lua_thread.create(function()
        wait(200)
        if active and sampIsPlayerConnected(playerId) then
            local cur_res, cur_ped = sampGetCharHandleBySampPlayerId(playerId)
            if cur_res and doesCharExist(cur_ped) and sampGetPlayerHealth(playerId) <= 0 and (getCharArmour(cur_ped) or 0) <= 0 then processKill(playerId) end
        end
    end)
end
function sampev.onPlayerDeathNotification(killerId, killedId) if active and killerId == getMySampIdSafe() and sampIsPlayerConnected(killedId) then processKill(killedId) end end
function sampev.onSendTakeDamage(playerId) if type(playerId) == "number" and playerId >= 0 and sampIsPlayerConnected(playerId) then last_attacker_nick = sampGetPlayerNickname(playerId) or "" end end
function sampev.onApplyPlayerAnimation(id, _, animName)
    if not active or not anti_lomka_enabled or not lomka_anim_names[animName] then return end
    local my_id = getMySampIdSafe(); if my_id == -1 or id == my_id then return false end
end
function sampev.onSendAimSync() if camhack_flymode == 1 and camhack_antiwarning then return false end end
function sampev.onPlayerChatBubble(id, col, dist, dur, msg) if camhack_flymode == 1 and camhack_bubble then return { id, col, 1488, dur, msg } end end
function sampev.onSetInterior() if active then last_interior_change = os.clock() end end
function sampev.onSetPlayerPos() if active then last_interior_change = os.clock() end end
function sampev.onTogglePlayerControllable(c) if active and not c and (os.clock() - last_interior_change) < 3.0 then return false end end

function sampev.onShowDialog(dialogId, style, title, b1, b2, text)
    local ct, cx_t = (title or ""):gsub("{%x+}", ""), (text or ""):gsub("{%x+}", "")
    if mdc.debug then sampAddChatMessage(string.format("{AAAAAA}[MDC DEBUG] ID=%d | req=%d (pid=%d) | %s", dialogId, mdc.req_seq, mdc.req_id, ct), -1) end
    if not mdc.waiting or not mdc.silent then return end
    local now = os.clock()
    if (now - (mdc.req_sent_at or 0)) > mdc.dialog_ttl then mdcReset(); return end
    if ct:find("Полицейский планшет") or cx_t:find("Ур%. розыска:") or cx_t:find("Преступление:") or cx_t:lower():find("не в розыске") then
        local tid = mdc.req_id
        local low_t = cx_t:lower()
        local is_access_error = low_t:find("доступ запрещ") or low_t:find("нельзя пробить") or low_t:find("нет доступа")
        if is_access_error and tid >= 0 then
            mdc.cops[tid] = true; mdc.wanted[tid], mdc.clean[tid], mdc.announced_wanted[tid] = nil, nil, nil
            mdcClearBlip(tid)
            if cop_tracked_id == tid then clearCopTarget("цель — сотрудник ПО", nil, now) end
            mdcReset(); sampSendDialogResponse(dialogId, 0, -1, ""); return false
        end
        local stars = tonumber(cx_t:match("Ур%.%s*розыска:%s*(%d+)")) or 0
        local crime = trimStr((cx_t:match("Преступление:%s*([^\r\n]+)") or ""):gsub("%s+$", ""))
        local is_clean_msg = low_t:find("не в розыске") or low_t:find("розыска нет") or low_t:find("не числится") or low_t:find("уровень розыска:%s*0")
        if tid >= 0 and sampIsPlayerConnected(tid) then
            if stars > 0 and not is_clean_msg and crime ~= "" then
                local prev = mdc.wanted[tid]
                local nick = sampGetPlayerNickname(tid) or ("ID " .. tid)
                mdc.wanted[tid] = { stars = stars, crime = crime, t = now }; mdc.clean[tid] = nil
                mdc.wanted_db[nick:lower()] = { nick = nick, id = tid, stars = stars, crime = crime, seen_time = getMskDateTimeSafe() }
                mdc_sorted_cache_time = 0
                local ann = mdc.announced_wanted[tid]
                if not ann or ann.stars ~= stars or ann.crime ~= crime or (now - ann.t) > mdc.ttl or not prev then
                    mdc.announced_wanted[tid] = { stars = stars, crime = crime, t = now }
                    sampAddChatMessage(string.format("{FF5555}[MDC] {FFFFFF}%s {FFFF00}[%d] {FFFFFF}| Звёзд: {FF2400}%d* {FFFFFF}| Статья: {FFD700}%s", nick, tid, stars, crime), -1)
                end
            else
                mdcMarkClean(tid, now)
            end
        end
        mdcReset()
        mdc.ok_streak = (mdc.ok_streak or 0) + 1
        sampSendDialogResponse(dialogId, 0, -1, ""); return false
    end
end

function sampev.onServerMessage(_, text)
    if not active or type(text) ~= "string" then return end
    local clean = text:gsub("{%x+}", ""); local low = clean:lower()
    if low:find("мочеиспускан") then return false end
    if anti_lomka_enabled and (text:find("У Вас началась ломка", 1, true) or text:find("Принять зелёную растительность", 1, true) or low:find("ломка")) then return false end
    local now = os.clock()
    if low:find("не флуд") or low:find("слишком часто") then
        cop_last_cmd_sent_time = now
        if cop_pending_cmd_kind and (now - cop_pending_sent_at) <= 2.2 then
            if cop_pending_cmd_kind == "su" then cop_retry_used.su = true
            elseif cop_pending_cmd_kind == "cuff" then cop_retry_used.cuff = true end
        end
        if mdc.enabled then
            mdcReset(); mdc.ok_streak = 0; mdc.delay_ms = math.min(mdc.max_delay_ms, mdc.delay_ms + 450)
            mdc.flood_backoff_until = now + 3.8 + (math.random(0, 120) / 100)
            if (now - (mdc.last_send_t or 0)) < 5.0 then return false end
        end
    end
    local ejected_pid = tonumber(clean:match("вытащили из машины[^%d]*(%d+)")) or tonumber(clean:match("%[(%d+)%]"))
    if low:find("вытащили из машины") and ejected_pid then
        cop_recently_ejected[ejected_pid] = now + 6.0
    end
    if cop_pending_cmd_kind == "su" and (now - cop_pending_sent_at) <= 3.0 and (low:find("выдан розыск") or low:find("объявил в розыск") or low:find("уровень розыска")) then
        cop_su_ok_for_tid = cop_pending_tid
        cop_retry_used.su = false
        clearCopPendingState()
    elseif cop_pending_cmd_kind == "cuff" and (now - cop_pending_sent_at) <= 3.0 and (low:find("надели наручники") or low:find("надел наручники")) then
        cop_cuff_ok_for_tid = cop_pending_tid
        cop_retry_used.cuff = false
        clearCopPendingState()
    end
    local arrest_nick, arrest_pid, arrest_reason
    local n1, p1 = clean:match("([A-Za-z0-9_]+)%[(%d+)%]%s+вышел из игры и был арестован вами")
    if n1 then arrest_nick, arrest_pid, arrest_reason = n1, p1, "арест анти-офф"
    elseif low:find("анти%-офф:") then local orig, p2 = clean:match("арестовал%s+([A-Za-z0-9_]+)%[(%d+)%]"); if orig then arrest_nick, arrest_pid, arrest_reason = orig, p2, "арест анти-офф" end
    else
        local n3, p3 = clean:match("арестовал%s+([A-Za-z0-9_]+)%[(%d+)%]")
        local n4, p4 = clean:match("([A-Za-z0-9_]+)%[(%d+)%]%s+был арестован")
        if n3 then arrest_nick, arrest_pid, arrest_reason = n3, p3, "арестован" elseif n4 then arrest_nick, arrest_pid, arrest_reason = n4, p4, "арестован" end
    end
    if arrest_nick or arrest_pid then removeArrestedFromWantedDb(arrest_nick, arrest_pid, now, arrest_reason); mdc_sorted_cache_time = 0 end
    if low:find("снял розыск") or low:find("очистил базу") or low:find("розыск снят") or low:find("уровень розыска:%s*0") then
        local pid = tonumber(low:match("%[(%d+)%]")) or tonumber(low:match("id%s*(%d+)"))
        if not pid then local found_id = findPlayerIdByNick(clean:match("([A-Za-z0-9_]+_[A-Za-z0-9_]+)")); if found_id >= 0 then pid = found_id end end
        if pid then clearWantedForId(pid, now, "снят розыск") end
    end
    if cop_reaction_enabled and low:find("оплатил штраф") then
        local pid = tonumber(low:match("%[(%d+)%]"))
        if pid then cop_paid_fine_until[pid] = now + cop_paid_grace_sec; if cop_tracked_id == pid then clearCopTarget("оплатил штраф", pid, now) end end
    end
    if drug_timer_enabled and isSelfDrugServerMessage(clean, low, now) then
        local s = tonumber(clean:match("(%d+)%s*сек") or "")
        startDrugTimer((s and s > 0 and s <= 180) and s or drug_cooldown_sec, now)
    end
end

local function handleFuckCommand(cmd)
    local name, arg = cmd:match("^/(%S+)%s*(.*)$"); if not name then return false end; name = name:lower(); arg = trimStr(arg)
    if name == "fuck" then
        active = not active; if not active then releaseHeliHover(); mdcReset(); mdcClearAll(); disableCamHack(); resetCopTrackingState(); clearCopPendingState() end
        sampAddChatMessage("Fuck.lua: " .. (active and "{00FF00}Включен" or "{FF0000}Выключен"), -1); return true
    elseif name == "fuckinfo" then mw_menu_tab = "info"; menu_minimized = false; toggleInfoMenu(not show_info_menu); return true
    elseif name == "fuckmw" then
        if arg:lower() == "sync" then syncMostWantedFromSite(false) else loadMostWantedCache(); printMostWantedChat() end
        return true
    elseif name == "fuckwd" then
        if arg:lower() == "clear" then mdc.wanted_db = {}; mdc_sorted_cache = {}; mdc_sorted_cache_time = 0; sampAddChatMessage("{00FF00}[Fuck.lua WD] {FFFFFF}Список пойманных очищен.", -1)
        else printWantedDbChat() end
        return true
    elseif name == "fuckmdc" then
        local sub, val = arg:match("^(%S+)%s*(.*)$"); sub = (sub or ""):lower()
        if sub == "clear" then mdc.wanted, mdc.clean, mdc.announced_wanted, mdc.cops = {}, {}, {}, {}; mdcClearAll(); sampAddChatMessage("{00FF00}[MDC] {FFFFFF}Кэш очищен", -1)
        elseif sub == "debug" then mdc.debug = not mdc.debug; sampAddChatMessage("{00FF00}[MDC] {FFFFFF}Debug: " .. (mdc.debug and "ВКЛ" or "ВЫКЛ"), -1)
        elseif sub == "clean" then mdc.show_clean_tag = not mdc.show_clean_tag; sampAddChatMessage("{00FF00}[MDC] {FFFFFF}Метки [ЧИСТ]: " .. (mdc.show_clean_tag and "ВКЛ" or "ВЫКЛ"), -1)
        elseif sub == "delay" or sub == "ms" then
            local n = tonumber(val)
            if n then setMdcDelayMs(n); saveBinds(); sampAddChatMessage(string.format("{00FF00}[MDC] {FFFFFF}Задержка: {FFFF00}%d мс", mdc.delay_ms), -1)
            else sampAddChatMessage(string.format("{FFFF00}[MDC] {FFFFFF}Задержка: {FFFF00}%d мс {FFFFFF}| /fuckmdc delay <1450..4500>", mdc.delay_ms), -1) end
        elseif tonumber(sub) then setMdcDelayMs(tonumber(sub)); saveBinds(); sampAddChatMessage(string.format("{00FF00}[MDC] {FFFFFF}Задержка: {FFFF00}%d мс", mdc.delay_ms), -1)
        elseif sub == "" then
            mdc.enabled = not mdc.enabled; mdcReset(); if not mdc.enabled then mdcClearAll() end
            sampAddChatMessage(string.format("{00FF00}[MDC] {FFFFFF}%s {78909C}| Задержка: {FFFF00}%d мс | delay <мс> | clear | clean | debug", mdc.enabled and "{00FF00}ВКЛ" or "{FF2400}ВЫКЛ", mdc.delay_ms), -1)
        else sampAddChatMessage("{FFFF00}[MDC] {FFFFFF}Команды: /fuckmdc, /fuckmdc delay <1450..4500>, clear, clean, debug", -1) end
        return true
    elseif name == "fuckheli" then heli_hover_enabled = not heli_hover_enabled; if not heli_hover_enabled then releaseHeliHover() end; saveBinds(); return true
    elseif name == "fuckcam" then camhack_enabled = not camhack_enabled; if not camhack_enabled then disableCamHack() end; saveBinds(); return true
    elseif name == "fuckcambubble" then camhack_bubble = not camhack_bubble; return true
    elseif name == "fuckcop" then cop_reaction_enabled = not cop_reaction_enabled; if not cop_reaction_enabled then resetCopTrackingState(); clearCopPendingState() end; return true
    elseif name == "fuckcopsu" then
        local st, rs = arg:match("^(%d+)%s+(.+)$")
        if st and rs then cop_su_stars, cop_su_reason = math.max(1, math.min(6, tonumber(st))), rs elseif arg ~= "" then cop_su_reason = arg end
        return true
    elseif name == "fuckantilomka" then anti_lomka_enabled = not anti_lomka_enabled; saveBinds(); return true
    elseif name == "fucksbiv" then sbiv_mode = (sbiv_mode == 1) and 2 or 1; saveBinds(); return true
    elseif name == "fucknick" then
        local nick, tid = "", tonumber(arg)
        if tid and sampIsPlayerConnected(tid) then nick = sampGetPlayerNickname(tid) elseif arg == "" then nick = last_attacker_nick end
        if nick ~= "" and setClipboardText then setClipboardText(nick); sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Ник: {00FF00}" .. nick, -1) end
        return true
    elseif name == "fuckcd" then local n = tonumber(arg); if n and n >= 5 and n <= 300 then drug_cooldown_sec = n; saveBinds() end; return true
    elseif name == "fuckmaxhp" then local n = tonumber(arg); if n and n >= 100 and n <= 200 then max_hp_limit = math.floor(n); saveBinds() end; return true
    elseif name == "fucksms" then
        local low_arg = arg:lower()
        if low_arg == "random" or low_arg == "rand" then
            use_random_sms = true
            sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Режим SMS: {00FF00}Рандом {78909C}(фраз: " .. #random_phrases .. ")", -1)
        elseif arg ~= "" then
            use_random_sms = false
            custom_sms_text = arg
            sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Режим SMS: {FFFF00}Своё сообщение {FFFFFF}-> {00FF00}" .. custom_sms_text, -1)
        else
            local mode_str = use_random_sms and "{00FF00}Рандом" or "{FFFF00}Своё сообщение"
            local preview = use_random_sms and (random_phrases[last_phrase_index] or random_phrases[1] or "") or custom_sms_text
            sampAddChatMessage(string.format("{00FF00}[Fuck.lua] {FFFFFF}Режим: %s {FFFFFF}| Фраза: {00FF00}%s", mode_str, preview), -1)
            sampAddChatMessage("{78909C}Использование: /fucksms random  |  /fucksms <текст>", -1)
        end
        return true
    elseif name == "fuckadd" then
        if arg ~= "" then
            random_phrases[#random_phrases + 1] = arg
            savePhrases()
            use_random_sms = true
            sampAddChatMessage(string.format("{00FF00}[Fuck.lua] {FFFFFF}Добавлена фраза #%d: {00FF00}%s", #random_phrases, arg), -1)
        else
            sampAddChatMessage("{FFFF00}[Fuck.lua] {FFFFFF}Укажите текст: {00FF00}/fuckadd <фраза>", -1)
        end
        return true
    elseif name == "fucklist" then
        sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Список фраз (" .. #random_phrases .. "):", -1)
        for i, p in ipairs(random_phrases) do sampAddChatMessage("{00FF00}" .. i .. ". {FFFFFF}" .. p, -1) end
        return true
    elseif name == "fuckdel" then
        local idx = tonumber(arg)
        if idx and random_phrases[idx] and #random_phrases > 1 then
            local removed = random_phrases[idx]
            table.remove(random_phrases, idx)
            savePhrases()
            sampAddChatMessage(string.format("{00FF00}[Fuck.lua] {FFFFFF}Удалена фраза #%d: %s", idx, removed), -1)
        else
            sampAddChatMessage("{FFFF00}[Fuck.lua] {FFFFFF}Неверный номер или осталась последняя фраза.", -1)
        end
        return true
    elseif name == "fucktest" then
        local now = os.clock()
        kill_streak = ((now - last_kill_time) <= streak_timeout) and (kill_streak + 1) or 1
        last_kill_time, killed_nick, kill_banner_time, show_kill_banner = now, "Test_Victim", now, true
        local phrase = getNextSmsText()
        local mode_lbl = use_random_sms and "Рандом" or "Своё"
        sampAddChatMessage(string.format("{00FF00}[Fuck.lua TEST SMS] {FFFFFF}(%s) -> {FFFF00}%s", mode_lbl, phrase), -1)
        triggerDotaStreak(kill_streak); startDrugTimer(10.0, now); return true
    end
    return false
end

function sampev.onSendCommand(cmd)
    if type(cmd) ~= "string" then return end
    if handleFuckCommand(cmd) then return false end
    cop_last_cmd_sent_time = os.clock()
    local cname, arg = cmd:match("^/(%S+)%s*(.*)$")
    if cname then
        cname = cname:lower(); local now = cop_last_cmd_sent_time
        if cname == "usedrugs" then last_drug_cmd_time = now; startDrugTimer(drug_cooldown_sec, now)
        elseif cname == "clear" or cname == "uncuff" then local pid = tonumber(arg:match("^(%d+)")); if pid then clearWantedForId(pid, now, "снят розыск") end
        elseif cname == "su" then local pid, stars = arg:match("^(%d+)%s+(%d+)"); pid, stars = tonumber(pid), tonumber(stars); if pid and stars == 0 then clearWantedForId(pid, now, "розыск снят") end end
    end
end

function onScriptTerminate(script)
    if script == thisScript() then
        releaseHeliHover(); mdcReset(); mdcClearAll(); disableCamHack(); resetCopTrackingState(); clearCopPendingState()
        for k, s in pairs(dota_streams) do if s then pcall(releaseAudioStream, s) end; dota_streams[k] = nil end
        if banner_tex and renderReleaseTexture then pcall(renderReleaseTexture, banner_tex); banner_tex = nil end
        if renderReleaseFont then
            for _, f in ipairs({ font_big, font_sub, font_dist, font_streak, font_soul, font_menu_title, font_menu_item, font_menu_desc, font_menu_small }) do
                if f then pcall(renderReleaseFont, f) end
            end
        end
    end
end

function onWindowMessage(msg, wparam)
    if waiting_bind_for and (msg == 0x0100 or msg == 0x0104) then
        if wparam == 0x1B then waiting_bind_for = nil; consumeWindowMessage(true, true); return end
        if wparam == 0x08 then
            if waiting_bind_for == "drugs" then key_drugs = 0 else key_sbiv = 0 end
            waiting_bind_for = nil; saveBinds(); playSound(1052); consumeWindowMessage(true, true); return
        end
        if wparam > 0x07 then
            if waiting_bind_for == "drugs" then key_drugs = wparam else key_sbiv = wparam end
            waiting_bind_for = nil; saveBinds(); playSound(1058); consumeWindowMessage(true, true); return
        end
    end
    if active and not show_info_menu and not isSampInputBlocked() and camhack_flymode == 0 and wparam == 0x56 then
        if (msg == 0x0100 or msg == 0x0104) and (key_sbiv == 0x56 or key_sbiv == 0) and (os.clock() - last_v_sbiv_time) > 0.12 then
            last_v_sbiv_time = os.clock()
            executeSbiv()
        end
        if msg == 0x0100 or msg == 0x0101 or msg == 0x0104 or msg == 0x0105 then
            consumeWindowMessage(true, true)
        end
    end
end

function main()
    while not isSampAvailable() do wait(100) end
    local cmds = { "fuck", "fuckinfo", "fuckmw", "fuckwd", "fuckmdc", "fuckheli", "fuckcam", "fuckcambubble", "fuckcop", "fuckcopsu", "fuckantilomka", "fucksbiv", "fucknick", "fuckcd", "fuckmaxhp", "fucksms", "fuckadd", "fucklist", "fuckdel", "fucktest" }
    for _, cname in ipairs(cmds) do sampRegisterChatCommand(cname, function(arg) handleFuckCommand("/" .. cname .. (arg ~= "" and (" " .. arg) or "")) end) end
    math.randomseed(os.time()); loadSoulsCount(); loadPhrases(); loadBinds(); loadMostWantedCache(); preloadDotaSounds(); loadBannerTexture()
    font_big = renderCreateFont("Arial", 30, font_flag.BOLD + font_flag.SHADOW)
    font_sub = renderCreateFont("Arial", 15, font_flag.BOLD + font_flag.SHADOW)
    font_dist = renderCreateFont("Arial", 11, font_flag.BOLD + font_flag.SHADOW)
    font_streak = renderCreateFont("Arial", 22, font_flag.BOLD + font_flag.SHADOW)
    font_soul = renderCreateFont("Arial", 13, font_flag.BOLD + font_flag.SHADOW)
    font_menu_title = renderCreateFont("Arial", 16, font_flag.BOLD + font_flag.SHADOW)
    font_menu_item = renderCreateFont("Arial", 12, font_flag.BOLD + font_flag.SHADOW)
    font_menu_desc = renderCreateFont("Arial", 11, font_flag.SHADOW)
    font_menu_small = renderCreateFont("Arial", 10, font_flag.BOLD + font_flag.SHADOW)
    updateScreenCache()

    lua_thread.create(function()
        while true do
            wait(140); local now = os.clock()
            if mdc.waiting and (now - mdc.req_sent_at) > mdc.dialog_ttl then mdcReset() end
            if active and mdc.enabled and sampIsLocalPlayerSpawned() and not mdc.waiting
                and not cop_reaction_running
                and (now - cop_last_cmd_sent_time) >= 1.6
                and now >= mdc.flood_backoff_until and not isSampInputBlocked() and not sampIsDialogActive() then
                local nid = mdcNextId(now)
                if nid ~= -1 then
                    mdc.req_seq = mdc.req_seq + 1
                    mdc.waiting, mdc.silent, mdc.pid, mdc.req_id = true, true, nid, nid
                    mdc.t, mdc.req_sent_at, mdc.last_send_t = now, now, now
                    sampSendChat("/mdc " .. nid)
                    local wait_until = now + (mdc.delay_ms / 1000.0)
                    while os.clock() < wait_until do wait(80) end
                end
            end
        end
    end)

    while not sampIsLocalPlayerSpawned() do wait(100) end
    wait(800)
    sampAddChatMessage("{00FF00}[Fuck.lua] {FFFFFF}Меню: {00FF00}/fuckinfo {FFFFFF}| MDC: {00FF00}/fuckmdc {FFFFFF}| WD: {00FF00}/fuckwd {FFFFFF}| MW: {00FF00}/fuckmw sync", -1)
    welcome_start_time, show_welcome = os.clock(), true

    while true do
        wait(0); local now = os.clock()
        if doesCharExist(PLAYER_PED) then
            if isCharDead(PLAYER_PED) then handlePlayerDeath() else death_handled_flag = false end
            updateAntiLomka(now)
        end
        if active then
            updateHeliHover(); updateCopTargetTracking(now); updateCamHack(); drawMdcRadar()
            if not show_info_menu then
                if not isSampInputBlocked() and camhack_flymode == 0 then
                    if key_drugs > 0 and isKeyJustPressed(key_drugs) then useSmartDrugs() end
                    if key_sbiv > 0 and key_sbiv ~= 0x56 and isKeyJustPressed(key_sbiv) then executeSbiv() end
                end
                if isKeyDown(0x02) and camhack_flymode == 0 then drawRangeIndicator() end
            else
                if not sampIsChatInputActive() and not sampIsDialogActive() then sampSetCursorMode(2) end
                drawInfoMenu(now)
                if isKeyJustPressed(0x1B) and not waiting_bind_for then toggleInfoMenu(false) end
            end
            if drug_timer_enabled then drawDrugTimer(now) end
        end
        if show_welcome then
            local elapsed = now - welcome_start_time
            if elapsed < welcome_duration then drawScreenWelcome((elapsed > (welcome_duration - 1.0)) and math.floor(255 * (welcome_duration - elapsed)) or 255)
            else show_welcome = false end
        end
        if show_kill_banner then
            local elapsed = now - kill_banner_time
            if elapsed < kill_banner_duration then drawKillBanner((elapsed > (kill_banner_duration - 0.7)) and math.floor(255 * ((kill_banner_duration - elapsed) / 0.7)) or 255)
            else show_kill_banner = false end
        end
    end
end

function drawFastClown(hx, hy, c_red, c_white, c_green)
    renderDrawBox(hx - 34, hy - 12, 68, 20, c_red); renderDrawBox(hx - 22, hy - 20, 44, 44, c_white)
    renderDrawBox(hx - 13, hy - 9, 6, 6, c_green); renderDrawBox(hx + 7, hy - 9, 6, 6, c_green)
    renderDrawBox(hx - 5, hy, 10, 8, c_red); renderDrawBox(hx - 12, hy + 12, 24, 4, c_red)
end
function drawScreenWelcome(alpha)
    local c_green, c_white, c_red = bit.bor(bit.lshift(alpha, 24), 0x00FF00), bit.bor(bit.lshift(alpha, 24), 0xFFFFFF), bit.bor(bit.lshift(alpha, 24), 0xFF1E1E)
    local c_bg = bit.bor(bit.lshift(math.floor(alpha * 0.65), 24), 0x050505)
    renderDrawBox(cx - 310, cy - 110, 620, 225, c_bg); renderDrawBox(cx - 310, cy - 110, 620, 2, c_green); renderDrawBox(cx - 310, cy + 113, 620, 2, c_green)
    drawFastClown(cx, cy - 55, c_red, c_white, c_green)
    renderFontDrawText(font_big, "WELCOME TO FUCK.LUA", cx - title_w, cy + 5, c_green); renderFontDrawText(font_sub, "BY ISAAC FISHER", cx - sub_w, cy + 60, c_white)
end
function drawKillBanner(alpha)
    local by = sh - 155
    local c_green, c_white, c_red = bit.bor(bit.lshift(alpha, 24), 0x00FF00), bit.bor(bit.lshift(alpha, 24), 0xFFFFFF), bit.bor(bit.lshift(alpha, 24), 0xFF1E1E)
    local c_bg, c_streak = bit.bor(bit.lshift(math.floor(alpha * 0.70), 24), 0x080808), bit.bor(bit.lshift(alpha, 24), bit.band(streak_color, 0x00FFFFFF))
    renderFontDrawText(font_streak, streak_text, cx - streak_text_w, by - 36, c_streak)
    renderDrawBox(cx - 230, by, 460, 48, c_bg); renderDrawBox(cx - 230, by, 460, 2, c_green); renderDrawBox(cx - 230, by + 46, 460, 2, c_green)
    drawFastClown(cx - 202, by + 24, c_red, c_white, c_green)
    renderFontDrawText(font_soul, "ДУША ПОГЛОЩЕНА: " .. killed_nick, cx - 172, by + 6, c_white)
    renderFontDrawText(font_soul, "ВСЕГО ДУШ В КОЛЛЕКЦИИ: " .. total_souls, cx - 172, by + 25, c_green)
end
function drawRangeIndicator()
    local max_dist = weapon_ranges[getCurrentCharWeapon(PLAYER_PED)]; if not max_dist then return end
    local valid, tp = getTargetingCharSafe()
    if valid and tp then
        local mx, my, mz = getCharCoordinates(PLAYER_PED); local tx, ty, tz = getCharCoordinates(tp)
        local dist = getDistanceBetweenCoords3d(mx, my, mz, tx, ty, tz)
        local text = string.format("%.1f / %.0f м [%s]", dist, max_dist, dist <= max_dist and "ПОПАДЕТ" or "НЕ ДОЛЕТИТ")
        renderFontDrawText(font_dist, text, aim_x - math.floor(renderGetFontDrawTextLength(font_dist, text) / 2), aim_y, dist <= max_dist and 0xFF00FF00 or 0xFFFF2400)
    end
end
function drawDrugTimer(now)
    local rem = drug_timer_end - now
    if rem > 0 then
        drug_ready_notify_end = now + 2.2
        renderDrawBox(timer_x, timer_y, 156, 30, 0xC8080808); renderDrawBox(timer_x, timer_y, 156, 1, 0xFF00FF00)
        renderDrawBox(timer_x + 2, timer_y + 26, math.floor(152 * math.max(0.0, math.min(1.0, rem / drug_cooldown_sec))), 2, 0xFFFFA500)
        renderFontDrawText(font_dist, string.format("DRUGS CD: %.1f с", rem), timer_x + 12, timer_y + 6, 0xFFFFD700)
    elseif now < drug_ready_notify_end then
        renderDrawBox(timer_x, timer_y, 156, 30, 0xC8080808); renderDrawBox(timer_x, timer_y, 156, 2, 0xFF00FF00)
        renderFontDrawText(font_dist, "DRUGS: ГОТОВО!", timer_x + 18, timer_y + 6, 0xFF00FF00)
    end
end

function getKeyNameSafe(vk)
    if not vk or vk == 0 then return "НЕТ" end
    local name = vkeys.id_to_name(vk)
    return name and name:upper() or ("KEY_" .. vk)
end
local function formatNumberCommas(n)
    local s = tostring(math.floor(tonumber(n) or 0)); local k
    repeat s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
    return s
end
local function drawRectBorder(x, y, w, h, t, col)
    renderDrawBox(x, y, w, t, col); renderDrawBox(x, y + h - t, w, t, col); renderDrawBox(x, y, t, h, col); renderDrawBox(x + w - t, y, t, h, col)
end
local function drawCornerBrackets(x, y, w, h, len, t, col)
    renderDrawBox(x, y, len, t, col); renderDrawBox(x, y, t, len, col); renderDrawBox(x + w - len, y, len, t, col); renderDrawBox(x + w - t, y, t, len, col)
    renderDrawBox(x, y + h - t, len, t, col); renderDrawBox(x, y + h - len, t, len, col); renderDrawBox(x + w - len, y + h - t, len, t, col); renderDrawBox(x + w - t, y + h - len, t, len, col)
end
local function drawPillToggle(x, y, w, h, title, state_text, enabled, cur_x, cur_y, lmb_pressed)
    local hover = isCursorInBox(x, y, w, h, cur_x, cur_y)
    renderDrawBox(x, y, w, h, enabled and (hover and 0x5500AA44 or 0x38004422) or (hover and 0x44333333 or 0xCC12191D))
    drawRectBorder(x, y, w, h, 1, enabled and 0xFF00E676 or (hover and 0xFF607D8B or 0xFF283842))
    renderFontDrawText(font_menu_small, title, x + 6, y + 3, enabled and 0xFFE8F5E9 or 0xFFB0BEC5)
    local pill_w, pill_h = 34, 13; local px, py = x + w - pill_w - 5, y + h - pill_h - 3
    renderDrawBox(px, py, pill_w, pill_h, enabled and 0xFF00E676 or 0xFF37474F)
    if enabled then renderDrawBox(px + pill_w - 9, py + 2, 7, pill_h - 4, 0xFF06130C) else renderDrawBox(px + 2, py + 2, 7, pill_h - 4, 0xFFCFD8DC) end
    renderFontDrawText(font_menu_small, state_text, x + 6, y + h - 15, enabled and 0xFF00FF88 or 0xFF90A4AE)
    return hover and lmb_pressed
end
local function drawMenuToggle(x, y, w, h, label, enabled, active_color, cur_x, cur_y, lmb_pressed)
    local hover = isCursorInBox(x, y, w, h, cur_x, cur_y)
    renderDrawBox(x, y, w, h, enabled and 0x3300E676 or (hover and 0x33FFFFFF or 0x22FFFFFF))
    drawRectBorder(x, y, w, h, 1, enabled and 0xFF00E676 or 0xFF30444F)
    local tw = renderGetFontDrawTextLength(font_menu_desc, label)
    renderFontDrawText(font_menu_desc, label, x + math.floor((w - tw) / 2), y + math.floor((h - 14) / 2), enabled and (active_color or 0xFF00FF88) or 0xFFB0BEC5)
    return hover and lmb_pressed
end
local function drawTacticalBanner(x, y, w, h)
    renderDrawBox(x, y, w, h, 0xF0070E13)
    drawRectBorder(x, y, w, h, 1, 0xFF214A5C)
    drawCornerBrackets(x + 4, y + 4, w - 8, h - 8, 14, 2, 0xFF00E676)
    if banner_tex and renderDrawTexture then
        renderDrawTexture(banner_tex, x + 2, y + 2, w - 4, h - 4, 0, 0xFFFFFFFF)
        return
    end
    renderFontDrawText(font_big, "FUCK.LUA", x + 24, y + 22, 0xFFFFFFFF)
    renderFontDrawText(font_menu_small, "TACTICAL POLICE & MDC UTILITY", x + 26, y + 62, 0xFF80CBC4)
    renderFontDrawText(font_menu_desc, "by Isaac Fisher", x + 26, y + 86, 0xFF00E676)
end
local function drawMetricCard(x, y, w, h, title, value, sub, accent_col)
    renderDrawBox(x, y, w, h, 0xE60B151B); drawRectBorder(x, y, w, h, 1, 0xFF1F3B47); drawCornerBrackets(x, y, w, h, 10, 2, accent_col)
    renderFontDrawText(font_menu_small, title, x + 52, y + 8, 0xFFB0BEC5); renderFontDrawText(font_menu_title, value, x + 52, y + 22, accent_col); renderFontDrawText(font_menu_small, sub, x + 52, y + 45, 0xFF78909C)
    renderDrawBox(x + 12, y + 14, 32, 32, 0x22FFFFFF); drawRectBorder(x + 12, y + 14, 32, 32, 1, accent_col); renderDrawBox(x + 20, y + 22, 16, 16, accent_col)
end

function drawInfoMenu(now)
    now = now or os.clock()
    local mw, mh = 760, menu_minimized and 54 or 548
    local mx, my = math.floor((sw - mw) / 2), math.floor((sh - mh) / 2)
    local cur_x, cur_y = getCursorPos(); local lmb_pressed = isKeyJustPressed(0x01)
    local c_green, c_neon, c_red, c_white, c_gray, c_yellow = 0xFF00E676, 0xFF00FF66, 0xFFFF3D3D, 0xFFFFFFFF, 0xFF90A4AE, 0xFFFFD54F

    renderDrawBox(mx - 3, my - 3, mw + 6, mh + 6, 0x66000000); renderDrawBox(mx, my, mw, mh, 0xF5070E12)
    drawRectBorder(mx, my, mw, mh, 1, 0xFF1F3B47); drawCornerBrackets(mx - 4, my - 4, mw + 8, mh + 8, 28, 3, c_neon)
    renderDrawBox(mx + 2, my + 2, mw - 4, 42, 0xFF0B161C)
    renderFontDrawText(font_menu_title, "FUCK.LUA", mx + 16, my + 11, c_white)
    renderDrawBox(mx + 122, my + 13, 66, 20, 0x3300E676); drawRectBorder(mx + 122, my + 13, 66, 20, 1, c_green)
    renderFontDrawText(font_menu_small, active and "ACTIVE" or "OFF", mx + 132, my + 16, active and c_green or c_red)
    renderFontDrawText(font_menu_desc, "v2.6  |  by Isaac Fisher", mx + 196, my + 14, c_gray)

    local min_hover = isCursorInBox(mx + mw - 66, my + 11, 24, 22, cur_x, cur_y)
    renderDrawBox(mx + mw - 66, my + 11, 24, 22, min_hover and 0x44FFFFFF or 0x22FFFFFF)
    renderFontDrawText(font_menu_item, menu_minimized and "+" or "_", mx + mw - 58, my + 13, c_white)
    if min_hover and lmb_pressed then menu_minimized = not menu_minimized; playSound(1058) end

    local close_hover = isCursorInBox(mx + mw - 36, my + 11, 24, 22, cur_x, cur_y)
    renderDrawBox(mx + mw - 36, my + 11, 24, 22, close_hover and c_red or 0x44FF3D3D)
    renderFontDrawText(font_menu_item, "x", mx + mw - 28, my + 13, c_white)
    if close_hover and lmb_pressed then toggleInfoMenu(false); return end
    if menu_minimized then return end

    local tabs = { { id = "info", label = "[ Справка ]" }, { id = "mw", label = "[ Most Wanted ]" }, { id = "mdc", label = "[ MDC Radar ]" }, { id = "binds", label = "[ Бинды / Настройки ]" } }
    local tab_y, cur_tx = my + 48, mx + 16
    renderDrawBox(mx + 10, tab_y, mw - 20, 32, 0xFF0A1318)
    for _, t in ipairs(tabs) do
        local tw = math.floor(renderGetFontDrawTextLength(font_menu_item, t.label)) + 22
        local is_sel = (mw_menu_tab == t.id); local thov = isCursorInBox(cur_tx, tab_y + 3, tw, 26, cur_x, cur_y)
        if is_sel then renderDrawBox(cur_tx, tab_y + 3, tw, 26, 0x3300E676); renderDrawBox(cur_tx, tab_y + 27, tw, 2, c_green)
        elseif thov then renderDrawBox(cur_tx, tab_y + 3, tw, 26, 0x22FFFFFF) end
        renderFontDrawText(font_menu_item, t.label, cur_tx + 11, tab_y + 8, is_sel and c_green or (thov and c_white or c_gray))
        if thov and lmb_pressed then mw_menu_tab = t.id; if t.id == "mw" then refreshNickIdCache(now) end; playSound(1058) end
        cur_tx = cur_tx + tw + 6
    end

    local body_y, body_h = my + 88, 340
    if mw_menu_tab == "info" then
        local left_w = 212; local left_x, right_x = mx + 12, mx + 234; local right_w = mw - right_x + mx - 12
        renderDrawBox(left_x, body_y, left_w, body_h, 0xD8091217); drawRectBorder(left_x, body_y, left_w, body_h, 1, 0xFF1A303B)
        for i = 1, #info_items do
            local item = info_items[i]; local iy = body_y + 8 + (i - 1) * 40
            local hov = isCursorInBox(left_x + 7, iy, left_w - 14, 34, cur_x, cur_y); local sel = (selected_info_idx == i)
            renderDrawBox(left_x + 7, iy, left_w - 14, 34, sel and 0x3300E676 or (hov and 0x22FFFFFF or 0xAA0D1920))
            drawRectBorder(left_x + 7, iy, left_w - 14, 34, 1, sel and c_green or 0xFF203642)
            renderFontDrawText(font_menu_item, item.tag, left_x + 16, iy + 9, sel and c_green or c_white)
            if hov and lmb_pressed then selected_info_idx = i; playSound(1058) end
        end
        drawTacticalBanner(right_x, body_y, right_w, 136)
        local cards_y = body_y + 146; local card_w = math.floor((right_w - 16) / 3)
        drawMetricCard(right_x, cards_y, card_w, 66, "ДУШИ", formatNumberCommas(total_souls), "В КОЛЛЕКЦИИ", c_green)
        drawMetricCard(right_x + card_w + 8, cards_y, card_w, 66, "MDC RADAR", mdc.enabled and "АКТИВЕН" or "ВЫКЛ", "БЛИЖНИЕ ЦЕЛИ", mdc.enabled and c_green or c_gray)
        drawMetricCard(right_x + (card_w + 8) * 2, cards_y, card_w, 66, "SMS СПАМ", use_random_sms and "РАНДОМ" or "СВОЁ", "ФРАЗ: " .. #random_phrases, c_green)
        local sum_y = cards_y + 76; local sum_h = (body_y + body_h) - sum_y
        renderDrawBox(right_x, sum_y, right_w, sum_h, 0xE60B151B); drawRectBorder(right_x, sum_y, right_w, sum_h, 1, 0xFF1F3B47)
        local cur_item = info_items[selected_info_idx] or info_items[1]
        renderFontDrawText(font_menu_small, "СВОДКА МОДУЛЕЙ — " .. cur_item.title, right_x + 14, sum_y + 9, c_green)
        for idx = 1, math.min(3, #cur_item.desc) do renderFontDrawText(font_menu_desc, cur_item.desc[idx], right_x + 14, sum_y + 26 + (idx - 1) * 18, c_white) end
    elseif mw_menu_tab == "mw" then
        refreshNickIdCache(now)
        renderDrawBox(mx + 12, body_y, mw - 24, body_h, 0xE60A1318); drawRectBorder(mx + 12, body_y, mw - 24, body_h, 1, 0xFF1F3B47)
        renderFontDrawText(font_menu_title, "MOST WANTED (ru.fbi-evolve.com)", mx + 24, body_y + 12, c_red)
        if drawMenuToggle(mx + mw - 146, body_y + 10, 122, 28, mw_sync_running and "Обновляю..." or "Обновить", not mw_sync_running, c_green, cur_x, cur_y, lmb_pressed) then
            syncMostWantedFromSite(false); playSound(1058)
        end
        renderFontDrawText(font_menu_desc, "Синхр.: " .. mw_last_sync .. "  |  Активных: " .. #mw_list, mx + 24, body_y + 42, c_gray)
        renderDrawBox(mx + 22, body_y + 64, mw - 44, 1, 0x33FFFFFF)
        if #mw_list == 0 then
            renderFontDrawText(font_menu_desc, "Список пуст. Нажмите «Обновить» или введите /fuckmw sync.", mx + 24, body_y + 84, c_yellow)
            if mw_last_error ~= "" then renderFontDrawText(font_menu_desc, "Ошибка: " .. mw_last_error:sub(1, 95), mx + 24, body_y + 110, c_red) end
        else
            for i = 1, math.min(10, #mw_list) do
                local item = mw_list[i]; local pid = nick_id_cache[item.nick:lower()]; local ry = body_y + 76 + (i - 1) * 25
                renderFontDrawText(font_menu_desc, string.format("%d. %s", i, item.nick), mx + 26, ry, c_white)
                renderFontDrawText(font_menu_desc, pid and ("[ID " .. pid .. "]") or "[не в игре]", mx + 235, ry, pid and c_green or c_gray)
                renderFontDrawText(font_menu_desc, item.reason, mx + 345, ry, c_red)
            end
        end
    elseif mw_menu_tab == "mdc" then
        refreshNickIdCache(now)
        renderDrawBox(mx + 12, body_y, mw - 24, body_h, 0xE60A1318); drawRectBorder(mx + 12, body_y, mw - 24, body_h, 1, 0xFF1F3B47)
        renderFontDrawText(font_menu_title, "MDC RADAR & WANTED DB (/fuckwd)", mx + 24, body_y + 12, c_green)
        local db_items = getSortedWantedDb(now)
        renderFontDrawText(font_menu_desc, string.format("Задержка: %d мс  |  В базе /fuckwd: %d", mdc.delay_ms, #db_items), mx + 24, body_y + 42, c_gray)
        local dx, dy = mx + mw - 318, body_y + 10
        if drawMenuToggle(dx, dy, 66, 28, "-200", false, c_yellow, cur_x, cur_y, lmb_pressed) then setMdcDelayMs(mdc.delay_ms - 200); saveBinds(); playSound(1058) end
        if drawMenuToggle(dx + 72, dy, 62, 28, "-50", false, c_yellow, cur_x, cur_y, lmb_pressed) then setMdcDelayMs(mdc.delay_ms - 50); saveBinds(); playSound(1058) end
        if drawMenuToggle(dx + 140, dy, 62, 28, "+50", false, c_green, cur_x, cur_y, lmb_pressed) then setMdcDelayMs(mdc.delay_ms + 50); saveBinds(); playSound(1058) end
        if drawMenuToggle(dx + 208, dy, 66, 28, "+200", false, c_green, cur_x, cur_y, lmb_pressed) then setMdcDelayMs(mdc.delay_ms + 200); saveBinds(); playSound(1058) end
        renderDrawBox(mx + 22, body_y + 64, mw - 44, 1, 0x33FFFFFF)
        for i = 1, math.min(10, #db_items) do
            local item = db_items[i]; local pid = nick_id_cache[item.nick:lower()]; local ry = body_y + 76 + (i - 1) * 25
            renderFontDrawText(font_menu_desc, string.format("%d. %s", i, item.nick), mx + 26, ry, c_white)
            renderFontDrawText(font_menu_desc, pid and ("[ID " .. pid .. "]") or "[не в игре]", mx + 235, ry, pid and c_green or c_gray)
            renderFontDrawText(font_menu_desc, string.format("[%d*] %s", item.stars, item.crime), mx + 345, ry, c_yellow)
        end
    else
        renderDrawBox(mx + 12, body_y, mw - 24, body_h, 0xE60A1318); drawRectBorder(mx + 12, body_y, mw - 24, body_h, 1, 0xFF1F3B47)
        renderFontDrawText(font_menu_title, "БИНДЫ И ДОПОЛНИТЕЛЬНЫЕ ПАРАМЕТРЫ", mx + 24, body_y + 12, c_green)
        renderFontDrawText(font_menu_desc, "Кулдаун наркотиков: " .. math.floor(drug_cooldown_sec) .. " сек (/fuckcd)  |  Причина /su: " .. cop_su_reason, mx + 24, body_y + 46, c_white)
        if drawMenuToggle(mx + 24, body_y + 140, 190, 34, "Очистить базу /fuckwd", false, c_red, cur_x, cur_y, lmb_pressed) then mdc.wanted_db = {}; mdc_sorted_cache = {}; mdc_sorted_cache_time = 0; playSound(1052) end
        if drawMenuToggle(mx + 226, body_y + 140, 190, 34, "Сброс кэша MDC", false, c_yellow, cur_x, cur_y, lmb_pressed) then mdc.wanted, mdc.clean, mdc.announced_wanted, mdc.cops = {}, {}, {}, {}; mdcClearAll(); playSound(1052) end
    end

    local bind_y = my + 436
    renderDrawBox(mx + 12, bind_y, mw - 24, 72, 0xE60A1318); drawRectBorder(mx + 12, bind_y, mw - 24, 72, 1, 0xFF1F3B47)
    renderFontDrawText(font_menu_small, "Юз:", mx + 20, bind_y + 7, c_gray)
    local b1_txt = waiting_bind_for == "drugs" and "..." or getKeyNameSafe(key_drugs)
    if #b1_txt > 6 then b1_txt = b1_txt:sub(1, 3) .. ".." end
    renderDrawBox(mx + 18, bind_y + 23, 62, 34, waiting_bind_for == "drugs" and 0x55FFD54F or 0xCC111C22); drawRectBorder(mx + 18, bind_y + 23, 62, 34, 1, 0xFF2B4A58)
    renderFontDrawText(font_menu_small, b1_txt, mx + 18 + math.floor((62 - renderGetFontDrawTextLength(font_menu_small, b1_txt)) / 2), bind_y + 34, c_white)
    if isCursorInBox(mx + 18, bind_y + 23, 62, 34, cur_x, cur_y) and lmb_pressed then waiting_bind_for = "drugs"; playSound(1058) end

    renderFontDrawText(font_menu_small, "Сбив:", mx + 88, bind_y + 7, c_gray)
    local b2_txt = waiting_bind_for == "sbiv" and "..." or getKeyNameSafe(key_sbiv)
    if #b2_txt > 6 then b2_txt = b2_txt:sub(1, 3) .. ".." end
    renderDrawBox(mx + 86, bind_y + 23, 54, 34, waiting_bind_for == "sbiv" and 0x55FFD54F or 0xCC111C22); drawRectBorder(mx + 86, bind_y + 23, 54, 34, 1, 0xFF2B4A58)
    renderFontDrawText(font_menu_small, b2_txt, mx + 86 + math.floor((54 - renderGetFontDrawTextLength(font_menu_small, b2_txt)) / 2), bind_y + 34, c_white)
    if isCursorInBox(mx + 86, bind_y + 23, 54, 34, cur_x, cur_y) and lmb_pressed then waiting_bind_for = "sbiv"; playSound(1058) end

    if drawMenuToggle(mx + 146, bind_y + 23, 74, 34, sbiv_mode == 1 and "[Прогр.]" or "[/piss]", sbiv_mode == 1, c_yellow, cur_x, cur_y, lmb_pressed) then sbiv_mode = (sbiv_mode == 1) and 2 or 1; saveBinds(); playSound(1058) end

    renderFontDrawText(font_menu_small, "ХП до:", mx + 232, bind_y + 7, c_gray)
    renderDrawBox(mx + 226, bind_y + 23, 62, 34, 0xCC111C22); drawRectBorder(mx + 226, bind_y + 23, 62, 34, 1, 0xFF2B4A58)
    renderFontDrawText(font_menu_item, tostring(max_hp_limit), mx + 242, bind_y + 32, c_white)
    if isCursorInBox(mx + 226, bind_y + 23, 62, 34, cur_x, cur_y) and lmb_pressed then max_hp_limit = (max_hp_limit == 160) and 100 or ((max_hp_limit == 100) and 130 or 160); saveBinds(); playSound(1058) end

    local p_x, p_w = mx + 298, 86
    if drawPillToggle(p_x, bind_y + 16, p_w, 42, "CD Таймер", drug_timer_enabled and "ВКЛ" or "ВЫКЛ", drug_timer_enabled, cur_x, cur_y, lmb_pressed) then drug_timer_enabled = not drug_timer_enabled; if not drug_timer_enabled then drug_timer_end = 0 end; saveBinds(); playSound(1058) end
    if drawPillToggle(p_x + 90, bind_y + 16, p_w, 42, "Анти-ломка", anti_lomka_enabled and "ВКЛ" or "ВЫКЛ", anti_lomka_enabled, cur_x, cur_y, lmb_pressed) then anti_lomka_enabled = not anti_lomka_enabled; saveBinds(); playSound(1058) end
    if drawPillToggle(p_x + 180, bind_y + 16, p_w, 42, "Heli F4", heli_hover_enabled and "ВКЛ" or "ВЫКЛ", heli_hover_enabled, cur_x, cur_y, lmb_pressed) then heli_hover_enabled = not heli_hover_enabled; if not heli_hover_enabled then releaseHeliHover() end; saveBinds(); playSound(1058) end
    if drawPillToggle(p_x + 270, bind_y + 16, p_w, 42, "Cam Z+1/2", camhack_enabled and "ВКЛ" or "ВЫКЛ", camhack_enabled, cur_x, cur_y, lmb_pressed) then camhack_enabled = not camhack_enabled; if not camhack_enabled and camhack_flymode == 1 then disableCamHack() end; saveBinds(); playSound(1058) end
    if drawPillToggle(p_x + 360, bind_y + 16, p_w - 6, 42, "Cop Auto", cop_reaction_enabled and "ВКЛ" or "ВЫКЛ", cop_reaction_enabled, cur_x, cur_y, lmb_pressed) then cop_reaction_enabled = not cop_reaction_enabled; if not cop_reaction_enabled then resetCopTrackingState(); clearCopPendingState() end; playSound(1058) end
end

function updateScreenCache()
    sw, sh = getScreenResolution(); cx, cy = math.floor(sw / 2), math.floor(sh / 2 - 30)
    aim_x, aim_y, timer_x, timer_y = math.floor(sw * 0.53), math.floor(sh * 0.40 + 35), sw - 185, 225
    title_w = math.floor(renderGetFontDrawTextLength(font_big, "WELCOME TO FUCK.LUA") / 2)
    sub_w = math.floor(renderGetFontDrawTextLength(font_sub, "BY ISAAC FISHER") / 2)
end
function toggleInfoMenu(state) show_info_menu, waiting_bind_for = state, nil; if state then updateScreenCache(); playSound(1058) else sampSetCursorMode(0); playSound(1052) end end
function isCursorInBox(x, y, w, h, cur_x, cur_y) return cur_x >= x and cur_x <= (x + w) and cur_y >= y and cur_y <= (y + h) end
function useSmartDrugs()
    local g = math.min(15, math.max(1, math.ceil((max_hp_limit - getCharHealth(PLAYER_PED)) / hp_per_gram)))
    if g > 0 then last_drug_cmd_time = os.clock(); startDrugTimer(drug_cooldown_sec, last_drug_cmd_time); sampSendChat("/usedrugs " .. g) end
end
function loadBinds()
    local f = io.open(binds_file, "r"); if not f then saveBinds(); return end
    local c = f:read("*a"); f:close()
    local kd, ks, mhp, ten, tcd, _, sm, _, al, chen, cbub, cwarn, hen, mdc_d = c:match("(%d+)%s+(%d+)%s+(%d+)%s*(%d*)%s*([%d%.]*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)%s*(%d*)")
    if kd and ks and mhp then
        key_drugs, key_sbiv, max_hp_limit = tonumber(kd), tonumber(ks), tonumber(mhp)
        if ten ~= "" then drug_timer_enabled = tonumber(ten) == 1 end
        if tcd ~= "" then drug_cooldown_sec = tonumber(tcd) or 60.0 end
        if sm ~= "" then sbiv_mode = tonumber(sm) or 1 end
        if al ~= "" then anti_lomka_enabled = tonumber(al) == 1 end
        if chen ~= "" then camhack_enabled = tonumber(chen) == 1 end
        if cbub ~= "" then camhack_bubble = tonumber(cbub) == 1 end
        if cwarn ~= "" then camhack_antiwarning = tonumber(cwarn) == 1 end
        if hen ~= "" then heli_hover_enabled = tonumber(hen) == 1 end
        if mdc_d and mdc_d ~= "" then setMdcDelayMs(tonumber(mdc_d)) end
    end
end
function saveBinds()
    local f = io.open(binds_file, "w"); if not f then return end
    f:write(string.format("%d %d %d %d %.0f 0 %d 0 %d %d %d %d %d %d", key_drugs, key_sbiv, max_hp_limit, drug_timer_enabled and 1 or 0, drug_cooldown_sec, sbiv_mode, anti_lomka_enabled and 1 or 0, camhack_enabled and 1 or 0, camhack_bubble and 1 or 0, camhack_antiwarning and 1 or 0, heli_hover_enabled and 1 or 0, mdc.delay_ms))
    f:close()
end
function loadPhrases() local f = io.open(phrases_file, "r"); if not f then return end; local t = {}; for l in f:lines() do l = l:gsub("\r", ""); if l ~= "" then t[#t + 1] = l end end; f:close(); if #t > 0 then random_phrases = t end end
function savePhrases() local f = io.open(phrases_file, "w"); if not f then return end; for i = 1, #random_phrases do f:write(random_phrases[i] .. "\n") end; f:close() end
function loadSoulsCount() local f = io.open(souls_file, "r"); if f then total_souls = tonumber(f:read("*a")) or total_souls; f:close() end end
function saveSoulsCount() local f = io.open(souls_file, "w"); if f then f:write(tostring(total_souls)); f:close() end end
function loadBannerTexture()
    if not renderLoadTextureFromFile then return end
    for _, path in ipairs({ getAbsPath("moonloader\\resource\\fuck_banner.png"), "moonloader/resource/fuck_banner.png", "moonloader/resource/fuck_banner.jpg" }) do
        if doesFileExist(path) then
            local ok, tex = pcall(renderLoadTextureFromFile, path)
            if ok and tex and tex ~= 0 then banner_tex = tex; return end
        end
    end
end
function preloadDotaSounds()
    local names = {
        [1] = "firstblood.mp3",
        [2] = "announcer_kill_double_01.mp3",
        [3] = "announcer_kill_triple_01.mp3",
        [4] = "announcer_kill_ultra_01.mp3",
        [5] = "announcer_kill_rampage_01.mp3",
        [6] = "holyshit_3.mp3"
    }
    for k, fname in pairs(names) do
        local path = getDotaSoundPath(fname)
        if path then local ok, s = pcall(loadAudioStream, path); if ok and s and s ~= 0 then pcall(setAudioStreamVolume, s, 1.0); dota_streams[k] = s end end
    end
end
function playSound(id) if doesCharExist(PLAYER_PED) then local x, y, z = getCharCoordinates(PLAYER_PED); addOneOffSound(x, y, z, id) end end
