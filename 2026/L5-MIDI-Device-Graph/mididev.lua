--[[
MididDev: a simple MIDI device input/output API built on the RtMidi library.

This wraps the RtMidi C-interface FFI functions into an idiomatic Lua class for
MIDI input and output. Unlike ALSA, the RtMidi library does not provide support
for building bus or graph routing as part of its API. So, with this API, event
routing is necessarily a bit DIY.

You'll need to create one MididDev instance for each node of your MIDI
device graph. It's not possible to open more than one input nor more than one
ouput per MididDev instance. To create a bus or graph routing arrangement,
you need to create multiple MididDev objects, poll them for input, and
provide your own event handling or routing logic.

Conceptual model for writing Lua code to use the MididDev API:
1. Create a MididDev instance for each node of your intended MIDI graph. For
   example, perhaps one MididDev for a Launchpad and a second MididDev for
   a Pure Data soft synth patch.
2. In your update() function, poll each MididDev object for input events.
3. In your update() function, after polling, implement your own event handling
   and routing logic.

--]]
local ffi = require("ffi")
-- Use LuaJIT BitOp for bitwise operations, see https://bitop.luajit.org/api.html
local bit = require("bit")
local band,bor,lshift,rshift = bit.band,bit.bor,bit.lshift,bit.rshift
-- Load and initialize RtMidi library.
-- The ffi.load() is tested on Debian Trixie (`sudo apt install librtmidi7`).
-- Load filename likely needs modification to work on Windows or macOS.
local rtmidi = ffi.load("librtmidi.so.7")


ffi.cdef[[
// C interface definitions copied from https://github.com/thestk/rtmidi/blob/master/rtmidi_c.h
// see https://github.com/thestk/rtmidi/blob/master/LICENSE
struct RtMidiWrapper {
    void* ptr;
    void* callback_proxy;
    void* error_callback_proxy;
    bool ok;
    char* msg;
};
typedef struct RtMidiWrapper* RtMidiPtr;
typedef struct RtMidiWrapper* RtMidiInPtr;
typedef struct RtMidiWrapper* RtMidiOutPtr;
const char*    rtmidi_get_version         ();
void           rtmidi_open_port           (RtMidiPtr device, unsigned int portNumber, const char *portName);
void           rtmidi_open_virtual_port   (RtMidiPtr device, const char *portName);
void           rtmidi_close_port          (RtMidiPtr device);
unsigned int   rtmidi_get_port_count      (RtMidiPtr device);
int            rtmidi_get_port_name       (RtMidiPtr device, unsigned int portNumber, char * bufOut, int * bufLen);
RtMidiInPtr    rtmidi_in_create_default   (void);
void           rtmidi_in_free             (RtMidiInPtr device);
void           rtmidi_in_ignore_types     (RtMidiInPtr device, bool midiSysex, bool midiTime, bool midiSense);
double         rtmidi_in_get_message      (RtMidiInPtr device, unsigned char *message, size_t *size);
RtMidiOutPtr   rtmidi_out_create_default  (void);
void           rtmidi_out_free            (RtMidiOutPtr device);
int            rtmidi_out_send_message    (RtMidiOutPtr device, const unsigned char *message, int length);
]]


local function midiOpen(device, port, name, tag)
    io.write(("Opening %s port %d: \"%s\"... "):format(tag, port, name))
    rtmidi.rtmidi_open_port(device, port, "L5 love2d "..tag)
    print(device.ok and "OK" or "ERROR")
    return device.ok
end

local function validate(mididev,chan,num,val)
    if not mididev and mididev.inPort then error("no open input port") end
    if not chan or chan<1 or chan>16 then error("chan out of range: "..tostring(chan)) end
    if not num or num<0 or num>127 then error("num out of range: "..tostring(num)) end
    if not val or val<0 or val>127 then error("val out of range: "..tostring(val)) end
end

local M = {}

-- MidiDev constructor
function M.MidiDev()
    local t = {
        -- RtMidi input and output devices
        inDev = rtmidi.rtmidi_in_create_default(),
        outDev = rtmidi.rtmidi_out_create_default(),
        -- C string buffer for checking port names
        buf    = ffi.new("char[255]"),
        bufLen = ffi.new("int[1]", 255),
        -- C byte buffer for MIDI messages
        msg    = ffi.new("unsigned char[1024]"),
        msgLen = ffi.new("size_t[1]", 1024),
        inPort = nil,
        outPort = nil,
    }
    return setmetatable(t,{__index=M})
end

-- Destructor to make sure C FFI memory gets cleaned up properly. This might
-- not be strictly necessary. It's intended to mitigate possible memory leak
-- should somebody decide to use the port listing iterator a lot.
function M:free()
    if not self then return end
    if self.inDev  then rtmidi.rtmidi_in_free(self.inDev)   self.inDev = nil  end
    if self.outDev then rtmidi.rtmidi_out_free(self.outDev) self.outDev = nil end
    self.buf = nil
    self.bufLen = nil
    self.msg = nil
    self.msgLen = nil
    self.inPort = nil
    self.outPort = nil
    setmetatable(self, {__index=function() error("attempted use after free") end})
end

function M:portIterator(device)
    local n = rtmidi.rtmidi_get_port_count(device)
    local port = -1
    return function()
        port = port+1
        if port<n then
            local len = rtmidi.rtmidi_get_port_name(device, port, self.buf, self.bufLen)
            local name = len>0 and ffi.string(self.buf, math.min(len, 255)) or ""
            return port,name
        end
    end
end

function M:inputPorts() return self:portIterator(self.inDev) end

function M:outputPorts() return self:portIterator(self.outDev) end

-- Open the lowest numbered input & ouput ports whose names contain pattern
function M:openPortsByNameMatch(pattern)
    for port,name in self:portIterator(self.inDev) do
        if name:find(pattern) then
            midiOpen(self.inDev, port, name, "IN")
            self.inPort = port
            break
        end
    end
    for port,name in self:portIterator(self.outDev) do
        if name:find(pattern) then
            midiOpen(self.outDev, port, name, "OUT")
            self.outPort = port
            break
        end
    end
end

-- Send note on using Lua-style 1-indexed channel numbers (1..16)
function M:noteOn(ch,num,val)
    validate(self,ch,num,val)
    local msg = self.msg
    msg[0],msg[1],msg[2] = bor(0x90,ch-1),num,val
    rtmidi.rtmidi_out_send_message(self.outDev, msg, 3)
end

-- Send note off using Lua-style 1-indexed channel numbers (1..16)
function M:noteOff(ch,num,val)
    validate(self,ch,num,val)
    local msg = self.msg
    msg[0],msg[1],msg[2] = bor(0x80,ch-1),num,val
    rtmidi.rtmidi_out_send_message(self.outDev, msg, 3)
end

-- Send CC using Lua-style 1-indexed channel numbers (1..16)
function M:cc(ch,num,val)
    validate(self,ch,num,val)
    local msg = self.msg
    msg[0],msg[1],msg[2] = bor(0xb0,ch-1),num,val
    rtmidi.rtmidi_out_send_message(self.outDev, msg, 3)
end

-- Get MIDI message. Channels are returned with 1-based numbering (1-16).
function M:getMessage(debug)
    if not self.inPort then return end
    local msg = self.msg
    local msgLen = self.msgLen
    -- CRITICAL: Must set msgLen[0] every time as rtmidi_in_get_message() uses
    -- it both for input (buffer length) and output (size of copied message)
    msgLen[0] = ffi.sizeof(msg)
    rtmidi.rtmidi_in_get_message(self.inDev, msg, msgLen)
    local len = tonumber(msgLen[0])
    -- Filter out boring results (focus on note on/off, cc, pitch bend)
    if len==0 then
        -- message queue was empty
        return nil
    elseif len~=3 then
        -- unexpected payload length (maybe SysEx?)
        if debug then print(("msgLen[0] = %d"):format(len)) end
        return nil
    end
    -- Decode 3-byte payload according to status byte message type nibble.
    -- RtMidi strips the USB MIDI packet header byte, so there's no CN nibble.
    -- Technically, the upper status byte nibble is the MIDI message type.
    -- Message type is subtly different from CIN. But, they usually have the
    -- same value and CIN is shorter. So, whatever. I'm calling it CIN.
    local cin,chan = band(msg[0],0xf0),band(msg[0],0x0f)+1
    local num,val = tonumber(msg[1]),tonumber(msg[2])
    if     cin==0x90 then return "on",chan,num,val   -- Note On
    elseif cin==0x80 then return "off",chan,num,val  -- Note Off
    elseif cin==0xb0 then return "cc",chan,num,val   -- Control Change
    elseif cin==0xe0 then return "pb",chan,num,val   -- Pitch Bend
    elseif debug then
        print(("%02x %02x %02x %02x"):format(cin,chan,num,val))
    end
    return nil
end

function M.version()  end

-- ===================================================================
-- Build the API to return when this module is imported with require()
-- ===================================================================

if not rtmidi then error("something went wrong with loading rtmidi") end

local R = {}

-- Constructor to make a MIDI device object
function R.MidiDev()
    return M.MidiDev()
end

-- Iterator to list all the available input and output ports.
--
-- This creates then frees a temporary MidiDev object because the RtMidi API
-- does not provide a way to list ports without creating an input or output
-- device. Doing it this way streamlines the FFI memory management for working
-- with those devices without resorting to global shared state. Assuming I
-- implemented this correctly, it shouldn't leak any memory.
--
function R.listPortNames()
    local t = {}
    local md = M.MidiDev()
    for port,name in md:inputPorts() do t[#t+1] = {"in",port,name} end
    for port,name in md:outputPorts() do t[#t+1] = {"out",port,name} end
    md:free()
    local i = 0
    return function()
        i=i+1
        if i<=#t then return unpack(t[i]) end
    end
end

-- Version Check: an easy way for calling code to verify RtMidi library loaded
function R.rtmidiVersion()
    return ffi.string(rtmidi.rtmidi_get_version())
end

return R
