shader_type spatial;render_mode cull_disabled,shadows_disabled;
uniform sampler2D hm:filter_linear,repeat_disable;uniform sampler2D wnm:filter_linear_mipmap,repeat_enable;uniform sampler2D iced:source_color,filter_linear_mipmap,repeat_enable;
uniform vec3 shallow:source_color=vec3(.27,.33,.27);uniform vec3 deep:source_color=vec3(.065,.14,.165);uniform float fx=0.;uniform float sea=0.;uniform float beach=0.;uniform float flow=0.;uniform float ice=0.;uniform float lv=-.34;uniform float soft=.5;
varying vec3 wp;
vec2 h2(vec2 q){return fract(sin(vec2(dot(q,vec2(127.1,311.7)),dot(q,vec2(269.5,183.3))))*43758.5);}
float vor(vec2 x){vec2 n=floor(x),f=fract(x);vec2 mg,mr;float md=8.;for(int j=-1;j<=1;j++)for(int i=-1;i<=1;i++){vec2 g=vec2(float(i),float(j));vec2 r=g+h2(n+g)-f;float d=dot(r,r);if(d<md){md=d;mr=r;mg=g;}}md=8.;for(int j=-2;j<=2;j++)for(int i=-2;i<=2;i++){vec2 g=mg+vec2(float(i),float(j));vec2 r=g+h2(n+g)-f;if(dot(mr-r,mr-r)>.00001)md=min(md,dot(.5*(mr+r),normalize(r-mr)));}return md;}
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
void fragment(){float d=lv-texture(hm,(wp.xz+51.)/162.).r;if(d<.0)discard;
 float k=smoothstep(0.,soft,d);vec3 c=mix(shallow,deep,k);vec2 p=wp.xz;
 vec3 n=(texture(wnm,p*.11).xyz+texture(wnm,p.yx*.17+.4).xyz-1.);float foam=(1.-smoothstep(0.,.07,d))*smoothstep(.45,.6,texture(wnm,p*.5).x);
 c=mix(c,vec3(.75,.78,.76),foam*.35);float al=mix(.35,.94,smoothstep(0.,.22,d));float r=.09;
 if(fx>.5){float rp=texture(wnm,p*.35+.2).x*texture(wnm,p.yx*.23+.6).y;float rq=texture(wnm,p*.9+.4).x*texture(wnm,p.yx*.61+.1).y;c*=.80+.9*rp;c+=vec3(1.,.86,.62)*(smoothstep(.30,.40,rp)*.16+smoothstep(.33,.42,rq)*.14)*k;c=mix(c,c*vec3(.55,.5,.42),(1.-smoothstep(0.,.10,d))*.6*(1.-beach));n*=1.8;}
 if(sea>.5){float wr=texture(wnm,p*.013+.2).x;float swl=sin(dot(p,vec2(.30,.95))*.75+wr*10.)*.5+.5;float sw2=sin(dot(p,vec2(-.5,.8))*1.9+wr*17.)*.5+.5;c*=.86+.20*swl+.10*sw2;float sf=(1.-smoothstep(.0,.55,d))*smoothstep(.40,.62,texture(wnm,p*.21+.3).x*.6+texture(wnm,p.yx*.5).y*.4+.12*swl);c=mix(c,vec3(.50,.58,.58),sf*.42);float cap=smoothstep(.335,.36,texture(wnm,p*.6+.1).x*texture(wnm,p.yx*.41+.7).y)*smoothstep(.6,1.,swl)*k;c=mix(c,vec3(.8,.86,.86),cap*.16);al=mix(.80,.98,smoothstep(0.,.45,d));n*=1.5;}
 // beach: the surf on gently sloping sand (an edge of foam and two lines behind it), clear water over the first metres
 if(beach>0.){float j=(texture(wnm,p*.045).x-.5)*.30+(texture(wnm,p*.17+.3).y-.5)*.10;float br=texture(wnm,p*.42+.6).x*.55+texture(wnm,p.yx*.95+.2).y*.45;
  float e0=1.-smoothstep(.0,.045+.05*br,d);float e1=smoothstep(.055,.0,abs(d-.24-j*.6));float e2=smoothstep(.07,.0,abs(d-.52-j));
  float ff=e0*.85+(e1*.62+e2*.34)*smoothstep(.42,.56,br);c=mix(c,vec3(.80,.83,.78),clamp(ff*beach*(1.-.55*min(flow,1.)),0.,.9));al=mix(.42,al,smoothstep(0.,.42,d));al=max(al,ff*beach*.8);}
 // a river: long streaks along x
 if(flow>.5){float st=texture(wnm,vec2(p.x*.018,p.y*.16)+(texture(wnm,p*.02).xy-.5)*.25).x;float s2=texture(wnm,vec2(p.x*.05,p.y*.42)+.3).y;c*=.84+(.10+.12*flow)*smoothstep(.35,.65,st)+.12*s2;c+=vec3(.9,.85,.7)*smoothstep(.56,.66,s2)*smoothstep(.45,.6,st)*.07;}
 if(ice>.5){float a1=vor(p*.17+3.1);float a2=vor(p*.43+9.7);float mk=smoothstep(.42,.58,texture(wnm,p*.006+.3).x);float cr=(1.-smoothstep(.006,.022,a1))*.9;float c2=(1.-smoothstep(.008,.03,a2))*.45*mk;float gl=smoothstep(.0,.35,a1);float q=texture(wnm,p*.0045+.15).x;c=mix(vec3(.36,.47,.54),vec3(.52,.62,.68),smoothstep(.40,.60,q));c*=.93+.07*gl;c=mix(c,vec3(.80,.87,.91),max(cr,c2));float sn=smoothstep(.50,.60,texture(wnm,p*.0085+.62).y+.10*(texture(wnm,p*.05).x-.5));c=mix(c,vec3(.74,.80,.87),sn*.85);c=mix(vec3(.74,.80,.87),c,smoothstep(0.02,.26,d));al=1.;r=.22;n=vec3(0.);}
 ALBEDO=c;ALPHA=al;ROUGHNESS=r;SPECULAR=.55;NORMAL=normalize((VIEW_MATRIX*vec4(normalize(vec3(n.x*.22,1.,n.y*.22)),0.)).xyz);}
