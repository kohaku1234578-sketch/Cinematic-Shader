#ifndef CINE_BUBBLES_GLSL
#define CINE_BUBBLES_GLSL
// Breath bubbles (screen space). Returns refraction offset, Fresnel rim, glint, coverage and the
// bubble distance in blocks (so the depth of field can blur it).
float bh(float n){return fract(sin(n*12.9898)*43758.5453);}
void bubbles(vec2 p,out vec2 off,out float rim,out float spec,out float cover,out float depth){
    off=vec2(0.0);rim=0.0;spec=0.0;cover=0.0;depth=0.0;
#ifdef BUBBLES
    float aspect=viewWidth/viewHeight;
    vec2 q=vec2(p.x*aspect,p.y);
    for(int i=0;i<16;i++){
        if(i>=BUBBLE_COUNT) break;
        float fi=float(i);
        float period=2.6+2.4*bh(fi+1.0);
        float rise=1.5+1.1*bh(fi+7.0);
        float tt=frameTimeCounter+period*bh(fi+3.0);
        float cyc=floor(tt/period);
        float age=tt-cyc*period;
        if(age>rise) continue;
        float a=age/rise;
        float seed=fi*17.0+cyc*3.1;
        float r=(0.006+0.022*pow(bh(seed+2.0),2.0))*BUBBLE_SIZE;
        float y=-0.06+1.22*(0.55*a+0.45*a*a);
        float x0=aspect*(0.5+(bh(seed+5.0)-0.5)*0.30)+(bh(seed+13.0)-0.5)*0.20*a;
        float wob=(0.010+0.020*bh(seed+9.0))*(0.6+a);
        float x=x0+wob*sin(age*(5.0+4.0*bh(seed+11.0))+bh(seed)*6.2831853);
        vec2 dd=q-vec2(x,y);
        dd.y*=1.0+0.10*sin(age*14.0+fi);
        float d=length(dd)/r;
        float aa=1.5/(viewHeight*r);
        if(d<1.0+aa){
            float dc=min(d,1.0);
            float z=sqrt(max(1.0-dc*dc,0.0));
            vec2 n2=dd/r;
            float life=smoothstep(0.0,0.06,a)*(1.0-smoothstep(0.88,1.0,a));
            float c=(1.0-smoothstep(1.0-aa,1.0+aa,d))*life;
            vec2 o=-n2*(1.0-z)*r*0.55;
            o.x/=aspect;
            off=o*c;
            rim=(0.04+0.96*pow(1.0-z,4.0))*c;
            vec2 h1=n2-vec2(-0.38,0.42);
            vec2 h2=n2-vec2(0.32,-0.48);
            spec=(exp(-dot(h1,h1)*35.0)+0.35*exp(-dot(h2,h2)*60.0))*c;
            cover=c;
            depth=0.25+1.6*bh(seed+21.0)*(0.5+a);
            break;
        }
    }
#endif
}
#endif
