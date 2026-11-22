"""Photos polaroid des images de fond (issue #1413).

Les images assets/images/www/bg_top_left.png et bg_top_right.png portent
chacune deux photos de scenes du jeu. Leur contenu est compresse : ce script le
refait a partir des captures du mode photo du jeu (touche F7 en dev, cf.
src/PhotoMode.au3).

Le contenu d'une photo est droit : seule sa decoupe est inclinee. Dans les
images de fond, un pixel du jeu (pixel des sprites) vaut un bloc de 4x4 ; dans
les captures (vue de jeu logique), un bloc de 2x2.

Pour chaque photo, le script :
  1. lit l'ancien contenu sous la decoupe (blocs 4x4, ramenes a 1 pixel) ;
  2. cherche, parmi toutes les images de la rafale de la scene, l'image et la
     position qui lui ressemblent le plus (ecart quadratique masque, par FFT).
     L'ancienne photo peut montrer la scene en miroir (celle du scooter) : les
     deux sens sont essayes, mais la nouvelle photo montre toujours la scene
     telle que le jeu la dessine ;
  3. ecrit, dans le dossier de sortie :
       <photo>_x1.png    le rectangle droit qui contient la decoupe, 1 pixel
                         par pixel du jeu ;
       <photo>_x4.png    le meme, agrandi x4 sans lissage (echelle des images
                         de fond) ;
       <photo>_cadre.png l'image de fond entiere, transparente sauf la partie
                         visible de la photo, posee a sa place ;
     puis, par image de fond, <fond>_apercu.png : l'image de fond avec les
     nouvelles photos a la place des anciennes.

Usage (depuis la racine du depot) :
    python tools/build_border_photos.py [--photos photos] [--out photos/out]

Dependances : Pillow et numpy.
"""

import argparse
import glob
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

REPO = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
BG_DIR = os.path.join(REPO, "assets", "images", "www")

# Taille d'un pixel du jeu dans les images de fond et dans les captures.
BG_BLOCK = 4
CAPTURE_BLOCK = 2

# Marges du cadre d'un polaroid autour de sa photo (pixels des images de fond),
# relevees sur les photos du dessous : bord haut, gauche et droit fins, bas
# large. Sert a savoir quelle partie de la photo du dessus est cachee.
FRAME_MARGIN_TOP = 11
FRAME_MARGIN_SIDE = 11
FRAME_MARGIN_BOTTOM = 60

# Coins de la photo (haut-gauche, haut-droit, bas-droit, bas-gauche dans le
# repere de la photo), en pixels de l'image de fond, releves sur les images
# d'origine. Ordre de la liste = ordre des scenes du mode photo.
#   folder   : sous-dossier de la rafale (PhotoModeRules_SceneFolder) ;
#   covered_by : photo dont le polaroid recouvre celle-ci.
PHOTOS = [
    {
        "name": "photo_canape",
        "folder": "1_canape",
        "bg": "bg_top_right.png",
        "corners": [(30.3, 229.3), (229.7, 194.1), (265.0, 394.2), (65.6, 429.4)],
        "covered_by": None,
    },
    {
        "name": "photo_tableau",
        "folder": "2_tableau",
        "bg": "bg_top_right.png",
        "corners": [(70.3, 45.2), (273.7, 27.5), (291.3, 230.7), (88.0, 248.3)],
        "covered_by": "photo_canape",
    },
    {
        "name": "photo_salle_des_profs",
        "folder": "3_salle_des_profs",
        "bg": "bg_top_left.png",
        "corners": [(120.0, 36.0), (324.0, 36.0), (324.0, 240.0), (120.0, 240.0)],
        "covered_by": "photo_scooter",
    },
    {
        "name": "photo_scooter",
        "folder": "4_scooter",
        "bg": "bg_top_left.png",
        "corners": [(177.8, 186.3), (374.5, 238.8), (321.8, 436.2), (125.1, 383.8)],
        "covered_by": None,
    },
]


# ---------------------------------------------------------------------------
# Geometrie
# ---------------------------------------------------------------------------

def expand_quad(corners, top, side, bottom):
    """Agrandit un quadrilatere dans son propre repere (marges en pixels)."""
    c = np.array(corners, float)
    ux = c[1] - c[0]
    ux /= np.linalg.norm(ux)
    uy = c[3] - c[0]
    uy /= np.linalg.norm(uy)
    return [
        tuple(c[0] - ux * side - uy * top),
        tuple(c[1] + ux * side - uy * top),
        tuple(c[2] + ux * side + uy * bottom),
        tuple(c[3] - ux * side + uy * bottom),
    ]


def polygon_mask(size, corners):
    img = Image.new("L", size, 0)
    ImageDraw.Draw(img).polygon([tuple(p) for p in corners], fill=255)
    return np.asarray(img) > 0


def visible_mask(photo, size):
    """Partie visible de la photo dans son image de fond."""
    mask = polygon_mask(size, photo["corners"])
    if photo["covered_by"]:
        top = PHOTO_BY_NAME[photo["covered_by"]]
        frame = expand_quad(top["corners"], FRAME_MARGIN_TOP, FRAME_MARGIN_SIDE, FRAME_MARGIN_BOTTOM)
        mask &= ~polygon_mask(size, frame)
    return mask


def block_phase(rgb, mask, block):
    """Decalage (x, y) de la grille des blocs dans l'image, mesure sur la zone
    masquee : la ou les colonnes / lignes changent le plus souvent."""
    inner = mask.copy()
    inner[1:, :] &= mask[:-1, :]
    inner[:, 1:] &= mask[:, :-1]
    diff_x = (np.abs(np.diff(rgb, axis=1)).sum(axis=2) > 0) & inner[:, 1:]
    diff_y = (np.abs(np.diff(rgb, axis=0)).sum(axis=2) > 0) & inner[1:, :]
    cols = np.nonzero(diff_x)[1] + 1
    rows = np.nonzero(diff_y)[0] + 1
    px = int(np.argmax(np.bincount(cols % block, minlength=block)))
    py = int(np.argmax(np.bincount(rows % block, minlength=block)))
    return px, py


# ---------------------------------------------------------------------------
# Ancien contenu (reference de la recherche)
# ---------------------------------------------------------------------------

def load_reference(photo):
    bg = np.asarray(Image.open(os.path.join(BG_DIR, photo["bg"])).convert("RGBA")).astype(float)
    h, w = bg.shape[:2]
    rgb = bg[..., :3]
    mask = visible_mask(photo, (w, h))
    px, py = block_phase(rgb, mask, BG_BLOCK)

    xs = [p[0] for p in photo["corners"]]
    ys = [p[1] for p in photo["corners"]]
    i0 = int(np.floor((min(xs) - px) / BG_BLOCK))
    i1 = int(np.ceil((max(xs) - px) / BG_BLOCK))
    j0 = int(np.floor((min(ys) - py) / BG_BLOCK))
    j1 = int(np.ceil((max(ys) - py) / BG_BLOCK))
    aw, ah = i1 - i0, j1 - j0

    ref = np.zeros((ah, aw, 3))
    weight = np.zeros((ah, aw))
    for j in range(ah):
        for i in range(aw):
            x = px + (i0 + i) * BG_BLOCK
            y = py + (j0 + j) * BG_BLOCK
            if x < 0 or y < 0 or x + BG_BLOCK > w or y + BG_BLOCK > h:
                continue
            m = mask[y:y + BG_BLOCK, x:x + BG_BLOCK]
            if m.all():
                # Moyenne du bloc : attenue les artefacts de compression.
                ref[j, i] = rgb[y:y + BG_BLOCK, x:x + BG_BLOCK].reshape(-1, 3).mean(axis=0)
                weight[j, i] = 1.0
    origin = (px + i0 * BG_BLOCK, py + j0 * BG_BLOCK)
    return ref, weight, origin, mask


# ---------------------------------------------------------------------------
# Captures
# ---------------------------------------------------------------------------

def capture_variants(path, mirror):
    """Image d'une capture ramenee a 1 pixel par pixel du jeu, pour les 4
    phases possibles de la grille 2x2."""
    img = Image.open(path).convert("RGB")
    if mirror:
        img = img.transpose(Image.FLIP_LEFT_RIGHT)
    a = np.asarray(img).astype(float)
    out = []
    for qy in range(CAPTURE_BLOCK):
        for qx in range(CAPTURE_BLOCK):
            sub = a[qy:, qx:]
            hh = sub.shape[0] // CAPTURE_BLOCK
            ww = sub.shape[1] // CAPTURE_BLOCK
            sub = sub[:hh * CAPTURE_BLOCK, :ww * CAPTURE_BLOCK]
            art = sub.reshape(hh, CAPTURE_BLOCK, ww, CAPTURE_BLOCK, 3).mean(axis=(1, 3))
            out.append(((qx, qy), art))
    return out


def correlate(a, k):
    """Correlation 'valide' de a (H, W) par k (h, w), par FFT."""
    H, W = a.shape
    h, w = k.shape
    fh, fw = H + h, W + w
    fa = np.fft.rfft2(a, (fh, fw))
    fk = np.fft.rfft2(k[::-1, ::-1], (fh, fw))
    full = np.fft.irfft2(fa * fk, (fh, fw))
    return full[h - 1:H, w - 1:W]


def best_offset(art, ref, weight):
    """Position du rectangle de reference dans l'image qui minimise l'ecart
    quadratique moyen sur les pixels ponderes. Renvoie (ecart, x, y)."""
    if art.shape[0] < ref.shape[0] or art.shape[1] < ref.shape[1]:
        return None
    total = weight.sum()
    ssd = np.zeros((art.shape[0] - ref.shape[0] + 1, art.shape[1] - ref.shape[1] + 1))
    for c in range(3):
        a = art[..., c]
        r = ref[..., c]
        ssd += correlate(a * a, weight) - 2 * correlate(a, weight * r) + (weight * r * r).sum()
    idx = np.unravel_index(np.argmin(ssd), ssd.shape)
    rms = np.sqrt(max(ssd[idx], 0) / (total * 3))
    return rms, int(idx[1]), int(idx[0])


# ---------------------------------------------------------------------------
# Programme
# ---------------------------------------------------------------------------

PHOTO_BY_NAME = {p["name"]: p for p in PHOTOS}


def build_photo(photo, photos_dir, out_dir):
    frames = sorted(glob.glob(os.path.join(photos_dir, photo["folder"], "*.png")))
    if not frames:
        print("  %s : aucune capture dans %s" % (photo["name"], os.path.join(photos_dir, photo["folder"])))
        return None
    ref, weight, origin, mask = load_reference(photo)

    best = None
    for path in frames:
        for mirror in (False, True):
            for phase, art in capture_variants(path, mirror):
                found = best_offset(art, ref, weight)
                if found and (best is None or found[0] < best[0]):
                    best = (found[0], found[1], found[2], path, phase, art, mirror)
    if best is None:
        print("  %s : captures plus petites que la photo" % photo["name"])
        return None

    rms, x, y, path, phase, art, mirror = best
    ah, aw = ref.shape[:2]
    crop = np.clip(np.round(art[y:y + ah, x:x + aw]), 0, 255).astype(np.uint8)
    if mirror:
        # Trouvee en miroir : rendue telle que le jeu la montre.
        crop = crop[:, ::-1]
    x1 = Image.fromarray(np.ascontiguousarray(crop), "RGB")
    x4 = x1.resize((aw * BG_BLOCK, ah * BG_BLOCK), Image.NEAREST)
    x1.save(os.path.join(out_dir, photo["name"] + "_x1.png"))
    x4.save(os.path.join(out_dir, photo["name"] + "_x4.png"))

    bg_size = mask.shape[::-1]
    placed = Image.new("RGBA", bg_size, (0, 0, 0, 0))
    placed.paste(x4.convert("RGBA"), origin)
    alpha = Image.fromarray((mask * 255).astype(np.uint8), "L")
    cadre = Image.new("RGBA", bg_size, (0, 0, 0, 0))
    cadre.paste(placed, (0, 0), alpha)
    cadre.save(os.path.join(out_dir, photo["name"] + "_cadre.png"))

    print("  %s : %s%s, phase %s, position (%d, %d), ecart moyen %.1f" % (
        photo["name"], os.path.basename(path), " (miroir)" if mirror else "", phase, x, y, rms))
    return cadre


def main():
    parser = argparse.ArgumentParser(description=__doc__.split("\n\n")[0])
    parser.add_argument("--photos", default=os.path.join(REPO, "photos"),
                        help="dossier des rafales du mode photo")
    parser.add_argument("--out", default=None, help="dossier de sortie (defaut : <photos>/out)")
    args = parser.parse_args()
    out_dir = args.out or os.path.join(args.photos, "out")
    os.makedirs(out_dir, exist_ok=True)

    built = {}
    for photo in PHOTOS:
        cadre = build_photo(photo, args.photos, out_dir)
        if cadre is not None:
            built[photo["name"]] = cadre

    for bg_name in sorted({p["bg"] for p in PHOTOS}):
        layers = [built[p["name"]] for p in PHOTOS if p["bg"] == bg_name and p["name"] in built]
        if not layers:
            continue
        preview = Image.open(os.path.join(BG_DIR, bg_name)).convert("RGBA")
        for layer in layers:
            preview.alpha_composite(layer)
        preview.save(os.path.join(out_dir, os.path.splitext(bg_name)[0] + "_apercu.png"))

    print("Sortie : %s" % out_dir)
    return 0 if len(built) == len(PHOTOS) else 1


if __name__ == "__main__":
    sys.exit(main())
