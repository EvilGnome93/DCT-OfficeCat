# Turns the cat made in Blender into cat_model.lua:
#   blender --background --factory-startup --disable-autoexec derp.blend --python tools/from_blend.py -- cat_model.lua
#
# In Blender: 1 unit = 1 cm, the floor at z = 0, the cat looks to +X and its left is +Y. Every part is one mesh with its
# origin on the joint it turns around, and one plain material per colour. In the game y is the right and z = 0 is the
# middle of the body.
import bpy, sys

HEIGHT = 26                                    # M.HEIGHT in look.lua
TREE = [("body", None), ("head", "body"), ("eyes", "head"), ("lids", "head")]          # look.lua wants the head second
for leg in ("fl", "fr", "bl", "br"):
    TREE += [(leg + "_upper", "body"), (leg + "_lower", leg + "_upper"), (leg + "_paw", leg + "_lower")]
TREE += [("tail%d" % i, "tail%d" % (i - 1) if i > 1 else "body") for i in range(1, 7)]

def num(v):
    s = ("%.2f" % v).rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s

def to_game(v): return (v[0], -v[1], v[2])

missing = [n for n, _ in TREE if n not in bpy.data.objects]
if missing: sys.exit("missing parts: " + ", ".join(missing))

joint, colors, text, triangles, points = {}, {}, [], 0, 0
for name, parent in TREE:
    o = bpy.data.objects[name]
    turn = o.matrix_world.to_3x3()
    if any(abs(turn[i][j] - (i == j)) > 1e-4 for i in range(3) for j in range(3)): sys.exit(name + ": apply rotation and scale first")
    at = to_game(o.matrix_world.translation)
    joint[name] = (at[0], at[1], at[2] - HEIGHT)
    pivot = [a - b for a, b in zip(joint[name], joint[parent])] if parent else joint[name]
    mesh = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    mesh.calc_loop_triangles()
    normals, by = mesh.corner_normals, {}
    for t in mesh.loop_triangles:
        m = o.material_slots[t.material_index].material
        color = m.name.split(".")[0]
        colors[color] = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED").inputs["Base Color"].default_value[:3]
        ids, tris = by.setdefault(color, ({}, []))
        # Mirroring y also turns the corners around, which is the way round Unreal wants them.
        corner = []
        for vertex, loop in zip(t.vertices, t.loops):
            key = ",".join(num(x) for x in to_game(mesh.vertices[vertex].co) + to_game(normals[loop].vector))
            corner.append(ids.setdefault(key, len(ids)))
        if len(set(corner)) == 3: tris += corner
    rows = []
    for color, (ids, tris) in by.items():
        triangles, points = triangles + len(tris) // 3, points + len(ids)
        rows.append('      { color = "%s", v = { %s },\n        t = { %s } },' % (color, ",".join(ids), ",".join(map(str, tris))))
    text.append('    { name = "%s", %spivot = { %s }, sections = {\n%s\n    } },' % (
        name, 'parent = "%s", ' % parent if parent else "", ", ".join(num(v) for v in pivot), "\n".join(rows)))

def bone(a, b): return "{ " + ", ".join(num(y - x) for x, y in zip(joint[a], joint[b])) + " }"
legs = ["%s = { knee = %s, ankle = %s }" % (end, bone(leg + "_upper", leg + "_lower"), bone(leg + "_lower", leg + "_paw"))
        for end, leg in (("front", "fr"), ("back", "br"))]

out = sys.argv[sys.argv.index("--") + 1]
with open(out, "w", newline="\n") as f:
    f.write("""-- Made in Blender and written by tools/from_blend.py: change the cat there, not here.
-- v: x, y, z and normal of every point; t: the three points of every triangle, counted from 0.
return {
  colors = { %s },
  legs = { %s },
  parts = {
%s
  },
}
""" % (", ".join("%s = { %s }" % (k, ", ".join("%g" % round(x, 3) for x in c)) for k, c in colors.items()), ",\n    ".join(legs), "\n".join(text)))
print("DONE %d parts, %d triangles, %d points" % (len(TREE), triangles, points))
