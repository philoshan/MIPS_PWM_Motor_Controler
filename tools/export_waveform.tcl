# GTKWave: grab waveform pane to PNG, then quit.
# Run manually after: gtkwave -f wave.vcd -a tools/wave.gtkw
# Or: make wave  (opens GTKWave with signals pre-loaded)
gtkwave::/Time/Zoom/Zoom_Full
hardcopy -format {PNG} -filename {docs/waveform_profile.png}
gtkwave::/File/Quit
