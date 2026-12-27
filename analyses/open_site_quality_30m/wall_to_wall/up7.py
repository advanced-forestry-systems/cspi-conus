# assemble the wall-to-wall deposit: fill README tokens, metadata, tables, code; then zen7.sh uploads to the unpublished draft
import json,shutil,os,glob,csv,zipfile,datetime
os.chdir('/fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225'); D='deposit/'
R=list(csv.DictReader(open('rt/isp_wall_summary.csv'))); f=lambda x:float(x)
tab='\n'.join(f"| {r['reg']} | {f(r['Mkm2']):.2f} | {100*f(r['inside']):.0f}% | {100*f(r['plots_in_cell']):.0f}% | {100*f(r['none']):.0f}% |" for r in sorted(R,key=lambda r:['Lower 48','Canada','Alaska','Mexico'].index(r['reg']) if r['reg'] in('Lower 48','Canada','Alaska','Mexico') else 9))
S=[r for r in csv.DictReader(open('rt/isp_wall_seams.csv')) if r['step'] not in('','NA')]; st=lambda l:max(abs(f(r['step'])) for r in S if r['line'].startswith(l))
seam=f"Where the map crosses 49° N, 5° strips differ in median ISP by up to {st('49'):.2f}. Part of this is real and part comes from the change of elevation and soil data."
s=open('README_wall.md').read(); extra=open('MEXICO_NOTE.txt').read().strip() if os.path.exists('MEXICO_NOTE.txt') else ''
for a,b in (('@DATE@',datetime.date.today().strftime('%-d %B %Y')),('@REGTAB@',tab),('@SEAM@',seam),('@GHIRES@','1 km')): assert a in s,a; s=s.replace(a,b)
if extra: s=s.replace("- **Mexico has no plots at all.**",'- **Mexico has no plots at all.** '+extra)
assert '@' not in s; open('README.md','w').write(s)
for x in os.listdir(D): os.remove(D+x)   # copies and hard links only; sources stay in pkg*/ and maps*/
for x in glob.glob('pkg6/*_open_NA_30m_*.tif'): os.link(x,D+os.path.basename(x))
for x in glob.glob('maps1km_wall/*.tif'): shutil.copy(x,D)
shutil.copy('out/open_site_quality_maps_wall.png',D+'00_open_site_quality_maps.png'); shutil.copy('README.md',D+'README.md')
m=json.load(open('zenodo_metadata.json')); d=m['metadata']; d['title']='Site productivity of North America at 30 m from open plot data: the ISP index, wall to wall, with forest height and biomass increment layers'
d['description']="""<p>30 m map of site productivity for all land in the lower 48 United States, Alaska, Canada and Mexico, forest or not, made from open plot data only (133,381 plots). ISP (integrated site productivity) is one growth rate index from height and biomass growth together (1 = median plot). It comes from an age-free generalized algebraic difference equation with one site value per plot, and the effects of species, planting and young stands are removed before mapping. GBI (biomass increment at 100 Mg ha<sup>-1</sup>, 30 m) and GHI (height increment, 1 km) cover forest in the US and Canada, and HREL (height increment relative to species, 1 km) the same without Alaska. The 1 km versions carry 90% limits. ISP also has an area of applicability, a plot support layer and a flag for land too cold for trees.</p><p>On held-out 2 degree cells ISP explains 0.38 (95% interval 0.27 to 0.48, Canada) and 0.65 (0.59 to 0.70, lower 48) of the variance in plot site values (log scale), and none in Alaska. Over 32 alternative tests the lower 48 value ranged from 0.56 to 0.67, and with whole Canadian provinces left out it was 0.02. Much of the skill is the contrast between regions; within a state or 2 degree cell the map separates sites poorly. With dominant species already in the growth model an earlier build lowered the squared error of US biomass growth by 12.5% (9.8 to 15.7%) and of US height growth by 9.4% (6.6 to 12.7%). When species is unknown, GHI and GBI predict growth better than ISP.</p><p>On land without forest ISP is the growth expected of forest at that climate, soil and terrain; no plot tests it there directly. Where there are no plots (Mexico, much of northern and central Canada, interior Alaska) values are extrapolated: regions left out whole were predicted at 0.6 to 1.4 times observed. Mexico is too low. Add local growth data for stand use. See README.md for limits, sources and required attributions.</p><p>Plots: US Forest Service FIA at public coordinates and the MAGPlot open package v1.2. Contains information licensed under the Open Government Licence - Canada. Contains modified Copernicus data; the organisations in charge of the Copernicus programme by law or by delegation do not incur any liability for any use of the Copernicus WorldDEM-30. ESA WorldCover, SoilGrids 2.0 (ISRIC) and Hansen Global Forest Change are used under CC BY 4.0.</p>"""
d['publication_date']=datetime.date.today().isoformat(); json.dump(m,open('zenodo_metadata.json','w'),ensure_ascii=False)
def cp(fs,t):
    os.makedirs(t,exist_ok=True)
    for x in fs:
        if os.path.exists(x): shutil.copy(x,t)
C='pkgcode/wall_to_wall/'; shutil.rmtree(C,ignore_errors=True); cp('x1.R x2.R x3.R k5.R k6.R k7.R cold.R fixm.R tcchk.R ver.R w_c1.R h6v.R h6g.R fig7.R h7g.sh up7.py sf/PLAN_EXT.md sf/PLAN_RT3.md'.split(),C); cp(glob.glob('wall/*.R')+glob.glob('wall/*.sh')+glob.glob('wall/*.slurm')+['wall/STATUS.md'],C+'stack')
cp(glob.glob('rt3/stress/*.R')+glob.glob('rt3/extrap/*.R')+['rt3/extrap/npp.py'],C+'red_team'); shutil.copy('RUN_ORDER.md','pkgcode/RUN_ORDER.md'); shutil.rmtree('z/code',ignore_errors=True); shutil.copytree('pkgcode','z/code'); cp(glob.glob('out/*.csv'),'z/tables')
T='z/tables/tests/integrated/'; cp(glob.glob('rt/isp_*.csv')+['sf/ext_test.csv','sf/plot_funnel.csv','rt/forest_layers_summary.csv','sf/j_repeat.csv','sf/ver_blocks.csv','rt/gbi_ghi_refit_skill.csv','rt/gbi_ghi_refit_test.csv'],T); cp([x for x in glob.glob('rt3/stress/*.csv')+glob.glob('rt3/extrap/*.csv') if os.path.getsize(x)<300000],T+'red_team')
for q in ('final','final01','final_bench'): cp([x for x in glob.glob(f'sf/{q}/*.csv') if os.path.getsize(x)<300000],T+q)
for root,_,fs in os.walk('z/tables'):
    for n in fs:
        if n.endswith('.csv'):
            h=open(os.path.join(root,n)).readline().lower().replace('"','').strip().split(',')
            if 'sites' not in h and set(h)&{'lat','lon','plt_cn','site','sid'}: raise SystemExit(('plot keys in table',n,h))
# summaries of maps that were later remade are dropped; tables of layers not released are set apart
import re as _re
E='z/tables/tests/earlier_layers/'; os.makedirs(E,exist_ok=True)
for n in os.listdir('z/tables'):
    if n.startswith(('map_summary','seam49')): os.remove('z/tables/'+n)
    elif _re.search(r'BGI|HGI|HINC|^coverage|^skill|^growth_|^fine_data',n): shutil.move('z/tables/'+n,E+n)
for z in ('tables','code'):
    with zipfile.ZipFile(f'{D}{z}.zip','w',zipfile.ZIP_DEFLATED) as o:
        for root,_,fs in os.walk('z/'+z):
            for n in fs: p=os.path.join(root,n); o.write(p,os.path.relpath(p,'z'))
k=os.listdir(D); g=sum(os.path.getsize(D+x) for x in k)/1e9; print('UP7_OK files',len(k),'GB',round(g,1)); assert len(k)+1<=99 and g<49
