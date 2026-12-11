shader_type canvas_item;
uniform float wetness : hint_range(0,1) = 0.0;
varying vec2 world_pixel;
void vertex(){world_pixel=(MODEL_MATRIX*vec4(VERTEX,0.0,1.0)).xy;}
void fragment(){
 vec4 c=COLOR;
 vec2 p=floor(world_pixel/2.0);
 float n=fract(sin(dot(floor(p/18.0),vec2(127.1,311.7)))*43758.5453);
 float patch=smoothstep(0.45,0.92,n);
 c.rgb*=1.0-0.18*wetness;
 c.rgb=mix(c.rgb,c.rgb+vec3(0.045,0.055,0.070),wetness*patch);
 COLOR=c;
}
