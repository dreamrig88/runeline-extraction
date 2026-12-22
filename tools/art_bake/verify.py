"""Offline, no Godot import and no manifest writes. Check the pack against the frozen example."""
import json, sys
from pathlib import Path
import numpy as np
from PIL import Image
from psd_tools import PSDImage
from plates import ROOT, CHANNELS, IDS, folder, open_res, sha, write_json

def validate(out,asset):
    doc=json.loads((folder(asset)/(asset+'.json')).read_text())
    example=json.loads((ROOT/'docs/contracts/visual_asset_v1.md').read_text(encoding='utf8').split('```json')[1].split('```')[0])
    assert doc.keys()==example.keys() and doc['schema_version']=='visual_asset_v1'
    wall=asset.startswith('fortress')
    assert doc['asset_id']==asset and doc['module_id']==(0 if wall else int(asset.split('_')[1]))
    assert doc['variant']==('turret' if asset.startswith('turret') else 'default')
    size=1024 if wall else 512
    assert doc['canvas_size']==doc['reference_size']==[size]*2
    assert doc['trim_rect']==doc['atlas_rect']==[0,0,size,size]
    assert doc['alpha_mode']=='straight' and doc['color_space']=='srgb' and doc['mask_channels']==CHANNELS
    assert set(doc['states'])<=set(example['states']) and doc['frame_count']==1 and not doc['event_frames']
    assert doc['textures']['albedo']=='res://'+doc['path'] and sha(ROOT/doc['path'])==doc['sha256']
    assert doc['textures'].keys()==example['textures'].keys()
    assert doc['pivot']==doc['sockets']['pivot']
    assert np.allclose(doc['facing'],-np.array(doc['recoil_axis']))
    assert np.isclose(np.linalg.norm(doc['facing']),1)
    src=json.loads((out/'audit'/(asset+'.json')).read_text())
    assert src['sockets']==doc['sockets'] and 'OPTIX'==src['cycles'][0][1]
    assert (out/'source'/(asset+'.blend')).stat().st_size>10000
    psd=PSDImage.open(out/'source'/(asset+'.psd'))
    assert [l.name for l in psd]==['Contact AO']+[p['id'] for p in doc['parts']]
    coords=doc['sockets']
    for key,(x,y) in coords.items():
        assert 0<x<size and 0<y<size,(key,x,y)
    if asset.endswith('ballista'):
        assert len({tuple(coords[k]) for k in ('pivot','mount','muzzle')})==3
        diff=np.subtract(coords['muzzle'],coords['pivot'])
        assert diff[0]>220 and np.allclose(diff/np.linalg.norm(diff),doc['facing'])
        if asset.startswith('turret'):
            assert abs(diff[1])<.1
    if wall:
        assert 'exhaust_valve' in coords
        for i,ratio in enumerate((.33,.56,.79)):
            x,y=coords[f'mount_{i}']
            assert abs(y-size*ratio)<2 and abs(x-222)<4,(x,y)
    def load(paths,kind):
        p=open_res(paths[kind])
        assert p.parent==folder(asset)
        with Image.open(p) as tex:
            assert tex.format=='PNG' and tex.size==(size,size)
            assert tex.mode==('RGB' if kind=='mask' else 'RGBA') and not tex.info.get('icc_profile')
            return tex.copy()
    beauty=load(doc['textures'],'albedo')
    alpha=np.asarray(beauty)[:,:,3]
    box=beauty.getbbox()
    occupancy=max(box[2]-box[0],box[3]-box[1])/size
    if asset.startswith('mod'):
        assert .72<=occupancy<=.78
        assert 32<=src['camera']['pitch']<=38 and 15<=src['camera']['yaw']<=20
    assert min(box[0],box[1],size-box[2],size-box[3])>=1,box
    mask=np.asarray(load(doc['textures'],'mask'))
    areas=(mask>128).sum(axis=(0,1))
    assert np.all(areas>32) and mask[alpha==0].max()==0
    assert np.all(mask.sum(axis=2)<=260)
    # Material ID R should illuminate the blue glass, G must follow the moving hardware.
    on=np.asarray(beauty)[mask[:,:,0]>205,:3].astype(float)
    assert (on[:,2]-on[:,0]).mean()>38
    shade=np.asarray(load(doc['textures'],'shadow'))[:,:,3]
    assert ((alpha<80)&(shade>8)).sum()>75
    assert shade.max()>48 and shade.min()==0
    assert not (shade[[0,-1],:].any() or shade[:,[0,-1]].any())
    stack=Image.new('RGBA',beauty.size)
    channels=np.zeros(mask.shape,dtype=float)
    seen=set()
    for i,part in enumerate(doc['parts']):
        assert part['z_index']==i and part['id'] not in seen and (part['parent'] in seen or i==0)
        seen.add(part['id'])
        piece=load(part['textures'],'albedo')
        mat=np.asarray(load(part['textures'],'mask'))
        a=np.asarray(piece)[:,:,3]
        assert (a>127).sum()>140 and (mat>128).any()
        assert not mat[a==0].any()
        assert mat.sum(axis=2).max()<=256
        if part['id'] in ('core','crystal'):
            # More than 90% of cut surfaces should be energy, never a captured beauty pixel.
            assert (mat[:,:,0][a>244]>224).mean()>.90
            assert not mat[:,:,1].any()
        stack.alpha_composite(piece)
        channels=channels*(1.-a[...,None]/255.)+mat
        layer_img=psd[i+1].topil().convert('RGBA')
        assert np.array_equal(np.array(layer_img),np.array(piece)),part['id']
    assert np.array_equal(np.asarray(beauty),np.asarray(stack))
    assert np.abs(mask-channels).max()<=len(seen)+1
    if asset.endswith('furnace'):
        assert seen=={'base','core','ring_1','ring_2','ring_3'}
    elif asset.endswith('prism'): assert seen=={'base','crystal'}
    elif not wall: assert seen=={'base','bow'}
    result=dict(bbox=box,occupancy=occupancy,RGB_pixels=areas.tolist(),part_count=len(seen),
                exposed_shadow_px=int(((alpha<80)&(shade>8)).sum()),sha256=doc['sha256'])
    print('PASS',asset,result)
    return result

if __name__=='__main__':
    out=Path(sys.argv[1]).resolve()
    for entry in json.loads((ROOT/'assets/ASSET_MANIFEST.json').read_text(encoding='utf8'))['protected_bespoke_assets']:
        assert sha(ROOT/entry['path'])==entry['sha256']
    report={a:validate(out,a) for a in sys.argv[2:] or IDS}
    write_json(out/'audit'/'checked.json',report)
