shader_type spatial;
render_mode cull_disabled;
// Runner und Fahrzeuge: Teile schieben sich beim Verwandeln hinter einer glühenden Naht hervor.
#define REVEAL
#include "res://shaders/kit.gdshaderinc"
