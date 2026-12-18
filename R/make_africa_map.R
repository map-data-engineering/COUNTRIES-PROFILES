## ==========================================================================
##  R/make_africa_map.R
##  One-time helper, run by DET when the set of live/coming-soon countries
##  changes. Builds the homepage hero's Africa graphic as an inline SVG with
##  one <path> per country (real Natural Earth boundaries, not an
##  approximation), tagged by coverage status so styles.scss can color them.
##
##  Run from the repo root:
##    install.packages(c("rnaturalearth", "rnaturalearthdata"))  # one-time
##    source("R/make_africa_map.R")
##
##  Writes images/africa-map.svg, which index.qmd embeds inline (so its
##  paths can be styled/colored via CSS, unlike a plain <img>).
## ==========================================================================

for (p in c("sf", "rnaturalearth")) {
  if (!requireNamespace(p, quietly = TRUE))
    stop("Package '", p, "' is needed. install.packages('", p, "')")
}
suppressPackageStartupMessages({ library(sf) })

## Update these two lists when a country's status on the homepage changes.
## Scope: the DET's current country set (live = published profile,
## soon = submission received / in progress, not yet published).
live <- c(BEN = "benin", BFA = "burkina-faso",
           MOZ = "mozambique", UGA = "uganda",
          MDG = "madagascar")
soon <- c(COD = "dr-congo", NAM = "namibia", CMR = "cameroon", AGO = "angola", 
          NGA = "nigeria", TZA = "tanzania")

## Display names for SVG <title> tooltips (native hover tooltip, no JS needed).
country_names <- c(
  tanzania = "Tanzania", cameroon = "Cameroon", benin = "Benin",
  "burkina-faso" = "Burkina Faso", nigeria = "Nigeria", mozambique = "Mozambique",
  angola = "Angola", uganda = "Uganda", madagascar = "Madagascar",
  "dr-congo" = "DR Congo", namibia = "Namibia"
)

africa <- rnaturalearth::ne_countries(scale = "small", continent = "Africa", returnclass = "sf")
africa <- sf::st_make_valid(africa)[, c("name", "iso_a3", "geometry")]

bbox <- sf::st_bbox(africa)
width <- 300
height <- width * (bbox["ymax"] - bbox["ymin"]) / (bbox["xmax"] - bbox["xmin"])

scale_x <- function(lon) (lon - bbox["xmin"]) / (bbox["xmax"] - bbox["xmin"]) * width
scale_y <- function(lat) height - (lat - bbox["ymin"]) / (bbox["ymax"] - bbox["ymin"]) * height

ring_to_path <- function(ring) {
  x <- scale_x(ring[, 1]); y <- scale_y(ring[, 2])
  paste0("M", paste(sprintf("%.2f,%.2f", x, y), collapse = "L"), "Z")
}

poly_to_path <- function(geom) {
  gtype <- sf::st_geometry_type(geom)
  parts <- character(0)
  if (gtype == "MULTIPOLYGON") {
    for (poly in sf::st_geometry(geom)[[1]]) for (ring in poly) parts <- c(parts, ring_to_path(ring))
  } else if (gtype == "POLYGON") {
    for (ring in sf::st_geometry(geom)[[1]]) parts <- c(parts, ring_to_path(ring))
  }
  paste(parts, collapse = " ")
}

lines <- character(0)
for (i in seq_len(nrow(africa))) {
  iso <- africa$iso_a3[i]
  d <- poly_to_path(africa[i, ])
  if (nchar(d) == 0) next
  cls <- "africa-country"
  slug <- NA_character_
  if (iso %in% names(live)) {
    cls <- paste0(cls, " africa-country--live")
    slug <- live[[iso]]
  } else if (iso %in% names(soon)) {
    cls <- paste0(cls, " africa-country--soon")
    slug <- soon[[iso]]
  }
  slug_attr <- if (!is.na(slug)) paste0(' data-country="', slug, '"') else ""
  title_tag <- if (!is.na(slug)) paste0("<title>", country_names[[slug]], "</title>") else ""
  lines <- c(lines, sprintf('<path class="%s" d="%s"%s>%s</path>', cls, d, slug_attr, title_tag))
}

svg <- paste0(
  '<svg viewBox="0 0 ', round(width, 1), ' ', round(height, 1),
  '" xmlns="http://www.w3.org/2000/svg" aria-hidden="true" fill-rule="evenodd">\n',
  paste(lines, collapse = "\n"),
  '\n</svg>\n'
)

writeLines(svg, file.path("images", "africa-map.svg"))
message("Wrote images/africa-map.svg (", nrow(africa), " countries, viewBox ",
        round(width, 1), " x ", round(height, 1), ")")
