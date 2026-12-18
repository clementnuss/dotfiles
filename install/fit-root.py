#!/usr/bin/env python3
"""Print CONFIG with its partitions laid out on DEVICE.

archinstall 4.5 has no "rest of the disk" size: it wants absolute, 1 MiB-aligned
lengths ending before the backup GPT header (last MiB). The partition with
size 0 gets whatever the others leave; starts are recomputed in order.
Usage: fit-root.py fw13.json [/dev/nvme0n1] > fw13-fit.json
"""
import json
import sys
from pathlib import Path

MiB = 1024**2
UNIT = {'MiB': 1, 'GiB': 1024, 'TiB': 1024**2}
cfg = json.load(open(sys.argv[1]))
dev_mod = cfg['disk_config']['device_modifications'][0]
dev = Path(sys.argv[2] if len(sys.argv) > 2 else dev_mod['device'])
name = dev.resolve().name
total = int(Path(f'/sys/block/{name}/size').read_text()) * 512 // MiB  # sysfs size is always in 512 B units
sector = {'unit': 'B', 'value': int(Path(f'/sys/block/{name}/queue/logical_block_size').read_text())}

parts = dev_mod['partitions']
sizes = [p['size']['value'] * UNIT[p['size']['unit']] for p in parts]
fill = sizes.index(0)
first = parts[0]['start']['value'] * UNIT[parts[0]['start']['unit']]
sizes[fill] = total - 1 - first - sum(sizes)
assert sizes[fill] > 0, f'{dev} is too small ({total} MiB)'

start = first
for p, size in zip(parts, sizes):
    p['start'] = {'sector_size': sector, 'unit': 'MiB', 'value': start}
    p['size'] = {'sector_size': sector, 'unit': 'MiB', 'value': size}
    print(f'{p["mountpoint"] or p["fs_type"]}: start {start} MiB, size {size} MiB', file=sys.stderr)
    start += size
print(f'{dev}: {total} MiB, {sector["value"]} B sectors, last partition ends {start} MiB', file=sys.stderr)
json.dump(cfg, sys.stdout, indent=2)
