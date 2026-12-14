import json,re,html,collections,os,glob
S='screens/'
c=json.load(open(S+'canvas.json')); B=c['boards']; notes=c['notes']
FOLDER={'v1':'1-v1-original','v2':'2-v2-flat','glass':'3-glass','clay':'4-clay','soft':'5-soft','bold':'6-bold','aurora':'7-aurora','single':'8-v2-single-screens'}
loc={os.path.basename(p):p[len(S):] for p in glob.glob(S+'*/*.dc.html')}
def text(f):
    s=open(S+loc[f]).read(); s=s.split('<x-dc>',1)[-1].split('</x-dc>',1)[0]
    s=re.sub(r'<helmet>.*?</helmet>','',s,flags=re.S); s=re.sub(r'<svg.*?</svg>','',s,flags=re.S); s=re.sub(r'<style.*?</style>','',s,flags=re.S)
    s=re.sub(r'<br\s*/?>|</div>|</p>|</li>|</label>',' \n',s); s=re.sub(r'<[^>]+>',' ',s); s=html.unescape(s)
    s=re.sub(r'[ \t]+',' ',s); s=re.sub(r'\s*\n\s*','\n',s); s=re.sub(r'\n+','\n',s); return s.strip()
def links(f): return sorted(set(os.path.basename(x) for x in re.findall(r'href="([\w./-]+\.dc\.html)"',open(S+loc[f]).read()))-{f})
def sec_of(pid,y):
    t=None
    for n in sorted([n for n in notes.values() if n['page']==pid],key=lambda n:n['y']):
        if n['y']<=y: t=n['text']
    return t
single=sorted([(k,v) for k,v in B.items() if v['page']=='single'],key=lambda kv:(kv[1]['y'],kv[1]['x']))
v1={k:v for k,v in B.items() if v['page']=='v1'}
idx=['# OddsClub mobile — screen index (generated)\n',
'Generated from `screens/canvas.json` and the screen files by the script described in `docs/MOBILE-APP-DESIGN.md` §11. Paths are relative to `design/mobile/screens/`.\n',
'## Folders = the pages of the design canvas\n','| Folder | Canvas page | What is in it | Files |','|---|---|---|---|']
desc={'1-v1-original':'First design: claret colours hard-coded, one screen per file. Superseded by V2 — reference only.',
'2-v2-flat':'V2 in the **Flat** style: one big board per group of screens (start, chat list, conversation…, 20 boards), each drawn once per **board palette** (5 rows: Tropical jewel, Deep ocean, Vintage harbour, Warm earth, Sunset), plus `V2-Colours` (the chat list in all 8 app themes).',
'3-glass':'Same flows in the **Glass** style (frosted layers over colour): 7 boards × 5 board palettes + `Glass-Colours` (8 app themes).',
'4-clay':'**Clay** style (soft, puffy, touchable): 7 boards × 5 board palettes + `Clay-Colours` (8 app themes).',
'5-soft':'**Soft UI** style (shapes pressed from the surface): 7 boards × 5 board palettes + `Soft-Colours` (8 app themes).',
'6-bold':'**Bold** style (`data-st="brutal"`: hard edges, solid shadows): 7 boards × 5 board palettes + `Bold-Colours` (8 app themes).',
'7-aurora':'**Aurora** style (moving colour behind glass): 7 boards × 5 board palettes + `Aurora-Colours` (8 app themes).',
'8-v2-single-screens':'**The source to build from**: every V2 screen as its own file (390×844 phone), with the palette and style switchable. Codes A1…N2.'}
pname={p['id']:p['name'] for p in c['pages']}
for pid,fd in FOLDER.items(): idx.append(f"| `{fd}/` | {pname[pid]} | {desc[fd]} | {len(os.listdir(S+fd))} |")
cur=None; nav=[]; txt=[]
for k,v in single:
    s=sec_of('single',v['y']).replace('V2 · ','')
    if s!=cur: idx.append(f'\n## {s}\n\n| Code | Screen | File (8-v2-single-screens/) | V1 twin (1-v1-original/) | Size | Goes to |\n|---|---|---|---|---|---|'); cur=s
    code,_,name=v['title'].replace('v2 ','',1).partition(' ')
    tw=k.replace('V2-','',1); L=links(k)
    idx.append(f"| {code} | {name} | `{k}` | {('`'+tw+'`') if tw in v1 else '—'} | {v['w']}×{v['h']} | {', '.join(x.replace('V2-','').replace('.dc.html','') for x in L) or '—'} |")
    nav.append((code,name,k,L)); txt.append(f'\n## {code} · {name}\n`8-v2-single-screens/{k}`\n\n```\n{text(k)}\n```')
for pid in ['v2','glass','clay','soft','bold','aurora']:
    idx.append(f'\n## {pname[pid]} boards (`{FOLDER[pid]}/`)\n\n| Board | File | Size |\n|---|---|---|')
    for k,v in sorted([(k,v) for k,v in B.items() if v['page']==pid],key=lambda kv:(kv[1]['y'],kv[1]['x'])): idx.append(f"| {v['title']} | `{k}` | {v['w']}×{v['h']} |")
    col=[f for f in os.listdir(S+FOLDER[pid]) if 'Colours' in f]; idx.append(f"| All 8 palettes side by side | `{col[0]}` | — |")
idx.append('\n## V1 boards (`1-v1-original/`)\n\nSame codes and names as V2 (V1 file = V2 file without `V2-`). Titles:\n')
for k,v in sorted(v1.items(),key=lambda kv:(kv[1]['y'],kv[1]['x'])): idx.append(f"- `{k}` — {v['title']}")
open('SCREENS-INDEX.md','w').write('\n'.join(idx)+'\n')
byfile={k:code for code,_,k,_ in nav}; inbound=collections.Counter()
m=['# Navigation map (generated)\n','Every link in the V2 prototype (`8-v2-single-screens/`): from → to. Screens nothing links to are reached from the system (notification, deep link, gesture, incoming call) or are state variants.\n']
for code,name,k,L in nav:
    for x in L: inbound[x]+=1
    m.append(f"- **{code} {name}** → "+('; '.join(f"{byfile.get(x,'?')} {x.replace('V2-','').replace('.dc.html','')}" for x in L) or '(no links)'))
m.append('\n## Not linked from any other screen\n\n'+', '.join(f"{code} {name}" for code,name,k,_ in nav if inbound[k]==0))
open('NAVIGATION.md','w').write('\n'.join(m)+'\n')
open('SCREEN-TEXT.md','w').write('# Screen text (generated)\n\nAll visible words of every V2 screen, in reading order, so copy, labels and sample data can be searched without opening the HTML. People, teams and numbers in it (Ana Ruiz, Harbour City, 2–1…) are sample data, not real.\n'+'\n'.join(txt)+'\n')
print('ok',len(nav))
