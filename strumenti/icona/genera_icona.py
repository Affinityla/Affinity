import random
random.seed(7)
stelle=[]
for i in range(150):
    x,y=random.uniform(0,1024),random.uniform(0,1024)
    r=random.choice([1,1,1.3,1.6,2.2])
    o=random.uniform(.25,.9)
    c=random.choice(['#ffffff','#ffffff','#cfe9ff','#ffe9c2'])
    stelle.append(f'<circle cx="{x:.0f}" cy="{y:.0f}" r="{r}" fill="{c}" opacity="{o:.2f}"/>')
S="\n".join(stelle)
A=(512,212); L=(286,800); R=(738,800); CL=(386,548); CR=(638,548)
def ln(p,q): return f'M{p[0]},{p[1]} L{q[0]},{q[1]}'
linee=" ".join([ln(A,CL),ln(CL,L),ln(A,CR),ln(CR,R),ln(CL,CR)])
def scintilla(x,y,s,col):
    return f'<path d="M{x},{y-s} Q{x+s*.12},{y-s*.12} {x+s},{y} Q{x+s*.12},{y+s*.12} {x},{y+s} Q{x-s*.12},{y+s*.12} {x-s},{y} Q{x-s*.12},{y-s*.12} {x},{y-s}Z" fill="{col}"/>'
svg=f'''<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
<defs>
 <radialGradient id="cielo" cx="50%" cy="44%" r="75%">
  <stop offset="0" stop-color="#2d2166"/><stop offset=".45" stop-color="#151040"/><stop offset="1" stop-color="#05040f"/>
 </radialGradient>
 <radialGradient id="neb1" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#7b5cff" stop-opacity=".55"/><stop offset="1" stop-color="#7b5cff" stop-opacity="0"/></radialGradient>
 <radialGradient id="neb2" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#2fc6e6" stop-opacity=".35"/><stop offset="1" stop-color="#2fc6e6" stop-opacity="0"/></radialGradient>
 <radialGradient id="neb3" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#e9a84d" stop-opacity=".30"/><stop offset="1" stop-color="#e9a84d" stop-opacity="0"/></radialGradient>
 <linearGradient id="oro" x1="0" y1="0" x2="0" y2="1">
  <stop offset="0" stop-color="#fff4d6"/><stop offset=".3" stop-color="#f3d18f"/><stop offset=".7" stop-color="#e0a955"/><stop offset="1" stop-color="#b9792f"/>
 </linearGradient>
 <linearGradient id="orbita" x1="0" y1="0" x2="1" y2="0">
  <stop offset="0" stop-color="#71e1f4"/><stop offset=".45" stop-color="#bff3ff"/>
  <stop offset=".7" stop-color="#ffe7b0"/><stop offset="1" stop-color="#e9c88d"/>
 </linearGradient>
 <radialGradient id="nodo" cx="40%" cy="35%" r="65%"><stop offset="0" stop-color="#ffffff"/><stop offset=".45" stop-color="#fff0c7"/><stop offset="1" stop-color="#d9a55a"/></radialGradient>
 <radialGradient id="nodoC" cx="40%" cy="35%" r="65%"><stop offset="0" stop-color="#ffffff"/><stop offset=".45" stop-color="#bdf4ff"/><stop offset="1" stop-color="#3ab9da"/></radialGradient>
 <radialGradient id="alone" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#ffe3a3" stop-opacity=".9"/><stop offset=".35" stop-color="#ffcf7a" stop-opacity=".35"/><stop offset="1" stop-color="#ffcf7a" stop-opacity="0"/></radialGradient>
 <radialGradient id="aloneC" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#a8f1ff" stop-opacity=".9"/><stop offset=".35" stop-color="#71e1f4" stop-opacity=".35"/><stop offset="1" stop-color="#71e1f4" stop-opacity="0"/></radialGradient>
 <filter id="bagliore" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="14"/></filter>
 <filter id="bagliore2" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur stdDeviation="5"/></filter>
 <filter id="sfuma"><feGaussianBlur stdDeviation="40"/></filter>
 <clipPath id="davanti"><rect x="0" y="560" width="1024" height="464"/></clipPath>
 <clipPath id="dietro"><rect x="0" y="0" width="1024" height="560"/></clipPath>
</defs>
<rect width="1024" height="1024" fill="url(#cielo)"/>
<g filter="url(#sfuma)">
 <ellipse cx="250" cy="300" rx="330" ry="230" fill="url(#neb1)"/>
 <ellipse cx="820" cy="760" rx="320" ry="240" fill="url(#neb2)"/>
 <ellipse cx="560" cy="520" rx="300" ry="300" fill="url(#neb3)"/>
</g>
{S}
<!-- orbita dietro -->
<g transform="rotate(-18 512 560)" clip-path="url(#dietro)">
 <ellipse cx="512" cy="560" rx="430" ry="138" fill="none" stroke="url(#orbita)" stroke-width="8" opacity=".5"/>
</g>
<!-- A: bagliore -->
<path d="{linee}" stroke="#ffcf7a" stroke-width="64" stroke-linecap="round" fill="none" opacity=".45" filter="url(#bagliore)"/>
<path d="{linee}" stroke="url(#oro)" stroke-width="36" stroke-linecap="round" stroke-linejoin="round" fill="none"/>
<path d="{linee}" stroke="#fffaf0" stroke-width="6" stroke-linecap="round" fill="none" opacity=".6"/>
<!-- orbita davanti -->
<g transform="rotate(-18 512 560)">
 <g clip-path="url(#davanti)">
  <ellipse cx="512" cy="560" rx="430" ry="138" fill="none" stroke="#ffe0a0" stroke-width="22" opacity=".35" filter="url(#bagliore2)"/>
  <ellipse cx="512" cy="560" rx="430" ry="138" fill="none" stroke="url(#orbita)" stroke-width="10"/>
 </g>
 <circle cx="{512+430*0.71:.0f}" cy="{560+138*0.70:.0f}" r="34" fill="url(#aloneC)"/>
 <circle cx="{512+430*0.71:.0f}" cy="{560+138*0.70:.0f}" r="12" fill="url(#nodoC)"/>
</g>
<!-- nodi -->
<circle cx="{A[0]}" cy="{A[1]}" r="120" fill="url(#alone)"/>
<circle cx="{L[0]}" cy="{L[1]}" r="85" fill="url(#alone)"/>
<circle cx="{R[0]}" cy="{R[1]}" r="85" fill="url(#alone)"/>
<circle cx="{CL[0]}" cy="{CL[1]}" r="80" fill="url(#aloneC)"/>
<circle cx="{CR[0]}" cy="{CR[1]}" r="80" fill="url(#aloneC)"/>
<circle cx="{A[0]}" cy="{A[1]}" r="44" fill="url(#nodo)"/>
<circle cx="{L[0]}" cy="{L[1]}" r="34" fill="url(#nodo)"/>
<circle cx="{R[0]}" cy="{R[1]}" r="34" fill="url(#nodo)"/>
<circle cx="{CL[0]}" cy="{CL[1]}" r="28" fill="url(#nodoC)"/>
<circle cx="{CR[0]}" cy="{CR[1]}" r="28" fill="url(#nodoC)"/>
{scintilla(A[0],A[1],105,'#ffffff')}
<g opacity=".8">{scintilla(170,190,18,'#cfe9ff')}{scintilla(860,250,22,'#ffe9c2')}{scintilla(140,840,14,'#ffe9c2')}</g>
</svg>'''
open('icona.svg','w').write(svg)
open('pagina.html','w').write('<html><body style="margin:0;background:#000">'+svg+'</body></html>')
