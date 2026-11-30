extends RefCounted
class_name ProceduralWallpaperLibrary
const WALLPAPER_SHADER=preload("res://scripts/os/procedural_wallpaper.gdshader")
const WALLPAPER_PRESETS := [
 {"id":"procwall://aurora_veil","name":"Aurora Veil","pattern":0,"colors":[Color("#061522"),Color("#102A43"),Color("#58D9C2"),Color("#A47BE0")]},
 {"id":"procwall://liquid_glass","name":"Liquid Glass","pattern":1,"colors":[Color("#0C1029"),Color("#283B70"),Color("#59D5D0"),Color("#DE8ECA")]},
 {"id":"procwall://silk_dunes","name":"Silk Dunes","pattern":2,"colors":[Color("#321B2B"),Color("#9B5E5A"),Color("#E9B27F"),Color("#FFE1B6")]},
 {"id":"procwall://calacatta_marble","name":"Calacatta Marble","pattern":3,"colors":[Color("#101A27"),Color("#34475B"),Color("#DCE5E8"),Color("#D4AF78")]},
 {"id":"procwall://contour_garden","name":"Contour Garden","pattern":4,"colors":[Color("#071B1A"),Color("#174A3C"),Color("#5FB58B"),Color("#C6D8A1")]},
 {"id":"procwall://solar_orbit","name":"Solar Orbit","pattern":5,"colors":[Color("#080D2B"),Color("#1B3263"),Color("#E9B86F"),Color("#77BCE8")]},
 {"id":"procwall://nebula_bloom","name":"Nebula Bloom","pattern":6,"colors":[Color("#120D2A"),Color("#452052"),Color("#E176B9"),Color("#83BDF4")]},
 {"id":"procwall://prism_wave","name":"Prism Wave","pattern":7,"colors":[Color("#121C37"),Color("#354B72"),Color("#70D9D3"),Color("#E5A7D1")]},
 {"id":"procwall://deep_ocean","name":"Deep Ocean","pattern":0,"colors":[Color("#031923"),Color("#07516A"),Color("#00C8B2"),Color("#94EEE1")]},
 {"id":"procwall://rose_gold","name":"Rose Gold","pattern":2,"colors":[Color("#2B1422"),Color("#784454"),Color("#D9988B"),Color("#F7D9BC")]},
 {"id":"procwall://volcanic_glass","name":"Volcanic Glass","pattern":3,"colors":[Color("#120F17"),Color("#46252A"),Color("#E16D4E"),Color("#F1C17D")]},
 {"id":"procwall://cobalt_ripple","name":"Cobalt Ripple","pattern":1,"colors":[Color("#07152D"),Color("#1A4E79"),Color("#59CBEA"),Color("#C4E8F4")]}
]
const WALLPAPER_IDS := ["procwall://aurora_veil","procwall://liquid_glass","procwall://silk_dunes","procwall://calacatta_marble","procwall://contour_garden","procwall://solar_orbit","procwall://nebula_bloom","procwall://prism_wave","procwall://deep_ocean","procwall://rose_gold","procwall://volcanic_glass","procwall://cobalt_ripple"]

static func get_wallpaper_ids() -> Array[String]:
 var result: Array[String] = []
 for wallpaper_id in WALLPAPER_IDS:
  result.append(str(wallpaper_id))
 return result
static func get_wallpapers() -> Array[Dictionary]:
 var result:Array[Dictionary]=[]
 for item in WALLPAPER_PRESETS: result.append(item.duplicate(true))
 return result
static func get_default_wallpaper_id() -> String:
 return str(WALLPAPER_IDS[0])
static func is_wallpaper_id(value:String)->bool:
 return WALLPAPER_IDS.has(value)
static func get_wallpaper_index(value:String)->int:
 return WALLPAPER_IDS.find(resolve_wallpaper_id(value))
static func get_wallpaper_name(value:String)->String:
 var resolved:=resolve_wallpaper_id(value)
 for item in WALLPAPER_PRESETS:
  if str(item["id"])==resolved: return str(item["name"])
 return "Procedural Wallpaper"
static func resolve_wallpaper_id(value:String)->String:
 if is_wallpaper_id(value): return value
 if value.is_empty(): return get_default_wallpaper_id()
 var filename:=value.get_file()
 if filename.begins_with("wallpaper-"):
  var n:=filename.get_basename().trim_prefix("wallpaper-").to_int()
  return str(WALLPAPER_IDS[posmod(maxi(n-1,0),WALLPAPER_IDS.size())])
 if value.begins_with("res://") or value.begins_with("OSHSG"):
  return str(WALLPAPER_IDS[absi(value.hash())%WALLPAPER_IDS.size()])
 return ""
static func create_material(value:String,seed_value:int=0)->ShaderMaterial:
 var wallpaper_id:=resolve_wallpaper_id(value)
 if not is_wallpaper_id(wallpaper_id): wallpaper_id=get_default_wallpaper_id()
 var preset:Dictionary={}
 for item in WALLPAPER_PRESETS:
  if str(item["id"])==wallpaper_id:
   preset=item
   break
 if preset.is_empty(): return null
 var material:=ShaderMaterial.new()
 material.shader=WALLPAPER_SHADER
 material.set_shader_parameter("pattern_id",int(preset["pattern"]))
 var actual_seed:=seed_value if seed_value!=0 else absi(wallpaper_id.hash())%100000
 material.set_shader_parameter("seed_value",float(actual_seed))
 var colors:Array=preset["colors"]
 material.set_shader_parameter("color_a",colors[0])
 material.set_shader_parameter("color_b",colors[1])
 material.set_shader_parameter("color_c",colors[2])
 material.set_shader_parameter("color_d",colors[3])
 return material
static func create_wallpaper_control(value:String,seed_value:int=0,control_name:String="ProceduralWallpaper")->ColorRect:
 var wallpaper_id:=resolve_wallpaper_id(value)
 var control:=ColorRect.new()
 control.name=control_name
 control.color=Color.WHITE
 control.material=create_material(wallpaper_id,seed_value)
 control.mouse_filter=Control.MOUSE_FILTER_IGNORE
 control.set_meta("wallpaper_id",wallpaper_id)
 return control
static func apply_to_color_rect(control:ColorRect,value:String,seed_value:int=0)->bool:
 if not is_instance_valid(control): return false
 var wallpaper_id:=resolve_wallpaper_id(value)
 if not is_wallpaper_id(wallpaper_id): return false
 control.material=create_material(wallpaper_id,seed_value)
 control.set_meta("wallpaper_id",wallpaper_id)
 return control.material is ShaderMaterial
