import base64

png_base64 = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8/5+hHgAGgwJ/lK3TAAAAAElFTkSuQmCC"

with open("C:\\Users\\darkl\\Downloads\\projects\\glass_music\\assets\\wallpaper.png", "wb") as f:
    f.write(base64.b64decode(png_base64))

print("Created minimal wallpaper.png placeholder")