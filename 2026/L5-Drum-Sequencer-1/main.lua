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
local theme = {clear=0,on=2,off=83,press=4,lane={1,9,17,25,33,41,49,57}}

-- Sequencer State
local seq={
    mode="pattern",
    prevMode="pattern",
    tempo=120,
    timeDiv=1/8,
    steps=16,
    page=1,
    playhead=1,
    lane={
        [1]={note=36, pattern={}}, -- kick
        [2]={note=38, pattern={}}, -- snare
        [3]={note=42, pattern={}}, -- closed hi-hat
        [4]={note=46, pattern={}}, -- open hi-hat
        [5]={note=31, pattern={}}, -- sticks
        [6]={note=72, pattern={}}, -- high wood block (77 for low)
        [7]={note=51, pattern={}}, -- ride
        [8]={note=27, pattern={}}, -- high Q (32 for square click)
    },
}
for i=1,#seq.lane do
    local lane = seq.lane[i]
    for step=1,seq.steps do lane.pattern[step]=false end
end

-- ==========================================================================

local function launchpadPalette(chan,page)
    if (not page) or page<0 or page>1 then
        error("palette page out of range: "..tostring(page))
    end
    for i=0,63 do
        local x,y = math.floor(i%8),math.floor(i/8)
        local note,color = 81-y*10+x,i+page*64
        launchpad:noteOn(chan,note,color)
    end
    -- Set round buttons on the right to lane theme colors
    for row=1,8 do
        launchpad:noteOn(chan,(9-row)*10+9,theme.lane[row])
    end
end

local function launchpadFill(chan,color)
    for cc=104,127 do launchpad:cc(chan,cc,color) end
    for row=0,7 do
        for col=1,9 do launchpad:noteOn(chan,80-row*10+col,color) end
    end
end

local function appendLabel(text)
    labels[#labels+1] = text
    if #labels > 5 then table.remove(labels,1) end
end

local function firstStep() return seq.page*8-7 end

local function launchpadRefreshGrid(chan)
    local mode = seq.mode
    if mode=="pattern" then
        local fs = firstStep()
        for row=1,8 do
            for col=1,8 do
                local step = fs+col-1
                local note = (9-row)*10+col
                local on = seq.lane[row].pattern[step]
                local color = on and theme.clear or theme.lane[row]
                launchpad:noteOn(chan,note,color)
            end
            -- clear round buttons on the right, except for the one
            -- representing the active page
            local color = row==seq.page and theme.on or theme.clear
            launchpad:noteOn(chan,(9-row)*10+9,color)
        end
    elseif mode=="palette0" then launchpadPalette(chan,0)
    elseif mode=="palette1" then launchpadPalette(chan,1)
    elseif mode=="dark"     then launchpadFill(chan,theme.clear)
    end
end


-- Click mouse to clear labels.
-- (helps set up an initial Launchpad button pattern at start of video)
function mouseReleased()
    labels = {}
end

-- ==========================================================================


local function lpUp(press,chan) end

local function lpDown(press,chan) end

local function lpLeft(press,chan)
    seq.mode = "pattern"
    if press then
        if seq.page>1 then seq.page=seq.page-1 end
        launchpadRefreshGrid(chan)
    end
end

local function lpRight(press,chan)
    seq.mode = "pattern"
    if press then
        if seq.page*8<seq.steps then seq.page=seq.page+1 end
        launchpadRefreshGrid(chan)
    end
end

local function lpSession(press,chan)
    if press then seq.prevMode=seq.mode end
    seq.mode = press and "palette0" or seq.prevMode
    launchpadRefreshGrid(chan)
end

local function lpUser1(press,chan)
    if press then seq.prevMode=seq.mode end
    seq.mode = press and "palette1" or seq.prevMode
    launchpadRefreshGrid(chan)
end

local function lpUser2(press,chan)
    seq.mode = "dark"
    launchpadRefreshGrid(chan)
end

local function lpMixer(press,chan) end

local function noteEvent(press,chan,num)
    local row = 9-math.floor(num/10)
    local lane = seq.lane[row]
    local col = num % 10
    local fs = firstStep()
    if seq.mode=="pattern" then
        if col<=8 and press then
            -- Toggle step state for button press (no action for release)
            local step = firstStep() + col - 1
            local s = not lane.pattern[step]
            lane.pattern[step] = s
            launchpad:noteOn(chan,num,s and theme.clear or theme.lane[row])
        end
    elseif seq.mode=="palette0" then
        if col==9 then
            launchpad:noteOn(chan,num,press and 3 or 0)
        end
    end
end

local function ccEvent(press,chan,num)
    -- Dispatch handlers for Launchpad's top row buttons (CC 104-111)
    if     num==104 then lpUp(press,chan)
    elseif num==105 then lpDown(press,chan)
    elseif num==106 then lpLeft(press,chan)
    elseif num==107 then lpRight(press,chan)
    elseif num==108 then lpSession(press,chan)
    elseif num==109 then lpUser1(press,chan)
    elseif num==110 then lpUser2(press,chan)
    elseif num==111 then lpMixer(press,chan)
    end
end

-- ==========================================================================

-- This gets called by love.update() (see below)
local function fastUpdate(dt)
    -- Poll RtMidi and handle midi input events
    for i=1,10 do
        local cin,chan,num,val = launchpad:getMessage(true)
        -- stop loop if message queue is empty
        if not cin then break end
        -- Dispatch events to handlers
        local pressed = val==127   -- release is val==0
        if     cin=="on" then noteEvent(pressed,chan,num)
        elseif cin=="cc" then ccEvent(pressed,chan,num)
        end
    end
end

-- IMPORTANT: This love.update() provides its own timing loop to poll midi
-- faster than the target fps for draw() calls.
function love.update()
    local tEnter = _now()
    -- ignoring love.run()'s dt argument here because we'll use a DIY dt
    local dt = tEndUpdate - tEnter
    local tGoal = tEnter + tDraw - tPoll
    repeat
        -- 1. Do the fast update work, timing how long it takes
        local t1 = _now()
        fastUpdate(dt)
        -- 2. Calculate a sleep interval to hit the target fast update rate,
        --    *but* use math.max to stay well clear of saturating the CPU
        local nap = math.max(tPoll/2, tPoll - (_now()-t1))
        -- 3. Sleep and update dt for the next fastUpdate call
        _sleep(nap)
        tEndUpdate = _now()
        dt = tEndUpdate - t1
    until tEndUpdate >= tGoal  -- 4. Stop at target interval to hit draw fps
    -- returning here gives control back to love.run() which will call draw()
end

function setup()
    -- NOTE: no framerate() call here because love.update() manages timing
    background(0)
    -- Check RtMidi
    print("Available MIDI Ports:")
    print("  Dir  #  Name")
    for dir,port,name in mididev.listPortNames() do
        print(("  %3s  %d  %s"):format(dir,port,name))
    end
    launchpad:openPortsByNameMatch("Launchpad")
    -- Pause briefly to let MIDI initialization finish. Without a delay,
    -- setting the initial button colors does not work.
    _sleep(0.05)
    local chan=1
    launchpadRefreshGrid(chan)
end

function draw()
    -- Clear screen to background color
    clear()
    background(0)
    -- Labels
    local str = table.concat(labels,"\n")
    textSize(30)
    text(str, width/9.5, 130)
end
