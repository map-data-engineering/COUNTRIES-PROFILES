## ==========================================================================
##  R/fig_timeline.R
##  Timeline of malaria control, built from the Timeline tab of the epi
##  workbook (Year, Category, Event, Source, Link).
##    source("R/fig_timeline.R")
##    fig_timeline("mozambique")
##  Category is one of five themed lanes (timeline_categories, below); each
##  lane is its own row, coloured consistently, with events placed by year
##  along a shared horizontal spine. Built directly with plotly (not
##  ggplot -> ggplotly: this layout's text-positioned pills don't survive
##  that translation), so it's interactive out of the box: hover shows the
##  full event and source, drag to pan through a long timeline, and the
##  modebar has a one-click PNG download.
##  Adding an event means adding a row to the Timeline tab; the chart
##  reflows on its own, no code change needed.
## ==========================================================================

source(file.path("R", "theme.R"))

timeline_categories <- c("Policy, strategy and funding", "Case management",
                         "Vector control", "Surveillance and data",
                         "Chemoprevention and vaccines")
.tl_pal <- det_palette(12)
timeline_cols <- stats::setNames(.tl_pal[c(1, 4, 2, 6, 7)], timeline_categories)
## Top-to-bottom row order (first lane nearest the spine).
timeline_lane_y <- stats::setNames(rev(seq_along(timeline_categories)), timeline_categories)

.tl_alpha <- function(hex, a) {
  rgb <- grDevices::col2rgb(hex) / 255
  grDevices::rgb(rgb[1, ], rgb[2, ], rgb[3, ], a)
}

read_timeline <- function(slug, path = file.path("submissions", slug,
                                                 paste0("epi_table_", slug, ".xlsx"))) {
  if (!requireNamespace("readxl", quietly = TRUE)) stop("install.packages('readxl')")
  if (!file.exists(path)) stop("Missing ", path)
  x <- as.data.frame(readxl::read_excel(path, sheet = "Timeline"))
  need <- c("Year", "Category", "Event", "Source", "Link")
  miss <- setdiff(need, names(x))
  if (length(miss)) stop("Timeline tab is missing column(s): ", paste(miss, collapse = ", "))
  x <- x[!is.na(x$Event) & nzchar(trimws(x$Event)), need, drop = FALSE]
  x$Year <- suppressWarnings(as.integer(x$Year))
  if (anyNA(x$Year)) stop("Timeline tab: every row needs a numeric Year.")
  x$Category <- trimws(x$Category)
  bad <- setdiff(unique(x$Category), timeline_categories)
  if (length(bad))
    stop("Timeline tab: unknown Category '", paste(bad, collapse = "', '"),
         "'. Use exactly one of: ", paste(timeline_categories, collapse = " | "))
  x[order(x$Year), ]
}

## One column per distinct year (equally spaced, not to calendar scale, so a
## 50-year gap takes no more room than a 1-year gap), one row per lane.
## Events sharing a (year, lane) cell are merged into a single pill.
timeline_layout <- function(slug, path = NULL, wrap = 22) {
  tl <- if (is.null(path)) read_timeline(slug) else read_timeline(slug, path)
  if (nrow(tl) > 24)
    warning("Timeline has ", nrow(tl), " events. More than about 24 will crowd the lanes. Ask the researcher to select.")
  yrs   <- sort(unique(tl$Year))
  x_of  <- stats::setNames(seq_along(yrs), as.character(yrs))
  now_x <- length(yrs) + 1

  wrap_br <- function(x) gsub("\n", "<br>", wrap_to(x, wrap), fixed = TRUE)
  src_txt <- function(s) ifelse(is.na(s) | !nzchar(trimws(s)), "", trimws(s))

  cells <- tl
  cells$x <- x_of[as.character(cells$Year)]
  cells$y <- timeline_lane_y[cells$Category]
  key <- paste(cells$x, cells$y)
  pills <- do.call(rbind, lapply(split(seq_len(nrow(cells)), key, drop = TRUE), function(i) {
    d <- cells[i, ]
    data.frame(
      x = d$x[1], y = d$y[1], Category = d$Category[1],
      label = paste(wrap_br(d$Event), collapse = "<br><br>"),
      hover = paste(sprintf("<b>%s</b> (%s)%s", d$Event, d$Year,
                            ifelse(nzchar(src_txt(d$Source)), paste0("<br>Source: ", src_txt(d$Source)), "")),
                   collapse = "<br><br>"),
      stringsAsFactors = FALSE
    )
  }))
  list(tl = tl, yrs = yrs, now_x = now_x, pills = pills)
}

fig_timeline <- function(slug, path = NULL) {
  if (!requireNamespace("plotly", quietly = TRUE)) stop("install.packages('plotly')")
  lay   <- timeline_layout(slug, path)
  pills <- lay$pills; yrs <- lay$yrs; now_x <- lay$now_x
  spine_y <- length(timeline_categories) + 1.1

  lane_rows <- data.frame(Category = timeline_categories,
                          y = timeline_lane_y[timeline_categories],
                          stringsAsFactors = FALSE)

  band_shapes <- lapply(seq_len(nrow(lane_rows)), function(i) {
    list(type = "rect", xref = "x", yref = "y", layer = "below", line = list(width = 0),
         x0 = 0.3, x1 = now_x + 0.7, y0 = lane_rows$y[i] - 0.46, y1 = lane_rows$y[i] + 0.46,
         fillcolor = .tl_alpha(timeline_cols[[lane_rows$Category[i]]], 0.16))
  })
  guide_shapes <- lapply(seq_len(nrow(pills)), function(i) {
    list(type = "line", xref = "x", yref = "y",
         x0 = pills$x[i], x1 = pills$x[i], y0 = spine_y - 0.12, y1 = pills$y[i] + 0.46,
         line = list(color = det_cols$spine, width = 1, dash = "dot"))
  })
  spine_shape <- list(type = "line", xref = "x", yref = "y",
                      x0 = 0.3, x1 = now_x + 0.7, y0 = spine_y, y1 = spine_y,
                      line = list(color = det_cols$spine, width = 1.5))

  lane_labels <- lapply(seq_len(nrow(lane_rows)), function(i) {
    list(xref = "paper", x = -0.01, xanchor = "right",
        yref = "y", y = lane_rows$y[i], yanchor = "middle",
        text = gsub("\n", "<br>", wrap_to(lane_rows$Category[i], 16), fixed = TRUE),
        showarrow = FALSE, align = "right",
        font = list(size = 12, color = det_cols$ink))
  })
  year_labels <- lapply(seq_along(yrs), function(i) {
    list(x = i, y = spine_y, xref = "x", yref = "y", yshift = 16,
        text = paste0("<b>", yrs[i], "</b>"), showarrow = FALSE,
        font = list(size = 11.5, color = det_cols$muted))
  })
  now_label <- list(x = now_x, y = spine_y, xref = "x", yref = "y", yshift = 16,
                    text = "<b>NOW</b>", showarrow = FALSE,
                    font = list(size = 12, color = det_cols$policy))
  pill_labels <- lapply(seq_len(nrow(pills)), function(i) {
    col <- timeline_cols[[pills$Category[i]]]
    list(x = pills$x[i], y = pills$y[i], xref = "x", yref = "y",
        text = pills$label[i], showarrow = FALSE, align = "center",
        font = list(size = 11, color = text_on(col)),
        bgcolor = col, bordercolor = col, borderwidth = 1, borderpad = 5)
  })

  ## A responsive, page-width container can't give every column enough
  ## room once there are more than about 8-9 of them, so the chart opens on
  ## the full span (so the eye sees the whole history), then eases -- the
  ## "squeeze towards now" -- into showing just the most recent stretch,
  ## where it settles; drag or scroll-zoom (same modebar tools as every
  ## other interactive figure on the site) reach the rest from there.
  n_tick     <- length(yrs) + 1
  full_range <- c(0.3, n_tick + 0.7)
  init_end   <- min(n_tick + 0.7, 8.5)
  init_range <- c(0.3, init_end)

  ## One legend-only trace per lane: parked off the visible axis range (not
  ## at NA -- plotly_build() silently drops an all-NA trace's name along
  ## with its data), so nothing draws but the lane still gets a coloured
  ## square and a name in the legend.
  fig <- plotly::plot_ly(height = 500)
  for (cat in timeline_categories)
    fig <- plotly::add_markers(fig, x = -9999, y = -9999,
      marker = list(size = 13, symbol = "square", color = timeline_cols[[cat]]),
      name = cat, hoverinfo = "skip", showlegend = TRUE)

  fig <- fig %>%
    plotly::add_markers(
      x = seq_len(n_tick), y = rep(spine_y, n_tick),
      marker = list(size = 11, color = c(rep(det_cols$muted, length(yrs)), det_cols$policy),
                   line = list(color = "white", width = 1)),
      hoverinfo = "skip", showlegend = FALSE
    ) %>%
    plotly::add_markers(
      data = pills, x = ~x, y = ~y,
      marker = list(size = 28, opacity = 0),
      text = ~hover, hoverinfo = "text", showlegend = FALSE
    ) %>%
    plotly::layout(
      shapes = c(list(spine_shape), band_shapes, guide_shapes),
      annotations = c(lane_labels, year_labels, list(now_label), pill_labels),
      xaxis = list(visible = FALSE, range = full_range, fixedrange = FALSE,
                  autorange = FALSE),
      yaxis = list(visible = FALSE, range = c(0.3, spine_y + 0.6), fixedrange = TRUE),
      margin = list(l = 150, r = 20, t = 30, b = 54),
      legend = list(orientation = "h", x = 0.5, xanchor = "center",
                   y = -0.08, yanchor = "top", font = list(size = 11)),
      dragmode = "pan",
      plot_bgcolor = "white", paper_bgcolor = "white",
      hoverlabel = list(align = "left", font = list(size = 12))
    ) %>%
    det_plotly_chrome(paste0(slug, "-timeline"))

  if (!requireNamespace("htmlwidgets", quietly = TRUE)) stop("install.packages('htmlwidgets')")
  if (init_end < full_range[2]) {
    fig <- htmlwidgets::onRender(fig, sprintf(
      "function(el) {
         var done = false;
         var squeeze = function() {
           if (done) return;
           done = true;
           Plotly.animate(el, {layout: {xaxis: {range: [%f, %f]}}},
             {transition: {duration: 1800, easing: 'cubic-in-out'},
              frame: {duration: 1800, redraw: false}});
         };
         // Fire when the chart actually scrolls into view, not on page
         // load -- on a long profile page the two are rarely the same
         // moment, and the point is for the visitor to see it happen.
         if ('IntersectionObserver' in window) {
           var obs = new IntersectionObserver(function(entries) {
             entries.forEach(function(e) { if (e.isIntersecting) { squeeze(); obs.disconnect(); } });
           }, {threshold: 0.4});
           obs.observe(el);
         } else {
           setTimeout(squeeze, 700);
         }
       }", init_range[1], init_range[2]))
  }
  fig
}

## Text for the profile: caption, source line, and a sources table
fig_timeline_text <- function(slug, path = NULL) {
  s  <- get_country_settings(slug)
  tl <- if (is.null(path)) read_timeline(slug) else read_timeline(slug, path)
  more <- length(unique(tl$Year)) > 8
  list(
    caption = paste0("Timeline of key malaria interventions and policy milestones in ",
                     s$country_name, ", ", min(tl$Year), " to ", max(tl$Year), ".",
                     if (more) " Drag to pan, or scroll to zoom, for the rest of the timeline." else ""),
    source  = "Compiled by the Data Engineering Team from the references listed in the table below."
  )
}

timeline_sources <- function(slug, path = NULL) {
  tl <- if (is.null(path)) read_timeline(slug) else read_timeline(slug, path)
  has_src  <- !is.na(tl$Source) & nzchar(trimws(tl$Source))
  has_link <- !is.na(tl$Link)   & nzchar(trimws(tl$Link))
  data.frame(Year = tl$Year, Event = tl$Event,
             Source = ifelse(!has_src, "Source needed",
                      ifelse(has_link, paste0("[", tl$Source, "](", tl$Link, ")"), tl$Source)),
             stringsAsFactors = FALSE)
}
