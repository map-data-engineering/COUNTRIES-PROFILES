## Fetch live values for the country profiles and write data/live/<slug>.json
##
## Usage (run from the project folder):
##   Rscript R/fetch_live_data.R --list          # list WHO malaria indicator codes (run once)
##   Rscript R/fetch_live_data.R mozambique      # one country
##   Rscript R/fetch_live_data.R all             # every country in config/country_settings.csv
##
## Needs R 4.1 or newer and the packages httr2 and jsonlite:
##   install.packages(c("httr2", "jsonlite"))
##
## What it fills automatically
##   capital            Wikidata (capital of the country, no end date), linked to Wikipedia
##   who_year           latest year that WHO estimates exist for the country
##   who_report_year    year of the World Malaria Report that carries them (data year + 1)
##   who_cases_share    country share of global estimated cases (computed)
##   who_global_cases   global estimated cases, sum over all countries (computed)
##   who_cases, who_deaths   estimated cases and deaths for the country
## What it takes from data/live/manual.csv until it can be automated
##   who_pop_at_risk, who_endemic_countries (and anything else listed there)
##
## It never overwrites a good file with an empty one: any failed check stops the
## run before the JSON is written. A change report is written to data/live/_changes.md
## so a person can review it in a pull request before publishing.

suppressPackageStartupMessages({ library(httr2); library(jsonlite) })

GHO  <- "https://ghoapi.azureedge.net/api/"
UA   <- "MAP-country-profiles/1.0 (https://github.com/map-data-engineering/COUNTRIES-PROFILES)"
WHO_LINK <- "https://www.who.int/teams/global-malaria-programme/reports"
today <- format(Sys.Date(), "%Y-%m-%d")

fail <- function(...) stop(paste0(...), call. = FALSE)

get_json <- function(url, query = list()) {
  req <- request(url) |> req_user_agent(UA) |> req_retry(max_tries = 3) |> req_timeout(60)
  if (length(query)) req <- do.call(req_url_query, c(list(req), query))
  resp <- tryCatch(req_perform(req), error = function(e) fail("Request failed: ", url, "\n  ", conditionMessage(e)))
  resp_body_json(resp, simplifyVector = FALSE)
}

## ---------- WHO Global Health Observatory ----------
list_who_indicators <- function() {
  x <- get_json(paste0(GHO, "Indicator"), list(`$filter` = "contains(IndicatorName,'alaria')"))
  rows <- x$value
  if (!length(rows)) fail("No malaria indicators returned. Check the address ", GHO)
  df <- data.frame(code = vapply(rows, function(r) r$IndicatorCode, ""),
                   name = vapply(rows, function(r) r$IndicatorName, ""), stringsAsFactors = FALSE)
  print(df[order(df$code), ], row.names = FALSE, right = FALSE)
  cat("\nCopy the codes for estimated cases and estimated deaths into config/live_sources.csv\n")
  invisible(df)
}

gho_series <- function(code, filter) {
  x <- get_json(paste0(GHO, code), list(`$filter` = filter))
  rows <- x$value
  if (!length(rows)) return(data.frame(spatial = character(), year = integer(), value = numeric()))
  data.frame(
    spatial = vapply(rows, function(r) as.character(r$SpatialDim), ""),
    year    = vapply(rows, function(r) as.integer(r$TimeDim), 0L),
    value   = vapply(rows, function(r) if (is.null(r$NumericValue)) NA_real_ else as.numeric(r$NumericValue), 0),
    stringsAsFactors = FALSE)
}

who_cases_block <- function(iso3, code_cases, code_deaths) {
  ctry <- gho_series(code_cases, sprintf("SpatialDim eq '%s'", iso3))
  ctry <- ctry[!is.na(ctry$value), ]
  if (!nrow(ctry)) fail("WHO returned no estimated cases for ", iso3, " using code ", code_cases,
                        ". Run: Rscript R/fetch_live_data.R --list and check config/live_sources.csv")
  yr <- max(ctry$year)
  cases <- ctry$value[ctry$year == yr][1]
  all_c <- gho_series(code_cases, sprintf("SpatialDimType eq 'COUNTRY' and TimeDim eq %d", yr))
  all_c <- all_c[!is.na(all_c$value), ]
  if (nrow(all_c) < 50) fail("Only ", nrow(all_c), " countries returned for ", yr, ": the global total would be wrong.")
  if (!(iso3 %in% all_c$spatial)) fail(iso3, " is missing from the ", yr, " country list.")
  global <- sum(all_c$value)
  d <- gho_series(code_deaths, sprintf("SpatialDim eq '%s' and TimeDim eq %d", iso3, yr))
  deaths <- if (nrow(d) && !is.na(d$value[1])) d$value[1] else NA_real_
  list(year = yr, cases = cases, global = global, deaths = deaths, n_countries = nrow(all_c))
}

## ---------- Wikidata ----------
wikidata_capital <- function(iso3) {
  q <- sprintf('
SELECT ?capLabel ?article WHERE {
  ?c wdt:P298 "%s" .
  ?c p:P36 ?st . ?st ps:P36 ?cap .
  FILTER NOT EXISTS { ?st pq:P582 ?end }
  ?st wikibase:rank ?rank . FILTER(?rank != wikibase:DeprecatedRank)
  OPTIONAL { ?article schema:about ?cap ; schema:isPartOf <https://en.wikipedia.org/> . }
  SERVICE wikibase:label { bd:serviceParam wikibase:language "en" . }
}', iso3)
  x <- get_json("https://query.wikidata.org/sparql", list(query = q, format = "json"))
  b <- x$results$bindings
  if (!length(b)) fail("Wikidata returned no capital for ", iso3)
  data.frame(name = vapply(b, function(r) r$capLabel$value, ""),
             link = vapply(b, function(r) if (is.null(r$article)) "" else r$article$value, ""),
             stringsAsFactors = FALSE)
}

## ---------- helpers ----------
fmt_share  <- function(x) sprintf("%.1f%%", x)
fmt_million <- function(x) paste0(format(round(x / 1e6), big.mark = ","), " million")
fmt_int    <- function(x) formatC(x, format = "f", digits = 0, big.mark = ",")

entry <- function(text, source, link = "", edition = NULL, method = "fetched") {
  e <- list(text = text, source = source, retrieved = today, method = method)
  if (nzchar(link)) e$link <- link
  if (!is.null(edition)) e$edition <- edition
  e
}

read_manual <- function(slug) {
  p <- file.path("data", "live", "manual.csv")
  if (!file.exists(p)) return(list())
  m <- read.csv(p, stringsAsFactors = FALSE, na.strings = "")
  m <- m[m$slug == slug, , drop = FALSE]
  out <- list()
  for (i in seq_len(nrow(m))) {
    out[[m$key[i]]] <- entry(m$text[i], m$source[i], if (is.na(m$link[i])) "" else m$link[i],
                             if (is.na(m$edition[i])) NULL else as.character(m$edition[i]), method = "manual")
  }
  out
}

fetch_country <- function(slug, settings, sources) {
  row <- settings[settings$slug == slug, , drop = FALSE]
  if (nrow(row) != 1) fail("Country '", slug, "' not found in config/country_settings.csv")
  iso3 <- row$iso3
  cat("\n==", row$country_name, "(", iso3, ") ==\n")

  code_cases  <- sources$code[sources$key == "who_cases"]
  code_deaths <- sources$code[sources$key == "who_deaths"]
  if (!length(code_cases) || is.na(code_cases) || !nzchar(code_cases) || grepl("^TODO", code_cases))
    fail("config/live_sources.csv has no code for who_cases. Run --list and fill it in.")

  who <- who_cases_block(iso3, code_cases, code_deaths)
  cap <- wikidata_capital(iso3)
  cap_name <- cap$name[1]
  if (nrow(cap) > 1) {
    hit <- which(cap$name == row$capital_name)
    if (length(hit)) cap_name <- cap$name[hit[1]]
    cat("  NOTE: Wikidata lists several current capitals: ", paste(cap$name, collapse = ", "),
        ". Using ", cap_name, ".\n", sep = "")
  }
  cap_link <- cap$link[cap$name == cap_name][1]
  if (!is.na(row$capital_name) && nzchar(row$capital_name) && cap_name != row$capital_name)
    cat("  WARNING: Wikidata capital '", cap_name, "' differs from config capital '", row$capital_name, "'. Review.\n", sep = "")

  ed <- as.character(who$year + 1)
  vals <- list(
    capital          = entry(cap_name, "Wikidata", ifelse(is.na(cap_link), "", cap_link)),
    who_year         = entry(as.character(who$year), "WHO Global Health Observatory", WHO_LINK, ed),
    who_report_year  = entry(ed, "WHO World Malaria Report", WHO_LINK, ed, method = "derived"),
    who_cases        = entry(fmt_int(who$cases), "WHO Global Health Observatory", WHO_LINK, ed),
    who_global_cases = entry(fmt_million(who$global), "WHO Global Health Observatory", WHO_LINK, ed, method = "computed"),
    who_cases_share  = entry(fmt_share(100 * who$cases / who$global), "WHO Global Health Observatory", WHO_LINK, ed, method = "computed")
  )
  if (!is.na(who$deaths)) vals$who_deaths <- entry(fmt_int(who$deaths), "WHO Global Health Observatory", WHO_LINK, ed)
  man <- read_manual(slug)
  for (k in names(man)) vals[[k]] <- man[[k]]

  ## checks
  share <- 100 * who$cases / who$global
  if (!(share > 0 && share < 100)) fail("Share of global cases is ", share, ": something is wrong.")
  list(values = vals, year = who$year, n = who$n_countries)
}

write_country <- function(slug, res) {
  path <- file.path("data", "live", paste0(slug, ".json"))
  old <- if (file.exists(path)) fromJSON(path, simplifyVector = FALSE)$values else list()
  chg <- character()
  for (k in names(res$values)) {
    o <- if (!is.null(old[[k]])) old[[k]]$text else "(new)"
    n <- res$values[[k]]$text
    if (!identical(o, n)) chg <- c(chg, sprintf("| %s | %s | %s | %s |", k, o, n, res$values[[k]]$method))
  }
  out <- list(generated = today,
              status = paste0("Fetched ", today, ". WHO estimates for ", res$year, " (", res$n, " countries in the global total)."),
              values = res$values)
  write_json(out, path, auto_unbox = TRUE, pretty = TRUE)
  cat("  Wrote ", path, " (", length(chg), " changed value(s))\n", sep = "")
  c(sprintf("### %s", slug), if (length(chg)) c("| key | before | after | method |", "|---|---|---|---|", chg) else "No changes.", "")
}

## ---------- main ----------
args <- commandArgs(trailingOnly = TRUE)
if (!length(args)) fail("Give a country slug, 'all', or --list")
if (args[1] == "--list") { list_who_indicators(); quit(status = 0) }

settings <- read.csv("config/country_settings.csv", stringsAsFactors = FALSE)
sources  <- read.csv("config/live_sources.csv", stringsAsFactors = FALSE)
slugs <- if (args[1] == "all") settings$slug[nzchar(settings$iso3)] else args
report <- c(paste0("# Live data changes, ", today), "")
for (s in slugs) {
  res <- tryCatch(fetch_country(s, settings, sources), error = function(e) { cat("  FAILED:", conditionMessage(e), "\n"); NULL })
  if (!is.null(res)) report <- c(report, write_country(s, res))
}
writeLines(report, file.path("data", "live", "_changes.md"))
cat("\nReview data/live/_changes.md, then commit on a branch and open a pull request.\n")
