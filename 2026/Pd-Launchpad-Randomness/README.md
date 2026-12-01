# Pd Launchpad Randomness

I wrote and tested this with pd-vanilla (debian puredata metapackage) on
debian trixie using JACK audio and ALSA MIDI.


## Audio MIDI Setup for Low Latency

In Pd, MIDI latency depends significantly on audio buffer size. Default size of
1024 frames/period gives 22ms delay. Decreasing to 128 frames/period allows
delay to be set down to 3 ms, but audio glitches are more likely. Buffer size
256 is less glitchy but not perfect.

IMPORTANT: Pd does not provide a way to auto-connect ALSA MIDI ports from
inside a patch. You have to use qjackctl's graph or some other suitable tool
to wire up the MIDI in and out connections.

Pd settings:

1. Media menu > jack
2. Media menu > ALSA-MIDI
3. Media menu > MIDI Settings... > **1 in port + 1 out port**
4. qjackctl > Setup >
    Driver=alsa
    Sample Rate=48000,
    **Frames/Period=256**
    Periods/Buffer=(default) (1)
4. Media menu > Audio Settings... > Delay (msec) = 6

