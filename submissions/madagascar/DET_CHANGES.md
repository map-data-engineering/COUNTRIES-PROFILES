# Madagascar profile: changes made by the Data Engineering Team

Submission: `madagascar-det-submission_v1.zip` (prepared by Sylviane Miharisoa, 2026-12-01).
Edited: 2026-12-10, on branch `madagascar-profile`. The original zip is unchanged in `submissions/`.

Items marked **CHECK** need the researcher's confirmation before the page goes live.

## 1. Survey data (Section 6b, Table 3)

- **Problem.** The submission had 5 StatCompiler exports, all broken down by region. The generator takes one export of national totals, so Table 3 could not be built.
- **Export kept.** `STATcompilerExport20261123_7217.xlsx` holds the most indicators (7). The other 4 are subsets of it and were moved to `superseded_statcompiler/`, unedited.
- **Reader change.** `R/statcompiler.R` now reads a regional export by using only its national "Total" rows. The raw file is still only read, never edited. Mozambique's Table 3 was checked and is byte-identical before and after the change.
- **Missing indicators.** Under-five mortality, SP 3+ doses and the three fever case-management indicators were not in the export.
  - They were downloaded from the official DHS Program API (the same database as StatCompiler).
  - The download is saved unedited as `dhs_api_madagascar_20261210.csv`, from this query: `https://api.dhsprogram.com/rest/dhs/data?countryIds=MD&indicatorIds=<18 indicators in config/display_survey.csv + ML_IPTP_W_2SP>&breakdown=national&perpage=5000&f=csv`
  - Where the export and the API both have a value, the export's value is used.
  - **Check of the API against the export:** all 29 cells that appear in both match exactly.
- **Result.** Table 3 shows all 10 standard indicators for the 5 most recent rounds (2008-09 DHS to 2021 DHS). Both sources are cited under the table.
- **Code changes.** `R/statcompiler.R` gained `read_dhs_api()` and `read_survey_sources()`. `step3_generate_qmd.R` now picks up any `dhs_api_*.csv` in the submission folder.

## 2. Profile text (`profile_madagascar.md`)

| Section | Change | Why |
|---|---|---|
| 1 | `r epi("Population_total")` and `r epi("Population_high_transmission")` replaced with 30.8 million and 26.4 million | No `epi()` helper exists, so the code showed on the page as text. Values are from the WHO 2025 country profile (her own source). |
| 1 | "*P. falciparum* predominates" → "accounts for all reported cases" | WHO 2025 reports 100% (mixed infections included). |
| 1 | "(WMR, 2025)" → "(WHO, 2025)" | One citation form, matching the reference list. |
| 1 | "Ramboarina et al., 2025" → "2026" (2 places) | The reference list and Section 4 give 2026 (Am J Trop Med Hyg vol. 114). |
| 1 | "(Howes et al., 2016; World Bank, 2014)" → "(Howes et al., 2016; PNLP, 2023)" | No World Bank 2014 document supporting the sentence could be found, and it is not in the reference list. The 2014 Public Expenditure Review does not discuss seasonality. Howes 2016 supports the coastal pattern; the "six months on the west coast" statement matches what Section 9 cites to PNLP 2023. **CHECK:** if a World Bank source was meant, send the full reference. |
| 2 | Added caption "**Table 1:** Statistical summary of Madagascar." | Same as Mozambique; turns on table numbering. |
| 4 | Removed two stray backticks | They turned a sentence into code text. |
| 4 | Incidence "36.7 to 82 (Ramboarina et al., 2026)" → "36.9 to 81.3 (PNLP, 2023)" | The strategic plan, p.19, is the primary source and the epi table's DHIS2 rows hold these values. Ramboarina is an editorial quoting the same data. |
| 6a | Added caption "**Table 2:** … 2021." | Table numbering. |
| 6b | "two or more doses reaching 31.0% … against 22.0%" → "three or more doses of SP reaching 31.0% … against 10.6%" | 31.0% is the 3+ dose figure; the 2+ dose figures are 41.2% (2021) and 23.0% (2016). The text now matches Table 3. **CHECK:** if 2+ doses was the point, use 41.2% and 23.0% instead. |
| 6b | Added caption "**Table 3:** …" | Table numbering. |
| 7 | "**Community health workers (optional):**" → heading "### Community health workers (CHWs)" | The template's "(optional)" was left in; the heading matches Mozambique. |
| 9 | Text and figure caption now mention the fifth class, the highland fringes (*marges*) | The researcher's map shows 5 classes while the text said 4. |
| 10 | Typed Table 9a replaced by `<!-- DET-TABLE -->` markers for Table 4 (vector summary) and Table 5 (susceptibility), under "### Vector and parasite species" | Same structure as Mozambique; the tables are built from the epi table. |
| 10 | Typed Table 9b (resistance mechanisms) removed; its key *An. funestus* finding is kept as one sentence | Table 9b is no longer part of the template. The *An. gambiae* findings (no kdr, PBO restores susceptibility) were already in the text. |
| 11 | "Kolodziej" → "Kołodziej" | Matches the in-text citation. |
| 11 | Added Rice et al. (2016), https://doi.org/10.1186/s12936-016-1644-4 | Cited in Section 1, missing from the list. Found on Crossref. |

## 3. Epi table (`epi_table_madagascar.xlsx`)

**Data tab**

- **Table 1 cut to the headline set.** 62 of the 69 KCI rows were re-typed to `Types = Context`. None were deleted; they stay in the file but are not shown. Table 1 now has 8 rows in this order: total population, population at risk, prevalence by RDT, estimated cases, estimated deaths, estimated incidence, urban population, capital city. This follows the template's KCI definition and the Mozambique page.
- **Population at risk.**
  - The new value is 30,800,000. The WHO 2025 profile reports 0% of the population in malaria-free areas, so the whole population is at risk.
  - The submitted 31,964,956 (Severe Malaria Observatory) was larger than the total population. It is kept as a Context row with a note.
- **Added row: prevalence by RDT, children 6–59 months, 2021 = 7.5%** (2021 DHS). Mozambique's Table 1 has the same row.
- **Duplicate deleted.** The second "Health districts" row (2023, 114) was an exact copy of the first.
- **Capital city.** Year "Not stated" left blank, as for Mozambique.
- **Vector facts under the standard names.** "Main malaria vector species" was renamed "Mosquito species". Five rows were added: Parasite, Peak transmission season, Drivers, Extreme weather events and Weather type. All come from her own text or the WHO profile. Table 4 is now built.
- **Incidence rows from Ramboarina** (36.7 in 2018, 82 in 2021) kept, with a note that the text uses the strategic plan's values.
- **Text fixes.** 3 HTML codes decoded (for example `&gt;97` → `>97`).
- **Routine data year (Table 2): 2021**, the generator's `dhis2_year`.
  - 2021 gives four indicators, one per standard group (incidence, cases, test positivity, deaths), all from the strategic plan, and it matches the 6a text.
  - 2024 would show only 2 standard rows; its other rows are "hidden" or fall outside the standard list.
- Every changed row has a dated "DET 2026-12-10" note in the Notes column.

**Facilities tab**

- HTML codes decoded in 40 facility names (for example `H&#244;pital` → `Hôpital`).
- **Tier changed to Tertiary for 9 national referral and university hospitals**, identified by name:
  - Joseph Ravoahangy Andrianavalona
  - Joseph Raseta Befelatanana
  - Enfants Tsaralalana
  - Mère-Enfant Befelatanana
  - Pédiatrie Ambohimiandra
  - Androva (Mahajanga)
  - EUSSPA Analakely
  - Stomatologie et Chirurgie Maxillo-Faciale
  - Cenhosoa
- **CHECK:** the facility list does not label CHUs. Regional CHUs (for example Toamasina, Fianarantsoa) appear only under generic names such as "Toamasina Hospital", so they were left as Secondary. The researcher should confirm or correct the list.

**Timeline tab**

- Cut from 44 to 17 events (Mozambique has 17). The ones kept are intervention and policy milestones.
- The other 27 were moved, unedited, to a new `Timeline_not_shown` tab: case counts, survey results, resistance findings, single-year spraying coverage and similar.
- Every event mentioned in the Section 5 text is kept. **CHECK:** the researcher may want to swap events.

**New `Insecticide_susceptibility` tab (Table 5)**

- 17 rows built from the typed Table 9a. Combined insecticides were split to one per row, as for Mozambique.
- **CHECK** these three rows (marked `Needs_review = Y`):
  - **S02** (*An. gambiae* s.l., deltamethrin, 2013–16): "No confirmed resistance" was entered as Susceptible.
  - **S08** (*An. arabiensis*, malathion): this is a laboratory colony, not a field population. Consider removing it.
  - **S10** (*An. funestus*, deltamethrin, 2017): the typed row gave 33.6% for permethrin and deltamethrin together. The typed mechanisms table puts 33.6% on permethrin, so deltamethrin is entered as Resistant without a figure. Please confirm from the paper.

**New `Abbreviations` tab**

- 43 entries. ~~**CHECK:** the full form of "DNRS" (strata DNRS1–DNRS4) was not found.~~ **Resolved 2026-12-14:** the researcher confirmed DNRS = *districts à niveau de risque* (surveillance), from DNRS1 (very low risk) to DNRS4 (high risk). The Abbreviations tab and the Section 9 text were updated.

## 4. Team-side setup (not part of the submission)

- **`config/country_settings.csv`:** Madagascar row added (Antananarivo; Region/District labels; facility source from her Data tab).
- **`config/boundaries.csv` and `data/boundaries/madagascar/`:** boundaries downloaded from MAP via malariaAtlas (release 202403): 22 regions, 114 districts.
- **`data/vectors/madagascar/`:** MAP vector surfaces averaged by district.

## 5. Open items for the team

- ~~**Mosquito map (Figure 8).** The shared script maps *An. funestus*, *An. arabiensis*, *An. gambiae* s.s. and *An. merus*. It does not show *An. mascarensis*, which the text calls the main vector on the east coast.~~ **Resolved 2026-12-15:**
  - MAP has no surface and no occurrence records for *An. mascarensis*. The researcher sent `mascarensis-presence-absence.xlsx`: 66 records (59 present, 7 absent) at 57 sites, 1997–2018, from 18 studies, extracted from the Vector Atlas full data release of 2026-06-18.
  - Checked against that release: all 66 rows are in it (Vector Atlas holds 133 *An. mascarensis* rows from the same 18 sources; her file has one row per site and sampling year). All points fall inside Madagascar. Two sites have both a presence and an absence record (different sampling years); both are shown.
  - Her file is kept unedited. `R/sec10_vector_profile.R` gained `import_vector_occurrence()`, which writes `data/vectors/madagascar/occurrence.csv`; `fig_vectors()` now adds a field-records panel (filled = present, open = absent) when that file exists. Other countries are unchanged.
  - The caption says the panel is not modelled and that areas without points were not sampled. The source line and the "Data and map sources" list cite Vector Atlas.
- **Researcher's own figures.** The stratification and faciès maps (Figures 6–7) use geoBoundaries with the 2018 regions; the rest of the page uses MAP boundaries. The maps are kept as submitted.
- **Going live.** Rename `countries/madagascar_TEST.qmd` to `countries/madagascar.qmd`, add Madagascar to the Countries menu in `_quarto.yml`, and render. `step3_generate_qmd.R` was run with `country_name = "Madagascar"`, `slug = "madagascar"` and `dhis2_year = "2021"`.
