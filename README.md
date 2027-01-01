# cspi-conus

Composite Site Productivity Index (CSPI) for the conterminous United States — analytical chain, pipeline scripts, and outreach materials.

## Citation

If you use any of the CSPI data products or analytical chain, please cite:

Weiskittel, A. R. (in preparation). Beyond site index: mapped biomass growth follows FIA site class more closely than mapped site index, and forest productivity measures do not substitute for one another across North America.

## December 2026 audit

The table behind the earlier plot-level results repeated plots: 114,587 rows held 38,981 unique plot IDs. Those results are retired and were recomputed at 135,272 US Forest Service FIA plots, one row per plot. The earlier claim that the composite recovers FIA site class better than its parts did not hold; biomass growth and site index together do better. The mapped rasters are unchanged. See [`analyses/audit_20261223/`](analyses/audit_20261223/README.md).

## Data releases

| Version | DOI | Contents |
|---|---|---|
| Concept, v1 and v2 | [10.5281/zenodo.20515034](https://doi.org/10.5281/zenodo.20515034) | v1.0.0 and v2.0.0 |
| Concept, v3 | [10.5281/zenodo.20763196](https://doi.org/10.5281/zenodo.20763196) | v3.0.0, v3.1.0 and v3.1.1 |
| v1.0.0 | [10.5281/zenodo.20515035](https://doi.org/10.5281/zenodo.20515035) | SICOND-target v3 and v4 surfaces |
| v2.0.0 | [10.5281/zenodo.20663652](https://doi.org/10.5281/zenodo.20663652) | 1 km ESI v6 surface + MOD17A3HGF NPP at 500 m + documentation |
| **v3.0.0** | **[10.5281/zenodo.20763197](https://doi.org/10.5281/zenodo.20763197)** | **Asym v9 corrective surface at 30 m (forest-masked and unmasked), parent material 30 m CONUS overlay, trained ranger model object, release notes** |
| v3.1.0 | [10.5281/zenodo.20960462](https://doi.org/10.5281/zenodo.20960462) | See the record. The manuscript draft in it carries retired results |
| **v3.1.1** | **[10.5281/zenodo.25566204](https://doi.org/10.5281/zenodo.25566204)** | **Three-component CSPI at 30 m, corrected forest-masked asymptote raster, manuscript draft removed. Use this version** |
| ISP v1.0.0 | [10.5281/zenodo.25636210](https://doi.org/10.5281/zenodo.25636210) | Integrated site productivity index for North America at 30 m. All versions: [10.5281/zenodo.25636209](https://doi.org/10.5281/zenodo.25636209). See [`analyses/open_site_quality_30m/`](analyses/open_site_quality_30m/README.md) |
| Analytical chain v1.0.0 | [10.5281/zenodo.20693106](https://doi.org/10.5281/zenodo.20693106) | Analysis CSVs and supplementary tables. The plot-level comparisons in it are retired |

## v3.0.0 deposit contents

> **Known limits, December 2026.** Asym v9 has values on 34% of forest area and 16% of land area, because it was predicted only where the parent material overlay has a class. Coverage is near zero in New England, New Jersey, Kentucky, Illinois and Indiana. The file labeled forest-masked is not masked: its values match the unmasked file at every one of 17.2 million pixels compared. Version 3.1.1 replaces it with a masked file. See [`v9_coverage_state.csv`](analyses/audit_20261223/results/v9_coverage_state.csv).

- `ASYM_V9_CONUS_30m_fm.tif` (6.7 GB): labeled forest-masked (Hansen tree cover 2000 ≥ 30%) but identical in value to the unmasked file.
- `ASYM_V9_CONUS_30m.tif` (unmasked, 13 GB): for reforestation planning. Non-forest pixels carry model-estimated potential mature carrying capacity given local environmental conditions.
- `parent_material_30m_CONUS_4326.tif`: gSSURGO 10-class overlay (Residuum, Alluvial, Marine, Glacial, Colluvium, Eolian, Other, Organic, Volcanic, Lacustrine).
- `m_asym_v9_v3stack.rds`: trained ranger random forest model, OOB R² = 0.836.
- `NEWS_v3.0.0.md`: release notes.

## Repository structure

| Directory | Contents |
|---|---|
| `analyses/audit_20261223/` | Current plot-level results, scripts and figures |
| `analyses/open_site_quality_30m/` | ISP, a joint height and biomass site productivity index for North America from open plot data: plans, scripts, tests and red team |
| `analyses/` (other folders) | Earlier CSV outputs; plot-level comparisons are retired |
| `figures_v10/` | F1–F13b figures (PNG + PDF) from the retired table |
| `zenodo/` | Zenodo deposit metadata templates |

## License

All data products are CC-BY-4.0. Code is MIT. See `LICENSE`.

## Acknowledgments

This work was supported by the University of Maine Center for Research on Sustainable Forests. Computation was performed on the Ohio Supercomputer Center Cardinal cluster under allocation PUOM0008.
