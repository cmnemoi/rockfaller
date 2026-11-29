"""Rebuilds res/atlases/fx.png and fx2.png from the mobile build's SWF (rockFallerMobile.swf).

Motion-Twin's archive has their XML but not their images. The mobile SWF embeds both atlases as
zlib-compressed PVR v3 textures in RGBA4444, with the same XML: each 4-bit channel is widened to 8 bits.

Usage: python3 -I tools/atlases/extract_mobile_atlases.py rockFallerMobile.swf res/atlases
"""
import struct
import sys
import zlib
from pathlib import Path

DEFINE_BINARY_DATA = 87
SYMBOL_CLASS = 76
ATLASES = {"__ASSET__fx_4444_pvr_z": "fx.png", "__ASSET__fx2_4444_pvr_z": "fx2.png"}
PVR3_SIGNATURE = 0x03525650
PVR3_HEADER_SIZE = 52
RGBA4444 = b"rgba\x04\x04\x04\x04"
NIBBLE_TO_BYTE = [nibble * 17 for nibble in range(16)]


def swf_tags(swf):
    if swf[:3] == b"CWS":
        body = zlib.decompress(swf[8:])
    elif swf[:3] == b"FWS":
        body = swf[8:]
    else:
        raise SystemExit("not a SWF, or compressed with LZMA")
    rect_bits = body[0] >> 3
    offset = (5 + rect_bits * 4 + 7) // 8 + 4  # the stage rectangle, then the frame rate and count
    while offset < len(body):
        code_and_length = struct.unpack_from("<H", body, offset)[0]
        offset += 2
        code, length = code_and_length >> 6, code_and_length & 0x3F
        if length == 0x3F:
            length = struct.unpack_from("<I", body, offset)[0]
            offset += 4
        yield code, body[offset:offset + length]
        offset += length


def binary_data_by_class(swf):
    tags = list(swf_tags(swf))
    class_names = {}
    for code, payload in tags:
        if code == SYMBOL_CLASS:
            position = 2
            for _ in range(struct.unpack_from("<H", payload, 0)[0]):
                character_id = struct.unpack_from("<H", payload, position)[0]
                end = payload.index(b"\0", position + 2)
                class_names[character_id] = payload[position + 2:end].decode()
                position = end + 1
    return {class_names.get(struct.unpack_from("<H", payload, 0)[0]): payload[6:]
            for code, payload in tags if code == DEFINE_BINARY_DATA}


def png_chunk(kind, payload):
    return struct.pack(">I", len(payload)) + kind + payload + struct.pack(">I", zlib.crc32(kind + payload))


def rgba4444_texture_to_png(compressed_texture):
    texture = zlib.decompress(compressed_texture)
    signature, _, pixel_format = struct.unpack_from("<II8s", texture, 0)
    if signature != PVR3_SIGNATURE or pixel_format != RGBA4444:
        raise SystemExit(f"expected a PVR v3 texture in RGBA4444, got {pixel_format!r}")
    height, width = struct.unpack_from("<II", texture, 24)
    metadata_size = struct.unpack_from("<I", texture, 48)[0]
    texels = memoryview(texture)[PVR3_HEADER_SIZE + metadata_size:]
    rows = bytearray()
    for y in range(height):
        rows.append(0)  # PNG filter: none
        for (texel,) in struct.iter_unpack("<H", texels[y * width * 2:(y + 1) * width * 2]):
            rows += bytes((NIBBLE_TO_BYTE[texel >> 12], NIBBLE_TO_BYTE[(texel >> 8) & 15],
                           NIBBLE_TO_BYTE[(texel >> 4) & 15], NIBBLE_TO_BYTE[texel & 15]))
    header = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)  # 8 bits per channel, RGBA
    return (b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", header)
            + png_chunk(b"IDAT", zlib.compress(bytes(rows), 9)) + png_chunk(b"IEND", b""))


if __name__ == "__main__":
    swf_path, atlases_dir = sys.argv[1:]
    embedded = binary_data_by_class(Path(swf_path).read_bytes())
    for class_name, png_name in ATLASES.items():
        Path(atlases_dir, png_name).write_bytes(rgba4444_texture_to_png(embedded[class_name]))
        print(Path(atlases_dir, png_name))
