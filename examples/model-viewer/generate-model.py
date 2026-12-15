"""Generate a small original glTF 2.0 binary sample: a rectangular housing."""
import json
import struct
import sys
from pathlib import Path

positions = [(-1,-.6,-.5),(1,-.6,-.5),(1,.6,-.5),(-1,.6,-.5),
             (-1,-.6,.5),(1,-.6,.5),(1,.6,.5),(-1,.6,.5)]
indices = [0,2,1,0,3,2,4,5,6,4,6,7,0,1,5,0,5,4,
           3,7,6,3,6,2,0,4,7,0,7,3,1,2,6,1,6,5]
binary = b"".join(struct.pack("<3f", *p) for p in positions)
offset = len(binary)
binary += struct.pack("<" + "H"*len(indices), *indices)
doc = {"asset":{"version":"2.0","generator":"vibe-webview sample"},
       "scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0,"name":"Sample housing"}],
       "meshes":[{"primitives":[{"attributes":{"POSITION":0},"indices":1,"material":0}]}],
       "materials":[{"pbrMetallicRoughness":{"baseColorFactor":[.18,.48,.72,1],"metallicFactor":.2,"roughnessFactor":.55}}],
       "buffers":[{"byteLength":len(binary)}],
       "bufferViews":[{"buffer":0,"byteOffset":0,"byteLength":offset,"target":34962},
                      {"buffer":0,"byteOffset":offset,"byteLength":len(binary)-offset,"target":34963}],
       "accessors":[{"bufferView":0,"componentType":5126,"count":8,"type":"VEC3","min":[-1,-.6,-.5],"max":[1,.6,.5]},
                    {"bufferView":1,"componentType":5123,"count":len(indices),"type":"SCALAR","min":[0],"max":[7]}]}
payload = json.dumps(doc,separators=(",",":")).encode()
payload += b" " * (-len(payload)%4)
binary += b"\0" * (-len(binary)%4)
chunks = struct.pack("<I4s",len(payload),b"JSON")+payload+struct.pack("<I4s",len(binary),b"BIN\0")+binary
Path(sys.argv[1]).write_bytes(struct.pack("<4sII",b"glTF",2,12+len(chunks))+chunks)
