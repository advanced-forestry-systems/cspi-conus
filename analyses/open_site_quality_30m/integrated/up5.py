import json,shutil,os,glob,csv,zipfile
os.chdir('/fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225')
new=glob.glob('pkg5/ISP_GBI_open_NA_30m_*.tif'); assert len(new)==36,len(new)
sm=lambda f:max(abs(float(x['step'])) for x in csv.DictReader(open(f)) if x['step'] not in('','NA'))
a,b,g=sm('out/seam49_isp.csv'),sm('out/seam49_gbi.csv'),sm('out/seam49_ghi.csv')
s=open('README_isp.md').read(); assert s.count('SEAMLINE')==1
s=s.replace('SEAMLINE',f'Where forest crosses 49° N, 5° strips differ in median by up to {a:.2f} (ISP), {b:.2f} Mg ha⁻¹ yr⁻¹ (GBI), {g:.2f} m yr⁻¹ (GHI) and 0.14 (HREL). Part of this is real and part comes from the change of plot program and soil data.'); open('README.md','w').write(s); print('seams',a,b,g)
D='deposit/'
for f in glob.glob(D+'BGI_open_NA_30m_*.tif'): os.remove(f)   # hard links; originals stay in the package folder
for f in new:
    t=D+os.path.basename(f)
    if os.path.exists(t): os.remove(t)
    os.link(f,t)
for l in ('ISP','GBI'):
    for q in ('','_p05','_p95'): shutil.copy(f'maps1km/{l}{q}_open_NA_1km.tif',D)
c=[D+f'{l}{q}_open_NA_1km.tif' for l in ('HINC','HGI') for q in ('','_p05','_p95')]
if all(map(os.path.exists,c)):
    with zipfile.ZipFile(D+'comparison_layers_1km.zip','w',zipfile.ZIP_STORED) as z:
        for f in c: z.write(f,os.path.basename(f))
    for f in c: os.remove(f)
assert os.path.exists(D+'comparison_layers_1km.zip')
shutil.copy('out/open_site_quality_maps_isp.png',D+'00_open_site_quality_maps.png'); shutil.copy('README.md',D+'README.md')
m=json.load(open('zenodo_metadata.json')); d=m['metadata']; d['title']='Site productivity of North American forest at 30 m from open plot data: the ISP index with height and biomass increment layers'
d['description']='<p>30 m maps of forest site productivity for the lower 48 United States and Canada south of 69 degrees N, made from open plot data only. ISP (integrated site productivity) is one growth rate index from height and biomass growth together (1 = median plot). It comes from an age-free generalized algebraic difference equation with one site value per plot, and the effects of species, planting and young stands are removed before mapping. GHI (height increment at 17.3 m) and GBI (biomass increment at 100 Mg ha<sup>-1</sup>) come from the same equation fitted to height and to biomass alone. HREL is height increment relative to the average for the species present. BGI, HINC and HGI are earlier layers, at 1 km for comparison. 1 km versions carry 90% intervals, an area of applicability flag and a plot support flag.</p><p>On held-out 2 degree cells ISP explains 0.40 (Canada) and 0.66 (US) of the variance in plot site values (log scale). With dominant species already in the growth model it lowered the squared error of US biomass growth by 12.5% (95% interval 9.8 to 15.7%) and of US height growth by 9.4% (6.6 to 12.7%). When species is unknown, GHI and GBI predict growth better than ISP.</p><p>One map serves scales from 10 km up. It does not separate single plots or stands, and in 30 of 49 states and provinces, Maine and New Brunswick among them, it gives the regional level only. Add local growth data for stand use. Alberta to Ontario has no remeasured plots in this build. See README.md.</p><p>Plots: US Forest Service FIA at public coordinates and the MAGPlot open package v1.2 (National Forest Inventory of Canada). Contains information licensed under the Open Government Licence - Canada.</p>'
json.dump(m,open('zenodo_metadata.json','w'),ensure_ascii=False)
def cp(fs,t):
    os.makedirs(t,exist_ok=True)
    for f in fs:
        if os.path.exists(f): shutil.copy(f,t)
C='pkgcode/integrated/'; shutil.rmtree(C,ignore_errors=True)
cp('b1.R b2.R b3.R b4.R k3.R h4d.R h4d.slurm h6d.R h7d.sh j1.R j2.R w3.R m1.R mkg2.py mkg3.py s0.R s2m.R s2a.R s2b.R s2c.R c3.R k4.R h4e.R h4e.slurm h6e.R h7e.sh sf/PLAN_VB.md sf/PLAN_VB2.md sf/PLAN_JOINT.md sf/PLAN_RED.md'.split(),C)
for t in ('ra_age','ra_fine','ra_audit','ra_bench'): cp([f for f in glob.glob(f'sf/{t}/*') if f.endswith(('.R','.c','.md'))],C+t)
shutil.rmtree('z/code',ignore_errors=True); shutil.copytree('pkgcode','z/code'); cp(glob.glob('out/*.csv'),'z/tables')
T='z/tables/tests/integrated/'; shutil.rmtree(T,ignore_errors=True); cp(glob.glob('sf/vb*_growth.csv')+glob.glob('sf/vb_height.csv')+glob.glob('sf/j_*.csv')+glob.glob('sf/jw_*.csv')+glob.glob('sf/fin*.csv')+glob.glob('sf/c3_*.csv')+glob.glob('rt/isp_*.csv')+glob.glob('rt/gbi_*.csv'),T)
for t in ('ra_age','ra_fine','ra_audit','ra_bench'):
    for f in glob.glob(f'sf/{t}/*.csv'):
        n=os.path.basename(f)
        if n.startswith('test_') or '_BX' in n or os.path.getsize(f)>300000: continue
        h=open(f).readline().lower(); 
        if any(k in h.replace('"','').strip().split(',') for k in ('site','sid','lat','lon','cn_plot','plt_cn','id')): print('left out',f); continue
        cp([f],T+t)
for root,_,fs in os.walk('z/tables'):
    for n in fs:
        h=open(os.path.join(root,n)).readline().lower().replace('"','').strip().split(',')
        assert not set(h)&{'lat','lon','plt_cn','site','sid'},(n,h)
for f in ('tables.zip','code.zip'):
    if os.path.exists(D+f): os.remove(D+f)
k=len(os.listdir(D)); print('UP5_OK files',k,'GB',sum(os.path.getsize(D+f) for f in os.listdir(D))/1e9); assert k+2<=99 and sum(os.path.getsize(D+f) for f in os.listdir(D))<49e9
