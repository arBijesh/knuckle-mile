Rebuild (from this folder's root; Blender and Godot go through the shared lane):
1  godot --headless --path . -s tools/sign_sheet.gd -- words        word list -> build/words.json
2  tools/signs/products.sh 32 0.9 tyre,coffee,oil                    billboard objects (Cycles); also cement,radio / paint / soda
3  python3 tools/signs/run_sheets.py [sheet=road]                    sheets, slopes and signs.json (headless Chrome, needs Pillow)
4  python3 tools/signs/import_settings.py                            Godot import settings (only once)
5  sign_sheet.gd -- proof check ; run_sheets.py page=proof ; tools/signs/proof.py      letters and rectangles tested
6  blender -b -P tools/signs/scene.py -- billboards,walls            test pictures in previews/

Joining the game
- Bend boards: one picture "bend"; batch.bend(i, count, xf) lays "i/count" over it. Count the bends in the venue and pass that number, nothing is painted again.
- Finish board: RoadSigns.mark_finish(node) on the MeshInstance3D that carries line_finish (scenery.gd _gantry, finish == true).
  In race.gd _open_road() add RoadSigns.hide_finish(get_tree()) before the Label3D loop, or the board stays over the road in free roam.
  The posts and truss stay unless they are part of the same node, as they are in _gantry() now.
- export_presets.cfg include_filter must also name assets/textures/signs/*.json.
