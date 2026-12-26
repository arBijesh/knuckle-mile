"""Runs several short steps in one Blender start:  blender -b -P veh_lorry_chain.py -- "1" "2 join" "2 maps" "4 shot lorry front 20 8 11 0,0,1.5 40" """
import sys, os, runpy, traceback
D = os.path.dirname(os.path.abspath(__file__)); J = sys.argv[sys.argv.index('--') + 1:]
for j in J:
    k, *a = j.split(' '); sys.argv = ['blender', '--', *a]; print('==', j, flush=True)
    for m in ('veh_lorry_geo', 'kmlib', 'veh_lorry_art'): sys.modules.pop(m, None)
    try: runpy.run_path(os.path.join(D, f'veh_lorry_{k}.py'))
    except Exception: traceback.print_exc()
