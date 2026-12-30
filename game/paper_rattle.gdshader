shader_type canvas_item;
uniform float rattle : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
void vertex() {
    float w = (1.0 - UV.y) * 0.75 + 0.12; // top plates move most, feet stay planted
    VERTEX.x += sin(UV.y * 46.0 + TIME * 62.0 + seed) * rattle * 2.6 * w;
    VERTEX.y += cos(UV.y * 34.0 + TIME * 54.0 + seed * 1.7) * rattle * 1.3 * w;
}
