#!/usr/bin/env python3
"""Verify legacy variant cell, transform, and alpha silhouette; never certifies native fit."""
import argparse
import json
import hashlib
from pathlib import Path
from PIL import Image, ImageChops


def check(candidate, lock_dir):
    lock_file = lock_dir / 'gear_lock.json'
    lock = json.loads(lock_file.read_text())
    reg = json.loads((candidate / 'registration.json').read_text())
    meta = json.loads((candidate / 'handoff.json').read_text())
    family = meta['family_id']
    expected = {'sword': ['sword'], 'bow': ['bow'], 'gloves': ['glove_r', 'glove_l']}[family]
    parts = {p['part_id']: p for p in reg['parts'] if p['role'] == 'gear'}
    if set(parts) != set(expected):
        raise ValueError('wrong gear part set')
    out = []
    def require(ok, msg):
        if not ok:
            raise ValueError(msg)
    for name in expected:
        p, spec = parts[name], lock['items'][name]
        require(p['size'] == spec['rect'][2:] and p['pivot_px'] == spec['grip'] and p['rotation_deg'] == spec['rotation'] and p['scale'] == spec['scale'], name + ': registration mismatch')
        require(p['mount_id'] == ('off_hand' if name == 'glove_l' else 'main_hand') and p['mirror_policy'] == 'rig_once', name + ': mount/mirror mismatch')
        ref = lock_dir / 'templates' / (name + '.png')
        with Image.open(ref) as r, Image.open(candidate / p['file']) as s:
            require(s.mode == 'RGBA' and s.size == r.size == tuple(p['size']), name + ': cell mismatch')
            threshold = lock['criteria']['alpha_silhouette_threshold']
            a, b = [im.convert('RGBA').getchannel('A').point(lambda v: 255 if v >= threshold else 0, mode='1') for im in (r,s)]
            require(a.getbbox() is not None and b.getbbox() is not None, name + ': empty silhouette')
            delta = max(abs(x-y) for x,y in zip(a.getbbox(),b.getbbox()))
            union = ImageChops.logical_or(a,b).histogram()[-1]
            iou = ImageChops.logical_and(a,b).histogram()[-1] / union
            require(delta <= lock['criteria']['max_bbox_delta_px'] and iou >= lock['criteria']['min_alpha_iou'], name + ': alpha silhouette mismatch')
            if name == 'bow':
                require(not b.crop(tuple(lock['bow_blank_string_corridor'])).getbbox(), 'bow: string corridor not blank')
            out.append({'part':name,'iou':iou,'bbox_delta':delta,'template_sha256':hashlib.sha256(ref.read_bytes()).hexdigest()})
    return {'legacy_offline':'PASS','native_fit':'NOT_RUN','lock_sha256':hashlib.sha256(lock_file.read_bytes()).hexdigest(),'parts':out}

if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('candidate', type=Path)
    parser.add_argument('lock_dir', type=Path)
    args=parser.parse_args()
    try:
        print(json.dumps(check(args.candidate,args.lock_dir)))
    except (ValueError, KeyError, OSError, TypeError) as exc:
        parser.exit(1, f'FAIL: {exc}\n')
