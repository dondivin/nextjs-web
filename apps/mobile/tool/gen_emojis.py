# Makes assets/emojis.json, the emoji of the emoji tray: Unicode's own list, with the names of CLDR in English and French.
#   python3 tool/gen_emojis.py <folder with the files> assets/emojis.json
# The files (free, licence in assets/emojis.LICENSE.txt):
#   test.txt          https://www.unicode.org/Public/emoji/14.0/emoji-test.txt
#   en.json, fr.json  https://raw.githubusercontent.com/unicode-org/cldr-json/45.0.0/cldr-json/cldr-annotations-full/annotations/<en|fr>/annotations.json
#   end.json, frd.json   …/cldr-annotations-derived-full/annotationsDerived/<en|fr>/annotations.json
# Each emoji: [character, English names, French names, 1 = skin tones + 2 = newer than Android 10 (checked on the phone)]
import json,re,sys
d,out=sys.argv[1:3]
def names(*fs):
    o={}
    for f in fs:
        j=json.load(open(f'{d}/{f}')); a=(j.get('annotations') or j.get('annotationsDerived'))['annotations']
        for k,v in a.items(): o[k]=(v.get('tts',[''])[0],v.get('default',[]))
    return o
en,fr=names('en.json','end.json'),names('fr.json','frd.json')
keys={'Smileys & Emotion':'people','People & Body':'people','Animals & Nature':'animals','Food & Drink':'food','Activities':'activities','Travel & Places':'travel','Objects':'objects','Symbols':'symbols','Flags':'flags'}
order=['people','animals','food','activities','travel','objects','symbols','flags']
T=[0x1F3FB+i for i in range(5)]
rows,all_=[],set()
g=None
for l in open(f'{d}/test.txt',encoding='utf-8'):
    if l.startswith('# group:'): g=l[8:].strip(); continue
    m=re.match(r'([0-9A-F ]+?)\s*; fully-qualified\s*# \S+ E([\d.]+) (.*)',l)
    if not m or g not in keys: continue
    cp=[int(x,16) for x in m[1].split()]; all_.add(tuple(cp))
    if not any(c in T for c in cp): rows.append((keys[g],cp,float(m[2]),m[3].strip()))
def tone(cp,t):
    r=cp[1:]; r=r[1:] if r and r[0]==0xFE0F else r
    return tuple([cp[0],t]+r)
res={k:[] for k in order}; miss=[0,0]
for k,cp,v,n in rows:
    s=''.join(map(chr,cp)); bare=s.replace('\ufe0f','')
    def look(o,i,fallback):
        x=o.get(s) or o.get(bare)
        if not x: miss[i]+=1; return fallback
        words=[w for w in x[1] if w.lower() not in x[0].lower()]
        return '|'.join([x[0] or fallback]+words)
    toned=all(tone(cp,t) in all_ for t in T)
    res[k].append([s,look(en,0,n),look(fr,1,n),(1 if toned else 0)|(2 if v>12.0 else 0)])
json.dump([{'k':k,'e':res[k]} for k in order],open(out,'w',encoding='utf-8'),ensure_ascii=False,separators=(',',':'))
print({k:len(v) for k,v in res.items()},'total',sum(map(len,res.values())),'no name en/fr',miss,'toned',sum(e[3]&1 for v in res.values() for e in v),'newer',sum(e[3]>>1 for v in res.values() for e in v))
