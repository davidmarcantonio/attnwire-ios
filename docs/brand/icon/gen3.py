import json, random, sys
S=1024
ROWS=["..###..",
      ".##.##.",
      ".##.##.",
      "##...##",
      "#######",
      "##...##",
      "##...##"]
PAL={
 'light': dict(bg=('#5330A0','#1B0C40'), halo='#7A55E0', g=('#D6FFEC','#3DF5A0','#14B877'), hot='#F2FFF8', p=('#B49BFF','#6A48D0'), glow='#3DF5A0', plate='#1A0B3D', edge='#8F72F0', dot='#C9B8FF', trace='#5EF2B0'),
 'dark':  dict(bg=('#1E1730','#07050D'), halo='#3A2A70', g=('#B6FADA','#2FDC92','#0F9A62'), hot='#E8FFF4', p=('#9578F5','#4E35A8'), glow='#34E39A', plate='#0E0A18', edge='#4A3A86', dot='#8D7AD0', trace='#34E39A'),
 'paper': dict(bg=('#FBFAF7','#ECE8F4'), halo='#FFFFFF', g=('#8B63F0','#5A2FC8','#3A1A8F'), hot='#C9B8FF', p=('#CFC4EE','#B3A4E0'), glow='#7A55E0', plate='#E3DDF2', edge='#FFFFFF', dot='#9C8CCF', trace='#6A44D8'),
 'tinted':dict(bg=('#0A0A0A','#000000'), halo='#2A2A2A', g=('#FFFFFF','#E4E4E4','#BDBDBD'), hot='#FFFFFF', p=('#8C8C8C','#5A5A5A'), glow='#FFFFFF', plate='#0C0C0C', edge='#3A3A3A', dot='#9A9A9A', trace='#D0D0D0'),
}
def build(v):
    c=PAL[v]; n=7; margin=158; gap=22
    cell=(S-2*margin-(n-1)*gap)/n; rx=cell*0.26; rnd=random.Random(11)
    pos=lambda r,k:(margin+k*(cell+gap), margin+r*(cell+gap))
    lit=[(r,k) for r in range(n) for k in range(n) if ROWS[r][k]=='#']
    L=set(lit)
    d=[]
    d.append(f'<linearGradient id="bg" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="{c["bg"][0]}"/><stop offset="1" stop-color="{c["bg"][1]}"/></linearGradient>')
    d.append(f'<radialGradient id="halo" cx="0.5" cy="0.45" r="0.5"><stop offset="0" stop-color="{c["halo"]}" stop-opacity="0.75"/><stop offset="1" stop-color="{c["halo"]}" stop-opacity="0"/></radialGradient>')
    d.append(f'<linearGradient id="lit" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c["g"][0]}"/><stop offset="0.45" stop-color="{c["g"][1]}"/><stop offset="1" stop-color="{c["g"][2]}"/></linearGradient>')
    d.append(f'<linearGradient id="unlit" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{c["p"][0]}"/><stop offset="1" stop-color="{c["p"][1]}"/></linearGradient>')
    d.append('<linearGradient id="sheen" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff" stop-opacity="0.55"/><stop offset="0.38" stop-color="#fff" stop-opacity="0.06"/><stop offset="0.39" stop-color="#fff" stop-opacity="0"/></linearGradient>')
    d.append('<linearGradient id="shade" x1="0" y1="0" x2="0" y2="1"><stop offset="0.6" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.28"/></linearGradient>')
    d.append(f'<radialGradient id="core" cx="0.5" cy="0.45" r="0.5"><stop offset="0" stop-color="{c["hot"]}" stop-opacity="0.95"/><stop offset="1" stop-color="{c["hot"]}" stop-opacity="0"/></radialGradient>')
    d.append(f'<filter id="glow" x="-60%" y="-60%" width="220%" height="220%"><feGaussianBlur stdDeviation="{cell*0.42:.1f}"/></filter>')
    d.append('<filter id="soft" x="-20%" y="-20%" width="140%" height="140%"><feGaussianBlur stdDeviation="3"/></filter>')
    d.append('<filter id="drop" x="-20%" y="-20%" width="140%" height="160%"><feDropShadow dx="0" dy="6" stdDeviation="6" flood-color="#000" flood-opacity="0.45"/></filter>')
    d.append('<radialGradient id="vig" cx="0.5" cy="0.4" r="0.78"><stop offset="0.62" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.4"/></radialGradient>')
    b=[f'<rect width="{S}" height="{S}" fill="url(#bg)"/>', f'<rect width="{S}" height="{S}" fill="url(#halo)"/>']
    # recessed plate with bevel edge
    pm=margin-gap*1.7; pw=S-2*pm; prx=rx*1.9
    b.append(f'<rect x="{pm}" y="{pm+4}" width="{pw}" height="{pw}" rx="{prx}" fill="#000" opacity="0.35" filter="url(#soft)"/>')
    b.append(f'<rect x="{pm}" y="{pm}" width="{pw}" height="{pw}" rx="{prx}" fill="{c["plate"]}" opacity="0.72"/>')
    b.append(f'<rect x="{pm+1.5}" y="{pm+1.5}" width="{pw-3}" height="{pw-3}" rx="{prx}" fill="none" stroke="{c["edge"]}" stroke-width="3" opacity="0.55"/>')
    # fine dot sub-grid at the gutter crossings
    for r in range(n+1):
        for k in range(n+1):
            x=margin+k*(cell+gap)-gap/2; y=margin+r*(cell+gap)-gap/2
            if 0<r<n and 0<k<n: b.append(f'<circle cx="{x:.1f}" cy="{y:.1f}" r="3.2" fill="{c["dot"]}" opacity="0.35"/>')
    # wire traces between neighbouring lit cells (sit in the gutters, under the cells)
    tr=[]
    for (r,k) in lit:
        x,y=pos(r,k); cx,cy=x+cell/2,y+cell/2
        for dr,dk in ((0,1),(1,0)):
            if (r+dr,k+dk) in L:
                x2,y2=pos(r+dr,k+dk)
                tr.append(f'<line x1="{cx:.1f}" y1="{cy:.1f}" x2="{x2+cell/2:.1f}" y2="{y2+cell/2:.1f}" stroke="{c["trace"]}" stroke-width="10" stroke-linecap="round"/>')
    b.append(f'<g opacity="0.85">{"".join(tr)}</g>')
    # glow under the A
    weight={}
    for (r,k) in lit:
        weight[(r,k)]=max(0.55, 1.0-0.075*r + rnd.uniform(-0.08,0.04))
    weight[(0,3)]=1.0; weight[(0,2)]=0.97; weight[(0,4)]=0.97; weight[(4,3)]=0.95
    g=''.join(f'<rect x="{pos(r,k)[0]:.1f}" y="{pos(r,k)[1]:.1f}" width="{cell:.1f}" height="{cell:.1f}" rx="{rx:.1f}" fill="{c["glow"]}" opacity="{0.6*weight[(r,k)]:.2f}"/>' for r,k in lit)
    b.append(f'<g filter="url(#glow)">{g}</g>')
    for r in range(n):
        for k in range(n):
            x,y=pos(r,k); R=f'x="{x:.1f}" y="{y:.1f}" width="{cell:.1f}" height="{cell:.1f}" rx="{rx:.1f}"'
            if (r,k) in L:
                a=weight[(r,k)]
                b.append(f'<g filter="url(#drop)"><rect {R} fill="url(#lit)" opacity="{0.7+0.3*a:.2f}"/></g>')
                b.append(f'<rect {R} fill="url(#shade)"/>')
                if a>0.9: b.append(f'<rect {R} fill="url(#core)" opacity="{(a-0.85)*5:.2f}"/>')
                ins=cell*0.09
                b.append(f'<rect x="{x+ins:.1f}" y="{y+ins*0.7:.1f}" width="{cell-2*ins:.1f}" height="{cell*0.5:.1f}" rx="{rx*0.75:.1f}" fill="url(#sheen)"/>')
                b.append(f'<rect x="{x+1.5:.1f}" y="{y+1.5:.1f}" width="{cell-3:.1f}" height="{cell-3:.1f}" rx="{rx:.1f}" fill="none" stroke="#fff" stroke-opacity="0.35" stroke-width="3"/>')
            else:
                near=min(abs(r-lr)+abs(k-lk) for lr,lk in lit)
                a=max(0.14, 0.40-0.10*near + rnd.uniform(-0.07,0.09))
                b.append(f'<rect {R} fill="url(#unlit)" opacity="{a:.2f}"/>')
                b.append(f'<rect x="{x+1.5:.1f}" y="{y+1.5:.1f}" width="{cell-3:.1f}" height="{cell-3:.1f}" rx="{rx:.1f}" fill="none" stroke="{c["p"][0]}" stroke-opacity="{a*0.9:.2f}" stroke-width="2.5"/>')
                b.append(f'<rect x="{x+cell*0.12:.1f}" y="{y+cell*0.1:.1f}" width="{cell*0.76:.1f}" height="{cell*0.3:.1f}" rx="{rx*0.6:.1f}" fill="#fff" opacity="{a*0.18:.2f}"/>')
    b.append(f'<rect width="{S}" height="{S}" fill="url(#vig)"/>')
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{S}" height="{S}" viewBox="0 0 {S} {S}"><defs>{"".join(d)}</defs>{"".join(b)}</svg>'
for v in PAL: open(f'B1d-{v}.svg','w').write(build(v))
json.dump([['B1d','7x7, detailed']],open('meta.json','w'))
