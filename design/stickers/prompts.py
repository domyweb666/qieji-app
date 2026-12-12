import json, sys

CHAR = ("A single cute chubby eggplant character: one plump, rounded teardrop-shaped eggplant body in soft violet purple (#9B5BF0) "
        "with a slightly deeper purple (#7A3FD6) shading on one side, a pale lavender (#DCC8FB) scalloped leafy calyx cap on top "
        "with a short stubby lavender stem. Two small dark dot eyes and a small smile on the purple body, small rosy pink cheeks (#F4A0B8). "
        "Tiny stubby arms, no legs.")
STYLE = ("Style: bold-outline cartoon sticker illustration. Thick, even, dark plum outline (#2A1058) around every shape, flat color fills, "
         "only a couple of small highlights, playful and cheerful, kawaii.")
END = ("Isolated on a fully transparent background. One single subject group, centered, everything fully visible with generous empty margin "
       "on all sides, nothing cropped. The silhouette is one connected shape. No text, no letters, no numbers, no readable writing, no watermark. "
       "No border, no white outline, no sticker edge, no frame. No drop shadow, no ground shadow, no background elements.")

SCENES = [
    ("line1", "The eggplant proudly holds a cream-colored (#F8EAD2) fountain pen and has just written one short squiggly line on a small cream paper card, looking pleased."),
    ("line10", "The eggplant happily holds up a small cream (#F8EAD2) notepad filled with several short squiggly lines."),
    ("line100", "The eggplant sits next to a tall neat stack of cream and corn-yellow (#F2C94C) paper cards, leaning on it contentedly."),
    ("line500", "The eggplant hugs a thick, chunky purple notebook bulging with pages, eyes closed in a satisfied smile."),
    ("line1000", "The eggplant stands triumphantly on top of a big pile of cream paper sheets, wearing a tiny golden crown, with a few small golden sparkles around it."),
    ("long30", "The eggplant holds the top of a very long cream paper list that unrolls in loops down to the ground, covered in short squiggly lines, looking amazed."),
    ("strike1", "The eggplant swipes a pen across a cream paper strip, drawing one bold purple strike-through line across a squiggle, with a satisfied wink."),
    ("strike30", "The eggplant sits beside a small heap of crumpled cream paper strips, each with a purple line crossed through it, wiping its brow happily."),
    ("strike300", "The eggplant wears a big round gold medal ribbon with a check mark on it, standing proud with chest out."),
    ("clearAll", "The eggplant cheers with both tiny arms raised next to a cream paper list where every squiggly line is crossed out and a big green check mark is drawn, small confetti pieces flying."),
    ("note3", "The eggplant juggles three paper sheets in the air: one corn-yellow (#F2C94C), one mint green (#9BD8B6) and one sky blue (#9CC9F0)."),
    ("note10", "The eggplant peeks out from behind a fanned-out spread of ten small colorful paper sheets in yellow, green, blue, pink and orange, like a hand of cards."),
    ("color", "The eggplant holds a wooden paint palette with dabs of corn yellow, pink, mint and blue paint, and a small brush with a fresh splash of color."),
    ("glyph", "The eggplant holds a calligraphy brush in one arm and a small square cream tile in the other, with a single bold brush stroke mark on the tile (an abstract stroke, not a letter)."),
    ("pin", "The eggplant hugs a big glossy red push pin that pins a small corn-yellow paper sheet, looking determined."),
    ("folder", "The eggplant hugs a purple paper folder with a few colorful paper sheets sticking out of the top, smiling warmly."),
]

reqs = []
for i, (sid, scene) in enumerate(SCENES):
    reqs.append({"index": i, "id": sid, "prompt": " ".join([CHAR, scene, STYLE, END])})
json.dump(reqs, open(sys.argv[1], "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print(len(reqs), max(len(r["prompt"]) for r in reqs))
