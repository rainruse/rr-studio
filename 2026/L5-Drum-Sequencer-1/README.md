# L5 Drum Sequencer 1

This sketch is my first attempt at building a drum sequencer using Launchpad
RGB LED buttons as the user interface. This builds on MIDI device IO explained
in more detail in my [L5-MIDI-Device-Graph](../L5-MIDI-Device-Graph) sketch.

Sequencer Data Structure:
- Sequencer has mode, tempo, time division, steps length, selected page,
  playhead position, and an array of lanes
- Each lane has a midi note and a pattern array of step on/off values

User Interface:
- Square buttons in the 8x8 grid represent trigger on/off states for 8 time
  steps across 8 instrument lanes. Press a button to toggle its value.
- Time moves left to right. Playhead position (current step) is shown by the
  round buttons above the 8x8 grid.
- Rows are lanes. Each row shows 8 steps for the pattern of 1 instrument lane.
  Each lane triggers 1 instrument.
- Columns are time steps in the pattern timeline. Leftmost column of page 1 is
  step 1, rightmost column of page 2 is step 16, etc.
- The first step of each lane in shown in the 8x8 grid (leftmost column)
  depends on which page of the pattern is selected.
- Round Left/Right buttons on the top row switch between pages. Page 1 has
  steps 1-8, page 2 has steps 9-16, etc.
