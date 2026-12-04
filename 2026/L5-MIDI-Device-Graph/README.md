# L5 MIDI Device Graph

This improves on [../L5-RtMidi-FFI-Test](../L5-RtMidi-FFI-Test) to unlock
building graphs of multiple MIDI devices and improve CPU usage.

Main Changes & Improvements:
1. Stop using `framerate()` because it forces `love.update()` and `draw()` to
   run at the same speed.
2. Implement DIY dual-framerate logic so a fast update function can poll for
   MIDI events at 200 Hz while `draw()` calls happen at 30 Hz. **This reduces
   MIDI lag and saves *a lot* of CPU.**
3. Re-work the wrapper module around the RtMidi FFI library to present an
   idiomatic Lua class where one `MidiDev` object corresponds to one
   input/output port pair for a single MIDI device.

The new approach in this sketch allows opening port pairs for multiple devices.
The calling code must provide its own event handling and routing logic.

Related Links (docs & background):
- [../L5-RtMidi-FFI-Test](../L5-RtMidi-FFI-Test)
- [LuaJIT ffi](https://luajit.org/ext_ffi_api.html)
- [LuaJIT FFI Tutorial](https://luajit.org/ext_ffi_tutorial.html)
- [RtMidi](https://github.com/thestk/rtmidi)
- [C interface](https://github.com/thestk/rtmidi/blob/master/rtmidi_c.h)
- [love.timer.sleep()](https://love2d.org/wiki/love.timer.sleep)

I've only tested this on Debian Trixie using Debian's `librtmidi7` package.
Odds are good that RtMidi can be made to work on Windows or macOS by adding
some additional logic around the `ffi.load()` call.

To run this sketch on Debian, ensure the RtMidi library is installed:
```
sudo apt install librtmidi7
```
