# SPDX-License-Identifier: AGPL-3.0-or-later
# What every figure is (for size classes) and where figures may move (stage zones), per image.
# figs: name -> (what, typical real-world height in metres or None for a sky body, moves)
# moves: walks | flies | swims | floats (on a water surface) | drives (on a road) | fixed
# horizon: y in sheet units (1000 along the short side) or None; zones: (kind, label, box [x0, y0, x1, y1] or polygon), sheet units
SKY = None
SEM = {
    'knights-and-dragon-sideways': dict(
        figs={'tall knight': ('knight', 1.8, 'walks'), 'knight with the yellow shield': ('knight', 1.8, 'walks'), 'small knight': ('knight', 1.8, 'walks'), 'dragon': ('dragon', 4.0, 'walks'),
              'tower with a flag': ('castle tower', 15.0, 'fixed'), 'sun': ('sun', SKY, 'fixed')},
        horizon=775, zones=[('sky', 'sky above the hill', [0, 0, 1414, 740]), ('ground', 'green hill', [(0, 800), (350, 765), (700, 752), (1060, 765), (1414, 800), (1414, 1000), (0, 1000)])]),
    'dog-on-a-rug-sideways': dict(
        figs={'dog': ('dog', 0.6, 'walks'), 'ball': ('ball', 0.2, 'fixed'), 'bone': ('bone', 0.1, 'fixed'), 'bowl': ('food bowl', 0.1, 'fixed')},
        horizon=None, zones=[('surface', 'rug', [300, 640, 1040, 745])]),
    'painted-elephant-with-balloons': dict(
        figs={'elephant': ('elephant', 3.0, 'walks'), 'red balloon': ('balloon', 0.3, 'flies'), 'yellow balloon': ('balloon', 0.3, 'flies'), 'blue balloon': ('balloon', 0.3, 'flies'),
              'brown ground': ('ground', None, 'fixed'), 'green bush': ('bush', 1.0, 'fixed'), 'sun': ('sun', SKY, 'fixed'), 'bird': ('bird', 0.2, 'flies')},
        horizon=1160, zones=[('sky', 'air above the ground', [0, 0, 1000, 1130]), ('ground', 'brown ground strokes', [60, 1135, 940, 1200])]),
    'pencil-robots-sideways': dict(
        figs={'big robot': ('robot', 2.0, 'walks'), 'round robot': ('robot', 1.6, 'walks'), 'alien': ('alien', 1.4, 'walks'), 'robot dog': ('robot dog', 0.5, 'walks'), 'rocket': ('rocket', 12.0, 'flies'),
              'planet with a ring': ('planet', SKY, 'fixed'), 'star left': ('star', SKY, 'fixed'), 'star middle': ('star', SKY, 'fixed'), 'star right': ('star', SKY, 'fixed'), 'flag': ('flag', 1.0, 'fixed')},
        horizon=800, zones=[('sky', 'space above the ground line', [0, 0, 1414, 790]), ('ground', 'moon ground below the line', [0, 800, 1414, 1000])]),
    'sea-animals-in-tanks': dict(
        figs={'octopus': ('octopus', 0.6, 'swims'), 'striped fish': ('fish', 0.15, 'swims'), 'starfish': ('starfish', 0.15, 'walks'), 'crab': ('crab', 0.1, 'walks'), 'blue fish': ('fish', 0.1, 'swims'), 'green fish': ('fish', 0.1, 'swims'),
              'big tank': ('aquarium', 0.8, 'fixed'), 'small tank': ('aquarium', 0.5, 'fixed'), 'lamp over the tank': ('lamp', 0.4, 'fixed'), 'sea plant': ('water plant', 0.4, 'fixed'), 'rock': ('rock', 0.2, 'fixed'), 'castle': ('toy castle', 0.15, 'fixed')},
        horizon=None, zones=[('water', 'water in the big tank', [50, 335, 905, 890]), ('ground', 'sand in the big tank', [50, 885, 905, 930]), ('water', 'water in the small tank', [990, 480, 1368, 870]), ('ground', 'sand in the small tank', [990, 866, 1368, 902])]),
    'boy-in-the-kitchen': dict(
        figs={'boy': ('boy', 1.3, 'walks'), 'cat': ('cat', 0.3, 'walks'), 'ceiling lamp': ('ceiling lamp', 0.4, 'fixed'), 'window': ('window', 1.2, 'fixed'), 'clock': ('wall clock', 0.3, 'fixed'), 'shelf with cups': ('shelf', 0.8, 'fixed'),
              'fridge': ('fridge', 1.8, 'fixed'), 'table': ('table', 0.75, 'fixed'), 'cake with a candle': ('cake', 0.2, 'fixed'), 'chair': ('chair', 0.9, 'fixed'), 'stove with a pot': ('stove', 1.1, 'fixed'), 'cat bowl': ('bowl', 0.08, 'fixed')},
        horizon=None, zones=[('ground', 'kitchen floor', [20, 1183, 985, 1300]), ('surface', 'table top', [235, 960, 455, 985])]),
    'night-camp-with-moon': dict(
        figs={'girl with a lantern': ('girl', 1.2, 'walks'), 'boy with a stick': ('boy', 1.2, 'walks'), 'fox': ('fox', 0.4, 'walks'), 'campfire': ('campfire', 0.6, 'fixed'), 'tent': ('tent', 1.5, 'fixed'), 'moon': ('moon', SKY, 'fixed'),
              **{f'star {i}': ('star', SKY, 'fixed') for i in range(1, 6)}},
        horizon=800, zones=[('sky', 'night sky', [0, 0, 1414, 790]), ('ground', 'grass', [10, 800, 1400, 990])]),
    'tadpole-family': dict(
        figs={'big blue one': ('person', 1.7, 'walks'), 'red one': ('person', 1.7, 'walks'), 'small green one': ('child', 1.1, 'walks'), 'purple one': ('child', 1.1, 'walks'), 'many-legged animal': ('dog', 0.5, 'walks'),
              'sun': ('sun', SKY, 'fixed'), 'scribble knot': ('scribble', 0.3, 'fixed')},
        horizon=1335, zones=[('sky', 'air above the ground line', [0, 0, 1000, 1320]), ('ground', 'below the green ground line', [0, 1335, 1000, 1414])]),
    'birthday-table': dict(
        figs={'girl with plaits': ('girl', 1.3, 'walks'), 'boy singing': ('boy', 1.3, 'walks'), 'child with the tongue out': ('child', 1.3, 'walks'), 'boy with teeth': ('boy', 1.3, 'walks'), 'dog under the table': ('dog', 0.5, 'walks'),
              'table': ('table', 0.75, 'fixed'), 'cake with five candles': ('cake', 0.25, 'fixed'), 'present': ('present', 0.2, 'fixed'), 'two cups': ('cups', 0.1, 'fixed'), 'garland': ('garland', 0.3, 'fixed'),
              'red balloon': ('balloon', 0.3, 'flies'), 'yellow balloon': ('balloon', 0.3, 'flies'), 'blue balloon': ('balloon', 0.3, 'flies')},
        horizon=None, zones=[('ground', 'floor line', [0, 925, 1414, 1000]), ('surface', 'table top', [250, 612, 1160, 640])]),
    'snail-garden-watercolour': dict(
        figs={'snail': ('snail', 0.04, 'walks'), 'butterfly': ('butterfly', 0.04, 'flies'), 'ladybird': ('ladybird', 0.01, 'walks'), 'red flower': ('flower', 0.4, 'fixed'), 'yellow flower': ('flower', 0.4, 'fixed'), 'blue flower': ('flower', 0.4, 'fixed'),
              'sun': ('sun', SKY, 'fixed'), 'cloud': ('cloud', SKY, 'fixed')},
        horizon=760, zones=[('sky', 'sky', [0, 0, 1414, 745]), ('ground', 'grass', [0, 755, 1414, 1000])]),
    'finger-paint-caterpillar-sideways': dict(
        figs={'caterpillar': ('caterpillar', 0.03, 'walks'), 'ladybird': ('ladybird', 0.01, 'flies'), 'pink flower': ('flower', 0.4, 'fixed'), 'blue flower': ('flower', 0.4, 'fixed'), 'sun': ('sun', SKY, 'fixed'), 'cloud': ('cloud', SKY, 'fixed')},
        horizon=800, zones=[('sky', 'sky', [0, 0, 1414, 740]), ('ground', 'grass strokes', [0, 740, 1414, 1000])]),
    'pony-under-a-rainbow': dict(
        figs={'pony': ('pony', 1.3, 'walks'), 'child with an apple': ('girl', 1.2, 'walks'), 'bird on the rainbow': ('bird', 0.2, 'flies'), 'rainbow': ('rainbow', SKY, 'fixed'), 'cloud left': ('cloud', SKY, 'fixed'), 'cloud right': ('cloud', SKY, 'fixed'),
              'sun': ('sun', SKY, 'fixed'), 'flower left': ('flower', 0.2, 'fixed'), 'flower right': ('flower', 0.2, 'fixed')},
        horizon=1130, zones=[('sky', 'sky', [0, 0, 1000, 1120]), ('ground', 'grass', [0, 1130, 1000, 1300])]),
    # ---- movement set
    'boats-on-the-lake': dict(
        figs={'sailing boat': ('sailing boat', 6.0, 'floats'), 'rowing boat with a rower': ('rowing boat', 1.2, 'floats'), 'steamship': ('ship', 15.0, 'floats'), 'duck': ('duck', 0.3, 'swims'), 'jumping fish': ('fish', 0.3, 'swims'),
              'gull': ('gull', 0.3, 'flies'), 'lighthouse': ('lighthouse', 25.0, 'fixed'), 'buoy': ('buoy', 1.0, 'floats'), 'sun': ('sun', SKY, 'fixed'), 'cloud': ('cloud', SKY, 'fixed')},
        horizon=338, zones=[('sky', 'sky', [0, 0, 1414, 270]), ('ground', 'far shore', [(0, 300), (350, 268), (700, 300), (1050, 262), (1414, 298), (1414, 338), (0, 338)]), ('water', 'lake', [0, 342, 1414, 1000])]),
    'street-with-cars-sideways': dict(
        figs={'red car': ('car', 1.5, 'drives'), 'yellow bus': ('bus', 3.0, 'drives'), 'child on a bike': ('child on a bike', 1.4, 'drives'), 'woman with a dog': ('woman', 1.7, 'walks'), 'house with a red roof': ('house', 8.0, 'fixed'),
              'block of flats': ('block of flats', 14.0, 'fixed'), 'tree': ('tree', 7.0, 'fixed'), 'street lamp': ('street lamp', 5.0, 'fixed'), 'traffic light': ('traffic light', 3.0, 'fixed'), 'sun': ('sun', SKY, 'fixed'), 'cloud': ('cloud', SKY, 'fixed'),
              'bird': ('bird', 0.2, 'flies')},
        horizon=595, zones=[('sky', 'sky above the houses', [0, 0, 1414, 300]), ('ground', 'far side in front of the houses', [0, 560, 1414, 598]), ('road', 'street', [(0, 602), (1414, 594), (1414, 852), (0, 860)]), ('ground', 'pavement in front', [0, 866, 1414, 1000])]),
    'kite-over-the-meadow': dict(
        figs={'child with the kite string': ('child', 1.2, 'walks'), 'kite': ('kite', 1.0, 'flies'), 'plane': ('plane', 4.0, 'flies'), 'bird': ('bird', 0.2, 'flies'), 'small bird left': ('bird', 0.2, 'flies'), 'small bird right': ('bird', 0.2, 'flies'),
              'yellow butterfly': ('butterfly', 0.05, 'flies'), 'pink butterfly': ('butterfly', 0.05, 'flies'), 'hot-air balloon': ('hot-air balloon', 20.0, 'flies'), 'rabbit': ('rabbit', 0.3, 'walks'),
              'sun': ('sun', SKY, 'fixed'), 'cloud top': ('cloud', SKY, 'fixed'), 'cloud left': ('cloud', SKY, 'fixed')},
        horizon=1185, zones=[('sky', 'sky', [0, 0, 1000, 1150]), ('ground', 'meadow', [0, 1185, 1000, 1414])]),
    'beach-day': dict(
        figs={'child with a bucket': ('child', 1.2, 'walks'), 'crab': ('crab', 0.1, 'walks'), 'dolphin': ('dolphin', 2.5, 'swims'), 'child with a swim ring': ('child', 1.2, 'swims'), 'sailing boat': ('sailing boat', 6.0, 'floats'),
              'gull left': ('gull', 0.3, 'flies'), 'gull right': ('gull', 0.3, 'flies'), 'sandcastle': ('sandcastle', 0.5, 'fixed'), 'parasol': ('parasol', 2.0, 'fixed'), 'ball': ('beach ball', 0.3, 'fixed'), 'sun': ('sun', SKY, 'fixed'), 'cloud': ('cloud', SKY, 'fixed')},
        horizon=325, zones=[('sky', 'sky', [0, 0, 1414, 315]), ('water', 'sea', [0, 330, 1414, 610]), ('ground', 'sand', [0, 625, 1414, 1000])]),
    'road-by-the-river-sideways': dict(
        figs={'cow': ('cow', 1.4, 'walks'), 'sheep': ('sheep', 0.8, 'walks'), 'tractor': ('tractor', 2.8, 'drives'), 'lorry': ('lorry', 3.5, 'drives'), 'angler': ('man', 1.8, 'walks'), 'canoe with two paddlers': ('canoe', 1.0, 'floats'),
              'duck family': ('duck', 0.3, 'swims'), 'fish': ('fish', 0.3, 'swims'), 'heron': ('heron', 1.0, 'flies'), 'tree': ('tree', 8.0, 'fixed'), 'sun': ('sun', SKY, 'fixed'), 'cloud': ('cloud', SKY, 'fixed')},
        horizon=262, zones=[('sky', 'sky', [0, 0, 1414, 235]), ('ground', 'meadow', [0, 268, 1414, 498]), ('road', 'road', [0, 506, 1414, 658]), ('ground', 'river bank', [0, 664, 1414, 738]), ('water', 'river', [0, 746, 1414, 1000])]),
}
