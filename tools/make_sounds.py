"""Generates simple placeholder sound effects for the game (all synthesized, no samples)."""
import struct, sys, numpy as np
SR = 22050
rng = np.random.default_rng(15)
OUT = sys.argv[1]

def t(sec): return np.arange(int(SR*sec))/SR
def env(n, attack=0.005, release=None):
    e = np.ones(n); a = max(1,int(attack*SR)); e[:a] = np.linspace(0,1,a)
    if release: r=int(release*SR); e[-r:] *= np.linspace(1,0,r)
    return e
def lowpass(x, a):  # one-pole, a in (0,1): smaller = darker
    y = np.empty_like(x); acc=0.0
    for i,v in enumerate(x): acc += a*(v-acc); y[i]=acc
    return y
def norm(x, peak=0.8): return x/ (np.max(np.abs(x))+1e-9) * peak

def write(name, x, loop=False):
    x = np.clip(x, -1, 1); data = (x*32767).astype('<i2').tobytes()
    chunks = b'fmt ' + struct.pack('<IHHIIHH', 16, 1, 1, SR, SR*2, 2, 16)
    chunks += b'data' + struct.pack('<I', len(data)) + data
    if loop:  # 'smpl' chunk so Godot's importer can also detect the loop
        smpl = struct.pack('<9I', 0,0,int(1e9/SR),60,0,0,0,1,0) + struct.pack('<6I', 0,0,0,len(x)-1,0,0)
        chunks += b'smpl' + struct.pack('<I', len(smpl)) + smpl
    with open(f'{OUT}/{name}.wav','wb') as f:
        f.write(b'RIFF' + struct.pack('<I', 4+len(chunks)) + b'WAVE' + chunks)

def seamless(x, fade=0.25):
    n=int(fade*SR); head=x[:n].copy(); x=x[n:].copy()
    x[-n:] = x[-n:]*np.linspace(1,0,n) + head*np.linspace(0,1,n); return x

# Fire: low roar + crackles
n=len(t(4.25)); roar = lowpass(rng.standard_normal(n), 0.02); roar = norm(roar,0.5)
crack = np.zeros(n)
for _ in range(90):
    p=rng.integers(0,n-800); L=rng.integers(80,600)
    crack[p:p+L] += rng.standard_normal(L)*np.exp(-np.arange(L)/(L/5))*rng.uniform(0.2,0.9)
fire = roar + 0.6*np.diff(np.concatenate([[0],crack]))*3
write('fire_loop', norm(seamless(fire),0.7), loop=True)

# Rotor: blade thumps at 11 Hz over a hum (2 s = whole number of thumps)
x=t(2.0); n=len(x); noise=lowpass(rng.standard_normal(n),0.08)
thump = (0.5+0.5*np.cos(2*np.pi*11*x))**6
rotor = noise*thump*1.5 + 0.25*np.sin(2*np.pi*55*x) + 0.1*np.sin(2*np.pi*110*x)
write('rotor', norm(rotor,0.7), loop=True)

# Splash: bright noise burst with fast decay + bubbles
x=t(0.9); n=len(x); s=np.diff(np.concatenate([[0],rng.standard_normal(n)]))*np.exp(-x*6)
for _ in range(8):
    f=rng.uniform(400,900); d=rng.uniform(0,0.4); b=np.where(x>d, np.sin(2*np.pi*f*(x-d)*(1+2*(x-d)))*np.exp(-(x-d)*25),0)
    s += 0.3*b
write('splash', norm(s*env(n,0.002,0.1),0.8))

# CO2 hiss
x=t(1.2); n=len(x); h=np.diff(np.concatenate([[0],rng.standard_normal(n)]))
write('hiss', norm(h*env(n,0.03,0.5)*0.6,0.6))

# Rescue chime: C E G C arpeggio
x=t(0.7); out=np.zeros(len(x))
for i,f in enumerate([523.25,659.25,783.99,1046.5]):
    d=i*0.07; m=x>d; tt=x[m]-d; out[m]+= np.sin(2*np.pi*f*tt)*np.exp(-tt*6)*0.5
write('rescue', norm(out,0.7))

# Fall: descending whistle, then distant thud
x=t(1.5); f=np.linspace(1300,250,len(x)); ph=2*np.cumsum(np.pi*f/SR)
fall=np.sin(ph)*np.where(x<1.2,1,0)*0.4*env(len(x),0.02)
thud=np.where(x>1.2, np.sin(2*np.pi*60*(x-1.2))*np.exp(-(x-1.2)*15),0)
write('fall', norm(fall+thud*0.8,0.7))

# Warning: two beeps
x=t(0.45); b=np.sign(np.sin(2*np.pi*880*x))*0.3
gate=((x<0.15)|((x>0.25)&(x<0.4))).astype(float)
write('warning', norm(lowpass(b*gate,0.3),0.5))

# Shield clang: inharmonic partials
x=t(0.6); c=sum(np.sin(2*np.pi*f*x)*np.exp(-x*k) for f,k in [(523,6),(1312,9),(2093,12),(2950,16)])
write('shield', norm(c,0.6))

# Spotter radio chirp
x=t(0.45); r=np.where(x<0.12,np.sin(2*np.pi*1200*x),0)+np.where((x>0.18)&(x<0.3),np.sin(2*np.pi*1600*x),0)
r+=0.15*rng.standard_normal(len(x))*np.where(x<0.32,1,0)
write('stall', norm(r,0.5))

def tune(notes, dur, wave='tri'):
    out=[]
    for f,d in notes:
        x=t(d); 
        w = 2/np.pi*np.arcsin(np.sin(2*np.pi*f*x)) if f>0 else np.zeros(len(x))
        out.append(w*env(len(x),0.01,min(0.08,d/2)))
    return np.concatenate(out)
write('win', norm(tune([(523.25,0.15),(659.25,0.15),(783.99,0.15),(1046.5,0.5),(0,0.05),(987.77,0.15),(1046.5,0.6)],0),0.6))
write('lose', norm(tune([(392,0.3),(369.99,0.3),(349.23,0.3),(261.63,0.8)],0),0.6))
print("ok")
