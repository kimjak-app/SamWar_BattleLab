shader_type spatial;
uniform sampler2D c0:filter_linear_mipmap,repeat_disable; uniform sampler2D c1:filter_linear_mipmap,repeat_disable;
uniform sampler2DArray alb:source_color,filter_linear_mipmap_anisotropic,repeat_enable; uniform sampler2DArray nrm:filter_linear_mipmap_anisotropic,repeat_enable;
uniform float beach=0.;uniform float paddy=0.;uniform sampler2D c2:filter_linear_mipmap,repeat_disable; uniform float wetmud=0.; uniform vec3 haze:source_color=vec3(.6,.62,.6); uniform float haze_k=.55;
uniform sampler2D nzt:filter_linear_mipmap,repeat_enable;uniform float sat=1.;uniform vec3 tint=vec3(1.);uniform vec3 dry=vec3(1.);uniform float mk=0.;uniform float dn=0.;uniform float nk=.85;uniform float ck=0.;uniform float hbk=1.6;uniform vec3 cdark=vec3(.7);uniform vec2 coff=vec2(.2,.6);
varying vec3 wp; varying vec3 wn;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;wn=NORMAL;}
vec4 lay(int i,vec2 u,float s){vec4 a=texture(alb,vec3(u*s,float(i)));vec2 v=mat2(vec2(.79,.61),vec2(-.61,.79))*u;vec4 b=texture(alb,vec3(v*s*.37+.3,float(i)));return mix(a,b,.38);}
vec4 tri(int i,vec3 p,vec3 n,float s){vec3 w=pow(abs(n),vec3(4.));w/=w.x+w.y+w.z;return texture(alb,vec3(p.zy*s,float(i)))*w.x+texture(alb,vec3(p.xz*s,float(i)))*w.y+texture(alb,vec3(p.xy*s,float(i)))*w.z;}
vec3 nl(int i,vec2 u,float s){return texture(nrm,vec3(u*s,float(i))).xyz*2.-1.;}
void add(inout vec3 c,inout vec3 n,inout float H,vec3 lc,vec3 ln,float w){float lh=dot(lc,vec3(.33))*.9;float a=w*1.6-.3+(lh-dot(c,vec3(.33)))*.7;float k=smoothstep(.12,.62,a)*step(.02,w);c=mix(c,lc,k);n=mix(n,ln,k);H=max(H*(1.-k),k);}
void fragment(){
 vec2 u=(wp.xz+51.)/162.;vec4 a=texture(c0,u),b=texture(c1,u);vec2 p=wp.xz;float H=0.;vec3 N=normalize(wn);
 vec3 c=lay(0,p,.19).rgb;vec3 n=nl(0,p,.19);
 vec3 cb=lay(7,p,.17).rgb;float v=smoothstep(.36,.72,b.z+(dot(c,vec3(.33))-.35)*.8);c=mix(c,cb,v*.8);n=mix(n,nl(7,p,.17),v);
 vec3 z1=texture(nzt,p*.011+.13).rgb;vec3 z2=texture(nzt,p*.037+.51).rgb;vec3 z3=texture(nzt,p*.14+.27).rgb;
 c*=.93+.14*z2.g;c*=.96+.08*z3.r;
 c=mix(c,c*dry,smoothstep(.30,.78,z1.r+.10*(z2.b-.5))*mk);c*=mix(1.,.86,smoothstep(.35,.8,z1.g+.08*(z3.g-.5))*mk);
 float dw=max(a.g,max(a.r,b.r));c=mix(c,c*vec3(1.14,1.03,.80),smoothstep(.02,.30,dw+.2*(z3.b-.5))*.55);
 float br=.7+.6*z3.b;
 add(c,n,H,lay(2,p,.2).rgb,nl(2,p,.2),a.g*br);
 add(c,n,H,lay(1,p,.21).rgb,nl(1,p,.21),a.r*br);
 add(c,n,H,lay(5,p,.2).rgb,nl(5,p,.2),b.r*br);
 float mud=b.r;
 add(c,n,H,texture(alb,vec3(p*.34,4.)).rgb,nl(4,p,.34),a.a);
 vec3 rk=tri(3,wp,N,.17).rgb*mix(.8,1.18,tri(3,wp,N,.045).g*1.6);
 float rw=a.b;float k=smoothstep(.25,.75,rw+(dot(rk,vec3(.33))-.4)*.5);c=mix(c,rk,k);n=mix(n,nl(3,vec2(p.x+wp.y*.7,p.y+wp.y*.9),.17)*vec3(1.6,1.6,1.),k);
 add(c,n,H,lay(6,p,.16).rgb,nl(6,p,.16)*vec3(.7,.7,1.),b.g*(1.-k*.75));
 float ao=b.a;c*=mix(.45,1.,ao);
 float wet=0.;
 if(beach>0.){float sw=smoothstep(.2,.6,a.a);c=mix(c,c*vec3(1.04,1.12,1.06),sw);float ws=(1.-smoothstep(.03,.17,wp.y+.05*(z3.r-.5)+.04*(z2.g-.5)))*beach;c*=mix(vec3(1.),vec3(.74,.73,.73),ws);wet=ws*.35;}
 wet=max(wet,wetmud*smoothstep(.4,.9,mud)*.3);
 c*=mix(1.,.55,wet);if(paddy>.5){vec4 f=texture(c2,u);float nz=texture(c1,u*9.).z;float n4=texture(c1,u*31.).z;vec3 wa=mix(vec3(.120,.125,.090),vec3(.265,.295,.285),smoothstep(.25,.75,texture(c1,u*2.3+.4).z+.25*(nz-.5)));wa=mix(vec3(.20,.17,.11),wa,smoothstep(.55,1.,f.r));
 vec2 q=vec2(p.x/.30,p.y/.42);vec2 id=floor(q);vec2 fr=fract(q)-.5;fr+=(vec2(fract(sin(dot(id,vec2(12.9,78.2)))*43758.5),fract(sin(dot(id,vec2(39.3,11.1)))*24634.6))-.5)*.25;float dt=1.-smoothstep(.16,.44,length(fr*vec2(.85,1.15)));float bl=smoothstep(.2,.45,1.-abs(fr.y)*2.);
 vec3 gy=vec3(.215,.245,.085)*(.8+.5*nz);vec3 gl=mix(vec3(.200,.235,.075),vec3(.40,.315,.135),smoothstep(.4,.6,f.b))*(.78+.36*bl+.35*(n4-.5))*(.85+.3*texture(c1,u*5.).z);vec3 rc=mix(wa,gy,dt*.85);rc=mix(rc,gl,smoothstep(.6,.9,f.g)*.94);rc=mix(wa,rc,smoothstep(.1,.35,f.g)*smoothstep(.75,1.,f.r));
 vec3 dk=mix(vec3(.115,.130,.055),vec3(.215,.165,.095),smoothstep(.55,.75,nz))*(.85+.4*n4);c=mix(c,dk,f.a*(1.-f.r)*.85);c=mix(c,rc,smoothstep(.35,.7,f.r));wet=smoothstep(.6,1.,f.r)*(1.-smoothstep(.1,.35,f.g)*.75);}c*=.80+.20*smoothstep(-.6,2.6,wp.y)*hbk;
 float hfv=dot(texture(alb,vec3(p*.71+.3,0.)).rgb,vec3(.33));float hav=dot(textureLod(alb,vec3(p*.71+.3,0.),9.).rgb,vec3(.33));float hf2=dot(texture(alb,vec3(p*1.93+.7,0.)).rgb,vec3(.33));c*=clamp(mix(1.,hfv/max(hav,.02),dn*.6*(1.-k)),.6,1.5)*clamp(mix(1.,hf2/max(hav,.02),dn*.4*(1.-k)),.7,1.4);
 float LL=dot(c,vec3(.3,.59,.11));c=mix(vec3(LL),c,sat)*tint;
 float cl=smoothstep(.46,.68,texture(nzt,p*.0075+coff).b);c*=mix(vec3(1.),cdark,cl*ck);
 float o=max(max(-p.x,p.x-60.),max(-p.y,p.y-60.));c=mix(c,haze,smoothstep(3.,44.,o)*haze_k);
 ALBEDO=c;ROUGHNESS=mix(mix(.93,.8,k),.07,wet);SPECULAR=mix(.25,.7,wet);AO=ao;
 n=mix(n,vec3(0.,0.,1.),wet*.96);n.xy+=nl(0,p,.71).xy*dn*(1.-k);n.xy*=nk;vec3 T=normalize(cross(vec3(0,0,1),N));vec3 B=cross(N,T);
 NORMAL=normalize((VIEW_MATRIX*vec4(normalize(T*n.x-B*n.y+N*max(n.z,.2)),0.)).xyz);
}
