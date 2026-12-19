# usage: python tests/montage.py <out.png> <cols> <scale> img1 img2 ...   (contact sheet of test pictures)
import sys
from PIL import Image
out, cols, scale = sys.argv[1], int(sys.argv[2]), float(sys.argv[3])
imgs = [Image.open(p).convert("RGB") for p in sys.argv[4:]]
w, h = int(imgs[0].width * scale), int(imgs[0].height * scale)
rows = (len(imgs) + cols - 1) // cols
sheet = Image.new("RGB", (cols * w, rows * h), (20, 20, 20))
for i, im in enumerate(imgs):
    sheet.paste(im.resize((w, h)), ((i % cols) * w, (i // cols) * h))
sheet.save(out)
print("saved", out, sheet.size)
