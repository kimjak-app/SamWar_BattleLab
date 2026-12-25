extends Control
## 640 title layout using existing approved portrait and map textures only.
## This is presentation; the faction selection owner retains gameplay/session actions.
const BODY=preload("res://assets/ui/worldmap/confirmed623/rev625/Pretendard-Bold.otf")
const SERIF=preload("res://assets/font/noto_serif_kr/NotoSerifKR-Bold.otf")
const BLACK=preload("res://assets/font/noto_serif_kr/NotoSerifKR-Black.otf")
const ART="res://assets/ui/worldmap/confirmed623/rev625/"
const MAP=preload("res://assets/source/worldmap/worldmap_bg_v2_test.png")
const INK=Color("#071217")
const GOLD=Color("#e9cd88")
const IVORY=Color("#ede7d8")
const CHECKPOINT="user://worldmap_left_panel_state.json"
var host:Control
var continue_button:Button
var continue_details:Label
var manual_button:Button
var settings_button:Button
var new_button:Button
var exit_button:Button
var selected_button:Button
var rows:Array[Button]=[]
var backgrounds:Dictionary={}
var selection_edges:Dictionary={}
var settings:PopupPanel
var _confirmed_quit:ConfirmationDialog
var _map:TextureRect
var _portrait_visuals:Array[TextureRect]=[]

func _ready()->void:
	name="TitleMenu";size=Vector2(1920,1080);mouse_filter=MOUSE_FILTER_STOP
	var bg:=ColorRect.new();bg.color=INK;bg.size=size;bg.mouse_filter=MOUSE_FILTER_IGNORE;add_child(bg)
	_map=_art("MapBackdrop",MAP,Vector2(220,-38),Vector2(1700,1120))
	_map.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED
	var map_shader:=Shader.new()
	map_shader.code="shader_type canvas_item;void fragment(){vec4 c=COLOR;float gray=dot(c.rgb,vec3(.299,.587,.114));c.rgb=mix(vec3(gray),c.rgb,.58)*.49*vec3(.77,.91,1.0);float left=smoothstep(.03,.30,UV.x);float top=smoothstep(.13,.33,UV.y);float bottom=1.0-smoothstep(.72,1.0,UV.y);c.a*=left*top*bottom;COLOR=c;}"
	var map_mat:=ShaderMaterial.new();map_mat.shader=map_shader;_map.material=map_mat
	_portrait("CaoCao",ART+"governor_cao_cao.webp",Vector2(720,190),600,.80)
	_portrait("Nobunaga",ART+"governor_nobunaga.webp",Vector2(1400,210),570,.80)
	_portrait("Gwanggaeto",ART+"governor_gwanggaeto.webp",Vector2(985,70),790,1.05)
	var veil:=ColorRect.new();veil.name="TitleVeil";veil.size=size;veil.mouse_filter=MOUSE_FILTER_IGNORE
	var veils:=Shader.new();veils.code="shader_type canvas_item;void fragment(){float l=1.0-smoothstep(.28,.46,UV.x);float b=smoothstep(.68,.99,UV.y);float a=max(l*.97,b*.98);COLOR=vec4(.027,.071,.090,a);}"
	var vm:=ShaderMaterial.new();vm.shader=veils;veil.material=vm;add_child(veil)
	var title:=_text(self,"Title","삼국워",Vector2(96,108),Vector2(580,166),136,Color("#e9c878"),BLACK)
	_shadow(title,5)
	var title_shader:=Shader.new()
	title_shader.code="shader_type canvas_item;varying float ty;void vertex(){ty=VERTEX.y;}void fragment(){vec4 c=COLOR;float y=smoothstep(.18,.95,ty/166.0);if(dot(c.rgb,vec3(.299,.587,.114))>.18)c.rgb=mix(vec3(1.0,.965,.83),vec3(.66,.46,.22),y);COLOR=c;}"
	var title_mat:=ShaderMaterial.new();title_mat.shader=title_shader;title.material=title_mat
	var english:=_text(self,"Subtitle","E A S T W A R",Vector2(96,274),Vector2(560,52),31,Color("#d9cfb4"),SERIF);_shadow(english,2)
	continue_button=_row("Continue","이어하기",Vector2(72,400),Vector2(560,112),Callable(host,"_on_continue_pressed"),40)
	continue_details=_text(continue_button,"SaveSummary","",Vector2(26,68),Vector2(510,36),18,GOLD,BODY)
	new_button=_row("NewGame","새 게임",Vector2(72,512),Vector2(560,75),Callable(host,"_show_faction_pick"))
	manual_button=_row("Load","불러오기",Vector2(72,587),Vector2(560,76),Callable())
	manual_button.disabled=true
	manual_button.tooltip_text="수동 저장 불러오기는 게임 안 설정 메뉴에서 이용할 수 있습니다. 시작 화면의 저장 목록은 아직 확정되지 않았습니다."
	manual_button.get_node("MenuLabel").add_theme_color_override("font_color",Color("#73848a"))
	_text(manual_button,"LoadHint","게임 안에서 이용 가능",Vector2(270,22),Vector2(265,32),17,Color("#819096"),BODY)
	settings_button=_row("Settings","설정",Vector2(72,663),Vector2(560,75),Callable(self,"open_settings"))
	exit_button=_row("Quit","끝내기",Vector2(72,738),Vector2(560,75),Callable(self,"_ask_quit"))
	settings=(load("res://WorldMapAudioSettings.tscn") as PackedScene).instantiate();add_child(settings)
	# Retain the existing controls and their signals; tighten only this embedded title instance.
	settings.get_node("Margin/Content").add_theme_constant_override("separation",4)
	# Existing controls, but use an explicitly shown embedded modal window on title.
	# A platform popup can lose focus immediately on the actual mouse release.
	settings.set_flag(Window.FLAG_POPUP,false)
	_confirmed_quit=ConfirmationDialog.new();_confirmed_quit.title="게임 끝내기";_confirmed_quit.dialog_text="삼국워를 종료하시겠습니까?";_confirmed_quit.ok_button_text="끝내기";_confirmed_quit.cancel_button_text="취소"
	_confirmed_quit.confirmed.connect(func():get_tree().quit());add_child(_confirmed_quit)
	refresh_save()

func _art(key:String,texture:Texture2D,at:Vector2,dim:Vector2)->TextureRect:
	var t:=TextureRect.new();t.name=key;t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;t.texture=texture;t.position=at;t.size=dim;t.mouse_filter=MOUSE_FILTER_IGNORE;add_child(t);return t

func _portrait(key:String,path:String,at:Vector2,width:float,brightness:float)->void:
	var texture:=load(path) as Texture2D
	if texture==null:return
	var height:=width*float(texture.get_height())/float(texture.get_width())
	var t:=_art(key,texture,at,Vector2(width,height));_portrait_visuals.append(t)
	var sh:=Shader.new();sh.code="shader_type canvas_item;uniform float brightness=1.0;void fragment(){vec4 c=COLOR;float edges=smoothstep(.01,.13,UV.x)*(1.0-smoothstep(.88,.99,UV.x));float bottom=1.0-smoothstep(.62,.92,UV.y);c.rgb*=brightness;c.a*=edges*bottom;COLOR=c;}"
	var mat:=ShaderMaterial.new();mat.shader=sh;mat.set_shader_parameter("brightness",brightness);t.material=mat

func _text(parent:Node,key:String,caption:String,at:Vector2,dim:Vector2,font_size:int,color:Color,font:Font)->Label:
	var l:=Label.new();l.name=key;l.text=caption;l.position=at;l.size=dim;l.add_theme_font_override("font",font);l.add_theme_font_size_override("font_size",font_size);l.add_theme_color_override("font_color",color);l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;l.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(l);return l

func _shadow(l:Label,n:int)->void:
	l.add_theme_color_override("font_shadow_color",Color(0,0,0,.8));l.add_theme_constant_override("shadow_offset_x",2);l.add_theme_constant_override("shadow_offset_y",n);l.add_theme_constant_override("outline_size",2);l.add_theme_color_override("font_outline_color",Color(0,0,0,.5))

func _row(key:String,caption:String,at:Vector2,dim:Vector2,callback:Callable,font_size:=33)->Button:
	var b:=Button.new();b.name=key;b.position=at;b.size=dim;b.focus_mode=FOCUS_ALL;b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	var neutral:=StyleBoxEmpty.new()
	for st in ["normal","hover","pressed","disabled","focus"]:b.add_theme_stylebox_override(st,neutral)
	add_child(b);rows.append(b)
	var bg:=ColorRect.new();bg.size=dim;bg.mouse_filter=MOUSE_FILTER_IGNORE
	var shader:=Shader.new();shader.code="shader_type canvas_item;void fragment(){COLOR=vec4(.92,.80,.56,.26*(1.0-smoothstep(0.0,1.0,UV.x)));}"
	var material:=ShaderMaterial.new();material.shader=shader;bg.material=material;b.add_child(bg);bg.hide();backgrounds[b]=bg
	var edge:=ColorRect.new();edge.color=GOLD;edge.size=Vector2(4,dim.y);edge.mouse_filter=MOUSE_FILTER_IGNORE;b.add_child(edge);edge.hide();selection_edges[b]=edge
	var label:=_text(b,"MenuLabel",caption,Vector2(26,10 if key=="Continue" else 0),Vector2(510,58 if key=="Continue" else dim.y),font_size,IVORY,BLACK);_shadow(label,3)
	var line:=ColorRect.new();line.color=Color(.91,.81,.54,.17);line.position=Vector2(0,dim.y-1);line.size=Vector2(dim.x,1);line.mouse_filter=MOUSE_FILTER_IGNORE;b.add_child(line)
	if callback.is_valid():b.pressed.connect(callback)
	b.mouse_entered.connect(func():if not b.disabled:_highlight(b))
	b.focus_entered.connect(func():if not b.disabled:_highlight(b))
	return b

func _highlight(b:Button)->void:
	selected_button=b
	for row in rows:
		backgrounds[row].visible=row==b;selection_edges[row].visible=row==b
		if not row.disabled:row.get_node("MenuLabel").add_theme_color_override("font_color",Color("#ffe9b5") if row==b else IVORY)

func _checkpoint_summary()->Dictionary:
	var session:Node=host.call("_get_game_session")
	if not session.has_valid_save():return {"valid":false,"summary":"저장 데이터 없음"}
	var f:=FileAccess.open(CHECKPOINT,FileAccess.READ)
	if f==null:return {"valid":false,"summary":"저장 데이터 확인 필요"}
	var raw:Variant=JSON.parse_string(f.get_as_text())
	if not raw is Dictionary or not raw.get("player_state") is Dictionary:return {"valid":false,"summary":"저장 데이터 확인 필요"}
	var state:Dictionary=raw["player_state"]
	var saved_session:Dictionary=raw.get("game_session",{}) if raw.get("game_session",{}) is Dictionary else {}
	var fact:=str(saved_session.get("player_faction_id",state.get("player_faction_id","")))
	var parts:=PackedStringArray()
	if not fact.is_empty():
		var nation:=WorldMapFactionNames.label(fact)
		var ruler_name:=WorldMapFactionNames.confirmed_ruler_label(fact)
		parts.append(nation+(" "+ruler_name if not ruler_name.is_empty() else ""))
	var turn:=int(state.get("turn_number",0))
	if turn>0:
		var calendar:=WorldCalendarService.new().get_calendar(turn)
		parts.append("%s %d턴"%[str(calendar.get("season_label","")),turn])
	var modified:=FileAccess.get_modified_time(CHECKPOINT)
	if modified>0:
		parts.append(_local_save_timestamp(modified, int(Time.get_unix_time_from_system())))
	return {"valid":true,"summary":" · ".join(parts) if not parts.is_empty() else "저장 데이터 있음"}

# Relative labels compare local calendar days (not elapsed 24-hour periods).
static func _local_save_timestamp(modified: int, now: int) -> String:
	var offset:=int(Time.get_time_zone_from_system().get("bias",0))*60
	var dt:=Time.get_datetime_dict_from_unix_time(modified+offset)
	var today_day:=floori(float(now+offset)/86400.0)
	var saved_day:=floori(float(modified+offset)/86400.0)
	var delta:=today_day-saved_day
	var day_label:="오늘" if delta==0 else ("어제" if delta==1 else "%02d/%02d"%[dt.month,dt.day])
	return "%s %02d:%02d"%[day_label,dt.hour,dt.minute]

func refresh_save()->void:
	var info:=_checkpoint_summary()
	continue_button.disabled=not bool(info.valid);continue_details.text=str(info.summary)
	continue_button.get_node("MenuLabel").add_theme_color_override("font_color",Color("#819096") if continue_button.disabled else IVORY)
	continue_details.add_theme_color_override("font_color",Color("#819096") if continue_button.disabled else GOLD)
	var target:=new_button if continue_button.disabled else continue_button;_highlight(target);target.grab_focus()

func open_settings()->void:
	if settings.visible:return
	var rect:=get_viewport_rect().size
	settings.call("_refresh")
	settings.size=Vector2i(mini(620,int(rect.x)-32),mini(650,int(rect.y)-32))
	settings.position=Vector2i((rect-Vector2(settings.size))*.5)
	settings.show()
	# The reused PopupPanel computes text minima after it becomes visible. Reset the
	# transient pre-layout oversized window once those existing controls settle.
	await get_tree().process_frame
	await get_tree().process_frame
	if not settings.visible:return
	var wanted:=Vector2i(mini(620,int(rect.x)-32),maxi(ceilf(settings.get_contents_minimum_size().y),mini(650,int(rect.y)-32)))
	settings.size=wanted;settings.position=Vector2i((rect-Vector2(settings.size))*0.5)

func _ask_quit()->void:
	_confirmed_quit.popup_centered()
