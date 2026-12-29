#ifndef CINE_SKY_GLSL
#define CINE_SKY_GLSL
// d = view-space direction. All celestial maths is done in world space.
#define SKY_MODE_FOG 0      // atmosphere only (terrain fog)
#define SKY_MODE_REFLECT 1  // water reflections: stars become a smooth glow
#define SKY_MODE_FULL 2     // the visible sky

float isMorning(){
    float t=mod(float(worldTime),24000.0);
    return (t>18000.0||t<6000.0)?1.0:0.0;
}
float sunElevationW(){return normalize(mat3(gbufferModelViewInverse)*sunPosition).y;}
float eveningGlow(){
    float h=sunElevationW();
    return (1.0-isMorning())*exp(-((h-0.05)/0.20)*((h-0.05)/0.20));
}
float morningGlow(){
    float h=sunElevationW();
    return isMorning()*exp(-((h-0.05)/0.20)*((h-0.05)/0.20));
}

float hash13(vec3 p3){
    p3=fract(p3*0.1031);
    p3+=dot(p3,p3.zyx+31.32);
    return fract((p3.x+p3.y)*p3.z);
}
vec3 hash33(vec3 p3){
    p3=fract(p3*vec3(0.1031,0.1030,0.0973));
    p3+=dot(p3,p3.yxz+33.33);
    return fract((p3.xxy+p3.yxx)*p3.zyx);
}
float vnoise3(vec3 p){
    vec3 i=floor(p),f=fract(p);
    f=f*f*(3.0-2.0*f);
    float a=hash13(i+vec3(0,0,0)),b=hash13(i+vec3(1,0,0));
    float c=hash13(i+vec3(0,1,0)),e=hash13(i+vec3(1,1,0));
    float g=hash13(i+vec3(0,0,1)),h=hash13(i+vec3(1,0,1));
    float k=hash13(i+vec3(0,1,1)),m=hash13(i+vec3(1,1,1));
    return mix(mix(mix(a,b,f.x),mix(c,e,f.x),f.y),mix(mix(g,h,f.x),mix(k,m,f.x),f.y),f.z);
}
float fbm3(vec3 p,int oct){
    float s=0.0,a=0.5,n=0.0;
    for(int i=0;i<6;i++){
        if(i>=oct) break;
        s+=a*vnoise3(p);
        n+=a;
        p=p*2.03+vec3(17.1,9.3,4.7);
        a*=0.5;
    }
    return s/max(n,1e-4);
}
float moonPhaseBrightness(){
    return max(abs(float(moonPhase)-4.0)/4.0,0.05);
}
void skyFrame(vec3 c,out vec3 t1,out vec3 t2){
    vec3 up=abs(c.y)<0.95?vec3(0.0,1.0,0.0):vec3(1.0,0.0,0.0);
    t1=normalize(cross(up,c));
    t2=cross(c,t1);
}

// ---------------- Giant star (day) ----------------
#ifdef GIANT_SUN
// Huge, close star: churning plasma, sunspots, corona, prominences and tilted rings.
// Returns rgb = emission, a = how much of the sky behind is hidden (opaque body / dense rings).
vec4 giantSun(vec3 wd,vec3 s,vec3 sunTint){
    float c=clamp(dot(wd,s),-1.0,1.0);
    float rS=0.0105*SUN_SIZE*GIANT_SUN_SCALE;
    float theta=acos(c);
    if(theta>rS*4.6) return vec4(0.0);
    vec3 t1,t2;skyFrame(s,t1,t2);
    vec2 p0=vec2(dot(wd,t1),dot(wd,t2));
    float lp=length(p0);
    vec2 p=(lp>1e-6)?p0/lp*theta/rS:vec2(0.0);
    float r=length(p);
    float t=frameTimeCounter;
    vec3 col=vec3(0.0);
    float cover=0.0;

    const float roll=0.45;
    vec2 q=mat2(cos(roll),sin(roll),-sin(roll),cos(roll))*p;
    vec2 qr=vec2(q.x,q.y/0.22);
    float rr=length(qr);
    float ring=0.0;
#ifdef SUN_RINGS
    if(rr>1.45&&rr<4.3){
        float bands=0.55+0.45*sin(rr*23.0)*sin(rr*7.3+1.0);
        float gaps=smoothstep(0.02,0.06,abs(rr-2.35))*smoothstep(0.03,0.08,abs(rr-3.30));
        float edge=smoothstep(1.45,1.62,rr)*(1.0-smoothstep(3.9,4.3,rr));
        float fine=0.70+0.30*vnoise(vec2(rr*90.0,0.5))*vnoise(vec2(rr*31.0,3.1));
        ring=clamp(bands*gaps*edge*fine,0.0,1.0);
    }
#endif
    bool ringBehind=q.y>0.0;
    float ringShadow=ringBehind?mix(0.25,1.0,smoothstep(0.80,1.15,abs(q.x))):1.0;

    float disk=1.0-smoothstep(0.992,1.0,r);
    if(disk>0.0){
        float mu=sqrt(max(1.0-r*r,0.0));
        float limb=0.30+0.70*pow(mu,0.7);
        vec2 w=vec2(vnoise(p*2.6+vec2(t*0.035,0.0)),vnoise(p*2.6+vec2(7.3,-t*0.03)))-0.5;
        vec2 pw=p+w*0.35;
        float cells=fbm3(vec3(pw*4.0,t*0.04),4);
        float gran=fbm3(vec3(pw*18.0,t*0.10),3);
        float plasma=0.55+0.75*cells*cells+0.35*(gran-0.5);
        float spots=1.0-0.75*smoothstep(0.70,0.82,fbm3(vec3(p*1.8,t*0.008)+5.0,3));
        float faculae=smoothstep(0.62,0.80,cells)*(1.0-mu)*0.6;
        vec3 hot=vec3(1.00,0.88,0.66),warm=vec3(1.00,0.55,0.20),cool=vec3(0.75,0.22,0.05);
        vec3 surf=mix(cool,mix(warm,hot,clamp(cells*1.3,0.0,1.0)),clamp(limb*plasma,0.0,1.0));
        surf*=limb*plasma*spots+faculae;
        col+=surf*1.6*disk;
        cover=disk;
    }
    if(r>0.9){
        float ang=atan(p.y,p.x);
        vec2 dirA=vec2(cos(ang),sin(ang));
        float stream=0.6+0.6*vnoise(dirA*4.0+vec2(r*1.2-t*0.15,0.0))*vnoise(dirA*7.0+vec2(3.0,t*0.05));
        float cor=exp(-(r-1.0)*4.0)*stream*CORONA_STRENGTH;
        float promN=vnoise(dirA*9.0+vec2(t*0.12))*vnoise(dirA*23.0+vec2(-t*0.2,r*3.0));
        float prom=smoothstep(0.30,0.55,promN)*exp(-max(r-1.0,0.0)*9.0)*step(0.985,r)*CORONA_STRENGTH;
        col+=(vec3(1.0,0.72,0.42)*cor*0.22+vec3(1.0,0.32,0.12)*prom*1.1)*(1.0-disk);
    }
    if(ring>0.0){
        float lit=0.55+0.45*exp(-(rr-1.45)*0.6);
        vec3 ringCol=mix(vec3(1.0,0.80,0.52),vec3(0.92,0.86,0.80),fract(rr*0.7))*ring*lit*ringShadow;
        float hidden=(ringBehind&&r<1.0)?1.0:0.0;
        if(!ringBehind&&r<1.0) col*=1.0-ring*0.65;
        col+=ringCol*0.95*(1.0-hidden);
        cover=max(cover,ring*0.65*(1.0-hidden));
    }
    return vec4(col*sunTint*mix(vec3(1.0),sunTint,0.7),cover);
}
#endif

// ---------------- Black hole (night, at the moon position) ----------------
#ifdef BLACK_HOLE
vec3 diskColor(float R){
    float heat=clamp(pow(2.2/max(R,0.01),1.5),0.0,1.0);
    vec3 c=mix(vec3(1.00,0.50,0.16),vec3(1.00,0.80,0.45),smoothstep(0.15,0.55,heat));
    return mix(c,vec3(0.82,0.90,1.20),smoothstep(0.60,1.0,heat));
}
float diskEmission(float R,float phi,float t,bool detail){
    if(R<2.2||R>7.5) return 0.0;
    float prof=pow(2.2/R,2.2)*smoothstep(2.2,2.5,R)*(1.0-smoothstep(6.0,7.5,R));
    if(detail){
        float a=phi+t*1.4/pow(R,1.5);
        float streak=0.55+0.9*fbm3(vec3(cos(a),sin(a),0.0)*R*1.8+vec3(0.0,0.0,R*2.5),3);
        prof*=streak;
    }
    return prof*1.8;
}
vec3 blackHole(vec3 wd,vec3 m,bool detail,out float shadowMask,out vec3 lensDir){
    shadowMask=0.0;lensDir=wd;
    float c=dot(wd,m);
    if(c<=0.0) return vec3(0.0);
    float rB=0.03*BLACK_HOLE_SIZE;
    float theta=acos(clamp(c,-1.0,1.0));
    vec3 t1,t2;skyFrame(m,t1,t2);
    vec2 p0=vec2(dot(wd,t1),dot(wd,t2));
    float lp=length(p0);
#ifdef BH_LENSING
    if(theta>1e-5&&lp>1e-6){
        float thE=1.7*rB;
        float beta=theta-thE*thE/theta;
        vec3 perp=(wd-m*c)/lp;
        lensDir=normalize(m*cos(beta)+perp*sin(beta));
    }
#endif
    vec2 p=(lp>1e-6)?p0/lp*theta/rB:vec2(0.0);
    float r=length(p);
    if(r>12.0) return vec3(0.0);
    shadowMask=1.0-smoothstep(0.97,1.03,r);
    float t=frameTimeCounter;
    const float roll=0.18;
    p=mat2(cos(roll),sin(roll),-sin(roll),cos(roll))*p;
    const float ci=0.13;
    vec3 e=vec3(0.0);
    float yd=p.y/ci;
    float R=length(vec2(p.x,yd));
    float phi=atan(yd,p.x);
    bool nearSide=yd<0.0;
    float dop=1.0+BH_DOPPLER*0.6*(-p.x/max(R,1e-3));
    float vis=nearSide?1.0:(1.0-shadowMask);
    e+=diskColor(R)*diskEmission(R,phi,t,detail)*max(dop,0.1)*vis;
    if(r>1.0&&r<3.4){
        float Rs=2.3+(r-1.08)*2.4;
        float ang=atan(p.y,p.x);
        float arc=0.35+0.65*pow(abs(sin(ang)),0.7);
        e+=diskColor(Rs)*diskEmission(Rs,ang+1.7,t,detail)*arc*smoothstep(1.02,1.12,r)*0.75;
    }
    float pr=(r-1.06)/0.025;
    e+=vec3(1.0,0.90,0.75)*exp(-pr*pr)*1.6;
    return e*BLACK_HOLE_BRIGHTNESS;
}
#endif

// ---------------- Milky Way ----------------
vec3 milkyWay(vec3 wd,int oct,out float starBoost,out float extinction){
    float e=radians(MILKY_WAY_ANGLE);
    float az=0.65;
    vec3 n=normalize(vec3(cos(e)*cos(az),sin(e),cos(e)*sin(az)));
    vec3 c0=normalize(cross(vec3(0.0,1.0,0.0),n));
    vec3 up=normalize(cross(n,c0));
    if(up.y<0.0) up=-up;
    vec3 center=normalize(c0*cos(0.45)+up*sin(0.45));
    vec3 e2=cross(n,center);
    float lat=asin(clamp(dot(wd,n),-1.0,1.0));
    float lon=atan(dot(wd,e2),dot(wd,center));
    float band =exp(-lat*lat/(2.0*0.17*0.17));
    float bulge=exp(-lon*lon/(2.0*0.50*0.50)-lat*lat/(2.0*0.24*0.24));
    float along=0.35+0.65*exp(-lon*lon/(2.0*1.7*1.7));
    float cloud=fbm3(wd*3.2,oct);
    float clump=fbm3(wd*9.5+5.0,oct);
    float neb=(band*along+bulge*1.1)*(0.55+0.75*cloud)*(0.80+0.40*clump);
    float laneC=0.03*sin(lon*2.3)+0.05*(fbm3(wd*4.0+11.0,oct)-0.5);
    float lane=exp(-(lat-laneC)*(lat-laneC)/(2.0*0.05*0.05));
    float dustN=fbm3(wd*15.0+23.0,oct);
    float dust=lane*smoothstep(0.28,0.62,dustN+0.12*lane)
              +band*0.45*smoothstep(0.58,0.82,fbm3(wd*26.0+41.0,oct));
    extinction=clamp(1.0-0.60*dust*MILKY_WAY_DUST,0.0,1.0);
    vec3 armCol =vec3(0.62,0.72,1.00);
    vec3 coreCol=vec3(1.00,0.84,0.64);
    vec3 col=mix(armCol,coreCol,clamp(bulge*1.5+0.3*band*cloud,0.0,1.0));
    float hii=smoothstep(0.70,0.90,fbm3(wd*19.0+7.0,oct))*band;
    starBoost=1.0+1.2*band*extinction+0.8*bulge;
    vec3 emission=col*neb*extinction+vec3(1.0,0.38,0.48)*hii*0.15*extinction;
    return emission*0.009*MILKY_WAY_STRENGTH;
}

// ---------------- Stars ----------------
vec3 faceDir(float face,vec2 uv){
    if(face<0.5) return normalize(vec3( 1.0,uv.y,uv.x));
    if(face<1.5) return normalize(vec3(-1.0,uv.y,uv.x));
    if(face<2.5) return normalize(vec3(uv.x, 1.0,uv.y));
    if(face<3.5) return normalize(vec3(uv.x,-1.0,uv.y));
    if(face<4.5) return normalize(vec3(uv.x,uv.y, 1.0));
    return normalize(vec3(uv.x,uv.y,-1.0));
}
vec2 cubeUV(vec3 d,out float face){
    vec3 a=abs(d);
    if(a.x>=a.y&&a.x>=a.z){face=d.x>0.0?0.0:1.0;return d.zy/a.x;}
    if(a.y>=a.z){face=d.y>0.0?2.0:3.0;return d.xz/a.y;}
    face=d.z>0.0?4.0:5.0;return d.xy/a.z;
}
vec3 starColor(float h){
    h=clamp(mix(0.42,h,STAR_COLOR_VARIATION),0.0,1.0);
    vec3 c;
    if(h<0.10)      c=mix(vec3(0.55,0.68,1.00),vec3(0.70,0.80,1.00),h/0.10);
    else if(h<0.35) c=mix(vec3(0.70,0.80,1.00),vec3(1.00,0.98,0.96),(h-0.10)/0.25);
    else if(h<0.65) c=mix(vec3(1.00,0.98,0.96),vec3(1.00,0.90,0.74),(h-0.35)/0.30);
    else if(h<0.88) c=mix(vec3(1.00,0.90,0.74),vec3(1.00,0.70,0.42),(h-0.65)/0.23);
    else            c=mix(vec3(1.00,0.70,0.42),vec3(1.00,0.52,0.30),(h-0.88)/0.12);
    return c/max(dot(c,vec3(0.2126,0.7152,0.0722)),1e-3);
}
vec3 starLayer(vec3 wd,float N,float prob,float fMin,float fMax,float pix,float halo,bool spikes,float seed){
    float face;
    vec2 fuv=cubeUV(wd,face);
    vec2 cell=floor((fuv*0.5+0.5)*N);
    vec3 key=vec3(cell,face*131.0+seed*17.0);
    vec3 h=hash33(key);
    if(h.x>prob) return vec3(0.0);
    float hf=hash13(key+vec3(7.3,1.1,3.7));
    float hc=hash13(key+vec3(3.1,5.7,9.2));
    vec2 sp=(cell+0.25+0.5*h.yz)/N*2.0-1.0;
    vec3 delta=faceDir(face,sp)-wd;
    float dist=length(delta);
    float f=mix(fMin,fMax,pow(hf,6.0));
#if STAR_TWINKLE_ON==1
    float scint=0.5+1.5*(1.0-clamp(wd.y,0.0,1.0));
    f*=1.0+STAR_TWINKLE*0.35*scint*(vnoise(vec2(frameTimeCounter*3.5,hf*251.0+hc*37.0))*2.0-1.0);
#endif
    float sigma=pix*0.55;
    float I=exp(-dist*dist/(2.0*sigma*sigma));
    I+=halo*exp(-dist/(pix*2.0));
#ifdef STAR_SPIKES
    if(spikes){
        vec3 dv=mat3(gbufferModelView)*delta;
        float L=pix*STAR_SPIKE_LENGTH*(0.9+0.5*sqrt(f));
        float w=pix*0.5;
        float sx=exp(-abs(dv.x)/L)*exp(-dv.y*dv.y/(2.0*w*w));
        float sy=exp(-abs(dv.y)/L)*exp(-dv.x*dv.x/(2.0*w*w));
        I+=0.10*(sx+sy)*clamp((f-fMin)/(fMax-fMin+1e-3)*2.0,0.3,1.0);
    }
#endif
    return starColor(hc)*f*I;
}
vec3 starField(vec3 wd,float boost,float ext,float pix){
    vec3 s=vec3(0.0);
    s+=starLayer(wd,400.0,clamp(0.07*STAR_DENSITY*boost,0.0,0.9),0.004,0.05,pix,0.0,false,1.0);
    s+=starLayer(wd,150.0,clamp(0.05*STAR_DENSITY*mix(1.0,boost,0.5),0.0,0.9),0.03,0.35,pix,0.0,false,2.0);
    s+=starLayer(wd,48.0,clamp(0.03*STAR_DENSITY,0.0,0.9),0.25,1.4,pix,0.015,false,3.0);
    s+=starLayer(wd,6.0,clamp(0.08*BRIGHT_STAR_AMOUNT,0.0,0.9),1.5,4.0,pix,0.03,true,4.0);
    return s*ext*STAR_BRIGHTNESS;
}

// ---------------- Sky ----------------
vec3 skyEx(vec3 d,int mode){
    mat3 viewToWorld=mat3(gbufferModelViewInverse);
    vec3 wd=normalize(viewToWorld*d);
    vec3 s=normalize(viewToWorld*sunPosition);
    vec3 moonDir=normalize(viewToWorld*moonPosition);
    float h=clamp(s.y,-1.0,1.0);
    float day=smoothstep(-0.14,0.10,h);
    float mu=clamp(dot(wd,s),-1.0,1.0);
    float zen=max(wd.y,0.0);
    float air=1.0/max(0.08,zen+0.12);

    vec3 beta=vec3(0.17,0.38,0.85);
    float rayPhase=0.75*(1.0+mu*mu);
    float g=(mode==SKY_MODE_FOG)?0.45:0.76;
    float miePhase=(1.0-g*g)/pow(max(0.05,1.0+g*g-2.0*g*mu),1.5);
    float sunset=pow(1.0-clamp(h,0.0,1.0),4.0);
    vec3 sunTint=mix(vec3(1.0,0.97,0.90),vec3(1.0,0.30,0.065),sunset);

    vec3 r=beta*(1.0-exp(-air*0.24))*rayPhase*1.5*RAYLEIGH_STRENGTH;
    vec3 haze=vec3(0.15,0.20,0.24)*(1.0-exp(-air*0.09))*HAZE_STRENGTH;
    vec3 mie=sunTint*miePhase*0.013*(1.0-exp(-air*0.3))*MIE_STRENGTH;
    float eve=eveningGlow(),mor=morningGlow();
    mie*=mix(1.0,0.45+0.35*SUNRISE_INTENSITY,mor);
    if(mode==SKY_MODE_FOG){
        mie*=1.0-0.6*mor;
        haze*=1.0-0.35*mor;
    }
    vec3 daySky=(r+haze+mie)*day;
    float eveAmt=eve*min(SUNSET_INTENSITY,2.5)/1.5;
    {
        float hz=exp(-max(wd.y,0.0)*3.5);
        float ns=pow(max(mu,0.0),2.0);
        vec3 tint=mix(vec3(0.80,0.58,0.95),vec3(1.15,0.30,0.05),hz);
        vec3 glow=vec3(0.22,0.045,0.0)*hz*(0.35+0.65*ns)+vec3(0.20,0.09,0.0)*ns*ns*exp(-zen*6.0);
        daySky=mix(daySky,daySky*tint+glow*day,clamp(eveAmt,0.0,1.0));
    }

    if(mode==SKY_MODE_FULL){
#ifdef GIANT_SUN
        vec4 gs=giantSun(wd,s,sunTint);
        float gv=day*smoothstep(-0.03,0.0,wd.y);
        daySky=daySky*(1.0-gs.a*gv*0.92)+gs.rgb*gv*mix(1.0,0.55+0.3*SUNRISE_INTENSITY,mor);
#else
        float sunCos=cos(0.0105*SUN_SIZE);
        float sunEdge=cos(0.0330*SUN_SIZE);
        float sunDisc=smoothstep(sunEdge,sunCos,mu);
        daySky+=sunTint*sunDisc*SUN_BRIGHTNESS*day*step(-0.02,wd.y);
#endif
    }

    float twl=exp(-(h/0.14)*(h/0.14))*TWILIGHT_STRENGTH;
    if(twl>0.001){
        float morning=isMorning();
        float horizonBand=exp(-zen*5.0);
        float nearSun=pow(max(mu,0.0),3.0);
        vec3 glowC=mix(vec3(1.00,0.24,0.035),vec3(1.00,0.55,0.35),morning);
        vec3 beltC=mix(vec3(0.62,0.18,0.40),vec3(0.85,0.50,0.62),morning);
        vec3 goldC=vec3(1.00,0.62,0.10);
        vec3 tw=glowC*horizonBand*(0.25+1.6*nearSun)*0.35
               +goldC*exp(-zen*9.0)*nearSun*0.16*(1.0-morning)
               +beltC*exp(-zen*2.2)*(0.6-0.4*mu)*mix(0.05,0.12,morning)
               +vec3(0.10,0.07,0.16)*pow(zen,0.7)*0.10;
        float twInt=mix(SUNSET_INTENSITY*0.80,SUNRISE_INTENSITY*0.9,morning)*(0.35+0.65*smoothstep(-0.15,0.02,wd.y));
        float fogK=(mode==SKY_MODE_FOG)?mix(0.6,0.15,morning):1.0;
        daySky+=tw*twl*twInt*fogK;
    }

    float airmass=1.0/(zen+0.025);
    vec3 night=vec3(0.0010,0.0022,0.0065)+vec3(0.005,0.009,0.021)*pow(zen,0.6);
    night+=vec3(0.0030,0.0045,0.0080)*(1.0-exp(-airmass*0.04))*NIGHT_HORIZON_GLOW;

    float pb=moonPhaseBrightness();
    float moonUp=smoothstep(-0.05,0.02,moonDir.y);
    float md=max(1.0-dot(wd,moonDir),0.0);
    float bhShadow=0.0;
    vec3 bhEmit=vec3(0.0);
    vec3 starDir=wd;
#ifdef BLACK_HOLE
    float moonGlow=(mode==SKY_MODE_FOG)?0.05*exp(-md*20.0):0.08*exp(-md*30.0);
    night+=vec3(0.20,0.13,0.06)*moonGlow*moonUp*BLACK_HOLE_BRIGHTNESS;
    if(mode!=SKY_MODE_FOG&&day<0.999){
        vec3 lensed;
        bhEmit=blackHole(wd,moonDir,mode==SKY_MODE_FULL,bhShadow,lensed);
        float bhVis=moonUp*smoothstep(-0.01,0.03,wd.y);
        bhEmit*=bhVis;
        bhShadow*=bhVis;
        starDir=normalize(mix(wd,lensed,moonUp));
    }
#else
    float moonGlow=(mode==SKY_MODE_FOG)?0.035*exp(-md*25.0):(0.20*exp(-md*600.0)+0.035*exp(-md*25.0));
    night+=vec3(0.10,0.13,0.20)*moonGlow*pb*moonUp*MOON_BRIGHTNESS;
    if(mode==SKY_MODE_FULL){
        float moonDisk=smoothstep(0.99975,0.99990,dot(wd,moonDir));
        night+=vec3(0.24,0.32,0.48)*moonDisk*pb*step(0.0,moonDir.y)*MOON_BRIGHTNESS;
    }
#endif

    if(mode!=SKY_MODE_FOG&&day<0.999){
        float horizonFade=exp(-0.06*min(airmass,40.0)*STAR_HORIZON_FADE)*smoothstep(-0.01,0.05,wd.y);
        float boost,ext;
        vec3 mw=milkyWay(starDir,mode==SKY_MODE_FULL?5:2,boost,ext);
        vec3 st;
        if(mode==SKY_MODE_FULL){
            float pix=2.0/(gbufferProjection[1][1]*viewHeight);
            st=starField(starDir,boost,ext,pix);
        }else{
            st=vec3(0.78,0.84,1.0)*0.003*STAR_BRIGHTNESS*STAR_DENSITY*WATER_STAR_GLOW*boost*ext;
        }
#ifdef BLACK_HOLE
        float moonWash=1.0;
#else
        float moonWash=1.0-0.6*pb*moonUp*exp(-md*6.0);
#endif
        night+=(mw+st)*horizonFade*moonWash*(1.0-rainStrength);
    }
    night=night*(1.0-bhShadow)+bhEmit*(1.0-rainStrength*0.8);

    vec3 outc=mix(night,daySky,day);
    float lum=dot(outc,vec3(0.2126,0.7152,0.0722));
    outc=mix(outc,vec3(lum)*vec3(0.95,0.98,1.02)*0.75,rainStrength*0.85);
    return outc*(1.0-rainStrength*0.35);
}
vec3 sky(vec3 d){return skyEx(d,SKY_MODE_FULL);}
#endif
