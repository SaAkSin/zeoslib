#!/usr/bin/env python3
"""Makes design/ZComponent.dcr from design/icons/*.svg. Needs rsvg-convert (brew install librsvg).

The pictures are 24 points wide and have twice as many pixels, for screens with a high resolution.
Their lines and colors are those of the components that Arti Studio draws itself."""
import pathlib
import struct
import subprocess

design = pathlib.Path(__file__).resolve().parent.parent / 'design'
RT_RCDATA = 10


def entry(kind, name, data):
    names = struct.pack('<HH', 0xFFFF, kind)
    names += name.encode('utf-16le') + b'\0\0' if name else struct.pack('<HH', 0xFFFF, 0)
    names += b'\0' * (-len(names) % 4)
    names += struct.pack('<IHHII', 0, 0x1030 if name else 0, 0, 0, 0)
    return struct.pack('<II', len(data), 8 + len(names)) + names + data + b'\0' * (-len(data) % 4)


result = entry(0, '', b'')
for file in sorted((design / 'icons').glob('*.svg')):
    picture = subprocess.run(['rsvg-convert', '-w', '48', '-h', '48', str(file)], check=True,
                             capture_output=True).stdout
    result += entry(RT_RCDATA, file.stem.upper(), picture)
(design / 'ZComponent.dcr').write_bytes(result)
