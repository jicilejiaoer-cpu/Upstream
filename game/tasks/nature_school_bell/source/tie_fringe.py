"""Brush the student and staff bob rig fringes above the brows for the close-up."""

from pathlib import Path
import json
import struct


def clear_brows(path):
    data = path.read_bytes()
    n = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20 : 20 + n])
    binary = bytearray(data[28 + n :])
    hair = next(node for node in doc["nodes"] if node.get("name") == "bob01")
    for primitive in doc["meshes"][hair["mesh"]]["primitives"]:
        acc = doc["accessors"][primitive["attributes"]["POSITION"]]
        view = doc["bufferViews"][acc["bufferView"]]
        offset = acc.get("byteOffset", 0) + view.get("byteOffset", 0)
        stride = view.get("byteStride", 12)
        bounds = []
        for i in range(acc["count"]):
            off = offset + i * stride
            x, y, z = struct.unpack_from("<3f", binary, off)
            front = min(1, max(0, (z - 0.067) / 0.044))
            center = min(1, max(0, (0.102 - abs(x)) / 0.032))
            influence = front * center
            if y < 1.59:
                y += max(0, 1.595 - y) * influence
                z -= 0.014 * influence
                x += 0.010 * influence
            struct.pack_into("<3f", binary, off, x, y, z)
            bounds.append((x, y, z))
        acc["min"] = [min(v[i] for v in bounds) for i in range(3)]
        acc["max"] = [max(v[i] for v in bounds) for i in range(3)]
    meta = json.dumps(doc, separators=(",", ":")).encode()
    meta += b" " * ((-len(meta)) % 4)
    path.write_bytes(
        struct.pack("<4sII", b"glTF", 2, 28 + len(meta) + len(binary))
        + struct.pack("<I4s", len(meta), b"JSON")
        + meta
        + struct.pack("<I4s", len(binary), b"BIN\0")
        + binary
    )


if __name__ == "__main__":
    for name in ["guide", "principal", "classmate"]:
        clear_brows(Path(__file__).resolve().parents[1] / "assets" / (name + ".glb"))
