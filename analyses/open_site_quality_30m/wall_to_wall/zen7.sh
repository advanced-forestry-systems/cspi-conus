#!/bin/bash
#SBATCH -A PUOM0008
#SBATCH -J zen7
#SBATCH -N 1 -n 2
#SBATCH --mem=9G
#SBATCH -t 18:00:00
#SBATCH -o logs/%x_%j.log
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225; if [ "$1" != only ]; then python3 up7.py || exit 1; (cd deposit && sha256sum $(ls | grep -v SHA256) > ../SUMS.new && mv ../SUMS.new SHA256SUMS.txt); fi
python3 - <<'P' || exit 1
import json,os,urllib.request
t=open(os.path.expanduser('~/.zenodo_token')).read().strip(); A='https://zenodo.org/api/deposit/depositions'; s=json.load(open('zen_state.json')); assert s['id']==25636210
def q(u,m='GET'):
    r=urllib.request.Request(u,method=m,headers={'Authorization':'Bearer '+t}); b=urllib.request.urlopen(r,timeout=120).read(); return json.loads(b) if b else {}
d=q(f"{A}/{s['id']}"); assert not d['submitted'] and d['state']!='done'; loc=set(os.listdir('deposit')); n=0
for f in d['files']:
    if f['filename'] not in loc: q(f"{A}/{s['id']}/files/{f['id']}",'DELETE'); n+=1
print('superseded files removed from the unpublished draft',n)
P
for i in 1 2 3; do python3 -u zen.py && break; sleep 60; done
