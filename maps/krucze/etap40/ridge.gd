extends Control
# A small layered mountain print, also used as the four light swatches.
var variant:=2
const SKY=[["566971","bcc7bd","465c59","273e3c"],["252636","c26849","613e40","322e34"],["101f2a","506a77","2a4652","172f39"],["637f87","d5d3b6","7a928e","405e5e"]]

func _draw()->void:
	var colors:Array=SKY[variant]
	var w:=size.x
	var h:=size.y
	for i in 48:
		draw_rect(Rect2(0,h*i/48.,w,h/48.+1),Color(colors[0]).lerp(Color(colors[1]),i/47.))
	var rng:=RandomNumberGenerator.new()
	rng.seed=46+variant
	if variant==2:
		for i in 40:
			draw_circle(Vector2(rng.randf()*w,rng.randf()*h*.51),.61,Color(1,1,.85,rng.randf_range(.15,.55)))
	var orb:=Vector2(w*.721,h*.315)
	if variant!=0:
		var r:=h*.103
		for i in 9:draw_circle(orb,r+i*r*.24,Color(1,.93,.69,.023))
		draw_circle(orb,r,Color("d8e6db") if variant==2 else Color("ffc590") if variant==1 else Color("efedcf"),true,-1,true)
	for j in 3:
		var path:=PackedVector2Array([Vector2(0,h)])
		var color:=Color(colors[2]) if j==0 else Color(colors[3]) if j==1 else Color("0d1b1c")
		var n:=ceili(w/3.)
		for i in n+1:
			var u:=float(i)/n
			var x:=w*u
			var y:=h*(.474+j*.18+.103*sin(8*u+j*1.6)+.047*cos(u*19.+j)+rng.randf_range(-.023,.023))
			y=minf(y,h-1.)
			path.append(Vector2(x,y))
			if j>0 and i>1 and i<n-1 and rng.randf()<.64:
				var tall:=h*rng.randf_range(.09,.29)*(.6 if j==1 else 1.)
				for k in 4:
					var v:=Vector2(x,y-tall+k*tall*.22)
					var b:=Vector2(tall*(.07+k*.033),tall*.49)
					draw_colored_polygon(PackedVector2Array([v,v+b,v+Vector2(-b.x,b.y)]),color)
		path.append(Vector2(w,h))
		draw_colored_polygon(path,color)
	if w>200:
		for i in int(w):
			draw_rect(Rect2(i,0,1,h),Color(.047,.094,.1,1.-smoothstep(.15,.77,i/w)))
