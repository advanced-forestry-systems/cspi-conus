module load gcc/12.3.0 2>/dev/null; module load gdal/3.7.3 geos/3.12.0 proj/9.2.1 2>/dev/null; module load R/4.4.0
export CURL_CA_BUNDLE=/etc/pki/tls/certs/ca-bundle.crt GDAL_HTTP_MAX_RETRY=8 GDAL_HTTP_RETRY_DELAY=5 GDAL_DISABLE_READDIR_ON_OPEN=EMPTY_DIR CPL_VSIL_CURL_ALLOWED_EXTENSIONS=.vrt,.tif
cd /fs/scratch/PUOM0008/crsfaaron/na_site_open30_20261225/wall
