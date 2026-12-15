"""House plans, one per contract (Jonny, 2026-12-14: "Every contract should have a new house fitted
to the victim", then: "The houses should be different sizes and different shapes, depending on the
victim ... the lighthouse, apartment, and other unique homes like a castle"). Contracts 1, 4 and 5
keep the hand-made houses that were already theirs (data/house.json, cottage.json, manor.json).
tools/houses/build.py turns these into data/houses/.

A plan:
  floors   [{name, rooms: [(name, kit, [x, z, width, depth], look)]}]. Rooms on a floor must not
           overlap; the footprint can be any shape (an L, a U, a tower beside a low wing). x runs
           east, z runs south, so the north wall of a room is at its z.
  doors    (room, room) or (room, room, fraction along their shared wall); the two rooms must share
           at least 1.3 m of wall.
  stairs   [(lower room, upper room, [x, z] foot, [x, z] top)], one storey each. Keep each end
           0.4 m from the walls, 3.2 m long, and doors off the wall the flight runs along.
  front    (room, side N/S/E/W, fraction along that outside wall).
  optional ground (grass | paving | rock | water), hedges [[x, z, w, d, h, colour?]], trees
           [[x, z, size]], wallHeight, exterior, cap, door, lamp.

Kits: living, kitchen, dining, hall, landing, bathroom, bedroom, single, study, or anything else for
a bare room dressed only by look['extras']. look: back (the wall the kit is laid out against, N by
default: turn it away from a doorway), floor (wood | carpet | tile), floorColor,
wallColor, wood, fabric, accent, rug, bed, counter, extras [(kind, wall N/S/E/W or C, along 0..1 or
(fx, fz), (w, d, h), colour, {rot, y, inset, turn, affords})], spots {name: (fx, fz)}.

VICTIMS: each victim's routine as (time, activity, room, spot) and where each of their clues sits,
in file order, as (room, on): on a piece of furniture of that kind, 'wall' (a poster) or 'floor'.
"""


def look(floor='wood', fc='#8a6238', wc='#e6dcc0', **k):
    return {'floor': floor, 'floorColor': fc, 'wallColor': wc, **k}


STONE = '#8a8478'


def SP(name, text, types, look='jolt', affords=(), **k):
    """A house's set piece (Jonny, 2026-12-14): extra options making a piece the one big scare."""
    return {'affords': ['setpiece', *affords], 'setpiece': {'name': name, 'text': text, 'types': types, 'look': look, **k}}

HOUSES = [
    # ---- Act one ------------------------------------------------------------------------------
    {'id': 'organ_bungalow', 'comment': 'Contract 2: Doris Pemberton, deaf retired organist. An L-shaped bungalow, all on one floor, with an organ room.',
     'exterior': '#e3d6c2', 'door': '#3a4a6a', 'front': ('Hall', 'W', 0.5),
     'trees': [[-3, 1, 1.2], [13.5, 2, 1.3], [10, 10, 1.1], [-3, 12, 1.0]], 'hedges': [[9.5, 8.5, 4.5, 0.6, 0.9]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Parlour', 'living', [0, 0, 6, 5], look('carpet', '#6a4a5a', '#d8c8a8', fabric='#8a5a6a', accent='#6b4a6b', rug='#4a3a5a')),
             ('Organ room', 'bare', [6, 0, 5, 5], look('wood', '#5a3a22', '#c8b48a', extras=[
                 ('organ', 'N', 0.5, (1.8, 0.7, 1.4), '#3a2416', SP('The organ', 'BWAAAMMM, the floor shakes', ['touch', 'sight'], affords=['appliance'], sounds=['appliance', 'knock'])),
                 ('chair', 'N', 0.5, (0.9, 0.45, 0.5), '#3a2416', {'inset': 0.85, 'turn': 180}),
                 ('bookcase', 'E', 0.6, (1.6, 0.4, 1.9), '#4a2e1a'),
                 ('plant', 'C', (0.12, 0.88), (0.45, 0.45, 1.0), '#3f7a3a')], spots={'organ': (0.5, 0.36)})),
             ('Hall', 'hall', [0, 5, 3, 4], look('wood', '#6e4a2a', '#8a7a9a')),
             ('Kitchen', 'kitchen', [3, 5, 4, 4], look('tile', '#d9cfb8', '#b8c8a8', counter='#efe8d8')),
             ('Bedroom', 'bedroom', [0, 9, 4.5, 5], look('carpet', '#7a6a8a', '#e0d0e0', bed='#f0e0e8')),
             ('Bathroom', 'bathroom', [4.5, 9, 2.5, 5], look('tile', '#e8e8e8', '#a8c8d8')),
         ]}],
     'doors': [('Parlour', 'Hall'), ('Parlour', 'Organ room'), ('Hall', 'Kitchen'), ('Hall', 'Bedroom'),
               ('Bedroom', 'Bathroom', 0.3), ('Kitchen', 'Bathroom', 0.6)]},

    {'id': 'family_home', 'comment': 'Contract 3: Clive and Sandra Hargreaves and Biscuit the dog. A wide detached house with a garage and a utility room for the dog, and a smaller upstairs.',
     'exterior': '#c9b8a0', 'door': '#7a2a2a', 'front': ('Hall', 'S', 0.75),
     'hedges': [[-1.5, 4.5, 0.6, 9, 1.0], [16, 4.5, 0.6, 9, 1.0]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Living room', 'living', [0, 0, 6, 5], look('carpet', '#7a8a6a', '#e8dcc0', fabric='#4a5a7a', rug='#9a5a3a')),
             ('Kitchen', 'kitchen', [6, 0, 5, 5], look('tile', '#e0d8c8', '#f0e0a0')),
             ('Utility room', 'bare', [11, 0, 3.5, 5], look('tile', '#c8c8c0', '#a8c0c8', extras=[
                 ('counter', 'E', 0.4, (2.2, 0.6, 0.9), '#e8e8e8', SP('The washing machine', 'THUD THUD THUD, it walks across the floor', ['sound', 'sight'], affords=['slam', 'appliance'], sounds=['slam', 'knock'])),
                 ('rug', 'C', (0.4, 0.6), (1.1, 0.8, 0.02), '#b07a3a'),
                 ('toy', 'C', (0.4, 0.65), (0.3, 0.12, 0.12), '#e04040')])),
             ('Hall', 'hall', [0, 5, 4, 4], look('wood', '#7a5a3a', '#c8b8a0')),
             ('Dining room', 'dining', [4, 5, 7, 4], look('wood', '#6a4a2a', '#d8c8b0')),
             ('Garage', 'bare', [11, 5, 3.5, 4], look('tile', '#8a8a88', '#a8a8a0', extras=[
                 ('cabinet', 'E', 0.5, (1.6, 0.5, 1.8), '#7a7a7a', {'affords': ['slam']}),
                 ('box', 'C', (0.35, 0.3), (0.6, 0.5, 0.4), '#c8a878', {'affords': ['nudge', 'throw']})])),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Main bedroom', 'bedroom', [0, 0, 6, 5], look('carpet', '#8a7a9a', '#e8d8d0')),
             ('Bathroom', 'bathroom', [6, 0, 4, 5], look('tile', '#f0f0f0', '#a0c8c0')),
             ('Landing', 'landing', [0, 5, 4, 4], look('carpet', '#6a6a7a', '#d8d0c0')),
             ('Spare room', 'single', [4, 5, 6, 4], look('carpet', '#7a8a9a', '#e0e0d8', bed='#6a8aa8')),
         ]}],
     'stairs': [('Hall', 'Landing', [0.55, 8.6], [0.55, 5.4])],
     'doors': [('Living room', 'Hall', 0.75), ('Hall', 'Dining room'), ('Living room', 'Kitchen'), ('Kitchen', 'Dining room'),
               ('Kitchen', 'Utility room'), ('Utility room', 'Garage'), ('Dining room', 'Garage'),
               ('Main bedroom', 'Landing', 0.75), ('Spare room', 'Landing'), ('Main bedroom', 'Bathroom')]},

    {'id': 'student_house', 'comment': 'Contract 6: four students in a tall, narrow terrace: three floors, six metres wide, a bedroom on every floor and the bathroom out the back.',
     'exterior': '#b8a088', 'door': '#2a5a3a', 'front': ('Lounge', 'N', 0.2),
     'hedges': [[-0.4, 6, 0.3, 14, 2.2, '#9a7a62'], [6.4, 6, 0.3, 14, 2.2, '#9a7a62']],
     'trees': [[3, 14.5, 1.0]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Lounge', 'living', [0, 0, 6, 4.5], look('carpet', '#5a5a4a', '#c8c0a0', fabric='#7a3a3a', accent='#4a6a4a', rug='#3a3a5a',
                                                       extras=[('box', 'C', (0.3, 0.75), (0.5, 0.4, 0.3), '#c8a878', {'affords': ['nudge', 'throw']})])),
             ('Hall', 'hall', [0, 4.5, 2.6, 4], look('wood', '#5a4a3a', '#b8b0a0')),
             ('Kitchen', 'kitchen', [2.6, 4.5, 3.4, 4], look('tile', '#c8c0b0', '#d8d8a8', counter='#d8d0c0')),
             ("Jake's room", 'single', [0, 8.5, 3.2, 3.5], look('carpet', '#4a5a7a', '#a8b8d8', bed='#3a5a9a')),
             ('Bathroom', 'bathroom', [3.2, 8.5, 2.8, 3.5], look('tile', '#d8d8d0', '#b8d0c8')),
         ]},
         {'name': 'First floor', 'rooms': [
             ("Tom's room", 'single', [0, 0, 6, 4.5], look('carpet', '#6a4a3a', '#c8b8a8', bed='#8a2a2a')),
             ('Landing', 'landing', [0, 4.5, 6, 4], look('carpet', '#5a5a5a', '#c8c0b0')),
             ("Priya's room", 'single', [0, 8.5, 6, 3.5], look('carpet', '#7a5a8a', '#e0c8e8', bed='#c86aa8')),
         ]},
         {'name': 'Attic', 'rooms': [
             ("Mo's room", 'single', [0, 0, 6, 4.5], look('carpet', '#3a3a3a', '#a8a8b8', bed='#2a2a2a',
                                                         extras=[('speaker', 'W', 0.2, (0.4, 0.4, 1.0), '#222222', SP('The speaker', 'DOOF DOOF DOOF at full volume', ['sound', 'touch'], affords=['appliance'], sounds=['appliance', 'knock', 'knock']))])),
             ('Attic landing', 'landing', [0, 4.5, 6, 4], look('wood', '#6a5a4a', '#b8b0a0')),
         ]}],
     'stairs': [('Hall', 'Landing', [0.55, 8.1], [0.55, 4.9]), ('Landing', 'Attic landing', [5.45, 8.1], [5.45, 4.9])],
     'doors': [('Lounge', 'Hall', 0.75), ('Hall', 'Kitchen'), ('Hall', "Jake's room"), ('Kitchen', 'Bathroom'),
               ("Tom's room", 'Landing', 0.4), ("Priya's room", 'Landing', 0.4), ("Mo's room", 'Attic landing', 0.4)]},

    {'id': 'lighthouse', 'comment': "Contract 7: Edna and Bernard Crump at the lighthouse. A keeper's cottage on the rocks and a four-storey tower: store, bedroom, watch room, lamp room.",
     'exterior': '#f0f0ea', 'cap': '#c03030', 'door': '#203a5a', 'ground': 'rock', 'front': ('Parlour', 'N', 0.6),
     'trees': [[15.5, 2, 0.7], [-2.5, 9, 0.7]],
     'hedges': [[-2, 2, 1.4, 1.1, 0.9, '#5a5a52'], [16, 7.5, 1.8, 1.4, 1.1, '#5a5a52'], [6, 11.5, 2.2, 1.2, 0.7, '#5a5a52'], [12.5, -2.5, 1.2, 1.0, 0.6, '#5a5a52']],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Tower', 'bare', [0, 0, 5.5, 5.5], look('tile', '#9a9a92', '#d8d8d0', extras=[
                 ('box', 'C', (0.55, 0.85), (0.6, 0.5, 0.5), '#8a6a4a', {'affords': ['nudge', 'throw']}),
                 ('cabinet', 'N', 0.6, (1.2, 0.5, 1.6), '#5a4a3a', {'affords': ['slam']})])),
             ('Parlour', 'living', [5.5, 1, 6, 4.5], look('wood', '#7a5a3a', '#c8d8e0', fabric='#3a5a7a', accent='#6a4a3a', rug='#2a4a6a')),
             ('Kitchen', 'kitchen', [5.5, 5.5, 4, 4], look('tile', '#d8d0c0', '#d0e0e8')),
             ('Seance room', 'bare', [9.5, 5.5, 4.5, 4], look('carpet', '#4a2a4a', '#5a3a5a', extras=[
                 ('table', 'C', (0.5, 0.5), (1.3, 1.3, 0.75), '#3a2416'),
                 ('chair', 'C', (0.5, 0.5), (0.45, 0.45, 0.9), '#3a2416', {'at_dz': -1.0}),
                 ('chair', 'C', (0.5, 0.5), (0.45, 0.45, 0.9), '#3a2416', {'at_dz': 1.0, 'rot': 180}),
                 ('chair', 'C', (0.5, 0.5), (0.45, 0.45, 0.9), '#3a2416', {'at_dx': 1.0, 'rot': 270}),
                 ('lamp', 'S', 0.88, (0.35, 0.35, 1.5), '#c080ff')], spots={'table': (0.5, 0.22)})),
         ]},
         {'name': 'Bedroom', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 5.5, 5.5], look('carpet', '#5a6a8a', '#e0e8f0')),
         ]},
         {'name': 'Watch room', 'rooms': [
             ('Watch room', 'bare', [0, 0, 5.5, 5.5], look('wood', '#6a5a4a', '#d8d0c0', extras=[
                 ('table', 'C', (0.5, 0.3), (1.0, 0.7, 0.75), '#5a3a22'),
                 ('chair', 'C', (0.5, 0.45), (0.45, 0.45, 0.9), '#5a3a22', {'rot': 180}),
                 ('book', 'C', (0.5, 0.3), (0.3, 0.2, 0.06), '#2a4a7a', {'y': 0.75})], spots={'table': (0.5, 0.48)})),
         ]},
         {'name': 'Lamp room', 'rooms': [
             ('Lamp room', 'bare', [0, 0, 5.5, 5.5], look('wood', '#8a7a5a', '#f0e8c0', extras=[
                 ('lens', 'C', (0.5, 0.5), (1.3, 1.3, 1.6), '#f6e8a0', SP('The great lamp', 'it blazes, and the tower sways', ['sight', 'temperature'], look='possess', emoji='💡', flicker=True, phobia='heights', sounds=['appliance'])),
                 ('telescope', 'C', (0.5, 0.15), (0.5, 0.5, 1.5), '#b08a3a')], spots={'telescope': (0.5, 0.25)})),
         ]}],
     'stairs': [('Tower', 'Bedroom', [0.55, 5.1], [0.55, 1.9]), ('Bedroom', 'Watch room', [4.95, 5.1], [4.95, 1.9]),
                ('Watch room', 'Lamp room', [0.55, 5.1], [0.55, 1.9])],
     'doors': [('Tower', 'Parlour'), ('Parlour', 'Kitchen', 0.5), ('Parlour', 'Seance room', 0.5), ('Kitchen', 'Seance room')]},

    # ---- Act two ------------------------------------------------------------------------------
    {'id': 'oddie_semi', 'comment': "Contract 8: Nigel and Wendy Oddie's suburban semi, with Wendy's conservatory sticking out the back.",
     'exterior': '#d8c8b0', 'door': '#3a5a3a', 'front': ('Hall', 'S', 0.75),
     'hedges': [[-0.4, 6, 0.3, 12, 1.8, '#c8b8a0'], [12, 0.5, 0.6, 7, 1.0]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Lounge', 'living', [0, 0, 5, 5], look('carpet', '#8a6a5a', '#f0e0c8', fabric='#7a6a4a', accent='#c07aa8', rug='#a86a7a')),
             ('Kitchen', 'kitchen', [5, 0, 4, 5], look('tile', '#e8e0d0', '#f8e8b0')),
             ('Hall', 'hall', [0, 5, 4, 4], look('wood', '#7a5a3a', '#d8c8b8')),
             ('Dining room', 'dining', [4, 5, 5, 4], look('wood', '#7a5a3a', '#e8d8c0')),
             ('Conservatory', 'bare', [4, 9, 6, 3.5], look('tile', '#d8c8a8', '#e8f0e0', extras=[
                 ('armchair', 'S', 0.3, (0.85, 0.85, 0.85), '#c8a87a', {'inset': 0.3}),
                 ('plant', 'S', 0.6, (0.6, 0.6, 1.4), '#3f7a3a'),
                 ('plant', 'S', 0.85, (0.5, 0.5, 1.1), '#4a8a3a'),
                 ('plant', 'E', 0.5, (0.6, 0.6, 1.5), '#3a6a3a', SP('The conservatory plants', 'the fronds creep and grab', ['touch', 'sight'], look='wander', emoji='🌿', sounds=['nudge'])),
                 ('table', 'C', (0.5, 0.55), (0.7, 0.7, 0.5), '#e8e0d0')])),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Main bedroom', 'bedroom', [0, 0, 9, 5], look('carpet', '#a88a9a', '#f0e0e8', bed='#f8e8f0')),
             ('Landing', 'landing', [0, 5, 4, 4], look('carpet', '#8a7a6a', '#e8dcc8')),
             ('Bathroom', 'bathroom', [4, 5, 5, 4], look('tile', '#f0f0f0', '#c8e0d8')),
         ]}],
     'stairs': [('Hall', 'Landing', [0.55, 8.6], [0.55, 5.4])],
     'doors': [('Lounge', 'Hall', 0.75), ('Lounge', 'Kitchen'), ('Hall', 'Dining room'), ('Kitchen', 'Dining room'),
               ('Dining room', 'Conservatory'), ('Main bedroom', 'Landing', 0.75), ('Bathroom', 'Landing')]},

    {'id': 'plumbers_terrace', 'comment': "Contract 9: Barry Stubbs, plumber. A two-up two-down terrace five and a half metres wide, with a boiler room out the back he is always fixing.",
     'exterior': '#9a6a4a', 'door': '#2a3a6a', 'front': ('Front room', 'N', 0.25),
     'hedges': [[-0.4, 5, 0.3, 13, 2.2, '#8a5a3a'], [5.9, 5, 0.3, 13, 2.2, '#8a5a3a']], 'trees': [[4.5, 12.5, 0.9]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Front room', 'living', [0, 0, 5.5, 4], look('carpet', '#5a4a3a', '#c8b898', fabric='#3a5f8a', rug='#6a3a2a',
                                                         extras=[('frame', 'E', 0.5, (0.6, 0.05, 0.6), '#d0a030', {'y': 1.3, 'inset': 0.02, 'affords': ['nudge', 'throw']})])),
             ('Hall', 'hall', [0, 4, 2.2, 4], look('wood', '#5a4a3a', '#a89888')),
             ('Kitchen', 'kitchen', [2.2, 4, 3.3, 4], look('tile', '#c8c0b0', '#d8c8a0')),
             ('Boiler room', 'bare', [0, 8, 3.5, 3], look('tile', '#8a8a88', '#9aa0a0', extras=[
                 ('cabinet', 'W', 0.6, (1.0, 0.6, 1.8), '#e0e0e0', SP('The boiler', 'BANG, GURGLE, and out pour the spiders', ['sound', 'sight'], affords=['slam', 'appliance'], emoji='🕷️', phobia='spiders', sounds=['slam', 'appliance'])),
                 ('counter', 'S', 0.6, (1.8, 0.6, 0.9), '#6a5a4a', {'affords': ['slam']}),
                 ('toy', 'S', 0.6, (0.4, 0.2, 0.15), '#c03030', {'y': 0.9, 'inset': 0.25, 'affords': ['nudge', 'throw']})],
                 spots={'boiler': (0.4, 0.6)})),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 5.5, 4], look('carpet', '#5a6a7a', '#d8d8c8')),
             ('Landing', 'landing', [0, 4, 2.2, 4], look('carpet', '#5a5a5a', '#c8c0b0')),
             ('Bathroom', 'bathroom', [2.2, 4, 3.3, 4], look('tile', '#e8e8e8', '#b8d8e8')),
         ]}],
     'stairs': [('Hall', 'Landing', [0.55, 7.6], [0.55, 4.4])],
     'doors': [('Front room', 'Hall', 0.8), ('Hall', 'Kitchen'), ('Hall', 'Boiler room', 0.8),
               ('Bedroom', 'Landing', 0.8), ('Bathroom', 'Landing')]},

    {'id': 'ashgrove_hall', 'comment': "Contract 10: Lady Philippa Ashgrove's hall. A U-shaped country house round a courtyard: a library and kitchen in one wing, the drawing and morning rooms in the other.",
     'exterior': '#c8b898', 'cap': '#4a4038', 'door': '#3a1a2a', 'front': ('Hall', 'N', 0.5),
     'hedges': [[9, 9.5, 1.6, 1.6, 0.6, '#a8a49a'], [6.8, 11.6, 0.5, 0.5, 0.9], [11.2, 11.6, 0.5, 0.5, 0.9],
                [4, -3.5, 7, 0.6, 1.0], [14, -3.5, 7, 0.6, 1.0]],
     'trees': [[-3, 2, 1.5], [21, 2, 1.5], [-3, 10, 1.3], [21, 10, 1.4], [9, 15, 1.2]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Library', 'study', [0, 0, 6, 6], look('wood', '#4a2e1a', '#5a3a2a', accent='#5a2a4a')),
             ('Hall', 'hall', [6, 0, 6, 6], look('tile', '#e0d8c8', '#a89878')),
             ('Drawing room', 'living', [12, 0, 6, 6], look('carpet', '#5a2a3a', '#d8c8a8', fabric='#7a3a5a', accent='#5a2a4a', rug='#3a2a4a')),
             ('Kitchen', 'kitchen', [0, 6, 6, 6], look('tile', '#d8d0c0', '#c8d0b8', back='S')),
             ('Morning room', 'bare', [12, 6, 6, 6], look('carpet', '#6a5a3a', '#e8e0c0', extras=[
                 ('table', 'C', (0.5, 0.5), (1.2, 1.2, 0.76), '#5a3a22'),
                 ('chair', 'C', (0.5, 0.5), (0.45, 0.45, 0.9), '#5a3a22', {'at_dz': -0.85}),
                 ('armchair', 'S', 0.3, (0.9, 0.9, 0.85), '#7a5a3a', {'inset': 0.3}),
                 ('plant', 'E', 0.85, (0.6, 0.6, 1.3), '#3f7a3a'),
                 ('clock', 'S', 0.8, (0.5, 0.35, 1.9), '#4a2e1a', SP('The grandfather clock', 'it stops dead, and every hand points at her', ['sight', 'temperature'], look='possess', emoji='🕰️'))])),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 6, 6], look('carpet', '#6a3a5a', '#e8d8e0', bed='#f0e0f0')),
             ('Gallery', 'landing', [6, 0, 6, 6], look('wood', '#5a3a22', '#b8a888')),
             ('Bathroom', 'bathroom', [12, 0, 6, 6], look('tile', '#f0f0f0', '#d8c8d8')),
         ]}],
     'stairs': [('Hall', 'Gallery', [7.4, 5.45], [10.6, 5.45])],
     'doors': [('Library', 'Hall', 0.4), ('Hall', 'Drawing room', 0.4), ('Library', 'Kitchen'), ('Drawing room', 'Morning room'),
               ('Bedroom', 'Gallery', 0.4), ('Gallery', 'Bathroom', 0.4)]},

    {'id': 'adjusters_house', 'comment': "Contract 11: Terry Mudge, loss adjuster. A rambling one-floor bungalow built round a huge kitchen (where the client wants it to happen), and a study of denied claims.",
     'exterior': '#b8b8b0', 'door': '#2a2a2a', 'front': ('Hall', 'S', 0.5),
     'hedges': [[4, 12, 8, 0.6, 0.8]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Kitchen', 'kitchen', [0, 0, 8, 6], look('tile', '#e8e8e0', '#e0d8a8', extras=[
                 ('counter', 'W', 0.45, (2.2, 0.65, 0.92), '#f2efe8', {'affords': ['slam']}),
                 ('stove', 'W', 0.8, (0.7, 0.65, 0.92), '#3a3a3a', SP('The hob', 'every ring lights at once', ['sight', 'temperature'], look='possess', emoji='🔥', phobia='fire', sounds=['appliance'])),
                 ('cup', 'W', 0.45, (0.1, 0.1, 0.14), '#3a8ac8', {'y': 0.92, 'inset': 0.2})])),
             ('Living room', 'living', [8, 0, 5, 6], look('carpet', '#6a6a6a', '#d8d8d0', fabric='#5a5a6a', rug='#4a4a5a')),
             ('Bedroom', 'bedroom', [0, 6, 5, 4.5], look('carpet', '#5a5a6a', '#d8d8e0')),
             ('Bathroom', 'bathroom', [5, 6, 3, 4.5], look('tile', '#e8e8e8', '#c8d8d8')),
             ('Hall', 'hall', [8, 6, 3, 4.5], look('wood', '#5a4a3a', '#b8b8b0')),
             ('Study', 'bare', [11, 6, 4, 4.5], look('carpet', '#4a4a3a', '#a8a898', extras=[
                 ('desk', 'S', 0.5, (1.4, 0.7, 0.75), '#4a3a2a'),
                 ('chair', 'S', 0.5, (0.45, 0.45, 0.9), '#2a2a2a', {'inset': 0.8, 'turn': 0}),
                 ('cabinet', 'E', 0.5, (1.2, 0.5, 1.4), '#7a7a7a')], spots={'desk': (0.5, 0.6)})),
         ]}],
     'doors': [('Kitchen', 'Living room'), ('Living room', 'Hall'), ('Living room', 'Study'), ('Hall', 'Study'),
               ('Hall', 'Bathroom'), ('Kitchen', 'Bedroom', 0.6), ('Bedroom', 'Bathroom')]},

    {'id': 'penthouse', 'comment': "Contract 12: Prudence Vale's serviced penthouse apartment. One floor, open plan, a home office, a roof terrace, and nothing out of place.",
     'exterior': '#e8e8e8', 'cap': '#5a5a5a', 'door': '#1a1a1a', 'ground': 'paving', 'front': ('Hall', 'E', 0.5), 'lamp': '#f0f4ff',
     'hedges': [[7, -3, 20, 0.25, 1.1, '#b8c8d0'], [-3, 5.5, 0.25, 17, 1.1, '#b8c8d0'], [7, 14, 20, 0.25, 1.1, '#b8c8d0'],
                [3, -1.2, 2.4, 0.6, 0.5, '#6a6a6a'], [11, -1.2, 2.4, 0.6, 0.5, '#6a6a6a']],
     'trees': [[3, -1.2, 0.7], [11, -1.2, 0.7], [15, 11, 0.8]],
     'floors': [
         {'name': 'Penthouse', 'rooms': [
             ('Lounge', 'living', [0, 0, 8, 6], look('wood', '#c8b8a0', '#f0f0f0', fabric='#9aa0a8', accent='#2a3a5a', rug='#d8d8d8')),
             ('Kitchen', 'kitchen', [8, 0, 5, 6], look('tile', '#f0f0f0', '#f8f8f8', counter='#ffffff', wood='#d8c8a8')),
             ('Hall', 'hall', [13, 2, 3, 4], look('wood', '#c8b8a0', '#f0f0f0')),
             ('Bedroom', 'bedroom', [0, 6, 5, 5], look('carpet', '#d8d8d8', '#f0f0f0', bed='#ffffff', wood='#d8c8a8', back='W')),
             ('Guest room', 'single', [5, 6, 4, 5], look('carpet', '#c8c8d0', '#eef0f8', bed='#a8b8d8', wood='#d8c8a8')),
             ('Home office', 'study', [9, 6, 4, 5], look('wood', '#c8b8a0', '#e8eef0', wood='#e8e0d0', accent='#2a3a5a', extras=[
                 ('computer', 'E', 0.3, (0.6, 0.5, 0.5), '#e8e8e8', SP('The printer', 'four hundred copies of her own resignation', ['sight', 'sound'], emoji='📄', sounds=['appliance']))])),
             ('Bathroom', 'bathroom', [0, 11, 4, 3], look('tile', '#f8f8f8', '#e0e8f0')),
         ]}],
     'doors': [('Lounge', 'Kitchen'), ('Kitchen', 'Hall'), ('Lounge', 'Bedroom'), ('Lounge', 'Guest room', 0.6),
               ('Kitchen', 'Home office'), ('Bedroom', 'Bathroom')]},

    # ---- Act three ----------------------------------------------------------------------------
    {'id': 'pickering_house', 'comment': "Contract 13: Gary and Lorraine Pickering. A detached house with Lorraine's single-storey candle workshop built on the side.",
     'exterior': '#d0b898', 'door': '#8a3a2a', 'front': ('Hall', 'S', 0.75),
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Lounge', 'living', [0, 0, 6, 5], look('carpet', '#7a5a4a', '#e8d8c0', fabric='#7a3a2a', accent='#9a6ab8', rug='#5a3a5a')),
             ('Kitchen', 'kitchen', [6, 0, 5, 5], look('tile', '#e0d8c8', '#f0d8a8')),
             ('Hall', 'hall', [0, 5, 4, 4], look('wood', '#6a4a2a', '#c8b8a8')),
             ('Dining room', 'dining', [4, 5, 7, 4], look('wood', '#6a4a2a', '#e8d8c0')),
             ('Candle workshop', 'bare', [11, 1, 5, 6], look('wood', '#6a5a3a', '#e8d0b0', extras=[
                 ('counter', 'E', 0.5, (3.0, 0.7, 0.9), '#8a6a4a', SP('The candles', 'every wick lights itself', ['sight', 'smell'], look='possess', affords=['slam'], emoji='🕯️', flicker=True, phobia='fire', sounds=['flicker'])),
                 ('vase', 'E', 0.4, (0.15, 0.15, 0.25), '#f0e0a0', {'y': 0.9, 'inset': 0.3}),
                 ('vase', 'E', 0.55, (0.15, 0.15, 0.3), '#e0a0c0', {'y': 0.9, 'inset': 0.3}),
                 ('cabinet', 'N', 0.6, (1.2, 0.5, 1.6), '#8a6a4a')])),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 7, 5], look('carpet', '#8a6a7a', '#e8d8d8')),
             ('Bathroom', 'bathroom', [7, 0, 4, 5], look('tile', '#f0f0f0', '#c0d8d0')),
             ('Landing', 'landing', [0, 5, 11, 4], look('carpet', '#7a6a5a', '#d8d0c0')),
         ]}],
     'stairs': [('Hall', 'Landing', [0.55, 8.6], [0.55, 5.4])],
     'doors': [('Lounge', 'Hall', 0.75), ('Lounge', 'Kitchen'), ('Hall', 'Dining room'), ('Kitchen', 'Dining room'),
               ('Kitchen', 'Candle workshop'), ('Bedroom', 'Landing', 0.75), ('Bathroom', 'Landing')]},

    {'id': 'narrowboat', 'comment': "Contract 14: Maureen Doyle, night nurse, lives on a narrowboat moored on the canal: one long room after another, three and a half metres wide.",
     'exterior': '#2a5a3a', 'cap': '#c8a040', 'door': '#8a2a2a', 'ground': 'water', 'front': ('Back room', 'N', 0.3), 'wallHeight': 2.2,
     'hedges': [[9.5, -4.3, 30, 2.6, 0.12, '#8a7a5a'], [-0.6, 1.7, 1.2, 2.4, 0.5, '#2a5a3a'], [19.6, 1.7, 1.2, 2.6, 0.5, '#2a5a3a']],
     'trees': [[2, -7, 1.2], [9, -7.5, 1.4], [17, -7, 1.1]],
     'floors': [
         {'name': 'Narrowboat', 'rooms': [
             ('Sitting room', 'living', [0, 0, 4.5, 3.4], look('wood', '#7a5a3a', '#e8dcc0', fabric='#5a8a9a', accent='#8a3a2a', rug='#3a5a6a')),
             ('Kitchen', 'kitchen', [4.5, 0, 4, 3.4], look('wood', '#7a5a3a', '#e8e0c8')),
             ('Back room', 'bare', [8.5, 0, 3.5, 3.4], look('wood', '#7a5a3a', '#d8c8b8', extras=[
                 ('table', 'C', (0.5, 0.55), (1.2, 0.8, 0.75), '#6a4a2a'),
                 ('chair', 'C', (0.5, 0.55), (0.45, 0.45, 0.9), '#6a4a2a', {'at_dz': 0.7, 'rot': 180}),
                 ('radio', 'C', (0.5, 0.55), (0.3, 0.18, 0.22), '#8a3a2a', {'y': 0.75, 'at_dx': 0.4})], spots={'table': (0.5, 0.82)})),
             ('Bathroom', 'bathroom', [12, 0, 3, 3.4], look('tile', '#e8e8e0', '#b8d8e8')),
             ('Bedroom', 'bedroom', [15, 0, 4, 3.4], look('wood', '#7a5a3a', '#e8e8f0', extras=[
                 ('cabinet', 'S', 0.85, (0.6, 0.5, 0.8), '#4a4a3a', SP('The bilge', 'the boat lists, and the water comes in', ['touch', 'temperature'], emoji='🌊', phobia='water', sounds=['coldspot', 'nudge']))])),
         ]}],
     'doors': [('Sitting room', 'Kitchen'), ('Kitchen', 'Back room'), ('Back room', 'Bathroom', 0.3), ('Bathroom', 'Bedroom', 0.3)]},

    {'id': 'landlords_house', 'comment': "Contract 15: Derek Platt, landlord, in a tall thin townhouse. Simon Reece, his lodger, rents the box room in the attic, three floors up.",
     'exterior': '#a89080', 'door': '#4a4a6a', 'front': ('Hall', 'S', 0.75),
     'hedges': [[-0.4, 4.5, 0.3, 12, 2.4, '#988070'], [7.4, 4.5, 0.3, 12, 2.4, '#988070']],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Living room', 'living', [0, 0, 7, 4.5], look('carpet', '#6a5a4a', '#c8b8a0', fabric='#4a4a6a', rug='#5a4a3a')),
             ('Hall', 'hall', [0, 4.5, 3.2, 4.5], look('wood', '#5a4a3a', '#b0a090')),
             ('Kitchen', 'kitchen', [3.2, 4.5, 3.8, 4.5], look('tile', '#c8c0b0', '#d0c8a0')),
         ]},
         {'name': 'First floor', 'rooms': [
             ("Derek's room", 'bedroom', [0, 0, 7, 4.5], look('carpet', '#5a5a7a', '#d0c8c0')),
             ('Landing', 'landing', [0, 4.5, 3.2, 4.5], look('carpet', '#5a5a5a', '#c0b8a8')),
             ('Bathroom', 'bathroom', [3.2, 4.5, 3.8, 4.5], look('tile', '#d8d8d0', '#a8c0b8')),
         ]},
         {'name': 'Attic', 'rooms': [
             ('Box room', 'single', [0, 0, 4, 4.5], look('carpet', '#3a5a4a', '#b8c8b0', bed='#3a7a4a',
                                                         extras=[('tv', 'W', 0.75, (0.8, 0.35, 0.6), '#222222', {'y': 0.0, **SP('The telly', "static, then Simon's own face, watching him", ['sight', 'sound'], look='possess', affords=['appliance'], sounds=['appliance'])})])),
             ('Loft', 'bare', [4, 0, 3, 4.5], look('wood', '#6a5a4a', '#a89888', extras=[
                 ('box', 'C', (0.4, 0.3), (0.6, 0.5, 0.5), '#c8a878', {'affords': ['nudge', 'throw']}),
                 ('box', 'C', (0.6, 0.7), (0.5, 0.4, 0.4), '#b89868', {'affords': ['nudge', 'throw']}),
                 ('lamp', 'E', 0.15, (0.35, 0.35, 1.5), '#d8c08a')])),
             ('Attic landing', 'landing', [0, 4.5, 3.2, 4.5], look('wood', '#6a5a4a', '#b8b0a0')),
         ]}],
     'stairs': [('Hall', 'Landing', [0.55, 8.6], [0.55, 5.4]), ('Landing', 'Attic landing', [2.65, 8.6], [2.65, 5.4])],
     'doors': [('Living room', 'Hall', 0.6), ('Hall', 'Kitchen'), ('Living room', 'Kitchen'),
               ("Derek's room", 'Landing'), ("Derek's room", 'Bathroom'), ('Box room', 'Attic landing'), ('Box room', 'Loft')]},

    {'id': 'smart_home', 'comment': "Contract 16: Zane Holloway's glass-and-concrete smart home: one long low floor, a double-height lounge, and a reading room on a mezzanine up a floating stair.",
     'exterior': '#d8dadc', 'cap': '#2a2a2a', 'door': '#111111', 'lamp': '#e0f0ff', 'front': ('Hall', 'W', 0.5),
     'hedges': [[7, -3, 12, 0.5, 0.5, '#7a7a7a'], [-3, 9, 0.6, 3, 0.5, '#7a7a7a'], [17, 5, 0.5, 8, 0.5, '#2a5a7a']],
     'trees': [[-3, 2, 1.0], [-3, 14, 0.9], [18, -2, 1.1], [7, 14.5, 0.9]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Lounge', 'living', [0, 0, 9, 7], look('wood', '#b8a890', '#e8eaec', fabric='#2a2a2a', accent='#5a5a5a', rug='#c8c8c8',
                                                     extras=[('speaker', 'N', 0.9, (0.3, 0.3, 1.1), '#1a1a1a')])),
             ('Kitchen', 'kitchen', [9, 0, 5, 7], look('tile', '#e0e0e0', '#f4f4f4', counter='#2a2a2a', wood='#c8b8a0')),
             ('Hall', 'hall', [0, 7, 4, 4], look('tile', '#d0d0d0', '#e8e8e8')),
             ('Studio', 'study', [4, 7, 6, 4], look('wood', '#b8a890', '#e0e4e8', wood='#d8d0c0', accent='#1a1a1a',
                                                    extras=[('computer', 'N', 0.35, (0.6, 0.3, 0.45), '#1a1a1a', {'y': 0.75, 'inset': 0.25, **SP('The smart screens', 'an eye opens on every screen', ['sight'], look='possess', affords=['appliance'], emoji='👁️', flicker=True)})])),
             ('Bedroom', 'bedroom', [10, 7, 5, 5], look('carpet', '#9a9a9a', '#eeeeee', bed='#2a2a2a', wood='#c8b8a0',
                                                        extras=[('speaker', 'S', 0.1, (0.3, 0.3, 1.1), '#1a1a1a')])),
         ]},
         {'name': 'Mezzanine', 'rooms': [
             ('Reading room', 'study', [0, 0, 5, 4.5], look('wood', '#b8a890', '#e8e8e8', wood='#c8b8a0', accent='#3a3a3a')),
         ]}],
     'stairs': [('Lounge', 'Reading room', [0.55, 6.6], [0.55, 3.4])],
     'doors': [('Lounge', 'Hall', 0.75), ('Lounge', 'Kitchen'), ('Lounge', 'Studio'), ('Hall', 'Studio'),
               ('Kitchen', 'Bedroom'), ('Studio', 'Bedroom')]},

    {'id': 'mortimer_castle', 'comment': "Contract 17: Castle Mortimer, where Mortimer died in the library in 1625. Rupert is selling it. A gatehouse, a great hall, a chapel, and a tower with Rupert's bedroom at the top.",
     'exterior': STONE, 'cap': '#3a3028', 'door': '#2a1a10', 'lamp': '#ffc880', 'wallHeight': 3.0, 'front': ('Gatehouse', 'S', 0.5),
     'hedges': [[3.3, 21, 11.2, 0.6, 1.4, STONE], [16.3, 21, 11.6, 0.6, 1.4, STONE], [-3, 9, 0.6, 24, 1.4, STONE],
                [22, 9, 0.6, 24, 1.4, STONE], [9.5, -3, 25.6, 0.6, 1.4, STONE]],
     'trees': [[-1.5, 18, 1.1], [20.5, 18, 1.2], [3, 15, 0.9]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Tower', 'bare', [0, 0, 5, 4], look('tile', '#7a746a', '#9a9488', extras=[
                 ('cabinet', 'N', 0.6, (1.2, 0.5, 1.8), '#4a3020', {'affords': ['slam']})])),
             ('Chapel', 'bare', [5, 0, 9, 4], look('tile', '#8a8478', '#b8b0a0', extras=[
                 ('table', 'N', 0.5, (1.6, 0.6, 1.0), '#e8e0d0', {'affords': ['levitate']}),
                 ('chair', 'C', (0.3, 0.65), (1.6, 0.45, 0.9), '#4a3020'), ('chair', 'C', (0.7, 0.65), (1.6, 0.45, 0.9), '#4a3020'),
                 ('lamp', 'N', 0.2, (0.3, 0.3, 1.2), '#f0d080')])),
             ('Pantry', 'bare', [14, 0, 5, 4], look('tile', '#8a8478', '#a8a090', extras=[
                 ('cabinet', 'E', 0.5, (2.0, 0.5, 1.8), '#5a3a22', {'affords': ['slam']}),
                 ('box', 'C', (0.4, 0.5), (0.5, 0.5, 0.6), '#7a5a3a', {'affords': ['nudge', 'throw']})])),
             ('Library', 'study', [0, 4, 5, 8], look('wood', '#3a2414', '#4a2e1a', wood='#3a2414', accent='#4a1a1a',
                                                    extras=[('bookcase', 'W', 0.85, (1.8, 0.4, 2.2), '#3a2414'), ('clock', 'S', 0.5, (0.5, 0.35, 2.0), '#3a2414'),
                                                            # The finale's own set piece (tougher finale, 2026-12-15): Mortimer's portrait.
                                                            ('frame', 'E', 0.5, (1.1, 0.06, 1.4), '#8a6a3a', {'y': 1.1, 'inset': 0.02, **SP('Your portrait', 'your painted face turns, and says his name', ['sight', 'sound'], emoji='🖼️', flicker=True, phobia='the_dark', sounds=['whisper', 'slam'])})])),
             ('Great hall', 'dining', [5, 4, 9, 8], look('tile', '#7a746a', '#8a6a4a', wood='#3a2414', extras=[
                 ('rug', 'C', (0.5, 0.5), (5.0, 3.0, 0.02), '#5a1a1a'),
                 ('frame', 'S', 0.2, (1.0, 0.06, 1.2), '#8a6a3a', {'y': 1.2, 'inset': 0.02}),
                 ('frame', 'S', 0.8, (1.0, 0.06, 1.2), '#8a6a3a', {'y': 1.2, 'inset': 0.02}),
                 ('armchair', 'C', (0.15, 0.8), (0.9, 0.9, 1.0), '#4a1a1a', {'rot': 90}),
                 ('armour', 'N', 0.85, (0.6, 0.5, 1.9), '#a8acb0', SP('The suit of armour', 'CLANK… CLANK… it follows him', ['sight', 'sound'], look='wander', sounds=['knock', 'slam']))])),
             ('Kitchen', 'kitchen', [14, 4, 5, 8], look('tile', '#8a8478', '#b8b0a0', wood='#5a3a22', back='E')),
             ('Gatehouse', 'bare', [7.5, 12, 4, 4], look('tile', '#7a746a', '#8a8478', extras=[
                 ('plant', 'E', 0.3, (0.5, 0.5, 1.2), '#3f7a3a'), ('lamp', 'W', 0.3, (0.3, 0.3, 1.6), '#f0c070')])),
         ]},
         {'name': 'Armoury', 'rooms': [
             ('Armoury', 'bare', [0, 0, 5, 4], look('wood', '#4a3020', '#7a746a', extras=[
                 ('cabinet', 'C', (0.5, 0.3), (1.2, 0.5, 1.8), '#5a5a5a', {'affords': ['slam']}),
                 ('rug', 'C', (0.5, 0.7), (1.6, 1.0, 0.02), '#4a1a1a')])),
         ]},
         {'name': 'Tower top', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 5, 4], look('carpet', '#4a2a3a', '#7a5a5a', bed='#d8c8b0', wood='#3a2414')),
         ]}],
     'stairs': [('Tower', 'Armoury', [0.55, 3.6], [0.55, 0.4]), ('Armoury', 'Bedroom', [4.45, 3.6], [4.45, 0.4])],
     'doors': [('Tower', 'Library'), ('Library', 'Great hall', 0.4), ('Chapel', 'Great hall'), ('Great hall', 'Kitchen', 0.6),
               ('Pantry', 'Kitchen'), ('Great hall', 'Gatehouse')]},
]

VICTIMS = {
    # act one
    'doris_pemberton': {'house': 'organ_bungalow', 'routine': [
        ('21:00', 'Knitting', 'Parlour', 'armchair'), ('22:15', 'Practising hymns', 'Organ room', 'organ'),
        ('23:30', 'Praying', 'Bedroom', 'bedside'), ('00:30', 'Asleep', 'Bedroom', 'bed')],
        'clues': [('Bedroom', 'nightstand'), ('Organ room', 'organ'), ('Parlour', 'table')]},
    'clive_hargreaves': {'house': 'family_home', 'routine': [
        ('21:00', 'Washing up', 'Kitchen', 'counter'), ('21:30', 'Watching the football', 'Living room', 'sofa'),
        ('23:15', 'Brushing his teeth', 'Bathroom', 'sink'), ('23:30', 'Asleep', 'Main bedroom', 'bedL')],
        'clues': [('Living room', 'wall'), ('Utility room', 'counter')]},
    'sandra_hargreaves': {'house': 'family_home', 'routine': [
        ('21:00', 'Doing the crossword', 'Living room', 'armchair'), ('22:00', 'Making cocoa', 'Kitchen', 'counter'),
        ('22:30', 'Reading in bed', 'Main bedroom', 'bedR'), ('23:20', 'Asleep', 'Main bedroom', 'bedR')],
        'clues': [('Main bedroom', 'nightstand'), ('Dining room', 'floor')]},
    'tom_baxter': {'house': 'student_house', 'routine': [
        ('21:00', 'Playing video games', 'Lounge', 'sofa'), ('23:30', 'Asleep', "Tom's room", 'bed')],
        'clues': [("Tom's room", 'desk')]},
    'priya_nair': {'house': 'student_house', 'routine': [
        ('21:00', 'Revising', "Priya's room", 'desk'), ('22:30', 'Making toast', 'Kitchen', 'counter'),
        ('23:45', 'Asleep', "Priya's room", 'bed')], 'clues': []},
    'jake_fenwick': {'house': 'student_house', 'routine': [
        ('21:00', 'Making a protein shake', 'Kitchen', 'counter'), ('21:30', 'Playing video games', 'Lounge', 'armchair'),
        ('23:00', 'Asleep', "Jake's room", 'bed')], 'clues': [("Jake's room", 'nightstand')]},
    'mo_okafor': {'house': 'student_house', 'routine': [
        ('21:00', 'Making a beat', "Mo's room", 'desk'), ('22:00', 'Having a bath', 'Bathroom', 'bath'),
        ('22:45', 'Making a beat', "Mo's room", 'desk'), ('23:50', 'Asleep', "Mo's room", 'bed')], 'clues': []},
    'edna_crump': {'house': 'lighthouse', 'routine': [
        ('21:00', 'Reading tarot', 'Parlour', 'armchair'), ('22:30', 'Holding a séance', 'Seance room', 'table'),
        ('23:30', 'Asleep', 'Bedroom', 'bedL')], 'clues': [('Seance room', 'table')]},
    'bernard_crump': {'house': 'lighthouse', 'routine': [
        ('21:00', 'Building a ship in a bottle', 'Kitchen', 'table'), ('22:15', 'Polishing his telescope', 'Lamp room', 'telescope'),
        ('23:15', 'Keeping watch', 'Watch room', 'table'), ('00:45', 'Asleep', 'Bedroom', 'bedR')], 'clues': [('Watch room', 'table')]},
    # act two
    'nigel_oddie': {'house': 'oddie_semi', 'routine': [
        ('21:00', 'Washing up', 'Kitchen', 'counter'), ('21:30', 'Watching the snooker', 'Lounge', 'sofa'),
        ('23:15', 'Brushing his teeth', 'Bathroom', 'sink'), ('23:30', 'Asleep', 'Main bedroom', 'bedL')],
        'clues': [('Lounge', 'wall'), ('Conservatory', 'floor')]},
    'wendy_oddie': {'house': 'oddie_semi', 'routine': [
        ('21:00', 'Doing the crossword', 'Conservatory', 'centre'), ('22:00', 'Making cocoa', 'Kitchen', 'table'),
        ('22:30', 'Reading in bed', 'Main bedroom', 'bedR'), ('23:20', 'Asleep', 'Main bedroom', 'bedR')],
        'clues': [('Main bedroom', 'nightstand'), ('Dining room', 'floor')]},
    'barry_stubbs': {'house': 'plumbers_terrace', 'routine': [
        ('21:00', 'Watching the darts', 'Front room', 'sofa'), ('22:15', 'Making a fry-up', 'Kitchen', 'counter'),
        ('00:15', 'Fixing the boiler', 'Boiler room', 'boiler'), ('01:30', 'Asleep', 'Bedroom', 'bed')],
        'clues': [('Front room', 'table'), ('Bedroom', 'nightstand'), ('Boiler room', 'wall')]},
    'philippa_ashgrove': {'house': 'ashgrove_hall', 'routine': [
        ('21:00', 'Writing letters of complaint', 'Library', 'desk'), ('21:40', 'Eating a light supper', 'Kitchen', 'table'),
        ('22:30', 'Doing the crossword', 'Drawing room', 'armchair'), ('23:30', 'Asleep', 'Bedroom', 'bed')],
        'clues': [('Drawing room', 'table'), ('Bedroom', 'floor')]},
    'terry_mudge': {'house': 'adjusters_house', 'routine': [
        ('21:00', 'Watching TV', 'Living room', 'sofa'), ('22:30', 'Making a sandwich', 'Kitchen', 'counter'),
        ('23:30', 'Reading in bed', 'Bedroom', 'bed'), ('00:30', 'Making cocoa', 'Kitchen', 'counter'),
        ('01:15', 'Asleep', 'Bedroom', 'bed'), ('03:00', 'Making toast', 'Kitchen', 'counter'), ('03:45', 'Asleep', 'Bedroom', 'bed')],
        'clues': [('Living room', 'floor'), ('Kitchen', 'counter'), ('Study', 'desk')]},
    'prudence_vale': {'house': 'penthouse', 'routine': [
        ('21:00', 'Filming a training video', 'Hall', 'centre'), ('21:40', 'Eating a salad', 'Kitchen', 'table'),
        ('22:30', 'Editing a report', 'Home office', 'desk'), ('00:30', 'Asleep', 'Bedroom', 'bed')],
        'clues': [('Home office', 'desk'), ('Guest room', 'desk')]},
    # act three
    'gary_pickering': {'house': 'pickering_house', 'routine': [
        ('21:00', 'Washing up', 'Kitchen', 'counter'), ('21:30', 'Watching the football', 'Lounge', 'sofa'),
        ('23:15', 'Brushing his teeth', 'Bathroom', 'sink'), ('23:30', 'Asleep', 'Bedroom', 'bedL')],
        'clues': [('Lounge', 'wall'), ('Candle workshop', 'counter')]},
    'lorraine_pickering': {'house': 'pickering_house', 'routine': [
        ('21:00', 'Doing the crossword', 'Lounge', 'armchair'), ('22:00', 'Making cocoa', 'Kitchen', 'table'),
        ('22:30', 'Reading in bed', 'Bedroom', 'bedR'), ('23:20', 'Asleep', 'Bedroom', 'bedR')],
        'clues': [('Bedroom', 'nightstand'), ('Candle workshop', 'floor')]},
    'maureen_doyle': {'house': 'narrowboat', 'routine': [
        ('21:00', 'Watching a box set', 'Sitting room', 'sofa'), ('23:00', 'Making tea', 'Kitchen', 'counter'),
        ('00:30', 'Doing a jigsaw', 'Back room', 'table'), ('02:30', 'Watching a box set', 'Sitting room', 'sofa'),
        ('04:00', 'Making toast', 'Kitchen', 'counter')],
        'clues': [('Bedroom', 'bed'), ('Bathroom', 'floor')]},
    'derek_platt': {'house': 'landlords_house', 'routine': [
        ('21:00', 'Eating dinner', 'Kitchen', 'table'), ('21:45', 'Watching TV', 'Living room', 'sofa'),
        ('23:00', 'Having a bath', 'Bathroom', 'bath'), ('23:30', 'Reading in bed', "Derek's room", 'bed'),
        ('23:50', 'Asleep', "Derek's room", 'bed')], 'clues': [("Derek's room", 'nightstand')]},
    'simon_reece': {'house': 'landlords_house', 'routine': [
        ('21:00', 'Playing video games', 'Box room', 'desk'), ('22:30', 'Making a sandwich', 'Kitchen', 'counter'),
        ('23:00', 'Watching TV', 'Box room', 'desk'), ('00:30', 'Asleep', 'Box room', 'bed')],
        'clues': [('Box room', 'desk')]},
    'zane_holloway': {'house': 'smart_home', 'routine': [
        ('21:00', 'Filming a pitch video', 'Hall', 'centre'), ('21:40', 'Eating a protein bar', 'Kitchen', 'table'),
        ('22:30', 'Editing a pitch deck', 'Studio', 'desk'), ('01:00', 'Reading in the library', 'Reading room', 'armchair'),
        ('03:30', 'Asleep', 'Bedroom', 'bed')], 'clues': [('Lounge', 'table'), ('Studio', 'floor')]},
    'rupert_mortimer': {'house': 'mortimer_castle', 'routine': [
        ('21:00', 'Writing a sales brochure', 'Library', 'desk'), ('22:00', 'Eating a cold supper', 'Great hall', 'table'),
        ('22:45', 'Reading in the library', 'Library', 'armchair'), ('02:00', 'Asleep', 'Bedroom', 'bed')],
        'clues': [('Library', 'wall'), ('Bedroom', 'floor')]},
}

CONTRACT_HOUSES = {
    '02_deaf_organist': 'organ_bungalow', '03_family_with_a_dog': 'family_home', '06_student_house': 'student_house',
    '07_medium_and_husband': 'lighthouse', '08_just_the_husband': 'oddie_semi', '09_budget_cuts': 'plumbers_terrace',
    '10_quiet_hours': 'ashgrove_hall', '11_an_unfortunate_accident': 'adjusters_house', '12_the_audit': 'penthouse',
    '13_two_for_one': 'pickering_house', '14_the_night_shift': 'narrowboat', '15_the_lodger': 'landlords_house',
    '16_the_smart_home': 'smart_home', '17_the_exit_interview': 'mortimer_castle',
}
