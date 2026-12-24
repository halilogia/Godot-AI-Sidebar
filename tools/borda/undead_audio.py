# Usage: python undead_audio.py <folder with zombie-N.wav> <project>/assets/audio/undead
# Groups the zombie recordings, mono, same loudness, small fades.
import wave,sys,array,math,os
src,dst=sys.argv[1:3]; os.makedirs(dst,exist_ok=True)
sets={"groan":[16,17,18,19,20,21],"growl":[1,8,9,12,15,23],"attack":[3,5,7,10,11,13],"die":[2,4,14,22]}
for key,ids in sets.items():
    for n,i in enumerate(ids,1):
        w=wave.open(os.path.join(src,"zombie-%d.wav"%i)); raw=w.readframes(w.getnframes()); c=w.getnchannels(); k=w.getsampwidth()
        a=[int.from_bytes(raw[j+k-2:j+k],"little",signed=True) for j in range(0,len(raw),k)]
        m=[sum(a[j:j+c])/c for j in range(0,len(a),c)]
        rate=w.getframerate(); size=rate//50
        loud=sorted((math.sqrt(sum(v*v for v in m[j:j+size])/size) for j in range(0,len(m)-size,size)),reverse=True)
        level=sum(loud[:8])/len(loud[:8]); gain=min(5200/level,29000/max(abs(v) for v in m)); f=rate//100
        out=array.array("h",(int(v*gain*min(1,j/f,(len(m)-1-j)/(f*4))) for j,v in enumerate(m)))
        o=wave.open(os.path.join(dst,"%s_%d.wav"%(key,n)),"wb"); o.setnchannels(1); o.setsampwidth(2); o.setframerate(rate); o.writeframes(out.tobytes()); o.close()
        zc=sum(1 for x,y in zip(m,m[1:]) if x*y<0)/len(m)*rate/2
        print(key,n,i,"%.2fs"%(len(m)/rate),"gain %.2f"%gain,"zc %d"%zc)
