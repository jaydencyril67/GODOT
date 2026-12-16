shader_type canvas_item;
uniform int pattern_id=0;
uniform float seed_value=1.0;
uniform vec4 color_a : source_color=vec4(0.02,0.06,0.10,1.0);
uniform vec4 color_b : source_color=vec4(0.08,0.18,0.28,1.0);
uniform vec4 color_c : source_color=vec4(0.25,0.75,0.70,1.0);
uniform vec4 color_d : source_color=vec4(0.65,0.45,0.85,1.0);
float hash21(vec2 p){p=fract(p*vec2(123.34,456.21));p+=dot(p,p+45.32);return fract(p.x*p.y);}
float noise2(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1.0,0.0)),f.x),mix(hash21(i+vec2(0.0,1.0)),hash21(i+vec2(1.0,1.0)),f.x),f.y);}
float fbm(vec2 p){float v=0.0;float a=0.5;for(int i=0;i<5;i++){v+=noise2(p)*a;p=p*2.03+vec2(17.1,9.2);a*=0.5;}return v;}
float stars(vec2 p){vec2 cell=floor(p);vec2 local=fract(p)-vec2(0.5);return (1.0-smoothstep(0.018,0.045,length(local)))*step(0.992,hash21(cell+seed_value));}
void fragment(){
 vec2 uv=UV;float cloud=fbm(uv*vec2(3.2,5.0)+seed_value*0.07);
 vec3 col=mix(color_a.rgb,color_b.rgb,smoothstep(0.02,0.98,uv.y*0.82+cloud*0.18));
 if(pattern_id==0){
  float warp=fbm(uv*vec2(3.0,4.0)+seed_value)*0.28;
  float wa=0.34+0.10*sin(uv.x*7.0+seed_value)+warp;
  float wb=0.61+0.11*sin(uv.x*5.2-seed_value*1.3)-warp*0.65;
  float ra=exp(-pow((uv.y-wa)/0.095,2.0));float rb=exp(-pow((uv.y-wb)/0.075,2.0));
  vec3 au=mix(color_c.rgb,color_d.rgb,0.5+0.5*sin(uv.x*4.0+seed_value));
  col=mix(col,au,ra*0.66);col=mix(col,mix(color_d.rgb,color_c.rgb,0.55),rb*0.55);
  col+=vec3(0.34,0.46,0.58)*stars(uv*vec2(72.0,132.0));
 }else if(pattern_id==1){
  vec2 q1=(uv-vec2(0.24+0.05*sin(seed_value),0.34))*vec2(1.0,0.78);
  vec2 q2=(uv-vec2(0.80,0.61+0.05*cos(seed_value)))*vec2(0.82,1.0);
  vec2 q3=(uv-vec2(0.50,0.88))*vec2(1.1,0.70);
  col=mix(col,color_c.rgb,(1.0-smoothstep(0.18,0.58,length(q1)))*0.72);
  col=mix(col,color_d.rgb,(1.0-smoothstep(0.14,0.52,length(q2)))*0.48);
  col=mix(col,mix(color_c.rgb,color_d.rgb,0.5),(1.0-smoothstep(0.08,0.38,length(q3)))*0.46);
  col=mix(col,vec3(0.83,0.91,1.0),smoothstep(0.76,0.98,fbm(uv*8.0+seed_value))*0.12);
 }else if(pattern_id==2){
  float fa=0.34+0.13*sin(uv.x*4.2+uv.y*2.5+seed_value);
  float fb=0.59+0.12*sin(uv.x*3.0-uv.y*3.8+seed_value*0.7);
  float ba=exp(-pow((uv.y-fa)/0.075,2.0));float bb=exp(-pow((uv.y-fb)/0.11,2.0));
  float hi=exp(-pow((uv.y-fa-0.028)/0.018,2.0));
  col=mix(col,color_c.rgb,ba*0.65);col=mix(col,color_d.rgb,bb*0.50);col+=color_d.rgb*hi*0.20;
 }else if(pattern_id==3){
  float mn=fbm(uv*vec2(3.1,6.4)+seed_value*0.11);
  float vw=sin((uv.x*2.4+uv.y*1.55+mn*0.55+seed_value*0.03)*16.0);
  float vein=1.0-smoothstep(0.0,0.105,abs(vw));
  float fine=1.0-smoothstep(0.0,0.055,abs(sin((uv.x*4.2-uv.y*1.2+mn)*25.0)));
  col=mix(color_a.rgb,color_b.rgb,mn*0.72+uv.y*0.15);col=mix(col,color_c.rgb,vein*0.52);col=mix(col,color_d.rgb,fine*0.42);
 }else if(pattern_id==4){
  float terrain=fbm(uv*vec2(4.2,7.0)+seed_value*0.08);
  float contour=1.0-smoothstep(0.012,0.038,abs(fract(terrain*10.0)-0.5));
  float broad=1.0-smoothstep(0.018,0.052,abs(fract(terrain*4.0)-0.5));
  col=mix(color_a.rgb,color_b.rgb,terrain);col=mix(col,color_c.rgb,contour*0.36);col=mix(col,color_d.rgb,broad*0.18);
 }else if(pattern_id==5){
  vec2 d=uv-vec2(0.54,0.40);d.x*=0.78;float r=length(d);
  float r1=exp(-pow((r-0.22)/0.006,2.0));float r2=exp(-pow((r-0.34)/0.0035,2.0));
  float r3=exp(-pow((r-0.46)/0.0025,2.0));float glow=exp(-r*7.0);float ang=atan(d.y,d.x);
  float orb=1.0-smoothstep(0.012,0.022,length(vec2(r-0.34,ang-0.8)));
  col+=color_c.rgb*(r1*0.74+r2*0.52+r3*0.34);col=mix(col,color_d.rgb,glow*0.42);col+=color_d.rgb*orb*0.85;
 }else if(pattern_id==6){
  float n=fbm(uv*vec2(4.0,6.0)+seed_value*0.10);float nd=fbm(uv*vec2(10.0,13.0)-seed_value*0.04);
  float mask=smoothstep(0.34,0.82,n*0.72+nd*0.28);
  col=mix(color_a.rgb,color_b.rgb,n*0.72);col=mix(col,color_c.rgb,mask*0.60);
  col=mix(col,color_d.rgb,smoothstep(0.48,0.84,nd)*0.34);col+=vec3(0.72,0.80,1.0)*stars(uv*vec2(82.0,148.0));
 }else if(pattern_id==7){
  float diag=uv.x*0.72+uv.y*0.38;
  float wave=0.5+0.5*sin(diag*20.0+fbm(uv*4.0+seed_value)*4.0+seed_value);
  float wave_b=0.5+0.5*sin(diag*12.0-uv.y*2.0+seed_value*1.7);
  col=mix(color_a.rgb,color_b.rgb,wave_b*0.78);col=mix(col,color_c.rgb,smoothstep(0.72,0.98,wave)*0.65);
  col=mix(col,color_d.rgb,smoothstep(0.08,0.22,wave)*0.26);col+=color_d.rgb*exp(-pow((wave-0.82)/0.055,2.0))*0.16;
 }
 col+=(noise2(uv*vec2(220.0,390.0)+seed_value*0.2)-0.5)*0.018;
 COLOR=vec4(clamp(col,vec3(0.0),vec3(1.0)),1.0);
}