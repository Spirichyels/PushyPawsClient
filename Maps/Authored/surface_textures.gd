extends RefCounted

const Document = preload("res://Maps/Authored/map_document.gd")
static var presets := {}

static func texture(id: String, uploaded: Dictionary) -> Texture2D:
    if id == "solid":
        return null
    if uploaded.has(id):
        var bytes := Document.image_bytes(uploaded[id])
        if not bytes.is_empty():
            var image := Image.new()
            if image.load_png_from_buffer(bytes) == OK:
                image.generate_mipmaps()
                return ImageTexture.create_from_image(image)
        return null
    if not id in Document.SURFACES:
        return null
    if not presets.has(id):
        var image := Image.create_empty(64,64,false,Image.FORMAT_RGB8)
        var rng := RandomNumberGenerator.new()
        rng.seed = 791
        for y in range(64):
            for x in range(64):
                var noise := rng.randf_range(-.08,.08)
                var shade := .8
                match id:
                    "stone":
                        var seam := y % 16 < 2 or (x + 12 * (y / 16)) % 24 < 2
                        shade = .43 if seam else .83
                    "wood":
                        shade = .45 if y % 16 < 2 else .78 + sin(y*1.8 + cos(x*.19))*.12
                    "metal":
                        shade = .46 if x % 32 < 2 or y % 32 < 2 else .86
                        if x % 32 in range(4,7) and y % 32 in range(4,7):
                            shade = .31
                    "tiles":
                        shade = .42 if x % 16 < 2 or y % 16 < 2 else .7 + .19 * ((x / 16 + y / 16) % 2)
                    "grass":
                        shade = .65 + rng.randf()*.3
                image.set_pixel(x,y,Color.WHITE * clampf(shade+noise,.1,1))
        image.generate_mipmaps()
        presets[id] = ImageTexture.create_from_image(image)
    return presets[id]
