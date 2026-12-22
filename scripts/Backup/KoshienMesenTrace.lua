-- Koshien MesenCE/Mesen2 trace harness v1.0
-- Generated scenario settings below. Start with ROM already loaded at RESET.
-- Captures frame/CPU state, cartridge RAM bus reads/writes, $4016 input polling.
-- Does not write emulated memory or alter cartridge save contents.
local CASE_ID = '__CASE_ID__'
local BUTTON = '__BUTTON__'
local MAX_FRAMES = 600
local PULSE_START, PULSE_END = 120, 123
local MAX_EVENTS = 12000
local events = 0
local frame = 0
local failed = false
local out = nil
local function emit(line)
  print(line)
  if out then out:write(line, '\n') end
end
local function guard(fn)
  return function(...)
    if failed then return end
    local ok, err = pcall(fn, ...)
    if not ok then
      failed = true
      emit('ERROR,' .. tostring(err):gsub('[\r\n,]', ' '))
      if out then out:flush(); out:close(); out = nil end
      if emu.stop then emu.stop(1) end
    end
  end
end
local function require_enum(tbl, key)
  if type(tbl) ~= 'table' or type(tbl[key]) ~= 'number' then
    error('Missing Mesen enum ' .. key .. '; inspect installed Mesen API')
  end
  return tbl[key]
end
-- Script Window must enable IO/OS access for per-case CSV output.
if io and io.open then
  local f = io.open('__LOG_PATH__', 'w')
  if f then out = f end
end
emit('kind,frame,pc,a,x,y,sp,address,value,detail')
emit('scenario,0,0000,00,00,00,00,0000,00,' .. CASE_ID)
local startFrame = require_enum(emu.eventType, 'startFrame')
local endFrame = require_enum(emu.eventType, 'endFrame')
local readType = require_enum(emu.callbackType, 'read')
local writeType = require_enum(emu.callbackType, 'write')
local nesMem = require_enum(emu.memType, 'nesMemory')
local nesCpu = require_enum(emu.cpuType, 'nes')
local function state()
  local s = emu.getState()
  local c = s.cpu or {}
  return c.pc or -1,c.a or -1,c.x or -1,c.y or -1,c.sp or -1
end
local function trace(kind, addr, value, detail)
  if events >= MAX_EVENTS then return end
  events = events + 1
  local pc,a,x,y,sp = state()
  emit(string.format('%s,%d,%04X,%02X,%02X,%02X,%02X,%04X,%02X,%s',
    kind,frame,pc & 0xffff,a & 0xff,x & 0xff,y & 0xff,sp & 0xff,
    addr & 0xffff,value & 0xff,detail or ''))
end
-- CPU bus $6000-$7FFF is a candidate WRAM aperture, not proof of Mapper 82's
-- actual physical save mapping. Mapper registers and bank state need follow-up.
emu.addMemoryCallback(guard(function(a,v) trace('ram-read',a,v,'cpu-bus') end), readType, 0x6000, 0x7fff, nesCpu, nesMem)
emu.addMemoryCallback(guard(function(a,v) trace('ram-write',a,v,'cpu-bus') end), writeType, 0x6000, 0x7fff, nesCpu, nesMem)
emu.addMemoryCallback(guard(function(a,v) trace('controller-read',a,v,'4016') end), readType, 0x4016, 0x4017, nesCpu, nesMem)
local function setButton(pressed)
  -- Mesen2/MesenCE uses 0-based port index; full input table avoids sticky bits.
  local b = {a=false,b=false,select=false,start=false,up=false,down=false,left=false,right=false}
  if BUTTON == 'A' then b.a = pressed end
  if BUTTON == 'START' then b.start = pressed end
  emu.setInput(0,b)
end
emu.addEventCallback(guard(function()
  frame = frame + 1
  setButton(frame >= PULSE_START and frame < PULSE_END)
  if frame == 1 or frame == 60 or frame == 119 or frame == 120 or frame == 123 or frame == 180 or frame == 300 or frame == 600 then
    trace('frame',0,0,'checkpoint')
  end
end),startFrame)
emu.addEventCallback(guard(function()
  if frame >= MAX_FRAMES then
    emit('END,' .. CASE_ID .. ',frames=' .. frame .. ',events=' .. events .. ',truncated=' .. tostring(events>=MAX_EVENTS))
    if out then out:flush();out:close();out=nil end
    if emu.stop then emu.stop(0) end
  end
end),endFrame)
