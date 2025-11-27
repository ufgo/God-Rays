#version 450

layout(location = 0) in mediump vec2 var_texcoord0;
layout(location = 1) in lowp vec4 var_color;
layout(location = 2) in lowp float var_time;

layout(location = 0) out vec4 frag_color;

layout(binding = 1) uniform sampler2D texture_sampler;
layout(binding = 2) uniform constants {
	lowp vec4 tint;
	lowp vec4 ray_settings;
};

// Константы из оригинального шейдера
const mat2 myt = mat2(.12121212, .13131313, -.13131313, .12121212);
const vec2 mys = vec2(1e4, 1e6);

// Хеш-функция для воронои шума
vec2 rhash(vec2 uv) {
	uv *= myt;
	uv *= mys;
	return fract(fract(uv/mys) * uv);
}

vec3 hash(vec3 p) {
	return fract(sin(vec3(dot(p, vec3(1.0, 57.0, 113.0)),
	dot(p, vec3(57.0, 113.0, 1.0)),
	dot(p, vec3(113.0, 1.0, 57.0)))) * 43758.5453);
}

// Функция воронои шума
float voronoi2d(const in vec2 point) {
	vec2 p = floor(point);
	vec2 f = fract(point);
	float res = 0.0;
	for(int j = -1; j <= 1; j++) {
		for(int i = -1; i <= 1; i++) {
			vec2 b = vec2(float(i), float(j));
			vec2 r = b - f + rhash(p + b);
			res += 1.0 / pow(dot(r, r), 8.0);
		}
	}
	return pow(1.0 / res, 0.0625);
}

// Преобразование из декартовых в полярные координаты
vec2 cart2polar(vec2 uv) {
	float phi = atan(uv.y, uv.x);
	float r = length(uv);
	return vec2(phi, r);
}

// Функция для создания мягкого круглого виньетирования
float createVignette(vec2 uv, float radius, float softness) {
	vec2 center = vec2(0.5, 0.5);
	float dist = length(uv - center);
	return smoothstep(radius, radius - softness, dist);
}

void main()
{
	// Получаем текстуру
	lowp vec4 tex = texture(texture_sampler, var_texcoord0.xy);

	// Нормализуем координаты и центрируем
	vec2 uv = var_texcoord0.xy;
	vec2 centered = (uv - 0.5) * 2.0;

	// Получаем полярные координаты
	vec2 polarCoords = cart2polar(centered / 50.0);

	// Используем ray_settings.x как множитель частоты для шаблона лучей
	float frequencyMultiplier = max(ray_settings.x, 0.1);
	if (frequencyMultiplier < 0.01) frequencyMultiplier = 1.0;

	// Модифицируем угловую составляющую для управления шириной лучей
	float modifiedAngle = polarCoords.x * frequencyMultiplier;

	// Используем var_time (из position.z) для анимации
	float n1 = voronoi2d((vec2(modifiedAngle, 0.0) + 0.04 * var_time) * 10.0);
	float n2 = voronoi2d((vec2(0.1, modifiedAngle) + 0.04 * var_time * 1.5) * 10.0);
	float n3 = min(n1, n2);

	// Создаем маску от центра с более плавным затуханием
	float distFromCenter = length(centered);
	float baseMask = smoothstep(1.8, 0.0, distFromCenter);

	// Добавляем круговую виньетку
	float vignette = createVignette(uv, 0.45, 0.4);

	// Комбинируем маску центра и виньетку
	float finalMask = baseMask * vignette;

	// Альфа-канал для прозрачности
	float alpha = n3 * finalMask;

	// Определяем цвета для лучей
	vec3 goldColor = vec3(1.0, 0.9, 0.7);
	vec3 blueColor = vec3(0.7, 0.85, 1.0);
	vec3 whiteColor = vec3(1.0);

	// Создаем переход между цветами
	float colorMix = 0.5 + 0.5 * sin(modifiedAngle * 3.0 + var_time);
	vec3 coloredRays = mix(blueColor, goldColor, colorMix);
	vec3 rayColor = mix(whiteColor, coloredRays, 0.3);

	// Добавляем белое свечение в центре
	float whiteGlow = smoothstep(0.5, 0.0, distFromCenter);
	rayColor = mix(rayColor, vec3(1.0), whiteGlow * 0.9);

	// Применяем эффект лучей к текстуре
	vec3 finalColor = rayColor * alpha * tint.rgb * var_color.rgb;
	frag_color = vec4(finalColor, alpha * tex.a * var_color.a * tint.a);
}