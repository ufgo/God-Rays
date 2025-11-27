varying mediump vec2 var_texcoord0;
varying mediump vec4 var_position;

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
	return fract(sin(vec3(dot(p, vec3(1., 57., 113.)),
	dot(p, vec3(57., 113., 1.)),
	dot(p, vec3(113., 1., 57.)))) *
	43758.5453);
}

// Функция воронои шума
float voronoi2d(const in vec2 point) {
	vec2 p = floor(point);
	vec2 f = fract(point);
	float res = 0.;
	for(int j = -1; j <= 1; j++) {
		for(int i = -1; i <= 1; i++) {
			vec2 b = vec2(i, j);
			vec2 r = vec2(b) - f + rhash(p + b);
			res += 1./pow(dot(r, r), 8.);
		}
	}
	return pow(1./res, .0625);
}

// Преобразование из декартовых в полярные координаты
vec2 cart2polar(vec2 uv) {
	float phi = atan(uv.y, uv.x);
	float r = length(uv);
	return vec2(phi, r);
}

// Функция для создания мягкого круглого виньетирования
float createVignette(vec2 uv, float radius, float softness) {
	// Нормализуем координаты к центру
	vec2 center = vec2(0.5, 0.5);
	float dist = length(uv - center);

	// Создаем мягкую виньетку с плавным затуханием
	return smoothstep(radius, radius - softness, dist);
}

uniform lowp vec4 tint;
uniform lowp vec4 time;
uniform lowp vec4 ray_settings; // ray_settings.x = множитель частоты лучей (ширина)

void main() {
	// Нормализуем координаты и центрируем
	vec2 uv = var_texcoord0.xy;
	vec2 p = uv;

	// Корректируем на аспект экрана
	vec2 centered = (uv - 0.5) * 2.0; // Центрируем относительно середины

	// Получаем полярные координаты
	vec2 polarCoords = cart2polar(centered / 50.0);

	// Используем ray_settings.x как множитель частоты для шаблона лучей
	// Значение по умолчанию - 1.0 (если ray_settings.x == 0)
	float frequencyMultiplier = max(ray_settings.x, 0.1);
	if (frequencyMultiplier < 0.01) frequencyMultiplier = 1.0; // Безопасное значение по умолчанию

	// Модифицируем угловую составляющую для управления шириной лучей
	float modifiedAngle = polarCoords.x * frequencyMultiplier;

	// Используем модифицированный угол для создания шаблона лучей
	float n1 = voronoi2d((vec2(modifiedAngle, 0.) + 0.04 * time.x) * 10.0);
	float n2 = voronoi2d((vec2(0.1, modifiedAngle) + 0.04 * time.x * 1.5) * 10.0);
	float n3 = min(n1, n2);

	// Создаем маску от центра с более плавным затуханием
	float distFromCenter = length(centered);
	float baseMask = smoothstep(1.8, 0.0, distFromCenter);

	// Добавляем круговую виньетку для удаления прямоугольных краев
	float vignette = createVignette(uv, 0.45, 0.4);

	// Комбинируем маску центра и виньетку
	float finalMask = baseMask * vignette;

	// Альфа-канал для прозрачности
	float alpha = n3 * finalMask;

	// Определяем цвета для лучей с меньшей насыщенностью
	vec3 goldColor = vec3(1.0, 0.9, 0.7);     // Менее насыщенный золотой
	vec3 blueColor = vec3(0.7, 0.85, 1.0);    // Менее насыщенный голубой
	vec3 whiteColor = vec3(1.0);              // Белый

	// Создаем переход между цветами на основе угла и времени
	float colorMix = 0.5 + 0.5 * sin(modifiedAngle * 3.0 + time.x);
	// Уменьшаем влияние цвета, увеличиваем белый
	vec3 coloredRays = mix(blueColor, goldColor, colorMix);
	// Больше белого (70%), меньше цвета (30%)
	vec3 rayColor = mix(whiteColor, coloredRays, 0.3);

	// Добавляем более сильное белое свечение в центре
	float whiteGlow = smoothstep(0.5, 0.0, distFromCenter);
	rayColor = mix(rayColor, vec3(1.0), whiteGlow * 0.9);

	// Итоговый цвет с полной прозрачностью фона
	gl_FragColor = vec4(rayColor * alpha, alpha);
}