"""Takes the three pictures of a person made with Meshy out of the GLB: python -I glb_pictures.py assets/models/big.glb assets/common/tex/big"""
import json
import struct
import sys

b = open(sys.argv[1], "rb").read(); n = struct.unpack("<I", b[12:16])[0]; j = json.loads(b[20:20 + n]); m = j["materials"][0]; p = m["pbrMetallicRoughness"]
for what, t in (("color", p["baseColorTexture"]), ("normal", m["normalTexture"]), ("rough", p["metallicRoughnessTexture"])):
    v = j["bufferViews"][j["images"][j["textures"][t["index"]]["source"]]["bufferView"]]; at = 28 + n + v.get("byteOffset", 0); png = b[at:at + v["byteLength"]]
    assert png[:8] == b"\x89PNG\r\n\x1a\n"; open(f"{sys.argv[2]}_{what}.png", "wb").write(png); print(what, struct.unpack(">II", png[16:24]), len(png) // 1024, "KB")
