extends SceneTree
## 653 provided portrait archive, import sidecars and shared large-portrait lookup.
var checks:=0
var failures:Array[String]=[]
func _initialize()->void:call_deferred("_run")
func _check(ok:bool,tag:String)->void:
	checks+=1
	if not ok:failures.append(tag);printerr("[CUTOUT653] FAIL ",tag)
func _run()->void:
	const BASE:="res://assets/heroes/portraits_cutout/"
	const ORIGINAL:="res://assets/heroes/portraits/"
	const APPROVED:="res://assets/ui/worldmap/confirmed623/rev625/governor_"
	var seen:={}
	for region in ["china","japan","korea","manchuria","mongol","steppe","tibet"]:
		for file in DirAccess.get_files_at(BASE+region):
			if not file.ends_with(".webp"):continue
			var path:String=BASE+region+"/"+file
			var original:String=ORIGINAL+region+"/"+file.get_basename()+".png"
			var id:=file.get_basename().trim_prefix(region+"_")
			_check(not seen.has(path) and ResourceLoader.exists(original),"matching unchanged original "+file);seen[path]=true
			var tex:=ResourceLoader.load(path) as Texture2D
			_check(tex!=null and tex.get_size()==Vector2(512,512),"supplied cutout imports 512x512 "+file)
			if tex!=null:
				var image:=tex.get_image()
				if image.is_compressed():image.decompress()
				_check(image.detect_alpha()!=Image.ALPHA_NONE,"actual alpha in imported texture "+file)
				var occupied:=false
				for x in range(image.get_width()):
					occupied=occupied or image.get_pixel(x,0).a>0.0
				_check(WorldMapHeroPortraitHelper.large_portrait_top_y(tex,55.0)==(0.0 if occupied else 55.0),"first alpha row chooses position "+file)
			var hero:={"hero_id":id,"portrait_image":original}
			var expected:String=APPROVED+id+".webp" if ResourceLoader.exists(APPROVED+id+".webp") else path
			_check(WorldMapHeroPortraitHelper.get_hero_large_portrait_path(hero)==expected,"approved > supplied cutout exact identity "+file)
	_check(seen.size()==297,"all 297 supplied assets imported")
	_check(WorldMapHeroPortraitHelper.get_hero_large_portrait_path({})=="","empty portrait no fake asset")
	# Independent synthetic cases verify the generic predicate, not hero names.
	var fixture:=Image.create(8,8,false,Image.FORMAT_RGBA8)
	fixture.fill(Color.TRANSPARENT);fixture.set_pixel(2,1,Color.WHITE)
	_check(WorldMapHeroPortraitHelper.large_portrait_top_y(ImageTexture.create_from_image(fixture),55.0)==55.0,"padding on first row retains inset")
	fixture.set_pixel(7,0,Color(1,1,1,1.0/255.0))
	_check(WorldMapHeroPortraitHelper.large_portrait_top_y(ImageTexture.create_from_image(fixture),55.0)==0.0,"visible first-row alpha at last column pins top")
	_check(WorldMapHeroPortraitHelper.large_portrait_top_y(ImageTexture.create_from_image(fixture),55.0,12.0)==12.0,"caller can supply an alternate screen edge")
	fixture.fill(Color.WHITE)
	_check(WorldMapHeroPortraitHelper.large_portrait_top_y(ImageTexture.create_from_image(fixture),55.0)==55.0,"opaque fallback retains inset")
	_check(WorldMapHeroPortraitHelper.large_portrait_top_y(null,55.0)==55.0,"missing image retains inset")
	print("[CUTOUT653] checks=",checks," failures=",failures);quit(0 if failures.is_empty() else 1)
