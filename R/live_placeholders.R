## Turns {{name}} placeholders in a section's text into spans that the site
## refreshes from data/live/<slug>.json when a page opens.
##
## - The text written into the span is the value in the JSON file at build time,
##   so the page is correct even if the browser cannot reach the file.
## - Lines inside code fences are left alone.
## - An unknown placeholder or a missing JSON file stops the build with a clear
##   message, so a wrong or empty value never reaches the page.
##
## Used by step3_generate_qmd.R (see the two lines to add at the bottom).

live_placeholders <- function(lines, slug, dir = file.path("data", "live")) {
  in_fence <- cumsum(grepl("^\\s*```", lines)) %% 2 == 1
  ## also skip HTML comments (the guidance block in the template)
  opens  <- grepl("<!--", lines, fixed = TRUE)
  closes <- grepl("-->",  lines, fixed = TRUE)
  in_comment <- cumsum(opens) - cumsum(c(FALSE, closes[-length(closes)])) > 0
  in_fence <- in_fence | in_comment
  pat <- "\\{\\{\\s*([a-z0-9_]+)\\s*\\}\\}"
  keys <- unique(unlist(lapply(lines[!in_fence], function(l) {
    m <- regmatches(l, gregexpr(pat, l, perl = TRUE))[[1]]
    gsub("[{}[:space:]]", "", m)
  })))
  if (!length(keys)) return(lines)

  path <- file.path(dir, paste0(slug, ".json"))
  if (!file.exists(path))
    stop("Placeholders are used but ", path, " does not exist. Run the live-data fetch for ", slug, " first.")
  vals <- jsonlite::fromJSON(path, simplifyVector = FALSE)$values
  unknown <- setdiff(keys, names(vals))
  if (length(unknown))
    stop("Unknown placeholder(s) for ", slug, ": ", paste(unknown, collapse = ", "),
         ". Known: ", paste(names(vals), collapse = ", "))

  esc <- function(x) { x <- gsub("&", "&amp;", x, fixed = TRUE); x <- gsub("<", "&lt;", x, fixed = TRUE); gsub(">", "&gt;", x, fixed = TRUE) }
  span <- function(k) sprintf('<span class="live" data-live="%s">%s</span>', k, esc(vals[[k]]$text))

  for (i in which(!in_fence)) {
    for (k in keys) {
      lines[i] <- gsub(paste0("\\{\\{\\s*", k, "\\s*\\}\\}"), span(k), lines[i], perl = TRUE)
    }
  }
  c(lines, "",
    '<p class="live-note">Values with a dotted underline update automatically from WHO, Wikidata and Wikipedia. Hover to see the source and date.</p>')
}

## ---- Add these to step3_generate_qmd.R ----
## 1) near the other source() calls (around line 128):
##      source(file.path("R", "live_placeholders.R"))
## 2) in the section loop, right after
##      lines <- strsplit(sec$content, "\n", fixed = TRUE)[[1]]
##    add:
##      lines <- live_placeholders(lines, slug)
