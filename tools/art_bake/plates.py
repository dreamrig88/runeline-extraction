"""Prepare lossless game plates, full-canvas rig parts and a layered local PS master."""
import hashlib, json, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from psd_tools import PSDImage
from psd_tools.api.layers import PixelLayer

ROOT=Path(__file__).resolve().parents[2]
CHANNELS=dict(r='klein_energy',g='metal_heat',b='gilded_refine')
IDS=['mod_200201_ballista','turret_200201_ballista','fortress_whalebone_v1',
     'mod_200001_furnace','mod_200101_prism']

def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

def write_json(path,data):
    path.write_text(json.dumps(data,indent=2,ensure_ascii=False)+'\n',encoding='utf8',newline='\n')

def folder(a):
    return ROOT/'assets'/('fortress' if a.startswith('fortress') else 'modules')

def open_res(path):
    return ROOT/path.removeprefix('res://')

def save(im,path):
    im.info.clear()
    im.save(path,optimize=True)
    return 'res://'+path.relative_to(ROOT).as_posix()

def plate(out,asset):
    data=json.loads((out/'audit'/(asset+'.json')).read_text())
    size=tuple(data['canvas_size'])
    wall=asset.startswith('fortress')
    turret=asset.startswith('turret')
    arrow=asset.endswith('ballista')
    path=folder(asset)
    path.mkdir(exist_ok=True,parents=True)
    sockets=data['sockets']
    base=path/asset
    rgb=Image.new('RGB',size)
    beauty=Image.new('RGBA',size)
    def raw(label):
        return Image.open(out/'bakes'/(asset+'_'+label+'.png')).convert('RGBA')
    ao=raw('ao').getchannel('R')
    assert ao.getextrema()[1]>36
    shadow=Image.new('RGBA',size,(7,11,26,0))
    occlusion=np.asarray(ao.filter(ImageFilter.GaussianBlur(2.5)),float)/255.
    # Feather the clipped limits of the backing plane, not the model's straight alpha.
    edge=np.minimum(np.arange(size[0]),np.arange(size[0])[::-1])
    fade=np.minimum(1,np.minimum(edge[:,None],edge[None,:])/(22 if wall else 18))
    opacity=184*occlusion**(1.47 if turret or wall else 1.22)
    shadow.putalpha(Image.fromarray(np.rint(opacity*fade).astype('uint8')))
    psd=PSDImage.new('RGBA',size,color=(0,0,0,0))
    PixelLayer.frompil(shadow,psd,name='Contact AO')
    parts=data['parts']
    for layer in parts:
        key=layer['id']
        albedo=raw(key)
        alpha=albedo.getchannel('A')
        mat=raw(key+'_rgb').convert('RGB')
        # PNG stores unassociated colour. Null the outside of the plate including denoiser fringes.
        empty=alpha.point(lambda p: 255 if p==0 else 0)
        mat.paste((0,0,0),(0,0,*size),empty)
        albedo.paste((0,0,0,0),(0,0,*size),empty)
        PixelLayer.frompil(albedo,psd,name=key)
        beauty.alpha_composite(albedo)
        rgb.paste(mat,(0,0),alpha)
        stem=asset+('__'+key if len(parts)>1 else '')
        if len(parts)>1:
            layer['textures']=dict(albedo=save(albedo,path/(stem+'.png')),
                mask=save(Image.composite(mat,Image.new('RGB',size),alpha),path/(stem+'_mask.png')))
    textures=dict(albedo=save(beauty,base.with_suffix('.png')),mask=save(rgb,path/(asset+'_mask.png')),
                  shadow=save(shadow,path/(asset+'_shadow.png')))
    if len(parts)==1:
        parts[0]['textures']={k:textures[k] for k in ('albedo','mask')}
    pivot=sockets['pivot']
    direction=np.array(sockets.get('muzzle',[pivot[0]+1,pivot[1]]))-pivot
    direction=direction/np.linalg.norm(direction)
    rect=[0,0,*size]
    doc=dict(schema_version='visual_asset_v1',asset_id=asset,module_id=0 if wall else int(asset.split('_')[1]),
             variant='turret' if turret else 'default',asset_version='1.0.0',canvas_size=size,
             reference_size=size,trim_rect=rect,atlas_rect=rect,pivot=pivot,facing=direction.round(7).tolist(),
             rotation_limit=[-.46,.46] if arrow else ([-.32,.32] if asset.endswith('prism') else [0,0]),
             recoil_axis=(-direction).round(7).tolist(),sockets=sockets,parts=parts,textures=textures,
             mask_channels=CHANNELS,alpha_mode='straight',color_space='srgb',
             states=['dormant','powered','active']+(['fire'] if arrow else [])+['recover'],
             fps=30,frame_count=1,loop=True,event_frames={},
             path=textures['albedo'][6:],sha256=sha(base.with_suffix('.png')))
    write_json(base.with_suffix('.json'),doc)
    psd.save(out/'source'/(asset+'.psd'))
    check=PSDImage.open(out/'source'/(asset+'.psd'))
    assert [l.name for l in check]==['Contact AO']+[p['id'] for p in parts]
    assert all(l.bbox==(0,0,*size) for l in check)
    print(asset,beauty.getbbox(),ao.getextrema(),len(check),'PSD layers',doc['sha256'])

if __name__=='__main__':
    out=Path(sys.argv[1]).resolve()
    for asset in sys.argv[2:] or IDS:
        plate(out,asset)
