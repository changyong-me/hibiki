#!/usr/bin/env python3
"""Keep C2–B6 at velocity 100 in the original FreePats YDP 2016-08-04 SF2.

Usage: python3 scripts/trim-piano.py ORIGINAL.sf2 OUTPUT.sf2
Preserves the active velocity layer and exact PCM data of retained samples.
This converter deliberately accepts only the verified upstream file.
"""

import hashlib
from pathlib import Path
import struct
import sys


def chunks(data):
    offset = 0
    while offset < len(data):
        tag, size = struct.unpack_from('<4sI', data, offset)
        yield tag, data[offset + 8:offset + 8 + size]
        offset += 8 + size + size % 2
    assert offset == len(data)


def chunk(tag, data):
    return struct.pack('<4sI', tag, len(data)) + data + b'\0' * (len(data) % 2)


def records(fmt, data):
    return list(struct.iter_unpack(fmt, data))


def packed(fmt, rows):
    return b''.join(struct.pack(fmt, *row) for row in rows)


def trim(source):
    assert hashlib.sha256(source).hexdigest() == (
        '8757076aecf80abdad1e8f8f6168370399b06f94481796986e6e75ceca09ad21'
    ), 'Expected the unmodified FreePats YDP 2016-08-04 SF2'
    lists = dict((data[:4], data[4:]) for tag, data in chunks(source[12:]))
    pdta = dict(chunks(lists[b'pdta']))
    pcm = dict(chunks(lists[b'sdta']))[b'smpl']
    instruments = records('<20sH', pdta[b'inst'])
    bags = records('<HH', pdta[b'ibag'])
    generators = records('<HH', pdta[b'igen'])
    headers = records('<20sIIIIIBbHH', pdta[b'shdr'])
    assert pdta[b'imod'] == bytes(10)

    # PianoAudioEngine plays at velocity 100. Preserve the original zone's
    # velocity range and generators, including its instrument-level envelope.
    presets = records('<20sHHHIII', pdta[b'phdr'])
    preset_bags = records('<HH', pdta[b'pbag'])
    preset_generators = records('<HH', pdta[b'pgen'])
    assert len(presets) == 2 and pdta[b'pmod'] == bytes(10)
    active_zones = []
    for (start, modulator), (end, _) in zip(preset_bags, preset_bags[1:]):
        assert modulator == 0
        zone = preset_generators[start:end]
        values = dict(zone)
        velocity_range = values[44]
        if velocity_range & 255 <= 100 <= velocity_range >> 8:
            active_zones.append(zone)
    assert len(active_zones) == 1
    selected_instrument = dict(active_zones[0])[41]
    new_preset_generators = [(op, 0 if op == 41 else value)
                             for op, value in active_zones[0]]
    terminal_preset = list(presets[-1])
    terminal_preset[3] = 1
    pdta[b'phdr'] = packed('<20sHHHIII', [presets[0], terminal_preset])
    pdta[b'pbag'] = packed('<HH', [(0, 0), (len(new_preset_generators), 0)])
    pdta[b'pgen'] = packed('<HH', new_preset_generators + [(0, 0)])

    new_instruments, new_bags, new_generators = [], [], []
    used = set()
    for instrument_id, ((name, first), (_, end)) in enumerate(zip(instruments, instruments[1:])):
        if instrument_id != selected_instrument:
            continue
        new_instruments.append((name, len(new_bags)))
        for index in range(first, end):
            start, modulator = bags[index]
            assert modulator == 0
            zone = generators[start:bags[index + 1][0]]
            values = dict(zone)
            if 53 in values:
                key_range = values[43]
                low, high = key_range & 255, key_range >> 8
                if high < 36 or low > 95:
                    continue
                zone = [(op, (max(low, 36) | min(high, 95) << 8) if op == 43 else value)
                        for op, value in zone]
                used.add(values[53])
            new_bags.append((len(new_generators), 0))
            new_generators.extend(zone)
    new_instruments.append((instruments[-1][0], len(new_bags)))
    new_bags.append((len(new_generators), 0))
    new_generators.append((0, 0))

    new_pcm = bytearray()
    new_headers = []
    mapping = {}
    for old_id in sorted(used):
        row = list(headers[old_id])
        assert row[-1] == 1  # This bank has only mono, unlinked samples.
        start, end = row[1:3]
        assert start <= row[3] <= row[4] <= end
        new_start = len(new_pcm) // 2
        sample = pcm[start * 2:end * 2]
        new_pcm.extend(sample)
        new_pcm.extend(bytes(46 * 2))
        for field in range(1, 5):
            row[field] += new_start - start
        assert new_pcm[row[1] * 2:row[2] * 2] == sample
        mapping[old_id] = len(new_headers)
        new_headers.append(row)
    new_headers.append(headers[-1])
    new_generators = [(op, mapping[value] if op == 53 else value)
                      for op, value in new_generators]

    pdta[b'inst'] = packed('<20sH', new_instruments)
    pdta[b'ibag'] = packed('<HH', new_bags)
    pdta[b'igen'] = packed('<HH', new_generators)
    pdta[b'shdr'] = packed('<20sIIIIIBbHH', new_headers)
    body = b'sfbk' + chunk(b'LIST', b'INFO' + lists[b'INFO'])
    body += chunk(b'LIST', b'sdta' + chunk(b'smpl', bytes(new_pcm)))
    body += chunk(b'LIST', b'pdta' + b''.join(chunk(tag, data) for tag, data in pdta.items()))
    result = chunk(b'RIFF', body)
    print(f'Samples: {len(headers) - 1} -> {len(used)}')
    print(f'Size: {len(source) / 2**20:.2f} -> {len(result) / 2**20:.2f} MiB')
    print(f'SHA-256: {hashlib.sha256(result).hexdigest()}')
    return result


if __name__ == '__main__':
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    Path(sys.argv[2]).write_bytes(trim(Path(sys.argv[1]).read_bytes()))
