"""House plans, one per contract (Jonny, 2026-12-14: "Every contract should have a new house fitted
to the victim"). Contracts 1, 4 and 5 keep the hand-made houses that were already theirs
(data/house.json, cottage.json, manor.json). tools/houses/build.py turns these into data/houses/.

A room: (name, kit, [x, z, width, depth], look). Kits: living, kitchen, dining, hall, landing,
bathroom, bedroom, single, study, or anything else for a bare room dressed only by look['extras'].
look: floor (wood | carpet | tile), floorColor, wallColor, wood, fabric, accent, rug, bed, counter,
extras [(kind, wall N/S/E/W or C, along 0..1 or (fx, fz), (w, d, h), colour, {rot, y, inset, turn})],
spots {name: (fx, fz)} for routine spots in the room.
Rules: rooms tile the footprint on each floor; the hall is the south-west room of the ground floor,
at least 4 m deep (the stairs run up its west wall); the upstairs landing covers the same corner.
A door: (room, room) or (room, room, fraction along their shared wall).

VICTIMS: each victim's routine as (time, activity, room, spot) and where each of their clues sits,
in file order, as (room, on): on a piece of furniture of that kind, 'wall' (a poster) or 'floor'.
"""

W_ = lambda c: {'floor': 'wood', 'floorColor': c}  # noqa: E731


def look(floor='wood', fc='#8a6238', wc='#e6dcc0', **k):
    return {'floor': floor, 'floorColor': fc, 'wallColor': wc, **k}


HOUSES = [
    # ---- Act one ------------------------------------------------------------------------------
    {'id': 'organ_bungalow', 'comment': 'Contract 2: Doris Pemberton, deaf retired organist. A chapel-quiet bungalow with an organ room, and her bedroom in the loft.',
     'hall': 'Hall', 'landing': 'Loft landing', 'exterior': '#e3d6c2', 'door': '#3a4a6a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Parlour', 'living', [0, 0, 6, 6], look('carpet', '#6a4a5a', '#d8c8a8', fabric='#8a5a6a', accent='#6b4a6b', rug='#4a3a5a')),
             ('Organ room', 'bare', [6, 0, 5, 6], look('wood', '#5a3a22', '#c8b48a', extras=[
                 ('organ', 'N', 0.5, (1.8, 0.7, 1.4), '#3a2416'),
                 ('chair', 'N', 0.5, (0.9, 0.45, 0.5), '#3a2416', {'inset': 0.85, 'turn': 180}),
                 ('bookcase', 'E', 0.6, (1.6, 0.4, 1.9), '#4a2e1a'),
                 ('plant', 'C', (0.12, 0.88), (0.45, 0.45, 1.0), '#3f7a3a')], spots={'organ': (0.5, 0.36)})),
             ('Hall', 'hall', [0, 6, 4, 4], look('wood', '#6e4a2a', '#8a7a9a')),
             ('Kitchen', 'kitchen', [4, 6, 7, 4], look('tile', '#d9cfb8', '#b8c8a8', counter='#efe8d8')),
         ]},
         {'name': 'Loft', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 6, 6], look('carpet', '#7a6a8a', '#e0d0e0', bed='#f0e0e8')),
             ('Bathroom', 'bathroom', [6, 0, 5, 6], look('tile', '#e8e8e8', '#a8c8d8')),
             ('Loft landing', 'landing', [0, 6, 11, 4], look('carpet', '#6a5a7a', '#d8c8b8')),
         ]}],
     'doors': [('Parlour', 'Hall'), ('Parlour', 'Organ room'), ('Hall', 'Kitchen'), ('Kitchen', 'Organ room'),
               ('Bedroom', 'Loft landing', 0.6), ('Bathroom', 'Loft landing')]},

    {'id': 'family_home', 'comment': 'Contract 3: Clive and Sandra Hargreaves and Biscuit the dog. A family semi with a kitchen-diner and a utility room for the dog.',
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#c9b8a0', 'door': '#7a2a2a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Living room', 'living', [0, 0, 6, 6], look('carpet', '#7a8a6a', '#e8dcc0', fabric='#4a5a7a', rug='#9a5a3a')),
             ('Kitchen', 'kitchen', [6, 0, 6, 6], look('tile', '#e0d8c8', '#f0e0a0')),
             ('Hall', 'hall', [0, 6, 4, 4], look('wood', '#7a5a3a', '#c8b8a0')),
             ('Utility room', 'bare', [4, 6, 8, 4], look('tile', '#c8c8c0', '#a8c0c8', extras=[
                 ('counter', 'S', 0.55, (2.4, 0.6, 0.9), '#e8e8e8', {'affords': ['slam', 'appliance']}),
                 ('rug', 'C', (0.75, 0.4), (1.1, 0.8, 0.02), '#b07a3a'),
                 ('toy', 'C', (0.72, 0.45), (0.3, 0.12, 0.12), '#e04040')])),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Main bedroom', 'bedroom', [0, 0, 7, 6], look('carpet', '#8a7a9a', '#e8d8d0')),
             ('Bathroom', 'bathroom', [7, 0, 5, 6], look('tile', '#f0f0f0', '#a0c8c0')),
             ('Landing', 'landing', [0, 6, 12, 4], look('carpet', '#6a6a7a', '#d8d0c0')),
         ]}],
     'doors': [('Living room', 'Hall'), ('Living room', 'Kitchen'), ('Hall', 'Utility room'), ('Kitchen', 'Utility room', 0.7),
               ('Main bedroom', 'Landing', 0.6), ('Bathroom', 'Landing')]},

    {'id': 'student_house', 'comment': 'Contract 6: four students. A tired terrace: three bedrooms upstairs, a fourth in the old dining room, one bathroom between them.',
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#b8a088', 'door': '#2a5a3a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Lounge', 'living', [0, 0, 6, 6], look('carpet', '#5a5a4a', '#c8c0a0', fabric='#7a3a3a', accent='#4a6a4a', rug='#3a3a5a',
                                                    extras=[('box', 'C', (0.3, 0.75), (0.5, 0.4, 0.3), '#c8a878', {'affords': ['nudge', 'throw']})])),
             ('Kitchen', 'kitchen', [6, 0, 6, 6], look('tile', '#c8c0b0', '#d8d8a8', counter='#d8d0c0')),
             ('Hall', 'hall', [0, 6, 4, 4], look('wood', '#5a4a3a', '#b8b0a0')),
             ("Jake's room", 'single', [4, 6, 4, 4], look('carpet', '#4a5a7a', '#a8b8d8', bed='#3a5a9a')),
             ('Bathroom', 'bathroom', [8, 6, 4, 4], look('tile', '#d8d8d0', '#b8d0c8')),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ("Tom's room", 'single', [0, 0, 4, 6], look('carpet', '#6a4a3a', '#c8b8a8', bed='#8a2a2a')),
             ("Priya's room", 'single', [4, 0, 4, 6], look('carpet', '#7a5a8a', '#e0c8e8', bed='#c86aa8')),
             ("Mo's room", 'single', [8, 0, 4, 6], look('carpet', '#3a3a3a', '#a8a8b8', bed='#2a2a2a',
                                                          extras=[('speaker', 'W', 0.15, (0.4, 0.4, 1.0), '#222222')])),
             ('Landing', 'landing', [0, 6, 12, 4], look('carpet', '#5a5a5a', '#c8c0b0')),
         ]}],
     'doors': [('Lounge', 'Hall'), ('Lounge', 'Kitchen'), ('Hall', "Jake's room"), ('Kitchen', 'Bathroom'),
               ("Tom's room", 'Landing', 0.6), ("Priya's room", 'Landing'), ("Mo's room", 'Landing')]},

    {'id': 'lighthouse', 'comment': "Contract 7: Edna and Bernard Crump, the lighthouse keeper's cottage. A seance room below, the lamp room above.",
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#f0f0ea', 'cap': '#c03030', 'door': '#203a5a',
     'trees': [[-3, 1, 0.9], [13, 3, 0.8], [-2.5, 8, 0.8]], 'hedges': [[7, 11.2, 4, 0.5, 0.6]],
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Parlour', 'living', [0, 0, 6, 5], look('wood', '#7a5a3a', '#c8d8e0', fabric='#3a5a7a', accent='#6a4a3a', rug='#2a4a6a')),
             ('Kitchen', 'kitchen', [6, 0, 4, 5], look('tile', '#d8d0c0', '#d0e0e8')),
             ('Hall', 'hall', [0, 5, 4, 5], look('wood', '#6a4a2a', '#9ab0c0')),
             ('Seance room', 'bare', [4, 5, 6, 5], look('carpet', '#4a2a4a', '#5a3a5a', extras=[
                 ('table', 'C', (0.5, 0.5), (1.3, 1.3, 0.75), '#3a2416'),
                 ('chair', 'C', (0.5, 0.5), (0.45, 0.45, 0.9), '#3a2416', {'at_dz': -1.0}),
                 ('chair', 'C', (0.5, 0.5), (0.45, 0.45, 0.9), '#3a2416', {'at_dz': 1.0, 'rot': 180}),
                 ('chair', 'C', (0.5, 0.5), (0.45, 0.45, 0.9), '#3a2416', {'at_dx': 1.0, 'rot': 270}),
                 ('lamp', 'N', 0.12, (0.35, 0.35, 1.5), '#c080ff')], spots={'table': (0.5, 0.25)})),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 6, 5], look('carpet', '#5a6a8a', '#e0e8f0')),
             ('Lamp room', 'bare', [6, 0, 4, 5], look('wood', '#8a7a5a', '#f0e8c0', extras=[
                 ('lens', 'C', (0.5, 0.45), (1.3, 1.3, 1.6), '#f6e8a0'),
                 ('telescope', 'E', 0.85, (0.5, 0.5, 1.5), '#b08a3a', {'inset': 0.3})], spots={'telescope': (0.55, 0.85)})),
             ('Landing', 'landing', [0, 5, 10, 5], look('wood', '#6a5a4a', '#d8d0c0')),
         ]}],
     'doors': [('Parlour', 'Hall'), ('Parlour', 'Kitchen'), ('Hall', 'Seance room'), ('Kitchen', 'Seance room'),
               ('Bedroom', 'Landing', 0.6), ('Lamp room', 'Landing')]},

    # ---- Act two ------------------------------------------------------------------------------
    {'id': 'oddie_semi', 'comment': "Contract 8: Nigel and Wendy Oddie's suburban semi, with Wendy's conservatory.",
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#d8c8b0', 'door': '#3a5a3a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Lounge', 'living', [0, 0, 6, 6], look('carpet', '#8a6a5a', '#f0e0c8', fabric='#7a6a4a', accent='#c07aa8', rug='#a86a7a')),
             ('Kitchen', 'kitchen', [6, 0, 5, 6], look('tile', '#e8e0d0', '#f8e8b0')),
             ('Hall', 'hall', [0, 6, 4, 4], look('wood', '#7a5a3a', '#d8c8b8')),
             ('Conservatory', 'bare', [4, 6, 7, 4], look('tile', '#d8c8a8', '#e8f0e0', extras=[
                 ('armchair', 'N', 0.35, (0.85, 0.85, 0.85), '#c8a87a', {'inset': 0.3}),
                 ('plant', 'S', 0.3, (0.6, 0.6, 1.4), '#3f7a3a'),
                 ('plant', 'S', 0.6, (0.5, 0.5, 1.1), '#4a8a3a'),
                 ('plant', 'E', 0.5, (0.6, 0.6, 1.5), '#3a6a3a'),
                 ('table', 'C', (0.55, 0.45), (0.7, 0.7, 0.5), '#e8e0d0')])),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Main bedroom', 'bedroom', [0, 0, 6, 6], look('carpet', '#a88a9a', '#f0e0e8', bed='#f8e8f0')),
             ('Bathroom', 'bathroom', [6, 0, 5, 6], look('tile', '#f0f0f0', '#c8e0d8')),
             ('Landing', 'landing', [0, 6, 11, 4], look('carpet', '#8a7a6a', '#e8dcc8')),
         ]}],
     'doors': [('Lounge', 'Hall'), ('Lounge', 'Kitchen'), ('Hall', 'Conservatory'), ('Kitchen', 'Conservatory', 0.6),
               ('Main bedroom', 'Landing', 0.6), ('Bathroom', 'Landing')]},

    {'id': 'plumbers_terrace', 'comment': "Contract 9: Barry Stubbs, plumber. A terrace with a boiler room he is always fixing.",
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#9a6a4a', 'door': '#2a3a6a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Front room', 'living', [0, 0, 5, 6], look('carpet', '#5a4a3a', '#c8b898', fabric='#3a5f8a', rug='#6a3a2a',
                                                       extras=[('frame', 'E', 0.85, (0.6, 0.05, 0.6), '#d0a030', {'y': 1.3, 'inset': 0.02, 'affords': ['nudge', 'throw']})])),
             ('Kitchen', 'kitchen', [5, 0, 5, 6], look('tile', '#c8c0b0', '#d8c8a0')),
             ('Hall', 'hall', [0, 6, 4, 4], look('wood', '#5a4a3a', '#a89888')),
             ('Boiler room', 'bare', [4, 6, 6, 4], look('tile', '#8a8a88', '#9aa0a0', extras=[
                 ('cabinet', 'N', 0.25, (1.0, 0.6, 1.8), '#e0e0e0', {'affords': ['slam', 'appliance']}),
                 ('counter', 'S', 0.6, (2.2, 0.7, 0.9), '#6a5a4a', {'affords': ['slam']}),
                 ('toy', 'S', 0.6, (0.4, 0.2, 0.15), '#c03030', {'y': 0.9, 'inset': 0.3, 'affords': ['nudge', 'throw']})],
                 spots={'boiler': (0.25, 0.4)})),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 6, 6], look('carpet', '#5a6a7a', '#d8d8c8')),
             ('Bathroom', 'bathroom', [6, 0, 4, 6], look('tile', '#e8e8e8', '#b8d8e8')),
             ('Landing', 'landing', [0, 6, 10, 4], look('carpet', '#5a5a5a', '#c8c0b0')),
         ]}],
     'doors': [('Front room', 'Hall'), ('Front room', 'Kitchen'), ('Hall', 'Boiler room'), ('Kitchen', 'Boiler room', 0.6),
               ('Bedroom', 'Landing', 0.6), ('Bathroom', 'Landing')]},

    {'id': 'ashgrove_hall', 'comment': "Contract 10: Lady Philippa Ashgrove's hall. A library, a drawing room, and very thin walls to the Fothergills.",
     'hall': 'Hall', 'landing': 'Gallery', 'exterior': '#c8b898', 'cap': '#4a4038', 'door': '#3a1a2a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Library', 'study', [0, 0, 7, 7], look('wood', '#4a2e1a', '#5a3a2a', accent='#5a2a4a')),
             ('Drawing room', 'living', [7, 0, 7, 7], look('carpet', '#5a2a3a', '#d8c8a8', fabric='#7a3a5a', accent='#5a2a4a', rug='#3a2a4a')),
             ('Hall', 'hall', [0, 7, 5, 5], look('tile', '#e0d8c8', '#a89878')),
             ('Kitchen', 'kitchen', [5, 7, 9, 5], look('tile', '#d8d0c0', '#c8d0b8')),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 8, 7], look('carpet', '#6a3a5a', '#e8d8e0', bed='#f0e0f0')),
             ('Bathroom', 'bathroom', [8, 0, 6, 7], look('tile', '#f0f0f0', '#d8c8d8')),
             ('Gallery', 'landing', [0, 7, 14, 5], look('wood', '#5a3a22', '#b8a888')),
         ]}],
     'doors': [('Library', 'Hall'), ('Library', 'Drawing room'), ('Hall', 'Kitchen'), ('Drawing room', 'Kitchen', 0.5),
               ('Bedroom', 'Gallery', 0.6), ('Bathroom', 'Gallery')]},

    {'id': 'adjusters_house', 'comment': "Contract 11: Terry Mudge, loss adjuster. A big kitchen (where the client wants it to happen) and a study of denied claims.",
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#b8b8b0', 'door': '#2a2a2a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Living room', 'living', [0, 0, 6, 6], look('carpet', '#6a6a6a', '#d8d8d0', fabric='#5a5a6a', rug='#4a4a5a')),
             ('Kitchen', 'kitchen', [6, 0, 6, 6], look('tile', '#e8e8e0', '#e0d8a8')),
             ('Hall', 'hall', [0, 6, 4, 4], look('wood', '#5a4a3a', '#b8b8b0')),
             ('Study', 'bare', [4, 6, 8, 4], look('carpet', '#4a4a3a', '#a8a898', extras=[
                 ('desk', 'S', 0.5, (1.4, 0.7, 0.75), '#4a3a2a'),
                 ('chair', 'S', 0.5, (0.45, 0.45, 0.9), '#2a2a2a', {'inset': 0.8, 'turn': 0}),
                 ('cabinet', 'E', 0.5, (1.2, 0.5, 1.4), '#7a7a7a')], spots={'desk': (0.5, 0.55)})),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 6, 6], look('carpet', '#5a5a6a', '#d8d8e0')),
             ('Bathroom', 'bathroom', [6, 0, 6, 6], look('tile', '#e8e8e8', '#c8d8d8')),
             ('Landing', 'landing', [0, 6, 12, 4], look('carpet', '#5a5a5a', '#c8c8c0')),
         ]}],
     'doors': [('Living room', 'Hall'), ('Living room', 'Kitchen'), ('Hall', 'Study'), ('Kitchen', 'Study', 0.6),
               ('Bedroom', 'Landing', 0.6), ('Bathroom', 'Landing')]},

    {'id': 'show_home', 'comment': "Contract 12: Prudence Vale's serviced show home. Open plan, a home office, and nothing out of place.",
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#e8e8e8', 'cap': '#5a5a5a', 'door': '#1a1a1a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Lounge', 'living', [0, 0, 7, 6], look('wood', '#c8b8a0', '#f0f0f0', fabric='#9aa0a8', accent='#2a3a5a', rug='#d8d8d8')),
             ('Kitchen', 'kitchen', [7, 0, 5, 6], look('tile', '#f0f0f0', '#f8f8f8', counter='#ffffff', wood='#d8c8a8')),
             ('Hall', 'hall', [0, 6, 4, 4], look('wood', '#c8b8a0', '#f0f0f0')),
             ('Home office', 'study', [4, 6, 8, 4], look('wood', '#c8b8a0', '#e8eef0', wood='#e8e0d0', accent='#2a3a5a')),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 6, 6], look('carpet', '#d8d8d8', '#f0f0f0', bed='#ffffff', wood='#d8c8a8')),
             ('Guest room', 'single', [6, 0, 6, 6], look('carpet', '#c8c8d0', '#eef0f8', bed='#a8b8d8', wood='#d8c8a8')),
             ('Landing', 'landing', [0, 6, 12, 4], look('wood', '#c8b8a0', '#f0f0f0')),
         ]}],
     'doors': [('Lounge', 'Hall'), ('Lounge', 'Kitchen'), ('Hall', 'Home office'), ('Kitchen', 'Home office', 0.6),
               ('Bedroom', 'Landing', 0.6), ('Guest room', 'Landing')]},

    # ---- Act three ----------------------------------------------------------------------------
    {'id': 'pickering_house', 'comment': "Contract 13: Gary and Lorraine Pickering. A detached house with Lorraine's candle workshop.",
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#d0b898', 'door': '#8a3a2a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Lounge', 'living', [0, 0, 7, 6], look('carpet', '#7a5a4a', '#e8d8c0', fabric='#7a3a2a', accent='#9a6ab8', rug='#5a3a5a')),
             ('Kitchen', 'kitchen', [7, 0, 5, 6], look('tile', '#e0d8c8', '#f0d8a8')),
             ('Hall', 'hall', [0, 6, 4, 4], look('wood', '#6a4a2a', '#c8b8a8')),
             ('Candle workshop', 'bare', [4, 6, 8, 4], look('wood', '#6a5a3a', '#e8d0b0', extras=[
                 ('counter', 'S', 0.5, (3.0, 0.7, 0.9), '#8a6a4a', {'affords': ['slam']}),
                 ('vase', 'S', 0.4, (0.15, 0.15, 0.25), '#f0e0a0', {'y': 0.9, 'inset': 0.3}),
                 ('vase', 'S', 0.55, (0.15, 0.15, 0.3), '#e0a0c0', {'y': 0.9, 'inset': 0.3}),
                 ('cabinet', 'E', 0.4, (1.2, 0.5, 1.6), '#8a6a4a')])),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 7, 6], look('carpet', '#8a6a7a', '#e8d8d8')),
             ('Bathroom', 'bathroom', [7, 0, 5, 6], look('tile', '#f0f0f0', '#c0d8d0')),
             ('Landing', 'landing', [0, 6, 12, 4], look('carpet', '#7a6a5a', '#d8d0c0')),
         ]}],
     'doors': [('Lounge', 'Hall'), ('Lounge', 'Kitchen'), ('Hall', 'Candle workshop'), ('Kitchen', 'Candle workshop', 0.6),
               ('Bedroom', 'Landing', 0.6), ('Bathroom', 'Landing')]},

    {'id': 'nurses_cottage', 'comment': "Contract 14: Maureen Doyle, night nurse. A small cottage with a back room for jigsaws at 2 am.",
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#e0d0b8', 'door': '#5a8a9a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Sitting room', 'living', [0, 0, 6, 5], look('carpet', '#5a7a8a', '#e0e8e8', fabric='#5a8a9a', rug='#3a5a6a')),
             ('Kitchen', 'kitchen', [6, 0, 4, 5], look('tile', '#d8d8d0', '#e8e0c8')),
             ('Hall', 'hall', [0, 5, 4, 5], look('wood', '#6a5a4a', '#c8c0b0')),
             ('Back room', 'bare', [4, 5, 6, 5], look('wood', '#7a5a3a', '#d8c8b8', extras=[
                 ('table', 'C', (0.5, 0.45), (1.4, 0.9, 0.75), '#6a4a2a'),
                 ('chair', 'C', (0.5, 0.45), (0.45, 0.45, 0.9), '#6a4a2a', {'at_dz': 0.75, 'rot': 180}),
                 ('radio', 'N', 0.85, (0.35, 0.2, 0.25), '#8a3a2a', {'y': 0.0}),
                 ('bookcase', 'E', 0.75, (1.2, 0.4, 1.6), '#6a4a2a')], spots={'table': (0.5, 0.75)})),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 6, 5], look('carpet', '#6a7a9a', '#e8e8f0')),
             ('Bathroom', 'bathroom', [6, 0, 4, 5], look('tile', '#f0f0f0', '#b8d8e8')),
             ('Landing', 'landing', [0, 5, 10, 5], look('carpet', '#6a6a6a', '#d8d0c8')),
         ]}],
     'doors': [('Sitting room', 'Hall'), ('Sitting room', 'Kitchen'), ('Hall', 'Back room'), ('Kitchen', 'Back room'),
               ('Bedroom', 'Landing', 0.6), ('Bathroom', 'Landing')]},

    {'id': 'landlords_house', 'comment': "Contract 15: Derek Platt, landlord, and Simon Reece, lodger, in the box room upstairs.",
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#a89080', 'door': '#4a4a6a',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Living room', 'living', [0, 0, 7, 6], look('carpet', '#6a5a4a', '#c8b8a0', fabric='#4a4a6a', rug='#5a4a3a')),
             ('Kitchen', 'kitchen', [7, 0, 5, 6], look('tile', '#c8c0b0', '#d0c8a0')),
             ('Hall', 'hall', [0, 6, 4, 4], look('wood', '#5a4a3a', '#b0a090')),
             ('Bathroom', 'bathroom', [4, 6, 8, 4], look('tile', '#d8d8d0', '#a8c0b8')),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ("Derek's room", 'bedroom', [0, 0, 7, 6], look('carpet', '#5a5a7a', '#d0c8c0')),
             ('Box room', 'single', [7, 0, 5, 6], look('carpet', '#3a5a4a', '#b8c8b0', bed='#3a7a4a',
                                                       extras=[('tv', 'W', 0.75, (0.8, 0.35, 0.6), '#222222', {'y': 0.0})])),
             ('Landing', 'landing', [0, 6, 12, 4], look('carpet', '#5a5a5a', '#c0b8a8')),
         ]}],
     'doors': [('Living room', 'Hall'), ('Living room', 'Kitchen'), ('Hall', 'Bathroom'),
               ("Derek's room", 'Landing', 0.6), ('Box room', 'Landing')]},

    {'id': 'smart_home', 'comment': "Contract 16: Zane Holloway's glass-and-concrete smart home, a speaker in every room.",
     'hall': 'Hall', 'landing': 'Landing', 'exterior': '#d8dadc', 'cap': '#2a2a2a', 'door': '#111111', 'lamp': '#e0f0ff',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Lounge', 'living', [0, 0, 8, 6], look('wood', '#b8a890', '#e8eaec', fabric='#2a2a2a', accent='#5a5a5a', rug='#c8c8c8',
                                                     extras=[('speaker', 'N', 0.9, (0.3, 0.3, 1.1), '#1a1a1a')])),
             ('Kitchen', 'kitchen', [8, 0, 6, 6], look('tile', '#e0e0e0', '#f4f4f4', counter='#2a2a2a', wood='#c8b8a0')),
             ('Hall', 'hall', [0, 6, 4, 4], look('tile', '#d0d0d0', '#e8e8e8')),
             ('Studio', 'study', [4, 6, 10, 4], look('wood', '#b8a890', '#e0e4e8', wood='#d8d0c0', accent='#1a1a1a',
                                                     extras=[('computer', 'N', 0.35, (0.6, 0.3, 0.45), '#1a1a1a', {'y': 0.75, 'inset': 0.25})])),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 7, 6], look('carpet', '#9a9a9a', '#eeeeee', bed='#2a2a2a', wood='#c8b8a0')),
             ('Reading room', 'study', [7, 0, 7, 6], look('wood', '#b8a890', '#e8e8e8', wood='#c8b8a0', accent='#3a3a3a')),
             ('Landing', 'landing', [0, 6, 14, 4], look('wood', '#b8a890', '#e8eaec')),
         ]}],
     'doors': [('Lounge', 'Hall'), ('Lounge', 'Kitchen'), ('Hall', 'Studio'), ('Kitchen', 'Studio', 0.6),
               ('Bedroom', 'Landing', 0.6), ('Reading room', 'Landing')]},

    {'id': 'mortimer_manor', 'comment': "Contract 17: the Mortimer family manor, where Mortimer died in the library in 1625. Rupert is selling it.",
     'hall': 'Hall', 'landing': 'Gallery', 'exterior': '#a89878', 'cap': '#3a3028', 'door': '#2a1a10', 'lamp': '#ffc880',
     'floors': [
         {'name': 'Ground floor', 'rooms': [
             ('Library', 'study', [0, 0, 7, 7], look('wood', '#3a2414', '#4a2e1a', wood='#3a2414', accent='#4a1a1a',
                                                     extras=[('bookcase', 'E', 0.3, (1.8, 0.4, 2.2), '#3a2414'), ('clock', 'S', 0.15, (0.5, 0.35, 2.0), '#3a2414')])),
             ('Dining room', 'dining', [7, 0, 7, 7], look('wood', '#4a2e1a', '#6a3a2a', wood='#3a2414')),
             ('Hall', 'hall', [0, 7, 5, 5], look('tile', '#c8c0b0', '#7a6a5a', wood='#3a2414')),
             ('Kitchen', 'kitchen', [5, 7, 9, 5], look('tile', '#b8b0a0', '#c8c0a8', wood='#5a3a22')),
         ]},
         {'name': 'Upstairs', 'rooms': [
             ('Bedroom', 'bedroom', [0, 0, 7, 7], look('carpet', '#4a2a3a', '#7a5a5a', bed='#d8c8b0', wood='#3a2414')),
             ('Portrait gallery', 'bare', [7, 0, 7, 7], look('wood', '#4a2e1a', '#5a4a3a', extras=[
                 ('frame', 'N', 0.3, (1.0, 0.06, 1.2), '#8a6a3a', {'y': 1.0, 'inset': 0.02}),
                 ('frame', 'N', 0.7, (1.0, 0.06, 1.2), '#8a6a3a', {'y': 1.0, 'inset': 0.02}),
                 ('armchair', 'S', 0.5, (0.9, 0.9, 0.9), '#4a1a1a', {'inset': 0.4}),
                 ('rug', 'C', (0.5, 0.5), (3.0, 2.0, 0.02), '#4a1a1a')])),
             ('Gallery', 'landing', [0, 7, 14, 5], look('wood', '#3a2414', '#6a5a4a')),
         ]}],
     'doors': [('Library', 'Hall'), ('Library', 'Dining room'), ('Hall', 'Kitchen'), ('Dining room', 'Kitchen', 0.5),
               ('Bedroom', 'Gallery', 0.6), ('Portrait gallery', 'Gallery')]},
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
        'clues': [('Main bedroom', 'nightstand'), ('Kitchen', 'floor')]},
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
        ('21:00', 'Building a ship in a bottle', 'Kitchen', 'table'), ('22:30', 'Polishing his telescope', 'Lamp room', 'telescope'),
        ('23:00', 'Asleep', 'Bedroom', 'bedR')], 'clues': [('Kitchen', 'table')]},
    # act two
    'nigel_oddie': {'house': 'oddie_semi', 'routine': [
        ('21:00', 'Washing up', 'Kitchen', 'counter'), ('21:30', 'Watching the snooker', 'Lounge', 'sofa'),
        ('23:15', 'Brushing his teeth', 'Bathroom', 'sink'), ('23:30', 'Asleep', 'Main bedroom', 'bedL')],
        'clues': [('Lounge', 'wall'), ('Conservatory', 'floor')]},
    'wendy_oddie': {'house': 'oddie_semi', 'routine': [
        ('21:00', 'Doing the crossword', 'Conservatory', 'centre'), ('22:00', 'Making cocoa', 'Kitchen', 'table'),
        ('22:30', 'Reading in bed', 'Main bedroom', 'bedR'), ('23:20', 'Asleep', 'Main bedroom', 'bedR')],
        'clues': [('Main bedroom', 'nightstand'), ('Kitchen', 'floor')]},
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
    'prudence_vale': {'house': 'show_home', 'routine': [
        ('21:00', 'Filming a training video', 'Hall', 'centre'), ('21:40', 'Eating a salad', 'Kitchen', 'table'),
        ('22:30', 'Editing a report', 'Home office', 'desk'), ('00:30', 'Asleep', 'Bedroom', 'bed')],
        'clues': [('Home office', 'desk'), ('Guest room', 'floor')]},
    # act three
    'gary_pickering': {'house': 'pickering_house', 'routine': [
        ('21:00', 'Washing up', 'Kitchen', 'counter'), ('21:30', 'Watching the football', 'Lounge', 'sofa'),
        ('23:15', 'Brushing his teeth', 'Bathroom', 'sink'), ('23:30', 'Asleep', 'Bedroom', 'bedL')],
        'clues': [('Lounge', 'wall'), ('Candle workshop', 'counter')]},
    'lorraine_pickering': {'house': 'pickering_house', 'routine': [
        ('21:00', 'Doing the crossword', 'Lounge', 'armchair'), ('22:00', 'Making cocoa', 'Kitchen', 'table'),
        ('22:30', 'Reading in bed', 'Bedroom', 'bedR'), ('23:20', 'Asleep', 'Bedroom', 'bedR')],
        'clues': [('Bedroom', 'nightstand'), ('Candle workshop', 'floor')]},
    'maureen_doyle': {'house': 'nurses_cottage', 'routine': [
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
    'rupert_mortimer': {'house': 'mortimer_manor', 'routine': [
        ('21:00', 'Writing a sales brochure', 'Library', 'desk'), ('22:00', 'Eating a cold supper', 'Kitchen', 'table'),
        ('22:45', 'Reading in the library', 'Library', 'armchair'), ('02:00', 'Asleep', 'Bedroom', 'bed')],
        'clues': [('Library', 'wall'), ('Bedroom', 'floor')]},
}

CONTRACT_HOUSES = {
    '02_deaf_organist': 'organ_bungalow', '03_family_with_a_dog': 'family_home', '06_student_house': 'student_house',
    '07_medium_and_husband': 'lighthouse', '08_just_the_husband': 'oddie_semi', '09_budget_cuts': 'plumbers_terrace',
    '10_quiet_hours': 'ashgrove_hall', '11_an_unfortunate_accident': 'adjusters_house', '12_the_audit': 'show_home',
    '13_two_for_one': 'pickering_house', '14_the_night_shift': 'nurses_cottage', '15_the_lodger': 'landlords_house',
    '16_the_smart_home': 'smart_home', '17_the_exit_interview': 'mortimer_manor',
}
