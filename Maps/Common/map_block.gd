@tool
extends StaticBody3D
@export var dimensions:=Vector3(2,.35,3):
    set(value):
        dimensions=value
        if is_node_ready():_build()
@export var tint:=Color("#526577"):
    set(value):
        tint=value
        if is_node_ready():_build()
@export var glow:=0.0:
    set(value):
        glow=value
        if is_node_ready():_build()
@export var albedo_texture: Texture2D:
    set(value):
        albedo_texture=value
        if is_node_ready():_build()
static var meshes: Dictionary={}
static var shapes: Dictionary={}
static var materials: Dictionary={}
func _ready() -> void:_build()
func _build() -> void:
    var size_key:=str(dimensions.snapped(Vector3.ONE*.001))
    if not meshes.has(size_key):
        var mesh:=BoxMesh.new();mesh.size=dimensions
        meshes[size_key]=mesh
        var shape:=BoxShape3D.new();shape.size=dimensions
        shapes[size_key]=shape
    var material_key:=str(tint)+str(glow)
    if not materials.has(material_key):
        var material:=StandardMaterial3D.new();material.albedo_color=tint;material.roughness=.85
        material.emission_enabled=glow>0;material.emission=tint;material.emission_energy_multiplier=glow
        materials[material_key]=material
    var current_material: StandardMaterial3D=materials[material_key]
    if albedo_texture:
        current_material=current_material.duplicate()
        current_material.albedo_texture=albedo_texture
    $Mesh.mesh=meshes[size_key];$Mesh.material_override=current_material
    $Collision.shape=shapes[size_key]
