# Pixel bounds include gutters. The head retains its authored UVs and the strip reads on both sides.
CUTS = [(0, 0, 768, 768), (768, 0, 1024, 192), (768, 192, 1024, 384),
        (768, 384, 1024, 512), (768, 512, 1024, 640), (768, 640, 1024, 768),
        (0, 768, 768, 952), (768, 768, 1024, 952), (0, 952, 768, 1024)]
HEAD, BLUE, PEARL, GOLD, JOINT, STONE, BOARD, SERIAL, LENS = range(len(CUTS))
# Split the original plain lens strip to house four readable enamel transfers on the same sheet.
CUTS[LENS] = (0, 952, 12, 1024)
CAMERA, LAMPS, DISPATCH, DIAGRAM = range(9, 13)
CUTS.extend([(24,952,274,1024),(274,952,524,1024),(524,952,774,1024),(774,952,1024,1024)])
LOOM = len(CUTS)
CUTS.append((12,952,24,1024))
