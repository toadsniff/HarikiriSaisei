-- Koshien MesenCE reset-triggered trace v1.1
-- Set CASE_ID and OUTPUT_PATH below for each isolated run.
-- Run the script, then power-cycle at your leisure. No events logged before reset.
local CASE_ID = 'A2-initialized-start'
local OUTPUT_PATH = 'X:/Game Development/NES Recomp Projects/HarikiriSaisei/_local_inventory/koshien-divergence/mesen-lua-batch/run-20261214-185402/B2-initialized-start/events-reset.csv'
local MAX_FRAMES, MAX_EVENTS = 1800, 200000
local START_ON, START_OFF = 120, 123
local armed, capturing, done = true, false, false
local frame, events, truncated = 0, 0, false
local out = nil

local function say(msg)
    print(msg)
    if out then out:write('# ', msg, '\n'); out:flush() end
end
local function finish(reason)
    if done then return end
    done = true
    capturing = false
    if out then
        out:write(string.format('# END scenario=%s frames=%d events=%d truncated=%s reason=%s\n', CASE_ID, frame, events, tostring(truncated), reason))
        out:flush(); out:close(); out = nil
    end
    print('CAPTURE COMPLETE: ' .. reason)
end
local function cpu()
    local s = emu.getState()
    local c = s.cpu or {}
    -- Do not invent register values when field names differ.
    return c.pc or c.PC, c.a or c.A, c.x or c.X, c.y or c.Y, c.sp or c.SP
end
local function hx(v, width)
    if type(v) ~= 'number' then return 'NA' end
    return string.format('%0' .. width .. 'X', v)
end
local function event(kind, addr, value)
    if not capturing or done then return end
    if events >= MAX_EVENTS then
        if not truncated then truncated = true; say('EVENT LIMIT REACHED; recording stopped, frame counter continues') end
        return
    end
    events = events + 1
    local pc,a,x,y,sp = cpu()
    out:write(table.concat({kind,frame,hx(pc,4),hx(a,2),hx(x,2),hx(y,2),hx(sp,2),hx(addr,4),hx(value,2)},','),'\n')
end
local function checked(fn)
    return function(...)
        if done then return end
        local ok,err = pcall(fn,...)
        if not ok then finish('ERROR: ' .. tostring(err)); print('TRACE ERROR: ' .. tostring(err)) end
    end
end
local function inputState(pressed)
    return {a=false,b=false,select=false,start=pressed,up=false,down=false,left=false,right=false}
end
if not (io and io.open) then error('Enable IO/OS access in Mesen Script Window options') end
-- File is created at reset, not at script load.
local function beginCapture()
    if not armed or done then return end
    local f,err = io.open(OUTPUT_PATH,'w')
    if not f then error('Cannot create output: ' .. tostring(err)) end
    out = f; out:setvbuf('line')
    out:write('kind,frame,pc,a,x,y,sp,address,value\n')
    frame,events,truncated = 0,0,false
    capturing,armed = true,false
    say('RESET DETECTED; CAPTURE STARTED: ' .. OUTPUT_PATH)
end

local resetEvent = assert(emu.eventType.reset, 'Mesen reset event unavailable')
local startEvent = assert(emu.eventType.startFrame, 'Mesen startFrame event unavailable')
local endEvent = assert(emu.eventType.endFrame, 'Mesen endFrame event unavailable')
local polledEvent = assert(emu.eventType.inputPolled, 'Mesen inputPolled event unavailable')
local readType = assert(emu.callbackType.read, 'Mesen read callback unavailable')
local writeType = assert(emu.callbackType.write, 'Mesen write callback unavailable')
local cpuType = assert(emu.cpuType.nes, 'Mesen NES cpuType unavailable')
local memType = assert(emu.memType.nesMemory, 'Mesen nesMemory unavailable')

emu.addEventCallback(checked(beginCapture), resetEvent)
emu.addEventCallback(checked(function()
    if not capturing then return end
    frame = frame + 1
    if frame == 1 or frame == 60 or frame == 119 or frame == 120 or frame == 123 or frame == 180 then
        event('frame',0,0)
    end
end), startEvent)
emu.addEventCallback(checked(function()
    if capturing then emu.setInput(inputState(frame >= START_ON and frame < START_OFF),0) end
end), polledEvent)
emu.addEventCallback(checked(function()
    if capturing and frame >= MAX_FRAMES then finish('frame limit') end
end), endEvent)
-- These memory callbacks are observational: returning nil never changes values.
emu.addMemoryCallback(checked(function(addr,value) event('ram-read',addr,value) end),readType,0x6000,0x7fff,cpuType,memType)
emu.addMemoryCallback(checked(function(addr,value) event('ram-write',addr,value) end),writeType,0x6000,0x7fff,cpuType,memType)
emu.addMemoryCallback(checked(function(addr,value) event('controller-read',addr,value) end),readType,0x4016,0x4017,cpuType,memType)
print('ARMED: Power-cycle Koshien when ready. No recording before reset.')
