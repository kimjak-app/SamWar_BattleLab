extends Control
## 640 personnel: a presentation adapter over existing approved officer rules.
const BODY=preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const SERIF=preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const ART="res://assets/ui/worldmap/confirmed623/"
const REV=ART+"rev625/"
const GOLD=Color("#c0a56a")
const IVORY=Color("#fff6df")
const MUTED=Color("#a8b8b9")
const GREEN=Color("#8fe0a8")
const WARN=Color("#f1a38c")
const HeroBook=preload("res://scripts/worldmap/ui/worldmap_hero_book.gd")
const COMMAND="recruit"
const FIELDS=["leadership","martial","intelligence","politics"]
const CAPTIONS=["통솔","무력","지력","정치"]
## Exact inline SVG paths from the approved 640 인사_등용.html.
## Mounted archers use the same bow symbol and their distinct authoritative 궁기병 label;
## the 640 reference supplies four symbols, not a fifth bespoke one.
const UNIT_PATHS := {
	"archer": "m492.656 20.406l-118.594 56.22L413.875 86l-86.97 86.97l-305.5 259.374l.69.687l104.75-47.467l-46.376 105.843l.905.906l272.5-319.875l73.22-73.218l9.342 39.81zm-473.25.063c-1.347 23.43 5 39.947 16.563 52.218l24.093 302.28l17.562-14.874l-21.72-272.438C113.879 119.609 225 112.82 272.811 194.375l66.625-56.564l1.22-1.218C292.74 38.666 86.01 99.716 19.406 20.47zm359.531 151.56l-1.156 1.157l-57.25 67.188c82.006 47.945 75.587 159.267 107.283 218.03l-272.157-24.5l-14.812 17.408l301.562 27.125c12.48 12.283 29.4 19.084 53.688 17.687c-79.95-67.2-18.36-275.754-117.156-324.094z",
	"infantry": "m256 27.93l-77 92.47l-5.8-2c-40.9-13.6-71.3-27.85-99.6-51.64c1.29 28.41 4.96 62.54 11.24 95.44c7.89 41.4 20.06 80.8 34.66 102.7c15.5 23.2 31.5 38.4 38.8 55.5c3.6 8.5 4.4 18.5.1 27.7c-3.9 7.9-10.9 14.9-21.1 22.2c1.3 19.6 11.7 39.8 31.1 59.2c20.2 20.3 50.1 39.2 87.6 54.6c37.5-15.4 67.4-34.3 87.6-54.6c19.4-19.4 29.8-39.6 31.1-59.2c-10.2-7.3-17.2-14.3-21.1-22.2c-4.3-9.2-3.5-19.2.1-27.7c7.3-17.1 23.3-32.3 38.8-55.5c14.6-21.9 26.8-61.3 34.7-102.7c6.2-32.9 9.9-67.03 11.2-95.44c-28.3 23.79-58.7 38.04-99.6 51.64l-5.8 2zm0 77.87l30.6 61.1H265v62h50.5l43.9-58.6l-6.7-5l-11.7-8.7l61-30.7l-11.9 67.2l-16.2-12.1l-49.4 65.9H265v142h21.6L256 450l-24.1-48.1l-6.5-13H247v-142h-59.5L138.1 181l-16.2 12.1l-11.9-67.2l48 24.2l13 6.5l-18.4 13.7l43.9 58.6H247v-62h-21.6z",
	"gunner": "m424.045 26.605l2.54 11.19l16.15-13.06zm-205.53 312.32a24.07 24.07 0 0 0 1.54-36l6.15-5.17q1.08 1.095 2.07 2.31a32.09 32.09 0 0 1-45.62 44.74q2.13-3.69 4.14-7a24.12 24.12 0 0 0 31.72 1.12m-18.1-19.47l10.32 7.66l-15.53-2.3c.58-.81 1.14-1.58 1.69-2.29zm76.89-80.34l-31.33-38.65l15.26-12.34l31.33 38.65zm137.88-111.75l-31.33-38.65l15.27-12.37l31.33 38.64zm-41.83-26.18l25.91 32c-26.82 22.18-62.15 51.42-96.92 80.29l-26.75-33zm-252.76 239.74l10 1.16l32.83-65.86a28.13 28.13 0 0 0 41-38.11l4.52-3.67l26.53-21.52l27.14 33.48c-32.82 27.33-61.6 51.43-77.37 65c-26.12 32.63-84.5 163.79-95.81 175.86c-13.73-4.68-26.77-40.12-54-55.2c9.14-18.66 85.16-91.14 85.16-91.14m33.05-113.81c1.5 2.11 5.69 5.81 8.38 5.81h.06c.35 0 1.29.17 2.48-1.65c7.15-11 18-16.41 25.26-12.77l-3.59 7.2c-1.77-.89-5.5.3-9.38 3.63l14.75 18.2a12.13 12.13 0 1 1-18.91.1l-6-7.44a10 10 0 0 1-4.4 1.12h-.23c-8.12 0-14.83-9.36-14.89-9.45zm259.84-158.46l46.5-37.73l11.06 13.68l-46.49 37.69zm63.08 1.27l-37.46 30.31l-5.73-7.07l37.42-30.34z",
	"cavalry": "M258.962 29.14c-3.21.063-6.68 1.158-10.303 3.4c-5.798 3.584-11.47 10.14-14.872 18.715c-3.4 8.575-3.767 17.236-2.004 23.82c1.763 6.585 5.248 10.765 9.83 12.583s9.986 1.165 15.784-2.42c5.797-3.586 11.467-10.143 14.87-18.717c3.4-8.573 3.767-17.235 2.005-23.82c-1.763-6.584-5.25-10.764-9.832-12.58a14 14 0 0 0-5.478-.98zm83.428 36.012c-8.823 13.437-17.545 27.577-36.268 45.2l-1.615 1.52l-2.137.596c-9.165 2.554-19 3.7-28.863 4.48c-.54 5.822-1.76 11.47-3.492 16.946c14.814.187 28.827-.778 41.297-4.62c18.26-17.188 36.623-35.375 44.685-56.7zm-133.135 31.58q-.258-.001-.527.02c-1.248.117-2.846.825-5.022 2.126c-11.898 12.29-14.007 33.196-.867 57.082c5.73 10.42 18.094 18.277 33.66 23.58c13.165 4.485 28.138 7.013 41.808 8.51l3.71-13.443c-6.24-1.808-14.008-3.65-22.142-6.082c-11.813-3.53-24.576-8.437-34.355-18.432l-.343-.35l-.303-.388c-5.047-6.43-5.557-13.842-5.6-22.496c-.037-7.045.813-15.254 2.02-24.023c-3.345-2.203-6.258-4.21-8.39-5.088c-1.395-.575-2.445-1.008-3.65-1.018zm29.242 12.676c-.806 6.653-1.25 12.573-1.226 17.36c.035 6.717 1.526 10.814 1.69 11.21c1.988 1.936 4.304 3.67 6.87 5.24c4.536-8.52 8.03-16.96 9.363-25.23zm202.955 36.5c-38.698.407-97.748 25.527-127.31 46.75l21.93 26.664c23.08-25.157 50.67-42.282 78.29-49.248c28.02-7.068 56.45-3.25 78.33 13.597c1.784-1.8 2.504-3.56 2.694-5.432c.305-3.01-.998-7.446-4.865-12.283c-7.734-9.675-24.947-19.342-45.388-20.008q-1.805-.059-3.68-.04zm-259.16 8.734c-6.568 16.39-10.208 33.35-7.805 47.883c2.263 13.104 8.145 17.46 18.125 21.94c9.99 4.483 23.807 7.117 36.907 14.036l6.466 3.417l-2.022 7.03c-5.67 19.72-14.65 38.776-28.312 56.41c8.66 10.85 24.016 19.95 40.84 29.016l6.138-10.893l-17.434-29.078l4.14-4.914c10.787-12.804 16.836-38.882 20.882-55.754c-7.692-7.7-25.79-16.08-42.803-28.55l-6.36-4.66l3.784-6.917c.52-.952 1.076-1.906 1.62-2.86c-12.188-5.97-22.86-14.237-29.39-26.11a97 97 0 0 1-4.778-9.995zm260.135 29.922c-7.587-.093-15.517.908-23.664 2.963c-26.07 6.576-53.767 24.346-75.986 51.377l-6.952 8.457l-33.34-40.54c-1.77.288-3.426.55-5.21.842c9.908 16.11 16.95 31.17 25.693 40.888c5.715 6.352 11.743 10.584 20.38 12.742c8.025 2.006 18.66 2.104 33.263-1.126c-2.695-7.855-2.26-16.004-.318-23.077c2.52-9.172 7.08-17.28 10.78-24.534l16.035 8.184c-2.167 4.244-4.322 8.392-6.112 12.324c5.102-.272 13.1-.745 20.61-1.246c8.984-.6 14.34-.982 17.38-1.197c1.703-3.57 3.562-6.718 5.905-9.497c3.513-4.17 8.686-7.383 14.256-8.108a28.4 28.4 0 0 1 4.13-.234c6.8.114 13.423 2.692 21.293 6.686c1.867-6.108 3.71-12.142 5.54-18.045c-12.05-11.18-27.044-16.652-43.683-16.856zM277.92 210.86c-4.448.743-8.952 1.51-13.448 2.27c5.022 3.758 9.534 8.032 13.05 13.293l2.204 3.297l-.948 3.852c-3.357 13.658-7.853 41.85-21.802 62.15l16.474 27.48l-14.802 26.26c6.94-1.8 13.538-4.246 19.607-7.447l11-5.8l2.074 12.26c5.978 35.36-13.102 68.48-22.475 99.294c6.508 9.05 12.247 14.98 17.275 20.388c4.097 4.407 8.004 9.006 10.654 14.683h28.254c-1.863-9.857-5.227-15.497-17.834-26.75l-5.578-4.98l3.87-6.396c15.287-25.248 24.903-82.92 28.925-111.46l.92-6.526l6.503-1.092c10.253-1.72 16.833-5.857 22.162-11.826s9.233-14.076 12.258-23.29c1.334-4.067 2.448-8.31 3.478-12.62c-16.163 3.494-29.45 3.68-40.754.855c-12.36-3.088-21.957-9.893-29.4-18.164c-12.948-14.39-20.65-32.733-31.665-49.73zm-108.337 19.524c-14.047 2.79-27.408 5.57-39.43 8.29c-12.594 4.275-20.655 10.807-26.92 19.765c-6.32 9.03-10.644 20.798-14.083 34.75c-6.85 27.778-10.026 63.737-23.073 100.858l-17.465 65.434c3.948 3.74 7.722 6.273 11.717 9.855c3.488 3.13 6.69 7.757 8.58 13.504h23.447c.593-9.5-2.71-19.834-10.856-26.5l-5.18-4.235l26.142-62.953l5.35-.537c21.24-2.133 40.548-26.11 51.19-40.262l3.75-4.982l5.982 1.758c22.6 6.637 49.11 10.156 73.326 7.377c-21.107-11.086-43.545-22.54-55.405-43.017l-3.175-5.483l4.09-4.84c12.58-14.873 20.877-30.868 26.6-47.8c-8.712-3.39-18.953-6.002-28.93-10.48c-5.508-2.472-10.967-5.897-15.657-10.5zm288.38.46a3 3 0 0 0-.493.02c-1.118.146-1.406.185-2.817 1.858c-1.352 1.604-3.214 4.944-5.216 9.785c-1.614 5.982-.063 10.297 4.242 15.903c2.565 3.34 6.158 6.746 10.16 10.117c4.106-10.06 7.79-20.716 11.25-31.467c-9.026-4.414-14.86-6.17-17.128-6.217zm-340.25 13.26c-.02 0-.32.076-.358.08c.37.02.43-.086.36-.08zm313.353 4.83c-4.126.288-5.917.422-12.262.845c-10.82.72-21.303 1.44-26.12 1.497c.313 2.1 1.08 4.127 2.41 6.265l.532.854l.33.95c.627 1.807 1.2 3.502 1.744 5.15c2.49 4.435 9.938 11.22 20.264 16.535c10.333 5.317 23.014 9.548 34.29 11.682a162 162 0 0 0 3.876-7.19c-5.863-4.615-11.877-9.832-16.727-16.148c-4.34-5.652-7.67-12.72-8.337-20.44m-347.57 7.306c-5.687 2.507-11.285 5.163-16.114 7.74c-6.134 3.273-10.633 6.54-12.37 8.03c-4.556 15.79-6.52 30.088-11.78 44.884c-4.72 13.276-12.487 26.58-26.66 40.11c11.624 10 23.234 16.21 37.47 15.316c8.202-29.22 11.38-58.08 17.63-83.44c2.888-11.71 6.472-22.743 11.825-32.64zm320.41 37.61c.224 5.742-.135 11.87-.944 19.608c-.05 6.863 3.644 11.33 9.248 12.71c5.623 1.388 14.58-.295 24.822-12.622l.204-.244l.22-.23a82 82 0 0 0 3.836-4.324c-10.776-2.654-21.76-6.668-31.562-11.71a138 138 0 0 1-5.825-3.19zm-27.463 33.017c-6.36 6.718-14.816 11.936-25.082 14.857c-.01.077-.026.17-.037.248l15.336 17.203l-8.665 25.655l-14.53 3.216c-1.706 8.07-3.678 16.264-5.95 24.278c.423.08.85.17 1.27.246c10.442 1.892 19.172 1.915 26.915-1.684c17.515-18.86 28.118-31.565 31.95-53.44c-1.87-7.903-10.127-20.008-19.666-29.138c-.512-.49-1.026-.967-1.54-1.44zm-210.993 42.66c-5.333 6.792-12.013 14.51-20.16 21.164c16.307 31.444 34.568 62.892 57.48 92.173h26.753c-28.96-35.58-47.84-75.123-64.073-113.336z",
}

var hud:Control
var world_map:Node
var city_id:=""
var selected_hero_id:=""
var selected_officer_id:=""
var tab:=0
var close_button:Button
var legacy:Button
var tabs:Array[Button]=[]
var left_rows:VBoxContainer
var right_rows:VBoxContainer
var left_buttons:Dictionary={}
var right_buttons:Dictionary={}
var right_values:Dictionary={}
var right_reasons:Dictionary={}
var center_portrait:TextureRect
var hero_name:Label
var hero_special:Label
var hero_story:Label
var book:Control
var hero_unit_icon:TextureRect
var _unit_icons:Dictionary={}
var stat_values:Array[Label]=[]
var stat_bars:Array[ColorRect]=[]
var city_label:Label
var left_heading:Label
var left_count:Label
var right_heading:Label
var right_caption:Label
var empty_left:Label
var empty_right:Label
var gold_caption:Label
var gold_value:Label
var status:Label
var recruit_button:Button
var governor_option:OptionButton
var transfer_option:OptionButton
var move_button:Button
var governor_policy:OptionButton
var chancellor_assignment:OptionButton
var chancellor_policy:OptionButton
var chancellor_summary:Label
var chancellor_info:Label
var _admin:Control
var _chancellor:Control
var _right_scroll:ScrollContainer
var _left_scroll:ScrollContainer
var _left:Control
var _center:Control
var _right:Control
var _footer:Control
var _tabs_group:Control
var _background:ColorRect
var _round_material:ShaderMaterial
var _portrait_material:ShaderMaterial
var _left_sig:=""
var _right_sig:=""
var _portrait_id:="!"
var _last_result:=""
var _last_success:=false
var _opened:=false
var _elapsed:=0.0
var _eligible:Dictionary={}
var _target_rows:Array[Dictionary]=[]
var _current_hero:Dictionary={}
var _confirm_caption:Label

func _ready()->void:
	name="PersonnelWindow640"
	mouse_filter=Control.MOUSE_FILTER_STOP
	var sh:=Shader.new()
	sh.code="shader_type canvas_item;uniform vec2 atlas_origin=vec2(0.0);uniform vec2 atlas_scale=vec2(1.0);void fragment(){vec4 c=COLOR;vec2 local_uv=(UV-atlas_origin)/atlas_scale;c.a*=1.0-smoothstep(.48,.5,distance(local_uv,vec2(.5)));COLOR=c;}"
	_round_material=ShaderMaterial.new();_round_material.shader=sh
	var ps:=Shader.new()
	ps.code="shader_type canvas_item;uniform bool opaque_fallback=false;void fragment(){vec4 c=COLOR;float edge=smoothstep(0.0,.06,UV.x)*(1.0-smoothstep(.94,1.0,UV.x));if(opaque_fallback){edge=smoothstep(0.0,.18,UV.x)*(1.0-smoothstep(.82,1.0,UV.x))*smoothstep(0.0,.13,UV.y);}float lower=smoothstep(.48,.82,UV.y);c.rgb*=mix(1.0,.28,lower);c.a*=edge*(1.0-smoothstep(.54,.91,UV.y));COLOR=c;}"
	_portrait_material=ShaderMaterial.new();_portrait_material.shader=ps
	_build();hide()

func _box(c:Color,border:=GOLD,r:=8)->StyleBoxFlat:
	var style:=StyleBoxFlat.new();style.bg_color=c;style.border_color=border;style.set_border_width_all(1);style.set_corner_radius_all(r);style.corner_detail=clampi(6+r/4,8,32)
	style.content_margin_left=14;style.content_margin_right=14
	return style

func _group(key:String,at:Vector2,dim:Vector2)->Control:
	var n:=Control.new();n.name=key;n.position=at;n.size=dim;n.mouse_filter=MOUSE_FILTER_IGNORE;add_child(n);return n

func _text(parent:Node,key:String,t:String,at:Vector2,dim:Vector2,sz:int,col:=IVORY,serif:=false)->Label:
	var label:=Label.new();label.name=key;label.text=t;label.position=at;label.size=dim
	label.add_theme_font_override("font",SERIF if serif else BODY)
	label.add_theme_font_size_override("font_size",sz);label.add_theme_color_override("font_color",col)
	label.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(label);return label

func _line(parent:Node,at:Vector2,w:float)->void:
	var l:=ColorRect.new();l.color=Color(.75,.65,.39,.61);l.position=at;l.size=Vector2(w,1.5);l.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(l)

func _button(parent:Node,key:String,t:String,at:Vector2,dim:Vector2,callback:Callable,r:=8)->Button:
	var b:=Button.new();b.name=key;b.text=t;b.position=at;b.size=dim;b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_override("font",BODY);b.add_theme_font_size_override("font_size",24);b.add_theme_color_override("font_color",IVORY);b.add_theme_color_override("font_disabled_color",MUTED.darkened(.2))
	b.add_theme_stylebox_override("normal",_box(Color("#1a333c"),GOLD,r));b.add_theme_stylebox_override("hover",_box(Color("#294d57"),GOLD,r));b.add_theme_stylebox_override("pressed",_box(Color("#66522f"),GOLD,r));b.add_theme_stylebox_override("disabled",_box(Color(.035,.065,.075,.8),Color(.34,.39,.38,.6),r))
	if callback.is_valid():b.pressed.connect(callback)
	parent.add_child(b);return b

func _art(parent:Node,key:String,texture:Texture2D,at:Vector2,dim:Vector2,circle:=false)->TextureRect:
	var t:=TextureRect.new();t.name=key;t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;t.mouse_filter=MOUSE_FILTER_IGNORE
	if circle:
		t.material=_round_material;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
		if texture is AtlasTexture:
			var atlas:=texture as AtlasTexture
			var local_material:=_round_material.duplicate() as ShaderMaterial
			local_material.set_shader_parameter("atlas_origin",atlas.region.position/atlas.atlas.get_size())
			local_material.set_shader_parameter("atlas_scale",atlas.region.size/atlas.atlas.get_size())
			t.material=local_material
	t.texture=texture;t.position=at;t.size=dim;parent.add_child(t);return t

func _right_text(parent:Node,key:String,t:String,at:Vector2,dim:Vector2,sz:int,col:=IVORY)->Label:
	var l:=_text(parent,key,t,at,dim,sz,col);l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT;return l

func _heading(parent:Node,key:String,t:String,y:float,w:float)->Label:
	var l:=_text(parent,key,t,Vector2(18,y),Vector2(w-36,40),27,Color("#ffe3a3"),true);_line(parent,Vector2(0,y+46),w);return l

func _headshot(hero:Dictionary)->Texture2D:
	var source:=WorldMapHeroPortraitHelper.load_hero_face_texture(hero)
	if source==null:return null
	var dim:=source.get_size()
	# 640 reference: portrait background-size 180%, upper 12% framing.
	var side:=minf(dim.x,dim.y)/1.8
	var atlas:=AtlasTexture.new();atlas.atlas=source;atlas.region=Rect2((dim.x-side)*.5,maxf(0.0,(dim.y-side)*.12),side,side)
	return atlas

func _scroll(parent:Control,key:String,at:Vector2,dim:Vector2)->VBoxContainer:
	var sc:=ScrollContainer.new();sc.name=key;sc.position=at;sc.size=dim
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;parent.add_child(sc)
	var box:=VBoxContainer.new();box.name="Rows";box.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",0);sc.add_child(box);return box

func _option(parent:Control,key:String,at:Vector2,dim:Vector2,callback:Callable)->OptionButton:
	var b:=OptionButton.new();b.name=key;b.position=at;b.size=dim;b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_override("font",BODY);b.add_theme_font_size_override("font_size",22)
	b.add_theme_color_override("font_color",IVORY)
	b.add_theme_stylebox_override("normal",_box(Color("#1a333c")))
	b.add_theme_stylebox_override("hover",_box(Color("#294d57")))
	b.add_theme_stylebox_override("pressed",_box(Color("#66522f")))
	b.add_theme_stylebox_override("disabled",_box(Color("#142228"),Color("#435351")))
	b.item_selected.connect(callback);parent.add_child(b)
	var popup:=b.get_popup();popup.add_theme_font_override("font",BODY);popup.add_theme_font_size_override("font_size",22)
	popup.add_theme_stylebox_override("panel",_box(Color("#142228")));popup.add_theme_stylebox_override("hover",_box(Color("#66522f"),GOLD,0))
	return b

func _build()->void:
	_background=ColorRect.new();_background.name="LiveMapBackdrop";_background.mouse_filter=MOUSE_FILTER_IGNORE
	var sh:=Shader.new()
	sh.code="shader_type canvas_item;uniform sampler2D screen_tex:hint_screen_texture,filter_linear_mipmap;void fragment(){vec3 map=textureLod(screen_tex,SCREEN_UV,4.0).rgb;float mid=smoothstep(.17,.40,UV.x)*(1.0-smoothstep(.58,.74,UV.x));vec3 ink=vec3(.027,.065,.079);COLOR=vec4(mix(ink,map*.33,mid*.82),1.0);}"
	var mat:=ShaderMaterial.new();mat.shader=sh;_background.material=mat;add_child(_background)
	_left=_group("LeftColumn",Vector2(34,0),Vector2(440,1080))
	_text(_left,"Title","인사",Vector2(0,30),Vector2(350,50),38,IVORY,true)
	city_label=_text(_left,"CityName","",Vector2(2,85),Vector2(430,30),20,MUTED)
	left_heading=_heading(_left,"TargetHeading","",150,440)
	left_count=_right_text(_left,"TargetCount","",Vector2(330,157),Vector2(90,32),18,MUTED)
	left_rows=_scroll(_left,"TargetScroll",Vector2(0,198),Vector2(440,620));_left_scroll=left_rows.get_parent()
	empty_left=_text(_left,"Empty","",Vector2(18,220),Vector2(402,100),23,MUTED);empty_left.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_center=_group("CenterColumn",Vector2(480,0),Vector2(770,1080))
	center_portrait=_art(_center,"SelectedPortrait",null,Vector2(0,95),Vector2(770,850));center_portrait.material=_portrait_material
	hero_name=_text(_center,"SelectedName","",Vector2(80,692),Vector2(695,70),60,IVORY,true)
	hero_name.add_theme_color_override("font_outline_color",Color(.02,.04,.045,.8));hero_name.add_theme_constant_override("outline_size",4)
	hero_unit_icon=_art(_center,"UnitTypeIcon",null,Vector2(80,779),Vector2(32,32))
	hero_special=_text(_center,"UnitAndSkill","",Vector2(124,775),Vector2(646,40),24,Color("#ffe3a3"),true)
	_text_shadow(hero_special)
	for i in range(4):
		var x:=80.0+i*161.0
		var stat_caption:=_text(_center,"Stat"+str(i),CAPTIONS[i],Vector2(x,830),Vector2(65,36),17,IVORY)
		_text_shadow(stat_caption)
		var stat_value:=_right_text(_center,"Value"+str(i),"",Vector2(x+65,821),Vector2(70,42),30)
		_text_shadow(stat_value);stat_values.append(stat_value)
		var rail:=ColorRect.new();rail.color=Color(.40,.39,.32,.65);rail.position=Vector2(x,866);rail.size=Vector2(135,4);rail.mouse_filter=MOUSE_FILTER_IGNORE;_center.add_child(rail)
		var fill:=ColorRect.new();fill.color=Color("#e0bb67");fill.position=Vector2(x,866);fill.size=Vector2(0,4);fill.mouse_filter=MOUSE_FILTER_IGNORE;_center.add_child(fill);stat_bars.append(fill)
	hero_story=_text(_center,"Story","",Vector2(80,882),Vector2(660,194),21,Color("#f1ead8"));hero_story.add_theme_constant_override("line_spacing",5);_text_shadow(hero_story)
	_right=_group("RightColumn",Vector2(1300,0),Vector2(572,1080))
	right_heading=_heading(_right,"OfficerHeading","누구를 보낼까",150,572)
	right_caption=_right_text(_right,"ChanceCaption","성공할 가능성",Vector2(360,157),Vector2(194,32),18,MUTED)
	right_rows=_scroll(_right,"OfficerScroll",Vector2(0,198),Vector2(572,565));_right_scroll=right_rows.get_parent()
	empty_right=_text(_right,"Empty","",Vector2(18,220),Vector2(530,105),22,MUTED);empty_right.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_admin=Control.new();_admin.name="GovernorAndMove";_admin.size=Vector2(572,1080);_admin.mouse_filter=MOUSE_FILTER_IGNORE;_right.add_child(_admin)
	_heading(_admin,"GovernorHeading","태수 임명",150,572)
	governor_option=_option(_admin,"Governor",Vector2(18,220),Vector2(536,54),_assign_governor)
	_text(_admin,"GovernorPolicyLabel","태수 정책",Vector2(18,304),Vector2(536,38),22,MUTED)
	governor_policy=_option(_admin,"GovernorPolicy",Vector2(18,351),Vector2(536,54),_set_governor_policy)
	_heading(_admin,"MoveHeading","장수 이동",466,572)
	_text(_admin,"MoveHelp","왼쪽 장수와 인접 아군 성을 선택한다.",Vector2(18,535),Vector2(536,42),20,MUTED)
	transfer_option=_option(_admin,"Destination",Vector2(18,589),Vector2(536,54),func(_i):_refresh_move_button())
	move_button=_button(_admin,"Move","이동한다",Vector2(18,674),Vector2(536,58),_move)
	move_button.set_meta("sfx_id","command_confirm")
	_chancellor=Control.new();_chancellor.name="Chancellor";_chancellor.size=Vector2(572,1080);_chancellor.mouse_filter=MOUSE_FILTER_IGNORE;_right.add_child(_chancellor)
	_heading(_chancellor,"ChancellorHeading","재상 임명",150,572)
	chancellor_assignment=_option(_chancellor,"Assignment",Vector2(18,220),Vector2(536,54),_assign_chancellor)
	chancellor_summary=_text(_chancellor,"CurrentChancellor","",Vector2(18,295),Vector2(536,70),25,IVORY,true);chancellor_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_heading(_chancellor,"PolicyHeading","재상 정책",392,572)
	chancellor_policy=_option(_chancellor,"Policy",Vector2(18,457),Vector2(536,54),_set_chancellor_policy)
	chancellor_info=_text(_chancellor,"PolicyDescription","",Vector2(18,538),Vector2(536,146),22,MUTED);chancellor_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_footer=_group("Footer",Vector2(1300,0),Vector2(572,1080))
	gold_caption=_text(_footer,"CostLabel","드는 금",Vector2(18,894),Vector2(385,28),19,MUTED)
	gold_value=_text(_footer,"Cost","",Vector2(18,920),Vector2(385,58),40)
	status=_text(_footer,"Result","",Vector2(18,976),Vector2(395,85),17,IVORY);status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	recruit_button=_button(_footer,"ConfirmRecruit","",Vector2(421,883),Vector2(174,174),_send,87)
	recruit_button.set_meta("sfx_id","command_confirm")
	var sky:=_art(recruit_button,"Sky",load("res://assets/ui/turn_button/sky_1_day.png"),Vector2(8,8),Vector2(158,158),true)
	# Approved circular sky art stays intact. Darken only its lower area behind the caption.
	var sky_shader:=Shader.new()
	sky_shader.code="shader_type canvas_item;void fragment(){vec4 c=COLOR;float lower=smoothstep(.42,.96,UV.y);c.rgb=mix(c.rgb,vec3(.015,.030,.038),lower*.88);c.a*=1.0-smoothstep(.48,.50,distance(UV,vec2(.5)));COLOR=c;}"
	var sky_material:=ShaderMaterial.new();sky_material.shader=sky_shader;sky.material=sky_material
	var ring:=Panel.new();ring.name="InnerGoldRing";ring.position=Vector2(8,8);ring.size=Vector2(158,158);ring.mouse_filter=MOUSE_FILTER_IGNORE
	var rim:=_box(Color(0,0,0,0),Color("#e3ca8b"),79);rim.set_border_width_all(3);ring.add_theme_stylebox_override("panel",rim);recruit_button.add_child(ring)
	_confirm_caption=_text(recruit_button,"Caption","등용하러\n간다",Vector2(6,77),Vector2(162,78),27,IVORY,true);_confirm_caption.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_confirm_caption.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;_text_shadow(_confirm_caption,3)
	_tabs_group=_group("Tabs",Vector2(550,40),Vector2(750,65))
	for i in range(4):
		var b:=_button(_tabs_group,"Tab"+str(i),["등용","태수와 이동","재상","장수 보기"][i],Vector2([0,100,302,404][i],0),Vector2([88,188,88,158][i],60),_switch_tab.bind(i),0)
		b.toggle_mode=true;b.add_theme_font_override("font",SERIF);b.add_theme_font_size_override("font_size",27)
		b.add_theme_stylebox_override("normal",_box(Color(0,0,0,0),Color(0,0,0,0),0))
		b.add_theme_stylebox_override("hover",_box(Color(.13,.23,.25,.45),Color(0,0,0,0),0))
		var underline:=_box(Color(0,0,0,0),GOLD,0);underline.set_border_width_all(0);underline.border_width_bottom=2
		b.add_theme_stylebox_override("pressed",underline);b.add_theme_color_override("font_pressed_color",Color("#ffe3a3"));b.add_theme_color_override("font_color",MUTED);tabs.append(b)
	book=HeroBook.new();book.window=self;add_child(book);book.hide()
	legacy=_button(self,"LegacyDetail","성 상세",Vector2(1655,34),Vector2(155,56),Callable(hud,"_open_legacy_personnel"))
	close_button=_button(self,"Close","×",Vector2(1840,34),Vector2(56,56),Callable(hud,"_close_personnel_window"));close_button.add_theme_font_size_override("font_size",34)

func begin(logical_size:Vector2)->void:
	_opened=true;city_id="";tab=0;selected_hero_id="";selected_officer_id="";_last_result="";_left_sig="!";_right_sig="!";_portrait_id="!"
	show();synchronize(logical_size);_refresh()

func finish()->void:
	_opened=false;hide();book.search.release_focus()
	for option in [governor_option,transfer_option,governor_policy,chancellor_assignment,chancellor_policy]:
		option.get_popup().hide()

func synchronize(logical_size:Vector2)->void:
	size=logical_size;_background.size=size
	var dx:=logical_size.x-1920.0;var dy:=logical_size.y-1080.0
	_center.position.x=480.0+dx*.5;_tabs_group.position.x=550.0+dx*.5
	_right.position.x=1300.0+dx;_footer.position=Vector2(1300.0+dx,dy)
	book.resize_to(logical_size)
	close_button.position.x=logical_size.x-80.0;legacy.position.x=logical_size.x-265.0
	if _opened and city_id!=str(world_map.get("selected_city_id")):_refresh()

func _process(delta:float)->void:
	if not _opened or not visible:return
	_elapsed+=delta
	if _elapsed>=.25:
		_elapsed=0.0;_refresh()

func _input(event:InputEvent)->void:
	if not _opened or not is_visible_in_tree() or not event.is_action_pressed("ui_cancel"):return
	for option in [governor_option,transfer_option,governor_policy,chancellor_assignment,chancellor_policy]:
		if option.get_popup().visible:return
	hud.call("_close_personnel_window");get_viewport().set_input_as_handled()

func _switch_tab(i:int)->void:
	var reading:=selected_hero_id
	tab=i;selected_hero_id="";selected_officer_id="";_last_result="";_left_sig="!";_right_sig="!"
	_refresh()
	if tab==3:book.open(reading)

func _count(n:int)->String:
	return preload("res://scripts/worldmap/ui/worldmap_nation_window_640.gd").format_count(n)

func _unit_skill(hero:Dictionary)->String:
	var unit:=HeroDesignDataRegistry.get_unit_type_display_name(str(hero.get("unit_type","")),"")
	var hero_id:=str(hero.get("hero_id",hero.get("id","")))
	var skill:=str(HeroDesignDataRegistry.get_unique_skill_for_hero(hero_id).get("display_name",""))
	var parts:Array[String]=[]
	if not unit.is_empty():parts.append(unit)
	if not skill.is_empty():parts.append(skill)
	return " · ".join(parts)

## A single authoritative visual binding for both the compact and large labels.
func _unit_icon(hero:Dictionary)->Texture2D:
	var kind:=str(hero.get("unit_type",""))
	if kind=="mounted_archer":kind="archer"
	if not UNIT_PATHS.has(kind):return null
	if not _unit_icons.has(kind):
		var svg:='<svg width="128" height="128" viewBox="0 0 512 512" xmlns="http://www.w3.org/2000/svg"><path fill="#EAD08F" d="%s"/></svg>'%str(UNIT_PATHS[kind])
		var img:=Image.new()
		if img.load_svg_from_string(svg)!=OK:return null
		img.generate_mipmaps()
		_unit_icons[kind]=ImageTexture.create_from_image(img)
	return _unit_icons[kind]

func _text_shadow(label:Label,outline:int=2)->void:
	label.add_theme_color_override("font_shadow_color",Color("#02080b"))
	label.add_theme_color_override("font_outline_color",Color(.015,.035,.045,.90))
	label.add_theme_constant_override("shadow_offset_x",2)
	label.add_theme_constant_override("shadow_offset_y",2)
	label.add_theme_constant_override("outline_size",outline)

func _row_for(id:String,hero:Dictionary)->Dictionary:
	return {"hero_id":id,"hero":hero,"name":str(hero.get("display_name",hero.get("name",id)))}

func _stationed(cid:String)->Array[Dictionary]:
	var rows:Array[Dictionary]=[]
	if cid.is_empty() or not bool(world_map.call("_is_city_owned_by_player_mvp",cid)):return rows
	for id in world_map.call("_get_city_stationed_hero_ids_for_battle_context",cid):
		var h:Dictionary=world_map.call("_get_hero_entry",str(id))
		if not h.is_empty():rows.append(_row_for(str(id),h))
	return rows

func _select_left(id:String)->void:
	selected_hero_id=id;_last_result="";_refresh()
func _select_right(id:String)->void:
	if _eligible.has(id):selected_officer_id=id;_last_result="";_refresh()

func _rebuild_left()->void:
	var sig:=str(_target_rows.map(func(row):return [row.hero_id,row.name]))
	if sig==_left_sig:return
	_left_sig=sig;left_buttons.clear()
	for old in left_rows.get_children():left_rows.remove_child(old);old.queue_free()
	for row in _target_rows:
		var id:=str(row.hero_id);var hero:Dictionary=row.hero
		var r:=Control.new();r.custom_minimum_size=Vector2(420,98);r.mouse_filter=MOUSE_FILTER_IGNORE;left_rows.add_child(r)
		var b:=_button(r,"Hero_"+id,"",Vector2.ZERO,Vector2(420,98),_select_left.bind(id),0)
		b.toggle_mode=true
		b.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.1),Color(0,0,0,0),0))
		b.add_theme_stylebox_override("hover",_box(Color(.13,.23,.25,.5),GOLD,0))
		b.add_theme_stylebox_override("pressed",_box(Color(.22,.19,.12,.65),GOLD,0))
		left_buttons[id]=b
		var circle:=Panel.new();circle.position=Vector2(14,15);circle.size=Vector2(68,68);circle.mouse_filter=MOUSE_FILTER_IGNORE;circle.add_theme_stylebox_override("panel",_box(Color("#29383e"),GOLD,34));r.add_child(circle)
		_art(r,"Portrait",_headshot(hero),Vector2(16,17),Vector2(64,64),true)
		_text(r,"HeroName",str(row.name),Vector2(102,18),Vector2(300,39),26,IVORY,true)
		var icon:=_art(r,"UnitTypeIcon",_unit_icon(hero),Vector2(103,60),Vector2(22,22))
		icon.visible=icon.texture!=null
		var description:=_text(r,"Skill",_unit_skill(hero),Vector2(131 if icon.visible else 104,59),Vector2(273 if icon.visible else 300,28),17,MUTED);description.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		_line(r,Vector2(0,97),420)

func _rebuild_right(rows:Array[Dictionary])->void:
	var sig:=str(rows.map(func(row):return [row.hero_id,row.name,_eligible.has(str(row.hero_id))]))
	if sig==_right_sig:return
	_right_sig=sig;right_buttons.clear();right_values.clear();right_reasons.clear()
	for old in right_rows.get_children():right_rows.remove_child(old);old.queue_free()
	for row in rows:
		var id:=str(row.hero_id);var hero:Dictionary=row.hero
		var r:=Control.new();r.custom_minimum_size=Vector2(552,82);r.mouse_filter=MOUSE_FILTER_IGNORE;right_rows.add_child(r)
		var b:=_button(r,"Officer_"+id,"",Vector2.ZERO,Vector2(552,82),_select_right.bind(id),0);b.toggle_mode=true
		b.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.1),Color(0,0,0,0),0))
		b.add_theme_stylebox_override("hover",_box(Color(.13,.23,.25,.5),GOLD,0))
		b.add_theme_stylebox_override("pressed",_box(Color(.22,.19,.12,.65),GOLD,0));b.disabled=not _eligible.has(id)
		right_buttons[id]=b
		var circle:=Panel.new();circle.position=Vector2(14,11);circle.size=Vector2(60,60);circle.mouse_filter=MOUSE_FILTER_IGNORE;circle.add_theme_stylebox_override("panel",_box(Color("#29383e"),GOLD,30));r.add_child(circle)
		var portrait:=_art(r,"Portrait",_headshot(hero),Vector2(16,13),Vector2(56,56),true)
		var name_label:=_text(r,"OfficerName",str(row.name),Vector2(89,23),Vector2(172,40),25,IVORY,true)
		right_reasons[id]=_text(r,"Stats","",Vector2(235,26),Vector2(206,36),18,MUTED)
		right_values[id]=_right_text(r,"Chance","",Vector2(437,21),Vector2(103,44),33)
		if b.disabled:portrait.modulate=Color(.5,.5,.5,.8);name_label.modulate=Color(.6,.6,.6,.8)
		_line(r,Vector2(0,81),552)

func _copy_option(old:OptionButton,new:OptionButton)->void:
	if not is_instance_valid(old):return
	var items:Array=[]
	for i in old.item_count:items.append([old.get_item_text(i),old.get_item_metadata(i),old.is_item_disabled(i)])
	_set_options(new,items,str(old.get_item_metadata(old.selected)) if old.selected>=0 else "")
	new.disabled=old.disabled or new.item_count==0

func _set_options(option:OptionButton,items:Array,preferred:String)->void:
	var sig:=str(items)
	if str(option.get_meta("items",""))!=sig:
		option.set_meta("items",sig);option.clear()
		for item in items:
			option.add_item(str(item[0]));var index:=option.item_count-1
			option.set_item_metadata(index,item[1]);option.set_item_disabled(index,bool(item[2]))
	if option.item_count==0:return
	for i in option.item_count:
		if str(option.get_item_metadata(i))==preferred:
			if option.selected!=i:option.select(i)
			return
	if option.selected<0:option.select(0)

func _option_value(b:OptionButton)->String:
	return str(b.get_item_metadata(b.selected)) if b.selected>=0 and b.selected<b.item_count else ""

func _refresh()->void:
	if not _opened:return
	var cid:=str(world_map.get("selected_city_id"))
	if cid!=city_id:
		city_id=cid;selected_hero_id="";selected_officer_id="";_last_result="";_left_sig="!";_right_sig="!"
	var own:=not cid.is_empty() and bool(world_map.call("_is_city_owned_by_player_mvp",cid))
	var city_name:=str(world_map.call("_format_city_name_by_id",cid,cid)) if not cid.is_empty() else ""
	city_label.text=city_name
	for i in tabs.size():tabs[i].set_pressed_no_signal(i==tab)
	var reading:=tab==3
	for part in [_left,_center,_right,_footer]:part.visible=not reading
	book.visible=reading
	if reading:return
	var recruit:=tab==0;var admin:=tab==1
	_right_scroll.visible=recruit;right_heading.visible=recruit;right_caption.visible=recruit;_admin.visible=admin;_chancellor.visible=tab==2
	gold_caption.visible=recruit;gold_value.visible=recruit;recruit_button.visible=recruit
	status.position.y=976 if recruit else 950;status.size.x=395 if recruit else 530
	if recruit:
		if own:_target_rows=WorldMapRonin.city_rows(world_map,cid)
		else:_target_rows.clear()
		left_heading.text=city_name+"에 머무는 인재"
	elif admin:
		_target_rows=_stationed(cid);left_heading.text=city_name+"의 주둔 장수"
	else:
		_target_rows=[]
		var old:OptionButton=world_map.get("chancellor_assignment_option")
		for i in old.item_count:
			var id:=str(old.get_item_metadata(i))
			if not id.is_empty():
				var h:Dictionary=world_map.call("_get_hero_entry",id)
				if not h.is_empty():_target_rows.append(_row_for(id,h))
		left_heading.text="재상 후보"
	left_count.text="%d명"%_target_rows.size();_rebuild_left()
	if not _target_rows.any(func(row):return str(row.hero_id)==selected_hero_id):
		selected_hero_id=str(_target_rows[0].hero_id) if not _target_rows.is_empty() else ""
		if tab==2:
			var current:=WorldMapChancellor.chancellor_id(world_map)
			if left_buttons.has(current):selected_hero_id=current
	empty_left.visible=_target_rows.is_empty();empty_left.text="머무는 재야 장수가 없습니다." if own and recruit else ("아군 성을 선택하세요." if not own else "선택할 장수가 없습니다.")
	_current_hero={}
	for row in _target_rows:
		if str(row.hero_id)==selected_hero_id:_current_hero=row.hero
	for id in left_buttons:left_buttons[id].set_pressed_no_signal(id==selected_hero_id)
	_show_hero(_current_hero)
	if recruit:
		_refresh_recruit(own)
	elif admin:
		_refresh_admin(own)
	else:
		_refresh_chancellor()
	empty_right.visible=recruit and right_buttons.is_empty()
	empty_right.text="보낼 수 있는 장수가 없습니다."

func _show_hero(hero:Dictionary)->void:
	hero_name.text=str(hero.get("display_name",hero.get("name","")));hero_special.text=_unit_skill(hero)
	hero_unit_icon.texture=_unit_icon(hero);hero_unit_icon.visible=hero_unit_icon.texture!=null
	hero_story.text=HeroBook.by_words(HeroBook.intro(selected_hero_id),BODY,21,600.0)
	hero_special.position.x=124 if hero_unit_icon.visible else 80
	for i in range(4):
		var amount:=WorldMapOfficerDispatch.stat(hero,FIELDS[i]);stat_values[i].text=str(amount) if not hero.is_empty() else ""
		stat_values[i].visible=not hero.is_empty();stat_bars[i].size.x=135.0*clampf(float(amount)/100.0,0.0,1.0)
		stat_values[i].get_parent().get_node("Stat"+str(i)).visible=not hero.is_empty()
	if _portrait_id==selected_hero_id:return
	_portrait_id=selected_hero_id
	var path:=WorldMapHeroPortraitHelper.get_hero_large_portrait_path(hero)
	var supplied:=path.begins_with("res://assets/heroes/portraits_cutout/");var approved:=path.begins_with(REV+"governor_")
	center_portrait.texture=WorldMapHeroPortraitHelper.load_hero_large_portrait_texture(hero)
	center_portrait.size=Vector2(770,770) if supplied else Vector2(770,920)
	center_portrait.position.y=WorldMapHeroPortraitHelper.large_portrait_top_y(center_portrait.texture,95.0)
	_portrait_material.set_shader_parameter("opaque_fallback",not (supplied or approved));center_portrait.visible=center_portrait.texture!=null

func _refresh_recruit(own:bool)->void:
	var available:Array[Dictionary]=[]
	if own:available=WorldMapOfficerDispatch.candidates(world_map,city_id,COMMAND)
	_eligible.clear()
	var all:Array[Dictionary]=[]
	for row in available:_eligible[str(row.hero_id)]=row;all.append(row)
	for row in _stationed(city_id):
		if not _eligible.has(str(row.hero_id)):all.append(row)
	if not _eligible.has(selected_officer_id):selected_officer_id=str(available[0].hero_id) if not available.is_empty() else ""
	_rebuild_right(all)
	for row in all:
		var id:=str(row.hero_id);var h:Dictionary=row.hero
		var b:Button=right_buttons[id];b.set_pressed_no_signal(id==selected_officer_id);b.disabled=not _eligible.has(id)
		var reason:Label=right_reasons[id];var value:Label=right_values[id]
		if _eligible.has(id):
			reason.text="지력 %d  정치 %d"%[WorldMapOfficerDispatch.stat(h,"intelligence"),WorldMapOfficerDispatch.stat(h,"politics")];reason.add_theme_color_override("font_color",MUTED)
			value.text="%d%%"%roundi(WorldMapRecruit.chance_for(h)*100.0);value.add_theme_color_override("font_color",GREEN if id==selected_officer_id else IVORY)
		else:
			reason.text="재상이라 갈 수 없다" if WorldMapChancellor.is_chancellor(world_map,id) else ("파견·부상 중" if WorldMapOfficerDispatch.is_busy(world_map,id) else "보낼 수 없다")
			reason.add_theme_color_override("font_color",WARN);value.text=""
	var allowed:=WorldMapRecruit.check(world_map,city_id,selected_hero_id) if not selected_hero_id.is_empty() else {"ok":false,"text":"등용할 인재가 없습니다."}
	recruit_button.disabled=not own or not bool(allowed.ok) or not _eligible.has(selected_officer_id)
	recruit_button.get_node("Sky").modulate=Color(.45,.45,.45,1) if recruit_button.disabled else Color.WHITE
	gold_value.text=_count(WorldMapRecruit.gold_cost());gold_value.add_theme_color_override("font_color",WARN if WorldMapRecruit.player_gold(world_map)<WorldMapRecruit.gold_cost() else IVORY)
	var last:=WorldMapRecruit.summary_text(WorldMapRecruit.last_results(world_map).filter(func(result):return str(result.get("city_id",""))==city_id))
	if not _last_result.is_empty():status.text=_last_result
	elif not own:status.text=WorldMapRecruit.REASON_TEXT.not_own_city
	elif not bool(allowed.ok):status.text=str(allowed.text)
	elif not last.is_empty():status.text=last
	else:status.text="턴이 끝나면 답을 듣는다.\n거절당하면 %s 뒤 다시 부를 수 있다."%WorldMapUiText.turn_words(WorldMapRecruit.fail_cooldown_turns())
	status.add_theme_color_override("font_color",GREEN if _last_success and not _last_result.is_empty() else (WARN if not bool(allowed.ok) else IVORY))

func _send()->void:
	if recruit_button.disabled:return
	var result:=WorldMapRecruit.start(world_map,city_id,selected_hero_id,selected_officer_id)
	_last_success=bool(result.get("ok",false))
	if _last_success:
		_last_result="%s에게 장수를 보냈다.\n턴이 끝나면 답을 듣는다."%hero_name.text
		world_map.call("_refresh_city_hud_data_bindings")
	else:_last_result=str(result.get("text",""))
	_refresh()

func _refresh_admin(own:bool)->void:
	var entry:Dictionary=world_map.call("_get_city_hud_entry",city_id)
	var items:Array=[["미임명","",false]]
	for row in _target_rows:items.append([row.name,row.hero_id,false])
	_set_options(governor_option,items,str(entry.get("governor_id","")));governor_option.disabled=not own
	var old_panel:Node=world_map.get("city_info_panel")
	_copy_option(old_panel.get("governor_policy_option"),governor_policy);governor_policy.disabled=not own or governor_policy.disabled
	var cities:Array=[]
	var preferred:=_option_value(transfer_option)
	if own:
		for id in world_map.call("_get_city_neighbors_mvp",city_id):
			if bool(world_map.call("_is_city_owned_by_player_mvp",str(id))):cities.append([str(world_map.call("_format_city_name_by_id",str(id),str(id))),str(id),false])
	if cities.is_empty():cities.append(["인접 아군 성 없음","",true])
	_set_options(transfer_option,cities,preferred);transfer_option.disabled=not own or _option_value(transfer_option).is_empty()
	_refresh_move_button()
	status.text=_last_result if not _last_result.is_empty() else ("이동 가능한 인접 아군 성이 없습니다." if transfer_option.disabled else "장수와 이동할 성을 선택하세요.")
	status.add_theme_color_override("font_color",GREEN if _last_success and not _last_result.is_empty() else MUTED)

func _refresh_move_button()->void:
	move_button.disabled=selected_hero_id.is_empty() or _option_value(transfer_option).is_empty() or transfer_option.disabled

func _assign_governor(index:int)->void:
	if governor_option.disabled:return
	var id:=str(governor_option.get_item_metadata(index))
	world_map.call("_on_city_info_governor_assignment_requested",city_id,id)
	_last_success=str((world_map.call("_get_city_hud_entry",city_id) as Dictionary).get("governor_id",""))==id
	_last_result="태수 임명을 변경했다." if _last_success else "태수 임명을 변경할 수 없습니다."
	_refresh()

func _set_governor_policy(index:int)->void:
	if governor_policy.disabled:return
	var old:OptionButton=world_map.get("city_info_panel").get("governor_policy_option")
	old.select(index);old.item_selected.emit(index);_refresh()

func _move()->void:
	if move_button.disabled:return
	var target:=_option_value(transfer_option);var id:=selected_hero_id
	world_map.call("_on_city_info_hero_transfer_confirmed",city_id,id,target)
	_last_success=(world_map.call("_get_city_stationed_hero_ids_for_battle_context",target) as Array).has(id) and not (world_map.call("_get_city_stationed_hero_ids_for_battle_context",city_id) as Array).has(id)
	_last_result="장수가 이동했다." if _last_success else "장수를 이동할 수 없습니다."
	_refresh()

func _refresh_chancellor()->void:
	var old:OptionButton=world_map.get("chancellor_assignment_option");_copy_option(old,chancellor_assignment)
	_copy_option(world_map.get("chancellor_policy_option"),chancellor_policy)
	var id:=WorldMapChancellor.chancellor_id(world_map)
	var hero:Dictionary=world_map.call("_get_hero_entry",id)
	chancellor_summary.text="현재 재상: "+str(hero.get("display_name",hero.get("name","미임명")))
	var policy:Dictionary=world_map.call("_get_chancellor_policy_entry",_option_value(chancellor_policy))
	chancellor_info.text=str(policy.get("description",""))
	status.text="재상은 다음 턴부터 연구를 돕는다.\n출전 및 파견할 수 없다."
	status.add_theme_color_override("font_color",MUTED)

func _assign_chancellor(index:int)->void:
	var old:OptionButton=world_map.get("chancellor_assignment_option")
	old.select(index);old.item_selected.emit(index)
	selected_hero_id=WorldMapChancellor.chancellor_id(world_map);_refresh()

func _set_chancellor_policy(index:int)->void:
	var old:OptionButton=world_map.get("chancellor_policy_option")
	old.select(index);old.item_selected.emit(index);_refresh()
