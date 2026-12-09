package.path = package.path .. ";" .. love.filesystem.getSource() .. "/../../../L5/?.lua"
require("L5")
local mididev = require("mididev")
local drumMap = require("drum_map")


-- ==========================================================================

-- Cache frequently used functions for faster access
local _now = love.timer.getTime
local _sleep = love.timer.sleep

-- Global vars
local labels = {}
local launchpad = mididev.MidiDev()  -- MidiDev object for launchpad
local tDraw = 1/30                   -- drawing update period in seconds
local tPoll = 1/200                  -- midi polling period in seconds
local tEndUpdate = _now() - tPoll    -- ending time of last fast update
local lpBtnFill=2                    -- launchpad button fill color

-- ==========================================================================

local function launchpadPalette(page)
    if (not page) or page<0 or page>1 then
        error("palette page out of range: "..tostring(page))
    end
    for i=0,63 do
        local x,y = math.floor(i%8),math.floor(i/8)
        local chan,note,color = 1,81-y*10+x,i+page*64
        launchpad:noteOn(chan,note,color)
    end
end

local function launchpadFill(color)
    local chan=1
    for cc=104,127 do launchpad:cc(chan,cc,color) end
    for row=0,7 do
        for col=1,9 do launchpad:noteOn(chan,80-row*10+col,color) end
    end
end

local function appendLabel(text)
    labels[#labels+1] = text
    if #labels > 5 then table.remove(labels,1) end
end

-- ==========================================================================


-- Click mouse to clear labels.
-- (helps set up an initial Launchpad button pattern at start of video)
function mouseReleased()
    labels = {}
end

function setup()
    -- NOTE: no framerate() call here because love.update() polls midi fast
    -- clear background
    background(0)
    -- Check RtMidi
    print("Available MIDI Ports:")
    print("  Dir  #  Name")
    for dir,port,name in mididev.listPortNames() do
        print(("  %3s  %d  %s"):format(dir,port,name))
    end
    launchpad:openPortsByNameMatch("Launchpad")
    launchpadFill(lpBtnFill)
end

-- ==========================================================================

local function noteDown(chan,num)
    launchpad:noteOn(chan,num,3) -- 8
    local name = drumMap[num]
    appendLabel(name)
end

local function noteUp(chan,num)
    launchpad:noteOn(chan,num,83)
end

local function ccDown(chan,num)
    launchpad:cc(chan,num,8)
end

local function ccUp(chan,num)
    launchpad:cc(chan,num,0)
    -- Do color fill cycling for first 4 cc buttons
    if num==104 then
        if lpBtnFill+4<=127 then lpBtnFill=lpBtnFill+4 end
        launchpadFill(lpBtnFill)
        appendLabel(("[fill = %d]"):format(lpBtnFill))
    elseif num==105 then
        if lpBtnFill-4>0 then lpBtnFill=lpBtnFill-4 end
        launchpadFill(lpBtnFill)
        appendLabel(("[fill = %d]"):format(lpBtnFill))
    elseif num==106 then
        if lpBtnFill-1>0 then lpBtnFill=lpBtnFill-1 end
        launchpadFill(lpBtnFill)
        appendLabel(("[fill = %d]"):format(lpBtnFill))
    elseif num==107 then
        if lpBtnFill+1<=127 then lpBtnFill=lpBtnFill+1 end
        launchpadFill(lpBtnFill)
        appendLabel(("[fill = %d]"):format(lpBtnFill))
    elseif num==108 then
        appendLabel("[Palette Page 0]")
        launchpadPalette(0)
    elseif num==109 then
        appendLabel("[Palette Page 1]")
        launchpadPalette(1)
    elseif num==110 then
        appendLabel("[Clear]")
        launchpadFill(0)
    end
end

-- This gets called by love.update() (see below)
local function fastUpdate(dt)
    -- Poll RtMidi and handle midi input events
    for i=1,10 do
        local cin,chan,num,val = launchpad:getMessage(true)
        -- stop loop if message queue is empty
        if not cin then break end
        -- Dispatch events to handlers
        local press   = val==127
        local release = val==0
        if     cin=="on" and press   then noteDown(chan,num)
        elseif cin=="on" and release then noteUp(chan,num)
        elseif cin=="cc" and press   then ccDown(chan,num)
        elseif cin=="cc" and release then ccUp(chan,num)
        end
    end
end

-- IMPORTANT: This love.update() provides its own timing loop to poll midi
-- faster than the target fps for draw() calls. For what I'm doing, drawing
-- faster than 30 fps is a waste of CPU. By sleeping in love.update() and
-- waiting until the target draw() framerate to return, this avoids burning
-- CPU on excessive draw() calls.
--
--
function love.update()
    local tEnter = _now()
    -- intentionally ignoring love.run()'s dt argument in favor of DIY dt
    local dt = tEndUpdate - tEnter
    local tGoal = tEnter + tDraw - tPoll
    repeat
        local t1 = _now()
        fastUpdate(dt)
        -- use math.max to stay well clear of saturating the CPU
        local nap = math.max(tPoll/2, tPoll - (_now()-t1))
        _sleep(nap)
        tEndUpdate = _now()
        dt = tEndUpdate - t1
    until tEndUpdate >= tGoal
end


-- ==========================================================================

function draw()
    -- Clear screen to background color
    clear()
    background(0)
    -- Labels
    local str = table.concat(labels,"\n")
    textSize(30)
    text(str, width/9.5, 130)
end
