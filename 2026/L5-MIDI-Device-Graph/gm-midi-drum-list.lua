--[[
This generates Lua source code for a lookup table of MIDI notes to Soundfont
GM/GS bank 128 percussion instrument names. This list should cover most bank
128 drum kit sounds for the FluidR3_GM.sf2 Soundfont with Qsynth on Debian
Trixie (`sudo apt install qsynth`).

References:
- Roland M-GS64_OM manual (GS drum set table)
  https://cdn.roland.com/assets/media/pdf/M-GS64_OM.pdf
- MIDI-CI Profile for GM drums (1980's MIDI drum conventions)
  https://midi.org/midi-ci-profile-for-default-drum-note-map
- General MIDI: https://en.wikipedia.org/wiki/General_MIDI
- Roland GS: https://en.wikipedia.org/wiki/Roland_GS
- SoundFont: https://en.wikipedia.org/wiki/SoundFont
- qsynth: https://packages.debian.org/trixie/qsynth
- fluid-soundfont-gm: https://packages.debian.org/trixie/fluid-soundfont-gm
--]]

local inputStr = [[
# MIDI note 27 = High Q
High Q
Slap
Scratch Push
Scratch Pull
Sticks
Square Click
Metronome Click
Metronome Bell
Kick 2 (Acoustic Bass Drum)
Kick 1 (Bass Drum 1)
Side Stick
Snare 1 (Acoustic Snare)
Hand Clap
Snare 2 (Electric Snare)
Low Tom2 (Low Floor Tom)
Closed Hi-hat1
Low Tom1 (High Floor Tom)
Pedal Hi-hat
Mid Tom2 (Low Tom)
Open Hi-hat1
Mid Tom1 (Low-Mid Tom)
High Tom2 (High Mid Tom)
Crash Cymbal1
High Tom1
Ride Cymbal1
Chinese Cymbal
Ride Bell
Tambourine
Splash Cymbal
Cowbell
Crash Cymbal2
Vibra-slap
Ride Cymbal2
High Bongo
Low Bongo
Mute High Conga
Open High Conga
Low Conga
High Timbale
Low Timbale
High Agogo
Low Agogo
Cabasa
Maracas
Short Hi Whistle
Long Low Whistle
Short Guiro
Long Guiro
Claves
High Wood Block
Low Wood Block
Mute Cuica
Open Cuica
Mute Triangle
Open Triangle
Shaker
Jingle Bell
Bell Tree
Castanets
Mute Surdo
Open Surdo
# MIDI note 87 = Open Surdo
]]

print "local drumMap = {"
local note = 27
for line in inputStr:gmatch('(.-)\n') do
    local comment, commentText = line:match('^%s*(#)%s*(.*)')
    --if not line:match('^%s*#') then
    if comment then
        print("    -- "..commentText)
    else
        print(("    [%d] = '%s',"):format(note, line))
        note = note + 1
    end
end
print "}"

--[[
local drumMap = {
    -- MIDI note 27 = High Q
    [27] = 'High Q',
    [28] = 'Slap',
    [29] = 'Scratch Push',
    [30] = 'Scratch Pull',
    [31] = 'Sticks',
    [32] = 'Square Click',
    [33] = 'Metronome Click',
    [34] = 'Metronome Bell',
    [35] = 'Kick 2 (Acoustic Bass Drum)',
    [36] = 'Kick 1 (Bass Drum 1)',
    [37] = 'Side Stick',
    [38] = 'Snare 1 (Acoustic Snare)',
    [39] = 'Hand Clap',
    [40] = 'Snare 2 (Electric Snare)',
    [41] = 'Low Tom2 (Low Floor Tom)',
    [42] = 'Closed Hi-hat1',
    [43] = 'Low Tom1 (High Floor Tom)',
    [44] = 'Pedal Hi-hat',
    [45] = 'Mid Tom2 (Low Tom)',
    [46] = 'Open Hi-hat1',
    [47] = 'Mid Tom1 (Low-Mid Tom)',
    [48] = 'High Tom2 (High Mid Tom)',
    [49] = 'Crash Cymbal1',
    [50] = 'High Tom1',
    [51] = 'Ride Cymbal1',
    [52] = 'Chinese Cymbal',
    [53] = 'Ride Bell',
    [54] = 'Tambourine',
    [55] = 'Splash Cymbal',
    [56] = 'Cowbell',
    [57] = 'Crash Cymbal2',
    [58] = 'Vibra-slap',
    [59] = 'Ride Cymbal2',
    [60] = 'High Bongo',
    [61] = 'Low Bongo',
    [62] = 'Mute High Conga',
    [63] = 'Open High Conga',
    [64] = 'Low Conga',
    [65] = 'High Timbale',
    [66] = 'Low Timbale',
    [67] = 'High Agogo',
    [68] = 'Low Agogo',
    [69] = 'Cabasa',
    [70] = 'Maracas',
    [71] = 'Short Hi Whistle',
    [72] = 'Long Low Whistle',
    [73] = 'Short Guiro',
    [74] = 'Long Guiro',
    [75] = 'Claves',
    [76] = 'High Wood Block',
    [77] = 'Low Wood Block',
    [78] = 'Mute Cuica',
    [79] = 'Open Cuica',
    [80] = 'Mute Triangle',
    [81] = 'Open Triangle',
    [82] = 'Shaker',
    [83] = 'Jingle Bell',
    [84] = 'Bell Tree',
    [85] = 'Castanets',
    [86] = 'Mute Surdo',
    [87] = 'Open Surdo',
    -- MIDI note 87 = Open Surdo
}
--]]
