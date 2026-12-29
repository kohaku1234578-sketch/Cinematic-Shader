import re,sys
from pathlib import Path
from playwright.sync_api import sync_playwright
EXE="/opt/pw-browsers/chromium_headless_shell-1228/chrome-headless-shell-linux64/chrome-headless-shell"
root=Path(sys.argv[1])
def resolve(path):
    return re.sub(r'#include\s+"([^"]+)"',lambda m:resolve(root/m.group(1).lstrip('/')),path.read_text())
VSHIM='''#version 300 es
precision highp float; precision highp int; precision highp sampler2D;
in vec4 cv_Vertex; in vec3 cv_Normal; in vec4 cv_Color; in vec4 cv_MTC0; in vec4 cv_MTC1;
uniform mat4 cv_MV; uniform mat4 cv_P; uniform mat3 cv_NM; uniform mat4 cv_TM[3];
'''
FSHIM='#version 300 es\nprecision highp float; precision highp int; precision highp sampler2D;\n'
REPL=[('gl_ModelViewMatrix','cv_MV'),('gl_ProjectionMatrix','cv_P'),('gl_NormalMatrix','cv_NM'),
('gl_TextureMatrix','cv_TM'),('gl_MultiTexCoord0','cv_MTC0'),('gl_MultiTexCoord1','cv_MTC1'),
('gl_Vertex','cv_Vertex'),('gl_Normal','cv_Normal'),('gl_Color','cv_Color'),('ftransform()','(cv_P*cv_MV*cv_Vertex)')]
def tr(src,stage,undefs=(),sets=()):
    assert src.startswith('#version 330 compatibility')
    src=src.split('\n',1)[1]
    for u in undefs: src=re.sub(r'(?m)^#define\s+'+u+r'\b.*$','// undef '+u,src)
    for k,v in sets: src=re.sub(r'(?m)^#define\s+'+k+r'\s+\S+',f'#define {k} {v}',src)
    for a,b in REPL: src=src.replace(a,b)
    return (VSHIM if stage=='v' else FSHIM)+src
st=(root/'lib/settings.glsl').read_text()
toggles=re.findall(r'(?m)^#define\s+([A-Z_0-9]+)\s*(?://.*)?$',st)
selects=[(m.group(1),m.group(2).split()) for m in re.finditer(r'(?m)^#define\s+([A-Z_0-9]+)\s+-?\d+\s*//\s*\[([-\d\s]+)\]',st)]
jobs=[]
for name in sorted({p.stem for p in root.glob('*.fsh')}):
    v=resolve(root/(name+'.vsh'));f=resolve(root/(name+'.fsh'))
    used=[t for t in toggles if re.search(r'\b'+t+r'\b',v+f)]
    variants=[((),())]+[((t,),()) for t in used]+[(tuple(used),())]
    for k,vals in selects:
        if re.search(r'#if[^\n]*\b'+k+r'\b',v+f): variants+=[((),((k,x),)) for x in vals]
    for u,s in variants: jobs.append({'name':name,'undef':list(u),'v':tr(v,'v',u,s),'f':tr(f,'f',u,s)})
JS='''(jobs)=>{const c=document.createElement('canvas');const gl=c.getContext('webgl2');const out=[];
for(const j of jobs){const r={name:j.name,undef:j.undef,err:''};
 const vs=gl.createShader(gl.VERTEX_SHADER);gl.shaderSource(vs,j.v);gl.compileShader(vs);
 if(!gl.getShaderParameter(vs,gl.COMPILE_STATUS))r.err+='VSH: '+gl.getShaderInfoLog(vs);
 const fs=gl.createShader(gl.FRAGMENT_SHADER);gl.shaderSource(fs,j.f);gl.compileShader(fs);
 if(!gl.getShaderParameter(fs,gl.COMPILE_STATUS))r.err+='FSH: '+gl.getShaderInfoLog(fs);
 if(!r.err){const p=gl.createProgram();gl.attachShader(p,vs);gl.attachShader(p,fs);gl.linkProgram(p);
  if(!gl.getProgramParameter(p,gl.LINK_STATUS))r.err+='LINK: '+gl.getProgramInfoLog(p);}
 out.push(r);}return out;}'''
with sync_playwright() as p:
    b=p.chromium.launch(executable_path=EXE,args=["--use-gl=angle","--use-angle=swiftshader","--enable-unsafe-swiftshader"])
    res=b.new_page().evaluate(JS,jobs); b.close()
bad=[r for r in res if r['err']]; seen=set()
for r in bad:
    k=(r['name'],r['err'])
    if k in seen: continue
    seen.add(k); print('==',r['name'],r['undef']); print(r['err'][:1200])
print(f"compiled {len(res)} program variants, {len(bad)} failing")
