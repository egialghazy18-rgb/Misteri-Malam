extends RefCounted

static var cache := {}

static func get_texture(path: String) -> Texture2D:
    if cache.has(path):
        return cache[path]
    var texture: Texture2D = load(path)
    var image := texture.get_image()
    if image != null:
        if image.is_compressed():
            image.decompress()
        image.generate_mipmaps()
        texture = ImageTexture.create_from_image(image)
    cache[path] = texture
    return texture
