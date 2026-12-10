"""Synthesize the five original, short arcade cues using only the standard library."""
import math
import wave
import struct
from pathlib import Path

root = Path(__file__).resolve().parents[1] / 'assets' / 'audio'
root.mkdir(exist_ok=True)
for name, notes in {
    'start': [(330,.075),(494,.075),(660,.16)],
    'draw': [(495,.045)],
    'claim': [(523,.065),(784,.13)],
    'clear': [(392,.07),(494,.07),(587,.07),(784,.10),(988,.24)],
    'loss': [(247,.10),(196,.10),(124,.21)],
}.items():
    samples=[]
    for freq,length in notes:
        for i in range(int(22050*length)):
            t=i/22050
            envelope=min(1,t/.006)*min(1,(length-t)/.035)*math.exp(-2*t/length)
            phase=2*math.pi*freq*t
            waveform=math.sin(phase)+.22*math.sin(phase*2)+.08*math.sin(phase*5)
            samples.append(int(11000*envelope*waveform))
    with wave.open(str(root/(name+'.wav')),'wb') as w:
        w.setparams((1,2,22050,0,'NONE','not compressed'))
        w.writeframes(struct.pack('<'+'h'*len(samples),*samples))
