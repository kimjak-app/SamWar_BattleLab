extends "res://scripts/worldmap/ui/worldmap_diplomacy_window_640.gd"
## Trade presentation only. Existing controllers validate and execute every order.
const TRADE=preload("res://scripts/worldmap/actions/trade_action_service.gd")
const TRANSFER=preload("res://scripts/worldmap/actions/internal_trade_transfer_service.gd")
const NAMES={"gold":"금","rice":"쌀","barley":"보리","seafood":"수산물","wood":"목재","iron":"철","horses":"말","silk":"비단","salt":"소금"}
var internal:=false
var target_id:=""
var source_option:OptionButton
var external_tab:Button
var internal_tab:Button
var auto_button:Button
var manual_button:Button
var target_buttons:Dictionary={}
var rows:Dictionary={}
var values:Dictionary={}
var table:Control
var target_heading:Label
var price_heading:Label
var trade_heading:Label
var gold_heading:Label
var pay_label:Label
var receive_label:Label
var net_label:Label
var chancellor_label:Label
var source_label:Label
var _targets:Array[String]=[]
var _table_sig:=""
var _target_sig:=""
var _refreshing:=false
var _message:=""
var _last_validation:Dictionary={}
var _last_preview:Dictionary={}
var _last_action_result:Dictionary={}

func _ready()->void:
	super._ready()
	name="TradeWindow640"

func _build()->void:
	_background=ColorRect.new();_background.color=Color("#0a151b");_background.mouse_filter=MOUSE_FILTER_IGNORE;add_child(_background)
	_left=_group("TradeLeft",Vector2(34,0),Vector2(400,1080))
	_text(_left,"Title","교역",Vector2(0,27),Vector2(360,60),38,IVORY,true)
	source_label=_text(_left,"SourceLabel","출발 성",Vector2(0,88),Vector2(100,38),20,MUTED)
	source_option=OptionButton.new();source_option.name="SourceCity";source_option.position=Vector2(104,87);source_option.size=Vector2(290,44)
	source_option.add_theme_font_override("font",BODY);source_option.add_theme_font_size_override("font_size",23);source_option.add_theme_stylebox_override("normal",_box(Color("#192f38")));source_option.item_selected.connect(_choose_source)
	_left.add_child(source_option)
	target_heading=_heading(_left,"TargetHeading","길이 닿는 나라",150,400)
	faction_rows=_scroll(_left,"TradeTargets",Vector2(0,196),Vector2(400,510),90)
	center_portrait=_art(_left,"ChancellorPortrait",null,Vector2(-25,710),Vector2(430,430));center_portrait.material=_portrait_material
	chancellor_label=_text(_left,"ChancellorName","",Vector2(8,963),Vector2(380,44),23,GOLD,true)
	_center=_group("TradeTable",Vector2(470,0),Vector2(1404,1080))
	external_tab=_button(_center,"ExternalTab","다른 나라와",Vector2(0,35),Vector2(185,55),Callable(self,"_switch_tab").bind(false));external_tab.toggle_mode=true
	internal_tab=_button(_center,"InternalTab","우리 성끼리",Vector2(200,35),Vector2(185,55),Callable(self,"_switch_tab").bind(true));internal_tab.toggle_mode=true
	auto_button=_button(_center,"ChancellorMode","재상 자동",Vector2(790,35),Vector2(156,48),Callable(self,"_mode").bind("chancellor"));auto_button.toggle_mode=true
	manual_button=_button(_center,"ManualMode","직접 교역",Vector2(960,35),Vector2(156,48),Callable(self,"_mode").bind("manual"));manual_button.toggle_mode=true
	_text(_center,"ResourceHeading","자원",Vector2(15,137),Vector2(170,32),20,MUTED)
	_text(_center,"StockHeading","창고 보유량",Vector2(205,137),Vector2(170,32),20,MUTED)
	price_heading=_text(_center,"PriceHeading","1개 시세",Vector2(365,137),Vector2(160,32),20,MUTED)
	trade_heading=_text(_center,"TradeHeading","◀ 팔기                         사기 ▶",Vector2(580,137),Vector2(470,32),20,GOLD)
	_text(_center,"AmountHeading","수량",Vector2(1074,137),Vector2(150,32),20,MUTED)
	gold_heading=_right_text(_center,"GoldHeading","금",Vector2(1220,137),Vector2(175,32),20,MUTED)
	_line(_center,Vector2(0,174),1404)
	table=_group("Rows",Vector2(470,180),Vector2(1404,648))
	_footer=_group("TradeFooter",Vector2(470,0),Vector2(1404,1080))
	notice=_text(_footer,"Notice","",Vector2(0,838),Vector2(1160,43),22,MUTED)
	status=_text(_footer,"Status","",Vector2(0,880),Vector2(1160,42),22,WARN)
	pay_label=_text(_footer,"Pay","",Vector2(0,939),Vector2(460,100),24)
	receive_label=_text(_footer,"Receive","",Vector2(475,939),Vector2(480,100),24)
	net_label=_text(_footer,"Net","",Vector2(960,939),Vector2(240,100),26,GREEN)
	for label in [pay_label,receive_label,net_label]:
		label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	send_button=_button(_footer,"Submit","",Vector2(1230,880),Vector2(174,174),Callable(self,"_submit"),87)
	send_button.set_meta("sfx_id","command_confirm")
	var sky:=_art(send_button,"Sky",load("res://assets/ui/turn_button/sky_1_day.png"),Vector2(8,8),Vector2(158,158),true)
	var sky_shader:=Shader.new()
	sky_shader.code="shader_type canvas_item;void fragment(){vec4 c=COLOR;float lower=smoothstep(.42,.96,UV.y);c.rgb=mix(c.rgb,vec3(.015,.030,.038),lower*.88);c.a*=1.0-smoothstep(.48,.50,distance(UV,vec2(.5)));COLOR=c;}"
	var sky_material:=ShaderMaterial.new();sky_material.shader=sky_shader;sky.material=sky_material
	var ring:=Panel.new();ring.position=Vector2(8,8);ring.size=Vector2(158,158);ring.mouse_filter=MOUSE_FILTER_IGNORE;var rim:=_box(Color.TRANSPARENT,GOLD,79);rim.set_border_width_all(3);rim.corner_detail=32;ring.add_theme_stylebox_override("panel",rim);send_button.add_child(ring)
	var cap:=_text(send_button,"Caption","교역한다",Vector2(6,94),Vector2(162,60),27,IVORY,true);cap.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;_shadow(cap,3)
	legacy=_button(self,"LegacyDetail","지도·상세",Vector2(1655,13),Vector2(155,45),Callable(hud,"_open_legacy_trade"))
	close_button=_button(self,"Close","×",Vector2(1840,13),Vector2(56,45),Callable(hud,"_close_trade_window"));close_button.add_theme_font_size_override("font_size",30)

func begin(logical_size:Vector2)->void:
	controller=world_map.call("_ensure_trade_controller")
	_opened=true;internal=false;city_id="";target_id="";values={};_target_sig="";_table_sig="";_message="";_portrait_key="!";_last_action_result={}
	_refresh_sources();city_id=str(world_map.get("selected_city_id"))
	if not controller.get_player_owned_city_ids_for_trade().has(city_id):
		city_id=str(source_option.get_item_metadata(0)) if source_option.item_count>0 else ""
	_choose_source_by_id(city_id)
	var stored:Dictionary=controller.get_manual_trade_order(city_id)
	if not stored.is_empty():
		target_id=str(stored.get("target_city_id",""))
		for rid in stored.get("orders",{}):
			var item:Dictionary=stored.orders[rid]
			values[rid]=int(item.amount)*(1 if item.action=="import" else -1)
	show();synchronize(logical_size);_refresh()

func synchronize(logical_size:Vector2)->void:
	size=logical_size;_background.size=size
	var dx:=logical_size.x-1920.0;var dy:=logical_size.y-1080.0
	_center.position.x=470.0+dx;table.position.x=_center.position.x;_footer.position=Vector2(_center.position.x,dy)
	close_button.position.x=logical_size.x-80;legacy.position.x=logical_size.x-265

func _input(event:InputEvent)->void:
	if _opened and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		hud.call("_close_trade_window");get_viewport().set_input_as_handled()

func _refresh_sources()->void:
	source_option.clear()
	for id in controller.get_player_owned_city_ids_for_trade():
		source_option.add_item(_label_city(id));source_option.set_item_metadata(source_option.item_count-1,id)

func _label_city(id:String)->String:
	return str(world_map.call("_format_city_name_by_id",id,id))

func _choose_source(index:int)->void:
	var id:=str(source_option.get_item_metadata(index))
	_choose_source_by_id(id)
	# Explicit source selection adopts this real city; existing HUD tracks
	# it independently from the temporary auto-source selected at entry.
	var marker=world_map.get("_city_markers_by_id").get(id)
	if marker!=null:GameAudio.quietly(marker.city_selected.emit.bind(marker))
	_refresh()

func _choose_source_by_id(id:String)->void:
	city_id=id;target_id="";values={};_target_sig="";_table_sig="";_message=""
	for index in source_option.item_count:
		if str(source_option.get_item_metadata(index))==id:source_option.select(index);break

func _switch_tab(value:bool)->void:
	if internal!=value:
		internal=value;target_id="";values={};_target_sig="";_table_sig="";_message=""
	_refresh()

func _tab_id()->String:
	return "internal-trade" if internal else "external-trade"

func _mode(mode:String)->void:
	# Same existing mode-change handler, including its existing persistence fields.
	world_map.set("_selected_city_detail_tab",_tab_id())
	world_map.call("_on_trade_control_mode_button_pressed",mode)
	world_map.call("_close_manual_trade_order_panel");world_map.call("_close_internal_trade_transfer_panel")
	_refresh()

func _auto()->bool:
	return str(world_map.get("_trade_control_modes").get(_tab_id(),"chancellor"))=="chancellor"

func _choose_target(id:String)->void:
	target_id=id;values={};_message="";_table_sig="";_refresh()

func _refresh_targets()->void:
	_targets=controller.get_internal_trade_connected_player_city_ids(city_id) if internal else controller.get_external_trade_candidate_city_ids(city_id)
	if not _targets.has(target_id):target_id=_targets[0] if not _targets.is_empty() else ""
	var relation_signature:Array=[]
	for id in _targets:relation_signature.append([_owner(id),controller.get_trade_efficiency_for_cities(city_id,id)])
	var sig:=str([internal,city_id,_targets,target_id,relation_signature])
	if sig==_target_sig:return
	_target_sig=sig
	for child in faction_rows.get_children():faction_rows.remove_child(child);child.queue_free()
	target_buttons.clear()
	for id in _targets:
		var nation:=_owner(id)
		var label:=_label_city(id) if internal else str(world_map.call("_format_faction_label",nation))+"   "+_label_city(id)
		var b:=_button(faction_rows,"Target_"+id,"",Vector2.ZERO,Vector2(400,85),Callable(self,"_choose_target").bind(id),0)
		b.custom_minimum_size=Vector2(380,85);b.toggle_mode=true
		b.add_theme_stylebox_override("normal",_box(Color(.02,.055,.065,.12),Color.TRANSPARENT,0));b.add_theme_stylebox_override("hover",_box(Color(.13,.23,.25,.65),GOLD,0))
		_setup_row_selection(b);_set_row_selection(b,id==target_id)
		var disc:=Panel.new();disc.position=Vector2(12,9);disc.size=Vector2(66,66);disc.mouse_filter=MOUSE_FILTER_IGNORE;disc.add_theme_stylebox_override("panel",_box(_faction_color(nation).darkened(.25),GOLD,33));b.add_child(disc)
		var crest:=_art(disc,"Crest",null,Vector2(8,8),Vector2(50,50));hud.dress_crest(disc,crest,nation,66.0)
		_text(b,"TargetName",label,Vector2(82,4),Vector2(280,40),26,IVORY,true)
		var eff:float=controller.get_trade_efficiency_for_cities(city_id,id) if not internal else 1.0
		var relation:=str(world_map.call("_format_faction_relation_status_for_ui",world_map.call("_get_faction_relation_status",_owner(city_id),nation))) if not internal else ""
		_text(b,"Relation","내부 이송" if internal else (relation+" · 효율 %s%%" % str(roundi(eff*100)) if eff>0 else relation+" · 교역할 수 없다"),Vector2(82,46),Vector2(290,30),19,GREEN if eff>0 else WARN)
		target_buttons[id]=b
	target_heading.text=("연결된 아군 성" if internal else "길이 닿는 나라")+"   "+str(_targets.size())

func _resources()->Array:
	return TRANSFER.RESOURCE_ORDER if internal else TRADE.TRADE_RESOURCE_ORDER

func _rebuild_rows()->void:
	var sig:=str([internal,city_id,target_id])
	if sig==_table_sig:return
	_table_sig=sig
	for child in table.get_children():table.remove_child(child);child.queue_free()
	rows.clear()
	var i:=0
	for rid in _resources():
		var row:=Control.new();row.name="Row_"+rid;row.position=Vector2(0,i*72);row.size=Vector2(1404,70);row.mouse_filter=MOUSE_FILTER_IGNORE;table.add_child(row)
		if i%2==1:
			var shade:=ColorRect.new();shade.color=Color(.15,.20,.19,.46);shade.size=row.size;shade.mouse_filter=MOUSE_FILTER_IGNORE;row.add_child(shade)
		_art(row,"Icon",load(hud.CRAFT+"res_"+rid+".png"),Vector2(14,9),Vector2(50,50))
		_text(row,"Resource",NAMES[rid],Vector2(76,8),Vector2(135,54),28,IVORY,true)
		var stock:=_text(row,"Stock","",Vector2(205,8),Vector2(145,54),25)
		var price:=_text(row,"Price","",Vector2(365,8),Vector2(155,54),25,GOLD)
		var minus:=_button(row,"Minus","−",Vector2(550,20),Vector2(40,40),Callable(self,"_step").bind(rid,-1),20)
		minus.set_meta("sfx_silent",true)
		var slider:=HSlider.new();slider.name="QuantitySlider";slider.position=Vector2(610,27);slider.size=Vector2(350,30);slider.step=1;slider.value_changed.connect(_value.bind(rid))
		var track:=_box(Color("#2a3d43"),Color.TRANSPARENT,3);track.content_margin_top=3;track.content_margin_bottom=3
		slider.add_theme_stylebox_override("slider",track);slider.add_theme_stylebox_override("grabber_area",_box(Color.TRANSPARENT,Color.TRANSPARENT,3));slider.add_theme_stylebox_override("grabber_area_highlight",_box(Color.TRANSPARENT,Color.TRANSPARENT,3));row.add_child(slider)
		var center_tick:=ColorRect.new();center_tick.position=Vector2(784,30);center_tick.size=Vector2(2,17);center_tick.color=MUTED;center_tick.mouse_filter=MOUSE_FILTER_IGNORE;row.add_child(center_tick)
		var fill:=ColorRect.new();fill.position=Vector2(785,37);fill.size=Vector2(0,5);fill.mouse_filter=MOUSE_FILTER_IGNORE;row.add_child(fill)
		var plus:=_button(row,"Plus","+",Vector2(980,20),Vector2(40,40),Callable(self,"_step").bind(rid,1),20)
		plus.set_meta("sfx_silent",true)
		var amount:=SpinBox.new();amount.name="Quantity";amount.position=Vector2(1040,5);amount.size=Vector2(150,40);amount.step=1;amount.add_theme_font_override("font",BODY);amount.add_theme_font_size_override("font_size",23);amount.value_changed.connect(_value.bind(rid));amount.get_line_edit().add_theme_font_override("font",BODY);amount.get_line_edit().add_theme_font_size_override("font_size",23);row.add_child(amount)
		var action_label:=_text(row,"ActionCaption","",Vector2(1046,45),Vector2(150,23),17,MUTED)
		var gold:=_right_text(row,"GoldDelta","",Vector2(1220,8),Vector2(175,54),25)
		_line(row,Vector2(0,70),1404)
		rows[rid]={"stock":stock,"price":price,"slider":slider,"amount":amount,"minus":minus,"plus":plus,"gold":gold,"action":action_label,"tick":center_tick,"fill":fill}
		i+=1

func _step(id:String,delta:int)->void:
	_value(int(values.get(id,0))+delta,id)

func _value(amount:float,id:String)->void:
	if _refreshing:return
	var limits:Dictionary=rows.get(id,{})
	if limits.is_empty():return
	var val:=clampi(roundi(amount),int(limits.amount.min_value),int(limits.amount.max_value))
	values[id]=val;_message="";_refresh()

func _order()->Dictionary:
	var items:Dictionary={}
	for rid in values:
		var n:=int(values[rid])
		if n!=0:items[rid]={"action":"import" if n>0 else "export","amount":absi(n)}
	return {"source_city_id":city_id,"target_city_id":target_id,"orders":items}

func _amounts()->Dictionary:
	var amounts:Dictionary={}
	for id in values:
		if int(values[id])>0:amounts[id]=int(values[id])
	return amounts

func _format_assets(items:Dictionary)->String:
	var parts:Array[String]=[]
	for id in NAMES:
		if int(items.get(id,0))>0:parts.append(NAMES[id]+" "+_count(int(items[id])))
	return " · ".join(parts) if not parts.is_empty() else "없음"

func _refresh()->void:
	if _refreshing or controller==null:return
	_refreshing=true
	_refresh_targets();_rebuild_rows()
	external_tab.set_pressed_no_signal(not internal);internal_tab.set_pressed_no_signal(internal)
	auto_button.set_pressed_no_signal(_auto());manual_button.set_pressed_no_signal(not _auto());manual_button.disabled=_targets.is_empty()
	var storage:Dictionary=controller.get_city_storage(city_id) if not city_id.is_empty() else {}
	var eff:float=controller.get_trade_efficiency_for_cities(city_id,target_id) if not internal else 1.0
	var blocked:=_auto() or target_id.is_empty() or eff<=0.0
	price_heading.visible=true;price_heading.text="남는 재고" if internal else "1개 시세";gold_heading.text="도착 성 창고" if internal else "금"
	var target_stock:Dictionary=controller.get_city_storage(target_id) if internal and not target_id.is_empty() else {}
	trade_heading.text="이송 수량" if internal else "◀ 팔기                                  사기 ▶"
	var pay:Dictionary={};var receive:Dictionary={};var net:=0
	for rid in rows:
		var row:Dictionary=rows[rid];var stock:=int(storage.get(rid,0));var lo:int=0 if internal else -mini(999,stock);var hi:int=stock if internal else 999
		row.stock.text=_count(stock);row.price.visible=true
		row.price.text=_count(int(world_map.call("_get_trade_market_price",rid))) if not internal else ""
		row.amount.min_value=lo;row.amount.max_value=hi;row.amount.set_value_no_signal(clampi(int(values.get(rid,0)),lo,hi));row.amount.editable=not blocked
		var no_stock:=internal and hi==0
		row.slider.min_value=0 if internal else -999;row.slider.max_value=1 if no_stock else hi if internal else 999
		row.slider.set_value_no_signal(row.amount.value);row.slider.editable=not blocked and not no_stock
		row.slider.modulate=Color(.55,.55,.55) if no_stock else Color.WHITE
		row.tick.visible=not internal
		var origin:=610.0 if internal else 785.0
		var fraction:=float(row.amount.value)/maxf(1.0,float(hi if internal else 999))
		var span:=fraction*(350.0 if internal else 175.0)
		row.fill.position.x=origin+minf(span,0.0);row.fill.size.x=absf(span);row.fill.color=GREEN if span>=0 else GOLD
		var n:=int(row.slider.value);values[rid]=n
		row.action.text="없음" if n==0 else "이송" if internal else "사기" if n>0 else "팔기"
		row.action.add_theme_color_override("font_color",MUTED if n==0 else GREEN if internal or n>0 else GOLD)
		row.minus.disabled=blocked or n<=lo;row.plus.disabled=blocked or n>=hi
		var delta:=0
		if internal:
			if n>0:pay[rid]=n;receive[rid]=n
			row.price.text=_count(stock-n)
			row.price.add_theme_color_override("font_color",WARN if n>0 else MUTED)
			row.gold.text=_count(int(target_stock.get(rid,0)))+(" +"+_count(n) if n>0 else "") if not target_id.is_empty() else "—"
		elif n>0:
			delta=-controller.calculate_trade_import_cost(rid,n,eff);pay["gold"]=int(pay.get("gold",0))-delta;receive[rid]=n
		elif n<0:
			delta=controller.calculate_trade_export_gain(rid,-n,eff);pay[rid]=-n;receive["gold"]=int(receive.get("gold",0))+delta
		if not internal:
			row.gold.text=("+" if delta>0 else "")+_count(delta) if delta!=0 else "—"
			row.price.add_theme_color_override("font_color",GOLD)
		row.gold.add_theme_color_override("font_color",GREEN if internal and n>0 or delta>0 else WARN if delta<0 else MUTED)
		net+=delta
	pay_label.text=("지금 보내는 것" if internal else "지금 내주는 것")+"\n"+_format_assets(pay)
	receive_label.text=("도착 성이 받는 것" if internal else "턴 종료에 받는 것")+"\n"+_format_assets(receive)
	var food_before:=0;var food_added:=0
	for rid in ["rice","barley","seafood"]:
		food_before+=int(target_stock.get(rid,0));food_added+=int(receive.get(rid,0))
	net_label.text="금 증감\n"+("+" if net>0 else "")+_count(net) if not internal else ("도착 성 식량\n"+_count(food_before)+" → "+_count(food_before+food_added) if not target_id.is_empty() else "")
	net_label.add_theme_color_override("font_color",GREEN if net>=0 else WARN)
	_last_validation=controller.validate_internal_transfer(city_id,target_id,_amounts()) if internal else controller.validate_external_manual_trade_execution(_order())
	_last_preview={} if internal else controller.build_external_manual_trade_execution_preview(_order())
	send_button.disabled=blocked or not bool(_last_validation.get("ok",false));send_button.get_node("Caption").text="이송한다" if internal else "교역한다"
	send_button.get_node("Sky").modulate=Color(.45,.45,.45) if send_button.disabled else Color.WHITE
	notice.position.y=838 if internal else 758
	status.position.y=880 if internal else 800
	notice.text="연결된 아군 성 사이에 즉시 이송합니다." if internal else "턴 종료에 정산합니다. 상대가 부족하면 예약 자원을 돌려받습니다."
	status.text=_message if not _message.is_empty() else ("재상 자동 설정" if _auto() else "교역할 상대가 없습니다." if target_id.is_empty() else str(_last_validation.get("message",_last_validation.get("reason",""))) if not bool(_last_validation.get("ok",false)) else "실행할 수 있습니다.")
	status.add_theme_color_override("font_color",GREEN if bool(_last_validation.get("ok",false)) and not blocked else MUTED if _auto() else WARN)
	var ch:=WorldMapChancellor.chancellor_id(world_map)
	if ch!=_portrait_key:
		_portrait_key=ch
		var hero:Dictionary=world_map.call("_get_hero_entry",ch) if not ch.is_empty() else {}
		center_portrait.texture=WorldMapHeroPortraitHelper.load_hero_large_portrait_texture(hero) if not hero.is_empty() else null
		center_portrait.visible=center_portrait.texture!=null
		var portrait_path:=WorldMapHeroPortraitHelper.get_hero_large_portrait_path(hero)
		_portrait_material.set_shader_parameter("opaque_fallback",not (portrait_path.begins_with(REV+"governor_") or portrait_path.begins_with("res://assets/heroes/portraits_cutout/")))
		chancellor_label.text="재상 "+str(hero.get("name","")) if not hero.is_empty() else "재상 미임명"
	_refreshing=false

func _submit()->void:
	_refresh()
	if send_button.disabled:return
	if internal:
		_last_action_result=controller.execute_internal_transfer(city_id,target_id,_amounts())
	else:
		var order:Dictionary=controller.normalize_manual_trade_order_payload(_order(),city_id)
		if order.is_empty():return
		controller.store_manual_trade_order(order)
		_last_action_result=world_map.call("_execute_external_manual_trade_order",order)
	var success:=bool(_last_action_result.get("ok",internal and _last_action_result.has("amounts")))
	_message=str(_last_action_result.get("message",_last_action_result.get("reason","")))
	if success:values.clear()
	world_map.call("_refresh_city_hud_data_bindings");world_map.call("_refresh_left_world_status_panel");world_map.call("_refresh_unified_panel_content");_refresh()
