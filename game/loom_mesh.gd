extends RefCounted
## Small vertex-colour mesh writer for the chase lens. Static fixtures are
## batched once, not a node per cell. Craft point toward local -Z.
var points := PackedVector3Array()
var colors := PackedColorArray()

func tri(a: Vector3, b: Vector3, c: Vector3, ink: Color) -> void:
	points.append_array(PackedVector3Array([a,b,c]))
	colors.append_array(PackedColorArray([ink,ink,ink]))

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, ink: Color) -> void:
	tri(a,b,c,ink)
	tri(a,c,d,ink)

func box(at: Vector3, span: Vector3, ink: Color) -> void:
	var lo := at - span * .5
	var hi := at + span * .5
	var a := Vector3(lo.x, hi.y, lo.z)
	var b := Vector3(hi.x, hi.y, lo.z)
	var c := Vector3(hi.x, hi.y, hi.z)
	var d := Vector3(lo.x, hi.y, hi.z)
	var h := Vector3.UP * span.y
	quad(a,b,c,d,ink)
	quad(a-h,b-h,b,a,ink.darkened(.24))
	quad(b-h,c-h,c,b,ink.darkened(.44))
	quad(c-h,d-h,d,c,ink.darkened(.19))
	quad(d-h,a-h,a,d,ink.darkened(.35))

# A square-section luminous cord between arbitrary points in 3D.
func rod(a: Vector3, b: Vector3, radius: float, ink: Color) -> void:
	var axis := (b - a).normalized()
	if axis == Vector3.ZERO: return
	var i := axis.cross(Vector3.UP if absf(axis.y) < .95 else Vector3.RIGHT).normalized() * radius
	var j := axis.cross(i)
	quad(a+i,a+j,b+j,b+i,ink)
	quad(a+j,a-i,b-i,b+j,ink.darkened(.14))
	quad(a-i,a-j,b-j,b-i,ink.darkened(.27))
	quad(a-j,a+i,b+i,b-j,ink)

func finish() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if points.is_empty(): return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_COLOR] = colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# Lathed bobbin with an axle running fore/aft, copper thread alternating
# light and dark over its facets. The split runners leave it exposed.
func _spool(z1: float, z2: float, radius: float, ink: Color) -> void:
	for i in 14:
		var a := Vector2.from_angle(TAU * i / 14.0) * radius
		var b := Vector2.from_angle(TAU * (i+1) / 14.0) * radius
		var c := Vector3(a.x, .47+a.y, z1)
		var d := Vector3(b.x, .47+b.y, z1)
		var dz := Vector3.BACK * (z2-z1)
		var shade := .24 - .21 * (a.y / radius)
		quad(c,d,d+dz,c+dz,ink.darkened(shade))
		tri(Vector3(0,.47,z2),c+dz,d+dz,ink.darkened(.28))
		tri(Vector3(0,.47,z1),d,c,ink.darkened(.2))

func shuttle(rival: bool) -> ArrayMesh:
	var enamel := Color("ffac73") if rival else Color("80f1d5")
	var edge := Color("ffe8af") if rival else Color("d5fff0")
	var frame := Color("845366") if rival else Color("356a7a")
	box(Vector3(0,.24,.12),Vector3(1.14,.22,1.75),frame.darkened(.48))
	_spool(-.94,.98,.115,Color("cbb38d"))
	_spool(-.56,.58,.25,Color("a36c64"))
	for i in 11: _spool(-.54 + i*.105,-.49 + i*.105,.267,Color("ffca8c"))
	for side: float in [-1,1]:
		var prev := PackedVector3Array()
		# station: depth, offset from axle, half width, top height
		for s: Vector4 in [Vector4(1.44,.57,.09,.42),Vector4(1.1,.62,.21,.64),Vector4(.44,.58,.22,.74),Vector4(-.59,.47,.19,.67),Vector4(-1.22,.32,.14,.49),Vector4(-1.7,.10,.055,.34)]:
			var ring := PackedVector3Array([
				Vector3(side*(s.y-s.z),s.w-.10,s.x),Vector3(side*(s.y-.62*s.z),s.w,s.x),
				Vector3(side*(s.y+.45*s.z),s.w+.025,s.x),Vector3(side*(s.y+s.z),s.w-.10,s.x),
				Vector3(side*(s.y+.7*s.z),.19,s.x),Vector3(side*(s.y-.65*s.z),.17,s.x)])
			if not prev.is_empty():
				var inks := [enamel.darkened(.24),edge,enamel,frame,frame.darkened(.48),frame.darkened(.30)]
				for j in 6: quad(prev[j],prev[(j+1)%6],ring[(j+1)%6],ring[j],inks[j])
			else:
				for j in range(1,5): tri(ring[0],ring[j],ring[j+1],frame)
			prev = ring
		rod(Vector3(.57*side,.39,1.45),Vector3(.68*side,.42,1.33),.045,edge)
		rod(Vector3(.79*side,.48,1.08),Vector3(.8*side,.51,.54),.032,enamel.lightened(.12))
		for i in 4:
			var z := .46 + i*.133
			rod(Vector3(side*.54,.745-(z-.46)*.16,z),Vector3(side*.68,.747-(z-.46)*.16,z-.04),.013,frame)
	box(Vector3(0,.48,.91),Vector3(.96,.18,.17),enamel)
	box(Vector3(0,.48,-.84),Vector3(.75,.18,.18),enamel)
	box(Vector3(0,.47,1.02),Vector3(.46,.08,.09),edge)
	return finish()

func patrol() -> ArrayMesh:
	var gold := Color("ffc566")
	# Spinning crown over a hot diamond core, not another rider silhouette.
	var top := Vector3(0,1.43,0)
	var bottom := Vector3(0,.12,0)
	for j in 8:
		var a := Vector2.from_angle(j*TAU/8.0) * (.76 if j%2==0 else .4)
		var b := Vector2.from_angle((j+1)*TAU/8.0) * (.4 if j%2==0 else .76)
		var c := Vector3(a.x,.67,a.y)
		var d := Vector3(b.x,.67,b.y)
		tri(c,d,top,gold if j%2 else Color("fff4b1"))
		tri(d,c,bottom,Color("dc815b") if j%2 else Color("8b5261"))
		rod(c,d,.033,Color("fff2a7"))
	return finish()
