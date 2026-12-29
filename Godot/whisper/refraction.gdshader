shader_type canvas_item;
render_mode unshaded;
uniform vec2 origin = vec2(0.0);
uniform float age = 1.0;
uniform float strength = 0.0;
uniform float clear_radius = 46.;
uniform float hurt = 0.0;
uniform vec2 pivot = vec2(0.0);
uniform float push = 0.0;

void fragment() {
	vec2 size = vec2(640.,360.);
	vec2 px = UV * size;
	px += (pivot - px) * push;
	vec2 delta = px - origin;
	float dist = max(1.,length(delta));
	// On a perfect guard the pressure gathers for a few frames before release.
	bool parry = strength > .95;
	float progress = parry ? age*age*(2.-age) : age;
	float front = 21. + 440. * (1.-pow(1.-progress,parry ? 3.7 : 2.6));
	float offset = (dist-front)/46.;
	float band = exp(-offset*offset);
	float falloff = strength * pow(1.-age,2.1);
	vec2 ray = delta / dist;
	// Refract the entire world with the moving pressure front. 24px safe margins.
	float lift = smoothstep(0.,.47,abs(ray.y))*sign(ray.y);
	// Keep the pressure front outside the contact pose and prevent the
	// displaced sample from crossing the centre line of the strike.
	float mask = parry ? smoothstep(36.,98.,dist) : smoothstep(clear_radius,clear_radius+50.,dist);
	vec2 deflection = vec2(ray.x * 16., lift * 32.) * falloff * band * mask;
	// Let the grass carry the strongest bend, with less stretch across the arms.
	if (parry) deflection *= mix(.58,1.,max(smoothstep(26.,65.,delta.y),smoothstep(85.,149.,dist)));
	deflection.y = sign(delta.y) * min(abs(deflection.y), abs(delta.y)*.61);
	vec2 st = (px + vec2(24.) - deflection) * TEXTURE_PIXEL_SIZE;
	vec3 c = texture(TEXTURE,st).rgb;
	if (parry && band*mask*falloff>.05) {
		vec2 fringe = deflection * .051 * TEXTURE_PIXEL_SIZE;
		c.r = texture(TEXTURE,st+fringe).r;
		c.b = texture(TEXTURE,st-fringe).b;
	}
	c += vec3(1.,.81,.48)*band*falloff*.13;
	vec2 r = UV-.5;
	float vignette = smoothstep(.14,.52,dot(r,r));
	c *= 1.-vignette*.18;
	c += vec3(.36,.025,.012) * hurt * vignette;
	COLOR = vec4(c,1.);
}
