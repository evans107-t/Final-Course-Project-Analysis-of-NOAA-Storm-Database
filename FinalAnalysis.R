## ----load-packages, message=FALSE------------------------------------------------------------------------------------------------------------------------
library(dplyr)
library(readr)
library(ggplot2)


## ----download-data---------------------------------------------------------------------------------------------------------------------------------------
if (!file.exists("data")) {
  dir.create("data")
}
noaa_url <- "https://www.ncei.noaa.gov/pub/data/swdi/stormevents/csvfiles/"
file_names <- c("StormEvents_details-ftp_v1.0_d2024_c20261119.csv.gz",
                "StormEvents_fatalities-ftp_v1.0_d2024_c20261119.csv.gz",
                "StormEvents_locations-ftp_v1.0_d2024_c20261119.csv.gz")
for (f in file_names) {
  if (!file.exists(paste("data/", f, sep = ""))) {
    download.file(paste(noaa_url, f, sep = ""),
                  destfile = paste("data/", f, sep = ""), mode = "wb")
  }
}


## ----load-data, cache=TRUE-------------------------------------------------------------------------------------------------------------------------------
details    <- read_csv("data/StormEvents_details-ftp_v1.0_d2024_c20261119.csv.gz", show_col_types = FALSE)
fatalities <- read_csv("data/StormEvents_fatalities-ftp_v1.0_d2024_c20261119.csv.gz", show_col_types = FALSE)
locations  <- read_csv("data/StormEvents_locations-ftp_v1.0_d2024_c20261119.csv.gz", show_col_types = FALSE)

joined_data <- details %>%
  left_join(locations, by = "EVENT_ID") %>%
  left_join(fatalities, by = "EVENT_ID", relationship = "many-to-many")

write_csv(joined_data, "data/StormEvents_joined_data.csv")


## ----join-check------------------------------------------------------------------------------------------------------------------------------------------
data.frame(
  dataset       = c("details", "joined_data"),
  rows          = c(nrow(details), nrow(joined_data)),
  direct_deaths = c(sum(details$DEATHS_DIRECT, na.rm = TRUE),
                    sum(joined_data$DEATHS_DIRECT, na.rm = TRUE))
)
max(table(details$EVENT_ID))


## ----clean-months----------------------------------------------------------------------------------------------------------------------------------------
details <- details %>%
  mutate(MONTH_NAME = factor(MONTH_NAME,
                             levels = c("January", "February", "March", "April", "May", "June",
                                        "July", "August", "September", "October", "November", "December")))


## ----combine-heat----------------------------------------------------------------------------------------------------------------------------------------
table(details$EVENT_TYPE)[c("Heat", "Excessive Heat")]
length(table(details$EVENT_TYPE))

heat_check <- details %>%
  filter(EVENT_TYPE %in% c("Heat", "Excessive Heat", "Tornado")) %>%
  group_by(EVENT_TYPE) %>%
  summarize(health_total = sum(DEATHS_DIRECT + DEATHS_INDIRECT +
                               INJURIES_DIRECT + INJURIES_INDIRECT))
heat_check

details <- details %>%
  mutate(EVENT_TYPE = ifelse(EVENT_TYPE == "Excessive Heat", "Heat", EVENT_TYPE))
length(table(details$EVENT_TYPE))


## ----health-total----------------------------------------------------------------------------------------------------------------------------------------
details <- details %>%
  mutate(HEALTH_TOTAL = DEATHS_DIRECT + DEATHS_INDIRECT +
                        INJURIES_DIRECT + INJURIES_INDIRECT)
sum(is.na(details$HEALTH_TOTAL))


## ----convert-damage--------------------------------------------------------------------------------------------------------------------------------------
table(gsub("[0-9.]", "", details$DAMAGE_PROPERTY))
table(gsub("[0-9.]", "", details$DAMAGE_CROPS))
sum(is.na(details$DAMAGE_PROPERTY))
sum(is.na(details$DAMAGE_CROPS))

convert_damage <- function(x) {
  number     <- as.numeric(gsub("[KMB]", "", x))
  multiplier <- ifelse(grepl("K", x), 1000,
                ifelse(grepl("M", x), 1000000,
                ifelse(grepl("B", x), 1000000000, 1)))
  number * multiplier
}

details <- details %>%
  mutate(PROPERTY_DMG = convert_damage(DAMAGE_PROPERTY),
         CROP_DMG     = convert_damage(DAMAGE_CROPS))
sum(is.na(details$PROPERTY_DMG))
sum(is.na(details$CROP_DMG))


## ----filter-states---------------------------------------------------------------------------------------------------------------------------------------
keep_states <- c(toupper(state.name), "DISTRICT OF COLUMBIA")

details_states <- details %>%
  filter(STATE %in% keep_states)

nrow(details_states)
length(table(details_states$STATE))
table(details$STATE[!(details$STATE %in% keep_states)])


## ----q1-table--------------------------------------------------------------------------------------------------------------------------------------------
health_by_type <- details %>%
  group_by(EVENT_TYPE) %>%
  summarize(deaths       = sum(DEATHS_DIRECT + DEATHS_INDIRECT),
            injuries     = sum(INJURIES_DIRECT + INJURIES_INDIRECT),
            health_total = sum(HEALTH_TOTAL)) %>%
  arrange(desc(health_total)) %>%
  as.data.frame()
rownames(health_by_type) <- health_by_type$EVENT_TYPE

knitr::kable(head(health_by_type, 10), row.names = FALSE,
             col.names = c("Event type", "Deaths", "Injuries", "Deaths + injuries"),
             caption = "Table 1. The 10 event types with the most deaths and injuries combined")

knitr::kable(head(arrange(health_by_type, desc(deaths)), 5), row.names = FALSE,
             col.names = c("Event type", "Deaths", "Injuries", "Deaths + injuries"),
             caption = "Table 2. The 5 event types with the most deaths")


## ----q1-plot, fig.width=9, fig.height=5------------------------------------------------------------------------------------------------------------------
top10 <- head(health_by_type, 10)
fig1_data <- rbind(data.frame(EVENT_TYPE = top10$EVENT_TYPE, harm = "Deaths", people = top10$deaths),
                   data.frame(EVENT_TYPE = top10$EVENT_TYPE, harm = "Injuries", people = top10$injuries))
fig1_data$EVENT_TYPE <- factor(fig1_data$EVENT_TYPE, levels = rev(top10$EVENT_TYPE))
fig1_data$harm <- factor(fig1_data$harm, levels = c("Injuries", "Deaths"))
ggplot(fig1_data, aes(x = EVENT_TYPE, y = people, fill = harm)) +
  geom_col() +
  coord_flip() +
  scale_fill_manual(values = c("Deaths" = "firebrick", "Injuries" = "gray75"),
                    breaks = c("Deaths", "Injuries")) +
  labs(title = "Top 10 Storm Event Types by Deaths and Injuries, U.S. 2024",
       x = NULL, y = "Number of people", fill = NULL) +
  theme_minimal() +
  theme(plot.title = element_text(hjust = 0.5))


## ----q2-table--------------------------------------------------------------------------------------------------------------------------------------------
state_type_counts <- as.data.frame(table(details_states$STATE, details_states$EVENT_TYPE)) %>%
  rename(STATE = Var1, EVENT_TYPE = Var2, events = Freq)

top_type_by_state <- state_type_counts %>%
  group_by(STATE) %>%
  mutate(percent = round(events / sum(events) * 100, 1)) %>%
  filter(events == max(events)) %>%
  arrange(desc(events)) %>%
  as.data.frame()

knitr::kable(top_type_by_state,
             col.names = c("State", "Most common event type", "Events", "Percent of state's events"),
             format.args = list(big.mark = ","),
             caption = "Table 3. The most common event type in each of the 50 states and DC")


## ----q2-plot-types, fig.width=10, fig.height=10----------------------------------------------------------------------------------------------------------
top6_types <- names(head(sort(table(details_states$EVENT_TYPE), decreasing = TRUE), 6))
fig2_data <- data.frame()
for (type in top6_types) {
  type_states <- details_states$STATE[details_states$EVENT_TYPE == type]
  top5_states <- head(sort(table(type_states), decreasing = TRUE), 5)
  fig2_data <- rbind(fig2_data,
                     data.frame(EVENT_TYPE = type,
                                STATE      = names(top5_states),
                                events     = as.numeric(top5_states),
                                leader     = as.numeric(top5_states) == max(top5_states)))
}
fig2_data$bar_id <- paste(fig2_data$STATE, fig2_data$EVENT_TYPE, sep = "___")
fig2_data$bar_id <- factor(fig2_data$bar_id, levels = rev(fig2_data$bar_id))
fig2_data$EVENT_TYPE <- factor(fig2_data$EVENT_TYPE, levels = top6_types)
ggplot(fig2_data, aes(x = bar_id, y = events, fill = leader)) +
  geom_col() +
  coord_flip() +
  facet_wrap(~ EVENT_TYPE, ncol = 2, scales = "free") +
  scale_x_discrete(labels = function(x) gsub("___.*", "", x)) +
  scale_fill_manual(values = c("TRUE" = "steelblue", "FALSE" = "gray80"), guide = "none") +
  labs(title = "Top 5 States for Each of the 6 Most Common Event Types, U.S. 2024",
       x = NULL, y = "Number of events") +
  theme_minimal() +
  theme(plot.title = element_text(hjust = 0.5))


## ----q3-table--------------------------------------------------------------------------------------------------------------------------------------------
top10_types <- names(head(sort(table(details$EVENT_TYPE), decreasing = TRUE), 10))

top_types_data <- details %>%
  filter(EVENT_TYPE %in% top10_types)

peak_month_by_type <- as.data.frame(table(top_types_data$EVENT_TYPE, top_types_data$MONTH_NAME)) %>%
  rename(EVENT_TYPE = Var1, MONTH = Var2, events = Freq) %>%
  group_by(EVENT_TYPE) %>%
  filter(events == max(events)) %>%
  arrange(MONTH) %>%
  as.data.frame()

knitr::kable(peak_month_by_type,
             col.names = c("Event type", "Peak month", "Events in peak month"),
             format.args = list(big.mark = ","),
             caption = "Table 4. Peak month for each of the 10 most common event types")
round(nrow(top_types_data) / nrow(details) * 100, 1)
flood_months <- table(top_types_data$MONTH_NAME[top_types_data$EVENT_TYPE == "Flood"])


## ----q3-plot, fig.width=10, fig.height=12----------------------------------------------------------------------------------------------------------------
fig3_data <- as.data.frame(table(top_types_data$EVENT_TYPE, top_types_data$MONTH_NAME)) %>%
  rename(EVENT_TYPE = Var1, MONTH = Var2, events = Freq) %>%
  group_by(EVENT_TYPE) %>%
  mutate(peak = events == max(events)) %>%
  as.data.frame()
fig3_data$EVENT_TYPE <- factor(fig3_data$EVENT_TYPE, levels = top10_types)
ggplot(fig3_data, aes(x = MONTH, y = events, fill = peak)) +
  geom_col() +
  facet_wrap(~ EVENT_TYPE, ncol = 2, scales = "free_y") +
  scale_x_discrete(labels = c("J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D")) +
  scale_fill_manual(values = c("TRUE" = "steelblue", "FALSE" = "gray80"), guide = "none") +
  labs(title = "Events per Month for the 10 Most Common Event Types, U.S. 2024",
       x = "Month", y = "Number of events") +
  theme_minimal() +
  theme(plot.title = element_text(hjust = 0.5))


## ----q4-table--------------------------------------------------------------------------------------------------------------------------------------------
damage_by_type <- details %>%
  group_by(EVENT_TYPE) %>%
  summarize(events            = length(EVENT_ID),
            no_estimate       = sum(is.na(PROPERTY_DMG)),
            property_millions = sum(PROPERTY_DMG, na.rm = TRUE) / 1000000,
            crop_millions     = sum(CROP_DMG, na.rm = TRUE) / 1000000) %>%
  mutate(total_millions = property_millions + crop_millions) %>%
  mutate(property_millions = round(property_millions, digits = 1),
         crop_millions     = round(crop_millions, digits = 1),
         total_millions    = round(total_millions, digits = 1)) %>%
  arrange(desc(total_millions)) %>%
  as.data.frame()
rownames(damage_by_type) <- damage_by_type$EVENT_TYPE

knitr::kable(head(damage_by_type, 10), row.names = FALSE,
             col.names = c("Event type", "Events", "No property estimate",
                           "Property", "Crop", "Total"),
             format.args = list(big.mark = ","),
             caption = "Table 5. The 10 event types with the most property and crop damage, in millions of dollars")
damage_by_type["Heat", c("events", "no_estimate", "total_millions")]
heat_zero_damage <- sum(details$EVENT_TYPE == "Heat" & details$PROPERTY_DMG == 0, na.rm = TRUE)
heat_zero_damage


## ----q4-plot, fig.width=9, fig.height=6------------------------------------------------------------------------------------------------------------------
fig4_types <- health_by_type$EVENT_TYPE[health_by_type$EVENT_TYPE %in%
                c(head(health_by_type$EVENT_TYPE, 10), head(damage_by_type$EVENT_TYPE, 10))]
fig4_data <- data.frame(EVENT_TYPE      = fig4_types,
                        health_total    = health_by_type[fig4_types, "health_total"],
                        damage_billions = damage_by_type[fig4_types, "total_millions"] / 1000)
top5_either <- c(head(health_by_type$EVENT_TYPE, 5), head(damage_by_type$EVENT_TYPE, 5))
fig4_data$label <- ifelse(fig4_data$EVENT_TYPE %in% top5_either, fig4_data$EVENT_TYPE, "")
ggplot(fig4_data, aes(x = damage_billions, y = health_total, label = label)) +
  geom_point(color = "steelblue", size = 3) +
  geom_text(nudge_y = 30, hjust = "inward", size = 3.5) +
  labs(title = "Damage vs. Harm to People by Event Type, U.S. 2024",
       x = "Property and crop damage (billions of dollars)",
       y = "Deaths and injuries") +
  theme_minimal() +
  theme(plot.title = element_text(hjust = 0.5))


## ----pair-check------------------------------------------------------------------------------------------------------------------------------------------
pairs <- c("Flood", "Flash Flood", "Tropical Storm", "Hurricane (Typhoon)")
pair_check <- data.frame(event_type      = pairs,
                         health_total    = health_by_type[pairs, "health_total"],
                         damage_millions = damage_by_type[pairs, "total_millions"])
knitr::kable(pair_check, row.names = FALSE,
             col.names = c("Event type", "Deaths + injuries", "Damage (millions of dollars)"),
             caption = "Table 6. Health and damage totals for two pairs of related event types")
sum(pair_check$health_total[1:2])
sum(pair_check$health_total[3:4])
sum(pair_check$damage_millions[1:2])
sum(pair_check$damage_millions[3:4])


## ----fatality-locations----------------------------------------------------------------------------------------------------------------------------------
fatal_types <- fatalities %>%
  left_join(select(details, EVENT_ID, EVENT_TYPE), by = "EVENT_ID") %>%
  mutate(LOCATION = ifelse(FATALITY_LOCATION %in% c("Outside/Open Areas", "Permanent Home",
                                                    "Mobile/Trailer Home", "Vehicle/Towed Trailer",
                                                    "In Water", "Unknown"),
                           FATALITY_LOCATION, "Other"))
c(nrow(fatalities), nrow(fatal_types))
top6_deadly <- head(arrange(health_by_type, desc(deaths))$EVENT_TYPE, 6)
fig5_deaths <- fatal_types %>%
  filter(EVENT_TYPE %in% top6_deadly)
fig5_data <- as.data.frame(table(fig5_deaths$EVENT_TYPE, fig5_deaths$LOCATION)) %>%
  rename(EVENT_TYPE = Var1, LOCATION = Var2, deaths = Freq) %>%
  group_by(EVENT_TYPE) %>%
  mutate(total   = sum(deaths),
         percent = deaths / sum(deaths) * 100) %>%
  as.data.frame()
nrow(fatalities)
sum(details$DEATHS_DIRECT + details$DEATHS_INDIRECT)


## ----fatality-plot, fig.width=10, fig.height=5-----------------------------------------------------------------------------------------------------------
fig5_totals <- table(fatal_types$EVENT_TYPE)[top6_deadly]
type_labels <- paste(top6_deadly, " (", fig5_totals, " deaths)", sep = "")
fig5_data$label <- factor(paste(fig5_data$EVENT_TYPE, " (", fig5_data$total, " deaths)", sep = ""),
                          levels = rev(type_labels))
fig5_data$LOCATION <- factor(fig5_data$LOCATION,
                             levels = c("Unknown", "Other", "In Water", "Vehicle/Towed Trailer",
                                        "Mobile/Trailer Home", "Permanent Home", "Outside/Open Areas"))
ggplot(fig5_data, aes(x = label, y = percent, fill = LOCATION)) +
  geom_col(color = "white") +
  geom_text(aes(label = ifelse(percent >= 10, paste(round(percent), "%", sep = ""), "")),
            position = position_stack(vjust = 0.5), size = 3.5) +
  coord_flip() +
  scale_fill_manual(values = c("Outside/Open Areas" = "darkorange", "Permanent Home" = "mediumseagreen",
                               "Mobile/Trailer Home" = "goldenrod", "Vehicle/Towed Trailer" = "hotpink",
                               "In Water" = "forestgreen", "Other" = "gray60", "Unknown" = "gray85"),
                    breaks = c("Outside/Open Areas", "Permanent Home", "Mobile/Trailer Home",
                               "Vehicle/Towed Trailer", "In Water", "Other", "Unknown")) +
  labs(title = "Where People Died, for the 6 Deadliest Event Types, U.S. 2024",
       x = NULL, y = "Percent of the event type's deaths", fill = "Location") +
  theme_minimal() +
  theme(plot.title = element_text(hjust = 0.5))


## ----session-info----------------------------------------------------------------------------------------------------------------------------------------
sessionInfo()

