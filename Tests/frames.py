"""Detect blank, frozen and abruptly changing frames in a 24 Hz atlas tour."""
import subprocess
import sys

p = subprocess.Popen(["ffmpeg", "-v", "error", "-i", sys.argv[1], "-vf",
                      "scale=96:54,format=gray", "-f", "rawvideo", "-"], stdout=subprocess.PIPE)
previous = None
peak = frozen = count = 0
while frame := p.stdout.read(96*54):
    assert len(frame) == 96*54 and max(frame)-min(frame)>14, count
    if previous:
        delta = sum(abs(a-b) for a,b in zip(frame, previous))/len(frame)
        peak = max(peak,delta)
        frozen = frozen+1 if delta == 0 else 0
        assert delta < 52 and frozen < 6, (count,delta,frozen)
    previous = frame
    count += 1
assert p.wait()==0 and count==652, count
print(f"{count} frames, peak mean absolute luminance change {peak:.2f}/255")
