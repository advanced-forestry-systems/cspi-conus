> **On hold, December 2026.** Numbers here comparing the productivity measures with each other or with FIA site class come from a joined table that repeated plots, and are retired. Do not circulate or cite them. Current values are in [`analyses/audit_20261223/`](../analyses/audit_20261223/README.md).

# Social media posts — CSPI v2.0.0 release

*Revised 14 June 2026 after v0.10b correction: SICOND orthogonality claim was a base-age Simpson paradox; SITECLCD finding is the robust headline.*

## LinkedIn variant A (long-form, technical audience: forest biometricians, growth-and-yield modelers, federal agency staff)

For nearly a century, U.S. foresters have used site index as the standard way to rank stand productivity. New CRSF research across 66,000 plus FIA plots covering the conterminous United States: a random forest predicting the Forest Service's own seven-class site productivity classification (SITECLCD) from biomass growth increment alone reaches OOB R squared of 0.808; the same model from site index alone reaches only 0.751. A six percentage point gap.

We computed four productivity measures at each plot: a unified-target site index, biomass growth increment, asymptotic biomass, and MODIS net primary production. Mean site index is essentially flat across the FIA's seven productivity classes (30.6 to 29.6 meters). Mean biomass growth drops from 2.11 to 0.92 megagrams per hectare per year across the same classes, a factor of 2.3.

The relationships among the four measures depend on stand age, on species, and on ecological regime. The ESI to BGI correlation flips sign at 120 years (negative 0.57 in middle-age stands to positive 0.33 in old growth); species-level range from 0.028 in yellow-poplar to 0.492 in Douglas-fir. A national productivity ranking using a single measure absorbs all this structure into the response variable.

CSPI v2 ships at 30 meters across CONUS as a 3-component composite plus the four component layers as standalone citable products. Concept DOI: 10.5281/zenodo.20515034. Manuscript prepared for Forest Ecology and Management. Pipeline at github.com/holoros/fvs-conus. Funded by USDA NIFA McIntire-Stennis.

#Forestry #ForestInventory #SiteProductivity #FIA #SiteIndex #Biometrics

---

## LinkedIn variant B (medium length, broader research audience)

Forest site productivity is multi-dimensional. New CRSF analysis at 66,000 plus FIA plots: site index, biomass growth, asymptotic biomass, and net primary production carry overlapping but partially independent information. No measure can be substituted for any other without loss.

The cleanest empirical demonstration: a random forest predicting FIA's own seven-class site productivity classification reaches R squared of 0.808 from biomass growth alone, only 0.751 from site index alone. The Forest Service's classification has been quietly tracking biomass growth for decades.

Practical implication: choose your productivity measure by application. Height-growth-and-yield work uses site index; carbon stock projections use biomass growth; long-run carbon accounting uses asymptotic biomass; land surface modeling uses NPP. The CSPI v2 composite ranks general site quality without committing to one dimension.

Open data: Zenodo concept DOI 10.5281/zenodo.20515034.

#Forestry #ResearchData #CarbonAccounting #Geospatial

---

## LinkedIn variant C (short, attention grabber)

The Forest Service's seven-class site productivity classification, used in American forestry since the 1950s, has been tracking biomass growth more closely than site index all along.

Across 66,000 plus FIA plots: random forest predicting the classification, BGI alone R squared 0.808; ESI alone 0.751.

CSPI v2 ships as a 3-component composite plus four standalone layers at 30 meters across CONUS. Pick the dimension your work actually needs.

Open data + paper draft: DOI 10.5281/zenodo.20515034.

#Forestry #SiteIndex #FIA

---

## X (Twitter) variant A (single post)

NEW: The Forest Service's seven-class site productivity classification has been tracking biomass growth more closely than site index. Random forest at 66,000 plus FIA plots: BGI alone R squared 0.808; ESI alone 0.751. CSPI v2 open data: DOI 10.5281/zenodo.20515034

## X variant B (thread)

1/ Site index has anchored U.S. growth-and-yield modeling for a century. New analysis at 66,000 plus FIA plots: the Forest Service's own seven-class productivity classification tracks biomass growth more closely than site index.

2/ Random forest predicts FIA's SITECLCD classification from biomass growth alone at OOB R squared = 0.808; from site index alone only R squared = 0.751. A six percentage point gap. NPP alone reaches only R squared = 0.133.

3/ Mean site index is essentially flat across the seven classes (30.6 to 29.6 meters). Mean biomass growth drops from 2.11 to 0.92 megagrams per hectare per year, a factor of 2.3.

4/ The relationships depend on stand age. ESI to BGI correlation is negative 0.57 in middle-age stands but positive 0.33 in old growth, a 0.9 r unit sign flip at 120 years.

5/ And on species. Yellow-poplar ESI to BGI = 0.028. Douglas-fir ESI to BGI = 0.492. Loblolly pine ESI to BGI = 0.145.

6/ Open data: CSPI v2 ships at 30 meters across CONUS as a 3-component composite plus four standalone citable layers (ESI, BGI, Asym, NPP). Zenodo concept DOI 10.5281/zenodo.20515034. Manuscript prepared for Forest Ecology and Management. Funded by USDA NIFA McIntire-Stennis.

---

## Hashtags and tagging cheatsheet

LinkedIn: #Forestry #ForestInventory #SiteProductivity #FIA #SiteIndex #Biometrics #ResearchData #CarbonAccounting #Geospatial #ResearchOpenAccess

Twitter/X: shorter, lower density. Use #Forestry and #FIA reliably; #SiteIndex and #FVS less commonly.

Tag for visibility:
- @umaine (UMaine main account)
- @umaine_crsf (CRSF account if active)
- @USDA_FS (Forest Service main)
- @forestservice_FIA (if active)

Tag selectively. Tagging Forest Service accounts on a post about their classification system needs careful framing. The framing in the LinkedIn long-form post (this is a clarification, not a criticism) is the right register.

---

*Coordinate posting with UMaine Communications. Suggested cadence: LinkedIn variant B (medium) Monday morning; X variant B thread Tuesday afternoon; LinkedIn variant A (technical) Wednesday morning to catch federal-agency reading rhythms. Hold LinkedIn variant C and X variant A for retargeting after the manuscript posts to FEM as preprint or in-press.*
