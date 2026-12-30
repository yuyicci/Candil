"""Puts captures side by side: python3 tests/hoja.py folder out.png name name…"""
import sys
from PIL import Image
folder, out, *names = sys.argv[1:]
images = [Image.open(f"{folder}/{n}.png").convert("RGB") for n in names]
sheet = Image.new("RGB", (sum(i.width + 12 for i in images), max(i.height for i in images)), "#444")
x = 0
for image in images:
    sheet.paste(image, (x, 0))
    x += image.width + 12
sheet.save(out)
