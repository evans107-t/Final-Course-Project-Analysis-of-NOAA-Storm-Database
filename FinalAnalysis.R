#' ---
#' title: "Health Harm, Economic Damage, and Where and When Severe Weather Strikes in the U.S., 2024"
#' author: "Taylor Evans"
#' date: "November 30, 2026"
#' output:
#'   html_document: default
#'   pdf_document: default
#' ---
#' 
#' ## Synopsis
#' 
#' This report uses NOAA's Storm Events Database to find which severe weather events harmed people and property most in the U.S. in 2024, and where and when they happened. Event counts come from the details file, which has one row for each of 69,802 events. Heat caused the most deaths and injuries combined (745), just ahead of tornadoes (711), but only because I combined Heat and Excessive Heat into one category. By deaths alone, heat (472) and flash floods (118) led, and most tornado deaths happened in mobile or trailer homes. Thunderstorm Wind was the most common event in 36 of the 50 states and DC, and the rest mostly recorded events that fit their climate, such as Hail in Texas. Winter events peaked in January, Hail and Thunderstorm Wind in May, Heat in July, and Flash Floods in August. Hurricanes caused the most property and crop damage, about $6.8 billion from only 76 events. The costliest event types were mostly not the most harmful to health. Damage totals include only events with a reported estimate, so true costs are likely higher.
#' 
#' ## Data Processing
#' 
#' The data come from the U.S. National Oceanic and Atmospheric Administration (NOAA) Storm Events Database. This database tracks major storms and weather events in the United States, including when and where they happened and estimates of fatalities, injuries, and property damage. I used three raw files for 2024 (file version `c20261119`): the **details** file, the **fatalities** file, and the **locations** file. All three are linked by the `EVENT_ID` variable. The code loads the compressed `.csv.gz` files without unzipping them first, so no processing happened outside this document.
#' 
#' All code, the raw data files, a README, and a codebook are in the project's GitHub repository: https://github.com/evans107-t/Final-Course-Project-Analysis-of-NOAA-Storm-Database
#' 
#' ### Loading packages
#' 
#' **Code explanation:**
#' 
#' 1. Chunk options: `message = FALSE` hides the messages dplyr prints when it loads, such as the list of functions it masks from other packages. The code itself still appears in the report because `echo` stays TRUE.
#' 2. 1st line: `library(dplyr)` loads dplyr, a package for working with data frames, such as joining, filtering, and summarizing them.
#' 3. 2nd line: `library(readr)` loads readr, a package for reading and writing files such as CSVs.
#' 4. 3rd line: `library(ggplot2)` loads ggplot2, a package that builds plots in layers: the data, the aesthetic mappings (`aes()`), the shapes drawn on screen (`geom_*()`), and the theme.
#' 
#' These are in their own chunk so they load every time the document is knit, even when the data chunk below is read from the cache.
#' 
## ----load-packages, message=FALSE--------------------------------------------------------------
library(dplyr)
library(readr)
library(ggplot2)

#' 
#' ### Downloading the raw data
#' 
#' If the raw files are not already in the `data` folder, this chunk downloads them from NOAA. The files are also included in the repository, because NOAA replaces older file versions when it publishes updates, and the download links may stop working.
#' 
#' **Code explanation:**
#' 
#' 1. 1st to 3rd lines: `file.exists()` checks whether the `data` folder exists, and `dir.create()` creates it if it is missing.
#' 2. 4th line: `noaa_url` stores the address of NOAA's bulk CSV folder.
#' 3. 5th to 7th lines: `c()` stores the three file names in `file_names`.
#' 4. 8th line: the `for` loop repeats the steps inside `{ }` once for each file name.
#' 5. 9th line: `!file.exists()` is TRUE when the file is not already in the `data` folder, so the download only runs for missing files.
#' 6. 10th and 11th lines: `download.file()` downloads the file from its URL. `paste(..., sep = "")` joins the folder address and the file name with no space between them, which gives the full link. `destfile` sets where the file is saved. `mode = "wb"` writes the file in binary mode, which compressed `.gz` files need on Windows.
#' 
## ----download-data-----------------------------------------------------------------------------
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

#' 
#' ### Reading and joining the raw data
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `read_csv()` reads the raw details file, which has one row per storm event. It can open `.gz` files without unzipping them first. `show_col_types = FALSE` stops `read_csv()` from printing a summary of every column's type.
#' 2. 2nd line: reads the raw fatalities file, which has one row per person who died.
#' 3. 3rd line: reads the raw locations file, which has one row per point along an event's path.
#' 4. 4th line: `joined_data <-` saves the result, and the pipe `%>%` passes `details` to the next step.
#' 5. 5th line: `left_join()` merges `details` with `locations`, using `EVENT_ID` as the common key. It keeps all rows from `details` and brings in the matching rows from `locations`.
#' 6. 6th line: a second `left_join()` merges that result with `fatalities` the same way. Events with no match still appear, with `NA` in the new columns. `relationship = "many-to-many"` tells `left_join()` that I expect some events to have several rows in both tables. Without it, dplyr prints a warning about the repeated rows. The next section checks how much those repeated rows inflate the totals.
#' 7. 7th line: `write_csv()` saves the joined data as `StormEvents_joined_data.csv` in the `data` folder.
#' 
#' The file paths start at the `data` folder inside the project, not at a folder on one specific computer, so the analysis runs on any machine that has the project folder. `cache = TRUE` saves this chunk's result after the first knit, so later knits skip reloading the large details file.
#' 
## ----load-data, cache=TRUE---------------------------------------------------------------------
details    <- read_csv("data/StormEvents_details-ftp_v1.0_d2024_c20261119.csv.gz", show_col_types = FALSE)
fatalities <- read_csv("data/StormEvents_fatalities-ftp_v1.0_d2024_c20261119.csv.gz", show_col_types = FALSE)
locations  <- read_csv("data/StormEvents_locations-ftp_v1.0_d2024_c20261119.csv.gz", show_col_types = FALSE)

joined_data <- details %>%
  left_join(locations, by = "EVENT_ID") %>%
  left_join(fatalities, by = "EVENT_ID", relationship = "many-to-many")

write_csv(joined_data, "data/StormEvents_joined_data.csv")

#' 
#' ### Checking the join
#' 
#' One event can have several location rows and several fatality rows. Because the join matches on `EVENT_ID`, an event with both gets one row for every pairing of a location row and a fatality row in `joined_data`. Before analyzing anything, I compared the row counts and the total direct deaths in the two tables.
#' 
#' **Code explanation:**
#' 
#' 1. 1st to 6th lines: `data.frame()` creates a small comparison table directly from named vectors, with one row for each data set.
#' 2. 2nd line: `dataset` names the two data sets being compared.
#' 3. 3rd line: `nrow()` returns the number of rows in each data set.
#' 4. 4th and 5th lines: `sum()` adds up `DEATHS_DIRECT` in each data set. `na.rm = TRUE` tells `sum()` to ignore missing values.
#' 5. 7th line: `table()` counts how many rows each `EVENT_ID` has, and `max()` returns the largest count. A result of 1 means no event ID repeats, so `details` has exactly one row per event.
#' 
## ----join-check--------------------------------------------------------------------------------
data.frame(
  dataset       = c("details", "joined_data"),
  rows          = c(nrow(details), nrow(joined_data)),
  direct_deaths = c(sum(details$DEATHS_DIRECT, na.rm = TRUE),
                    sum(joined_data$DEATHS_DIRECT, na.rm = TRUE))
)
max(table(details$EVENT_ID))

#' 
#' The details table has one row per event (69,802 rows for 69,802 events). The joined table has extra rows, and each event's deaths are counted once for every repeated row. As a result, its direct death total is 4,852, more than six times the 774 in the details table. This is the duplication that `relationship = "many-to-many"` acknowledges in the join above. Every count of events, deaths, and injuries in Questions 1 to 4 comes from the details table, and I used the joined table only to show the duplication above. All four questions and Figures 1 to 4 use `details` or `details_states`. Figure 5 joins the fatalities file to the details table alone, which does not repeat rows, as its section shows.
#' 
#' ### Cleaning the month variable
#' 
#' `MONTH_NAME` is stored as plain text, so R would sort it alphabetically (April, August, December...). I converted it to a factor with the months in calendar order so tables and plots list the months from January through December.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `details <-` saves the changes to `details`. The pipe `%>%` passes `details` to the next step.
#' 2. 2nd line: `mutate()` changes the existing `MONTH_NAME` column. `factor()` converts it into a factor, which is R's type for categorical variables.
#' 3. 3rd and 4th lines: the `levels` argument sets the order of the categories, so the twelve months follow calendar order.
#' 
## ----clean-months------------------------------------------------------------------------------
details <- details %>%
  mutate(MONTH_NAME = factor(MONTH_NAME,
                             levels = c("January", "February", "March", "April", "May", "June",
                                        "July", "August", "September", "October", "November", "December")))

#' 
#' ### Combining the two heat categories
#' 
#' NOAA records Heat and Excessive Heat as separate event types. Both describe periods of dangerous heat, so keeping them apart would split heat's impact across two categories and make heat look less harmful than it is. In 2024, NOAA recorded 3,171 Heat events and 2,660 Excessive Heat events. I combined them into one "Heat" category with 5,831 events. This choice affects Question 1. Kept separate, each heat type has fewer deaths and injuries than tornadoes, but combined, heat ranks first. The code below prints the health total for each heat type before combining, so this claim can be checked.
#' 
#' NOAA's list has other pairs of related event types, such as Flood and Flash Flood, and Hurricane (Typhoon) and Tropical Storm. I kept NOAA's categories for those pairs. At the end of the Results section, I check whether combining them would change any of the main rankings.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `table()` counts how many events of each type there are, and `[ ]` with the two names keeps only the counts for Heat and Excessive Heat.
#' 2. 2nd line: `table()` counts how many events of each type there are, so the table has one entry per event type. `length()` counts the entries, which gives the number of event types before combining.
#' 3. 3rd line: `heat_check <-` saves the result as a new table, and `%>%` passes `details` to the next step. `details` itself stays unchanged.
#' 4. 4th line: `filter()` with `%in%` keeps only Heat, Excessive Heat, and Tornado events.
#' 5. 5th line: `group_by()` groups the rows by `EVENT_TYPE`.
#' 6. 6th and 7th lines: `summarize()` adds the four death and injury columns within each group. This shows each heat type's health total on its own, next to tornadoes.
#' 7. 8th line: prints `heat_check`. The Limitations section also pulls these totals from it.
#' 8. 9th line: `details <-` saves the changes to `details`, and `%>%` passes `details` to the next step.
#' 9. 10th line: `mutate()` changes the existing `EVENT_TYPE` column. `ifelse()` takes three arguments: a logical test (`EVENT_TYPE == "Excessive Heat"`), the value to use when the test is TRUE (`"Heat"`), and the value to use when it is FALSE (the original `EVENT_TYPE`).
#' 10. 11th line: `length(table())` counts the event types again. It should be one fewer than before.
#' 
## ----combine-heat------------------------------------------------------------------------------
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

#' 
#' Excessive Heat alone has 353 deaths and injuries, and Heat alone has 392. Both are below Tornado's 711, but together they reach 745. Combining the two categories reduces the number of event types from 50 to 49.
#' 
#' ### Creating a total health impact variable
#' 
#' To measure harm to population health, I added direct deaths, indirect deaths, direct injuries, and indirect injuries into one total for each event. NOAA counts a death or injury as direct when the event itself caused it and as indirect when the event caused it less directly. I included both because both are harm the event led to, and leaving out the indirect ones would understate the harm. This total counts a death and an injury the same way, even though a death is more serious. To keep that difference visible, the Question 1 table also shows deaths and injuries in separate columns.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `details <-` saves the changes to `details`, and `%>%` passes `details` to the next step.
#' 2. 2nd and 3rd lines: `mutate()` creates a new variable, `HEALTH_TOTAL`, by adding the four death and injury columns row by row. This gives one total per event.
#' 
## ----health-total------------------------------------------------------------------------------
details <- details %>%
  mutate(HEALTH_TOTAL = DEATHS_DIRECT + DEATHS_INDIRECT +
                        INJURIES_DIRECT + INJURIES_INDIRECT)

#' 
#' ### Converting damage estimates to dollar amounts
#' 
#' NOAA stores property and crop damage as text with a letter for the unit, such as "10.00K" for $10,000, "1.50M" for $1.5 million, and "1.00B" for $1 billion. R cannot add or compare these values while they are text. `sum()` will not work on them, and sorting puts them in alphabetical order, so "1.50M" would come before "10.00K" even though it is 150 times larger. The number alone is also misleading without its unit, since 1.50 million is far more than 10.00 thousand. I converted every value to a full dollar amount so the totals can be added and ranked correctly. Events with no damage estimate stay `NA` instead of becoming 0, because a missing estimate does not mean the event caused no damage. NOAA records events with no damage as "0.00K", so a reported zero and a missing estimate mean different things. Leaving the missing ones as `NA` keeps them out of the totals, so the damage totals in this report count only events with a reported estimate. Before writing the conversion, I checked which unit letters actually appear in the two columns.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `gsub()` performs global substitution, replacing all occurrences of a pattern within each value. The pattern `[0-9.]` is a character class. The square brackets define a set of acceptable characters, and the hyphen defines an inclusive range, so `[0-9.]` matches any digit from 0 to 9 or a decimal point. Replacing those with `""` leaves only the unit letter, and `table()` counts how often each letter appears. This shows which units the function has to handle.
#' 2. 2nd line: does the same for crop damage.
#' 3. 3rd line: `sum(is.na())` counts how many NAs are in `DAMAGE_PROPERTY` before conversion. `is.na()` returns TRUE for each missing value, and `sum()` adds them up, since TRUE counts as 1 and FALSE as 0.
#' 4. 4th line: does the same for `DAMAGE_CROPS`.
#' 5. 5th line: `convert_damage` is created using the `function()` directive and stored as an R object. It has one formal argument, `x`, which stands for the damage column passed in. Writing the steps once as a function means the same conversion runs on both damage columns without repeating the code.
#' 6. 6th line: `gsub()` replaces the pattern `[KMB]`, a character class that matches any one of the letters K, M, or B, with `""`, so the letter is removed. For example, "1.50M" becomes "1.50". `as.numeric()` then coerces that text to the number 1.5, which the next lines multiply by the right amount.
#' 7. 7th to 9th lines: `grepl()` returns a logical vector (TRUE or FALSE) showing whether each value contains that letter. The nested `ifelse()` picks the matching multiplier: 1,000 for K, 1,000,000 for M, and 1,000,000,000 for B.
#' 8. 10th line: multiplies each number by its multiplier, which gives the dollar amount. This is the last line of the function, so it is the value the function returns. A missing value stays `NA`.
#' 9. 11th line: `}` closes the function.
#' 10. 12th to 14th lines: `mutate()` uses `convert_damage()` to create two new numeric variables, `PROPERTY_DMG` and `CROP_DMG`.
#' 11. 15th line: `sum(is.na())` counts how many NAs are in `PROPERTY_DMG` after conversion, which is the number of events with no property damage estimate.
#' 12. 16th line: does the same for `CROP_DMG`.
#' 
## ----convert-damage----------------------------------------------------------------------------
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

#' 
#' The only unit letters are K, M, and B, so the function covers every reported value. The number of missing values after conversion (15,046 and 15,413) matches the number before, so the conversion did not create any new missing values.
#' 
#' ### Keeping only the 50 states and DC
#' 
#' The `STATE` column holds more than the 50 states and DC. It also includes 4 U.S. territories (American Samoa, Guam, Puerto Rico, and the Virgin Islands) and 13 bodies of water, such as the Gulf of Mexico and the Great Lakes. NOAA records storms over water in these marine zones, and most of the events there are marine types, such as Marine Thunderstorm Wind. Question 2 compares states, so a lake, an ocean zone, or a territory does not belong in that comparison. I made a separate data set, `details_states`, that keeps only the 50 states and DC, which leaves 66,388 events. The code lists the places to keep instead of the places to remove, so if a later version of the file adds a new marine zone, it is still left out. The last line prints the 17 removed areas and how many events each had, so the list can be checked. The full `details` table stays unchanged for Questions 1, 3, and 4, because those questions look at event types across the whole database, and harm and damage in territories and coastal waters still count there. This is also why Marine Thunderstorm Wind appears in Question 3 but never in Question 2.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `state.name` is a list of the 50 state names that comes with R. `toupper()` converts them to capital letters to match how NOAA writes `STATE`. `c()` adds "DISTRICT OF COLUMBIA", and the result is saved as `keep_states`.
#' 2. 2nd line: `details_states <-` saves the result as a new data set, so `details` itself stays unchanged.
#' 3. 3rd line: `filter()` with `%in%` keeps only the rows whose `STATE` appears in `keep_states`.
#' 4. 4th line: `nrow()` counts the rows in `details_states`, which is the number of events left for Question 2.
#' 5. 5th line: `table()` counts the events in each place left, and `length()` counts the entries. It should be 51.
#' 6. 6th line: `details$STATE %in% keep_states` is TRUE for rows in the 50 states and DC, and `!` flips TRUE and FALSE, so it is TRUE for the removed areas. Putting that inside `[ ]` keeps only those rows' `STATE` values, and `table()` counts the events in each one. This lists the 17 removed areas and how many events each had.
#' 
## ----filter-states-----------------------------------------------------------------------------
keep_states <- c(toupper(state.name), "DISTRICT OF COLUMBIA")

details_states <- details %>%
  filter(STATE %in% keep_states)

nrow(details_states)
length(table(details_states$STATE))
table(details$STATE[!(details$STATE %in% keep_states)])

#' 
#' ## Results
#' 
#' ### Question 1: Which event types are most harmful to population health?
#' 
#' To answer this question, I added up `HEALTH_TOTAL` (deaths plus injuries) for each event type and ranked the types from most to least harmful. I used the full `details` table, so harm in territories and coastal waters counts too. The table also splits each total into deaths and injuries, because two event types with similar totals can affect people in very different ways. Table 1 and Figure 1 show the 10 most harmful event types. Table 2 ranks event types by deaths alone, because someone focused on preventing deaths would rank them differently.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `health_by_type <-` saves the result, and `%>%` passes `details` to the next step.
#' 2. 2nd line: `group_by()` groups the data by `EVENT_TYPE`, so the next step calculates one result per event type.
#' 3. 3rd to 5th lines: `summarize()` generates summary statistics, one row per event type. `sum()` adds up deaths (direct plus indirect), injuries (direct plus indirect), and the total health impact within each group.
#' 4. 6th line: `arrange()` sorts the rows by `health_total`, and wrapping it in `desc()` sorts them from highest to lowest.
#' 5. 7th line: `as.data.frame()` turns the result into a plain data frame so the next line can give it row names.
#' 6. 8th line: `rownames()` names each row after its event type. This lets the Answer below pull a single number, such as `health_by_type["Heat", "deaths"]`, straight from the data instead of retyping it.
#' 7. 9th to 11th lines: `knitr::kable()` prints the first 10 rows as a formatted table instead of raw console output. `knitr::` calls the function from the knitr package without loading the whole package. `row.names = FALSE` hides the row names, since the event type is already the first column. `col.names` gives the columns readable headings, and `caption` adds a title.
#' 8. 12th to 14th lines: `arrange(desc(deaths))` sorts the event types by deaths alone, `head(..., 5)` keeps the top 5, and `kable()` prints them as a second table.
#' 
## ----q1-table----------------------------------------------------------------------------------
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

#' 
#' **Code explanation:**
#' 
#' 1. Chunk options: `fig.width = 9, fig.height = 5` set the size of the figure in inches.
#' 2. 1st line: `head(health_by_type, 10)` keeps the 10 most harmful event types and saves them as `top10`.
#' 3. 2nd and 3rd lines: to stack deaths and injuries, ggplot2 needs one row for each piece of a bar. `data.frame()` builds two small tables, one with each event type's deaths and one with its injuries, and the `harm` column labels which is which. `rbind()` combines them as rows into one data frame, `fig1_data`, with 20 rows.
#' 4. 4th line: `factor()` with `levels` sets the order of the event types. `rev()` reverses the top 10 order, because `coord_flip()` below draws the first level at the bottom. Reversing it puts Heat at the top.
#' 5. 5th line: sets the order of `harm`. ggplot2 stacks the last level closest to the axis, so listing "Deaths" second puts the deaths at the start of each bar.
#' 6. 6th line: `ggplot()` starts the plot with `fig1_data`. `aes()` maps the event types to the x-axis, the number of people to the y-axis, and `harm` to the fill color.
#' 7. 7th line: `geom_col()` draws bars using the actual values in the data rather than counting rows. Each event type has two rows, so its deaths and injuries stack in one bar.
#' 8. 8th line: `coord_flip()` rotates the plot 90 degrees, so the bars run sideways and the long event type names read left to right.
#' 9. 9th and 10th lines: `scale_fill_manual()` sets the colors, `"firebrick"` for deaths and `"gray75"` for injuries. `breaks` lists deaths first in the legend.
#' 10. 11th and 12th lines: `labs()` sets the title and the axis label. `x = NULL` removes the event type axis title, since the names explain themselves, and `fill = NULL` removes the legend title.
#' 11. 13th line: `theme_minimal()` removes the heavy gray background for a cleaner look.
#' 12. 14th line: `theme(plot.title = element_text(hjust = 0.5))` centers the title.
#' 
## ----q1-plot, fig.width=9, fig.height=5--------------------------------------------------------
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

#' 
#' **Figure 1.** Deaths (red) and injuries (gray), direct and indirect, for the 10 storm event types that harmed the most people in the United States in 2024. Each bar's full length is the combined total. Heat (including Excessive Heat) caused the most combined harm with `r health_by_type["Heat", "health_total"]`, followed closely by tornadoes with `r health_by_type["Tornado", "health_total"]`, but the two harm people differently. Most of the heat bar is deaths, while most of the tornado bar is injuries. After these two, harm drops sharply. Flash Flood's bar is short, but most of it is deaths, which is why it ranks second in Table 2.
#' 
#' **Answer:** Heat (including Excessive Heat) was the most harmful event type in 2024, with `r health_by_type["Heat", "health_total"]` deaths and injuries, followed closely by tornadoes with `r health_by_type["Tornado", "health_total"]`. The two harm people in different ways. Heat caused far more deaths (`r health_by_type["Heat", "deaths"]` vs. `r health_by_type["Tornado", "deaths"]`), while most tornado harm was injuries (`r health_by_type["Tornado", "injuries"]` of `r health_by_type["Tornado", "health_total"]`). Ranked by deaths alone, Flash Flood is second with `r health_by_type["Flash Flood", "deaths"]`, more than twice as many as tornadoes.
#' 
#' ### Question 2: Which event types happen most in which states?
#' 
#' To answer this question, I used `details_states`, which covers the 50 states and DC. For each of these 51 places, I counted how many events of each type were recorded and kept the type with the highest count. I also calculated what percent of each place's events that type made up, which shows how dominant it is. The table lists every place with its most common event type, and Figure 2 shows the five states with the most events for each of the six most common event types.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `table()` takes two variables, state and event type, and creates a two-dimensional contingency table that counts how many events of each type happened in each state. `as.data.frame()` then turns that table into a data frame with one row for each state and event type pair. The count for each pair goes in a column named `Freq`.
#' 2. 2nd line: `rename()` gives the columns clear names, using `new_name = old_name`.
#' 3. 3rd line: `top_type_by_state <-` saves the result, and `%>%` passes `state_type_counts` to the next step.
#' 4. 4th line: `group_by(STATE)` groups the data by state.
#' 5. 5th line: `mutate()` creates `percent`, the share of each state's events that belong to each type. Because the data are still grouped by state, `sum(events)` adds up only that state's events. `round(..., 1)` keeps one decimal place. This step comes before `filter()` so that `sum(events)` still includes every event type in the state.
#' 6. 6th line: `filter(events == max(events))` picks only the row with the highest count within each state. That's the most common event type there.
#' 7. 7th line: `arrange(desc(events))` sorts the states from the most events to the fewest.
#' 8. 8th line: `as.data.frame()` turns the grouped result back into a plain data frame.
#' 9. 9th to 12th lines: `knitr::kable()` prints all 51 rows as a formatted table instead of raw console output. `knitr::` calls the function from the knitr package without loading the whole package. `col.names` gives the columns readable headings, `format.args = list(big.mark = ",")` adds commas to large numbers, and `caption` adds a title.
#' 
## ----q2-table----------------------------------------------------------------------------------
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

#' 
#' **Code explanation:**
#' 
#' 1. Chunk options: `fig.width = 10, fig.height = 10` make the figure big enough for six panels.
#' 2. 1st line: `table(details_states$EVENT_TYPE)` counts how many times each event type occurs in the 50 states and DC. `sort(..., decreasing = TRUE)` orders them from most to least common, `head(..., 6)` keeps the top 6, and `names()` returns just the event type names. They're saved as `top6_types`.
#' 3. 2nd line: `data.frame()` with nothing inside creates an empty data frame, `fig2_data`, that the loop below fills in.
#' 4. 3rd line: the `for` loop repeats the steps inside `{ }` once for each event type in `top6_types`. Each time through, `type` holds the current event type.
#' 5. 4th line: `details_states$EVENT_TYPE == type` gives TRUE for rows of the current type. Putting that inside `[ ]` keeps only those rows' states, saved as `type_states`.
#' 6. 5th line: `table(type_states)` counts how many events of the current type happened in each state. `sort(..., decreasing = TRUE)` orders the states from most to fewest, and `head(..., 5)` keeps the top 5, saved as `top5_states`.
#' 7. 6th to 10th lines: `data.frame()` turns the current type's top 5 into five rows. `names()` gives the state names, and `as.numeric()` gives the counts as plain numbers. `leader` is TRUE only for the state with the most events. `rbind()` adds these rows to the bottom of `fig2_data`.
#' 8. 11th line: `}` closes the loop.
#' 9. 12th line: `paste()` joins each state and event type into one label, such as "TEXAS___Hail". Texas shows up in several panels, and this gives each of its bars a unique name so each panel can sort its own bars.
#' 10. 13th line: `factor()` with `levels` keeps the bars in the order the loop created them. `rev()` reverses that order, because `coord_flip()` below draws the first level at the bottom. Reversing it puts each panel's leading state at the top.
#' 11. 14th line: sets the order of the panels, from the most common event type to the sixth most common.
#' 12. 15th line: `ggplot()` starts the plot with `fig2_data`. `aes()` maps the bar labels to the x-axis, the number of events to the y-axis, and `leader` to the fill color.
#' 13. 16th line: `geom_col()` draws bars using the actual values in the data rather than counting rows.
#' 14. 17th line: `coord_flip()` rotates the plot 90 degrees so the long state names read left to right.
#' 15. 18th line: `facet_wrap(~ EVENT_TYPE)` creates a separate panel for each event type, with `ncol = 2` putting them in two columns. `scales = "free"` lets each panel show only its own states and use its own number scale.
#' 16. 19th line: `scale_x_discrete()` changes the bar labels. `gsub("___.*", "", x)` removes the "___" and everything after it, so only the state name shows.
#' 17. 20th line: `scale_fill_manual()` colors the leading state `"steelblue"` and the other states `"gray80"`. `guide = "none"` hides the legend, since the caption explains the blue.
#' 18. 21st and 22nd lines: `labs()` sets the title and the axis label. `x = NULL` removes the state axis title.
#' 19. 23rd line: `theme_minimal()` removes the heavy gray background for a cleaner look.
#' 20. 24th line: `theme(plot.title = element_text(hjust = 0.5))` centers the title.
#' 
## ----q2-plot-types, fig.width=10, fig.height=10------------------------------------------------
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

#' 
#' **Figure 2.** Number of events in the five states, out of the 50 states and DC, with the most events for each of the six most common storm event types in the U.S. in 2024. The figure has six panels, one per event type, arranged in order from the most common type overall (Thunderstorm Wind) to the sixth most common (Winter Weather). Within each panel, the states run from the most events at the top to the fifth most at the bottom, and the leading state is highlighted in blue. Each bar is one state's count, not the national total. Each panel has its own scale, so compare the pattern within a panel, not the bar lengths across panels. Texas appears in `r sum(fig2_data$STATE == "TEXAS")` of the `r length(top6_types)` panels, more than any other state.
#' 
#' **Answer:** Thunderstorm Wind was the most common event type in `r sum(top_type_by_state$EVENT_TYPE == "Thunderstorm Wind")` of the `r nrow(top_type_by_state)` places (the 50 states and DC). The other 15 places most often recorded events that fit their local climate. In the West, High Wind led in California, Montana, Nevada, and Wyoming, and Heavy Snow led in Colorado, Washington, and Oregon. In the Southwest and the Plains, Heat led in Oklahoma and Arizona, Hail led in Texas and North Dakota, and Drought led in New Mexico. Alaska, Hawaii, and Vermont each had a top event of their own: Blizzard, High Surf, and Winter Weather.
#' 
#' Looking at the same data by event type, Figure 2 shows that the most common event types are not distributed across the country in the same way. Some are concentrated in one or two states. Texas recorded 1,588 Hail events, about twice as many as Kansas (767) or Oklahoma (765), and Heat is even more localized, with Oklahoma (1,479) and Texas (1,164) each recording more than three times as many Heat events as Mississippi (358). Texas also led Flash Flood with 539 events, well ahead of North Carolina (367). Other event types cluster by region. Hail centers on the Plains, and High Wind on the West, led by California (583) and Montana (435). In two event types, the leading state is barely ahead of the next one. Kansas led Thunderstorm Wind with 1,043 events, only 22 more than New York (1,021), and all five of its top states fall between 971 and 1,043. In Winter Weather, New York (283) led Colorado (273) by only 10 events. Thunderstorm Wind occurs at similar levels in many states, which helps explain why it was the most common event type in 36 of the 51 places.
#' 
#' Some states' top types come from thousands of events, while others come from only a handful. Hail in Texas comes from 1,588 events, but Thunderstorm Wind in DC and Rhode Island comes from only 11 events each. In Rhode Island, Heavy Snow and High Wind each had 9 events, so the top type there could easily change in another year.
#' 
#' The percent column in Table 3 shows how dominant each top type is within its state. Thunderstorm Wind made up 60% of Georgia's events, while Heavy Snow made up only 17.6% of Oregon's, so Oregon has no single dominant event type. This column also helps with a limit of the raw counts. States that record more events overall, such as Texas, tend to fill the top spots in Figure 2. The percent column compares each type with that state's own total, so large and small states are on the same scale.
#' 
#' ### Question 3: Which event types are characteristic of which months?
#' 
#' To answer this question, I focused on the 10 most common event types, which together make up about 82% of all events in 2024. Many of the remaining types are rare. Some, such as Lakeshore Flood and Marine Tropical Depression, have only one event all year, so a peak month would say almost nothing about them. For each of the 10 types, I counted the events in each month and found its peak month, the month with the most events. A peak month alone does not show whether an event type happens in one season or all year, so Figure 3 shows the number of events in all 12 months for each of the 10 types, with the peak month highlighted in blue.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `table(details$EVENT_TYPE)` counts the occurrences of each event type. `sort(..., decreasing = TRUE)` orders them from most to least common, `head(..., 10)` keeps the top 10, and `names()` returns just the event type names. They're saved as `top10_types`.
#' 2. 2nd and 3rd lines: `filter()` with `%in%` picks only the events whose type appears in `top10_types`, and saves them as `top_types_data`.
#' 3. 4th line: `table()` takes two variables, event type and month, and creates a two-dimensional contingency table that counts how many events of each type happened in each month. `as.data.frame()` then turns that table into a data frame with one row for each event type and month pair. The count for each pair goes in a column named `Freq`.
#' 4. 5th line: `rename()` gives the columns clear names.
#' 5. 6th and 7th lines: `group_by(EVENT_TYPE)` groups the data by event type, and `filter(events == max(events))` keeps the month with the most events for each type. That's its peak month.
#' 6. 8th line: `arrange(MONTH)` sorts the results in calendar order. This works because `MONTH_NAME` is the factor I created during cleaning.
#' 7. 9th line: `as.data.frame()` turns the grouped result back into a plain data frame.
#' 8. 10th to 13th lines: `knitr::kable()` prints the table with readable column names, commas in large numbers, and a caption.
#' 9. 14th line: `nrow()` counts the rows in `top_types_data` and in `details`. Dividing the first by the second and multiplying by 100 gives the percent of all events that belong to the 10 most common types. `round(..., 1)` keeps one decimal place. R leaves off a decimal that ends in zero, so 82.0 prints as 82.
#' 10. 15th line: `flood_months` stores Flood's number of events in each month. The Answer below uses it to report Flood's January and June counts straight from the data.
#' 
## ----q3-table----------------------------------------------------------------------------------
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

#' 
#' **Code explanation:**
#' 
#' 1. Chunk options: `fig.width = 10, fig.height = 12` make the figure big enough for ten panels.
#' 2. 1st line: `table()` counts how many events of each of the 10 types happened in each month, and `as.data.frame()` turns that into a data frame with one row for each event type and month pair. `%>%` passes it to the next step.
#' 3. 2nd line: `rename()` gives the columns clear names.
#' 4. 3rd line: `group_by(EVENT_TYPE)` groups the rows by event type.
#' 5. 4th line: `mutate()` creates `peak`, which is TRUE for the month with the most events of each type. Because the data are grouped, `max(events)` finds the highest month within each type.
#' 6. 5th line: `as.data.frame()` turns the grouped result back into a plain data frame, saved as `fig3_data`.
#' 7. 6th line: `factor()` with `levels = top10_types` orders the panels from the most common event type to the tenth most common.
#' 8. 7th line: `ggplot()` starts the plot with `fig3_data`. `aes()` maps the months to the x-axis, the number of events to the y-axis, and `peak` to the fill color. `MONTH` keeps the calendar order from the factor I created during cleaning.
#' 9. 8th line: `geom_col()` draws bars using the actual values in the data rather than counting rows.
#' 10. 9th line: `facet_wrap(~ EVENT_TYPE)` creates a separate panel for each event type, with `ncol = 2` putting them in two columns. `scales = "free_y"` gives each panel its own y-axis scale, so rare and common types are both readable.
#' 11. 10th line: `scale_x_discrete()` labels the months with their first letters so the labels fit.
#' 12. 11th line: `scale_fill_manual()` colors the peak month `"steelblue"` and the other months `"gray80"`. `guide = "none"` hides the legend, since the caption explains the blue.
#' 13. 12th and 13th lines: `labs()` sets the title and the axis labels.
#' 14. 14th line: `theme_minimal()` removes the heavy gray background for a cleaner look.
#' 15. 15th line: `theme(plot.title = element_text(hjust = 0.5))` centers the title.
#' 
## ----q3-plot, fig.width=10, fig.height=12------------------------------------------------------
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

#' 
#' **Figure 3.** Number of events per month (January through December) for the 10 most common storm event types in the U.S. in 2024, with each type's peak month highlighted in blue. Each panel has its own y-axis scale, so compare the shape of each pattern, not the bar heights across panels. Three patterns stand out. Winter Weather and Heavy Snow are cold-season events that drop to almost nothing in summer, and High Wind falls to its lowest point in July and August. Thunderstorm Wind, Hail, Heat, Flash Flood, and Marine Thunderstorm Wind are warm-season events, and Heat is the most concentrated, with nearly all of its events in June through August. Flood and Drought happen all year, although Drought is most common in the fall.
#' 
#' **Answer:** Most storm event types follow a clear seasonal pattern. Winter Weather, Heavy Snow, and High Wind peak in January and are least common in summer. Hail and Thunderstorm Wind peak in May, Heat peaks in July, and Flash Flood and Marine Thunderstorm Wind peak in August, all during the warm months. Drought peaks in November. Flood is the exception. It technically peaks in January (`r flood_months["January"]` events), but June is close behind (`r flood_months["June"]`), so it has no single season.
#' 
#' ### Question 4: Do the event types that cost the most also harm the most people?
#' 
#' This is my own question. Question 1 ranked event types by harm to people, but a manager preparing for severe weather also has to plan for repair costs. If the same event types led both rankings, one plan could cover both. To answer it, I added up property and crop damage for each event type, using the dollar amounts created during cleaning, ranked the types from most to least damaging, and compared that ranking with Question 1. I used the full `details` table, and the totals include only events with a reported damage estimate. Table 5 shows damage in millions of dollars and the number of events of each type, so a type with a few very costly events can be told apart from a type with many smaller ones. It also shows how many events of each type have no property damage estimate, because a type with many missing estimates could look cheaper than it really is. Figure 4 plots each event type's damage against its harm to people, so the two rankings can be compared in one picture.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `damage_by_type <-` saves the result, and `%>%` passes `details` to the next step.
#' 2. 2nd line: `group_by()` groups the data by `EVENT_TYPE`.
#' 3. 3rd line: `summarize()` generates summary statistics for each event type. `length(EVENT_ID)` counts the events in each type.
#' 4. 4th line: `is.na()` returns TRUE for each event with no property damage estimate, and `sum()` counts the TRUEs. This gives the number of events of each type with no estimate.
#' 5. 5th and 6th lines: `sum()` adds up property damage and crop damage, and `na.rm = TRUE` tells `sum()` to ignore events with no damage estimate. Dividing by 1,000,000 converts the totals to millions of dollars.
#' 6. 7th line: `mutate()` creates a new variable with the combined property and crop damage for each event type.
#' 7. 8th to 10th lines: `round(..., digits = 1)` rounds each damage column to one decimal place so the table is easier to read.
#' 8. 11th line: `arrange(desc())` sorts the event types from the most damage to the least.
#' 9. 12th line: `as.data.frame()` turns the result into a plain data frame so the next line can give it row names.
#' 10. 13th line: `rownames()` names each row after its event type, the same way as in Question 1.
#' 11. 14th to 18th lines: `knitr::kable()` prints the 10 most damaging event types as a formatted table. `row.names = FALSE` hides the row names, `col.names` gives readable headings, `format.args = list(big.mark = ",")` adds commas to large numbers, and `caption` adds a title.
#' 12. 19th line: `damage_by_type["Heat", c(...)]` uses the row name to print Heat's number of events, number with no estimate, and total damage. Heat is not in the top 10, so this line lets the comparison with Question 1 be checked.
#' 13. 20th line: `details$EVENT_TYPE == "Heat" & details$PROPERTY_DMG == 0` is TRUE for heat events recorded with $0 in property damage. `&` requires both conditions to be TRUE. `sum()` counts them, and `na.rm = TRUE` skips events with no estimate. The count is saved as `heat_zero_damage`.
#' 14. 21st line: prints `heat_zero_damage`.
#' 
## ----q4-table----------------------------------------------------------------------------------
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

#' 
#' **Code explanation:**
#' 
#' 1. Chunk options: `fig.width = 9, fig.height = 6` set the size of the figure in inches.
#' 2. 1st and 2nd lines: `head(..., 10)` takes the top 10 event types from Question 1 and from Question 4, and `c()` combines the two lists. `%in%` checks which event types in `health_by_type` appear in that combined list, and `[ ]` keeps those names. Each type appears only once, even if it is in both top 10 lists. They're saved as `fig4_types`.
#' 3. 3rd to 5th lines: `data.frame()` builds a table with one row per event type. The row names from Questions 1 and 4 pull each type's health total and damage. Dividing the damage by 1,000 converts millions to billions of dollars. The table is saved as `fig4_data`.
#' 4. 6th line: `c()` combines the top 5 event types from each ranking, saved as `top5_either`.
#' 5. 7th line: `ifelse()` gives each event type in `top5_either` its name as a label and gives every other type an empty label `""`. Only the most important points are labeled, so the names don't pile on top of each other.
#' 6. 8th line: `ggplot()` starts the plot with `fig4_data`. `aes()` maps damage to the x-axis, health total to the y-axis, and `label` to the text labels.
#' 7. 9th line: `geom_point()` draws a point for each event type. `color = "steelblue"` sets the color, and `size = 3` makes the points large enough to see.
#' 8. 10th line: `geom_text()` adds the labels. `nudge_y = 30` moves each label up so it does not cover its point, and `hjust = "inward"` pulls labels near the edges toward the center so they don't get cut off.
#' 9. 11th to 13th lines: `labs()` sets the title and the axis labels.
#' 10. 14th line: `theme_minimal()` removes the heavy gray background for a cleaner look.
#' 11. 15th line: `theme(plot.title = element_text(hjust = 0.5))` centers the title.
#' 
## ----q4-plot, fig.width=9, fig.height=6--------------------------------------------------------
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

#' 
#' **Figure 4.** Property and crop damage, in billions of dollars, against deaths and injuries for the `r nrow(fig4_data)` event types that are in the top 10 of either Question 1 or Question 4. The labeled points are in the top 5 of either ranking. No event type sits in the upper right corner, where high damage meets high harm, so event types tend to be high on one measure or the other, not both. Heat sits at the top left, with `r health_by_type["Heat", "health_total"]` deaths and injuries but almost no recorded damage. Hurricanes sit at the far right, with about $`r round(damage_by_type["Hurricane (Typhoon)", "total_millions"] / 1000, 1)` billion in damage but only `r health_by_type["Hurricane (Typhoon)", "health_total"]` deaths and injuries. Tornadoes come closest to being high on both, with `r health_by_type["Tornado", "health_total"]` deaths and injuries and about $`r round(damage_by_type["Tornado", "total_millions"] / 1000, 1)` billion in damage. Damage totals include only events with a reported estimate, so the true costs are likely higher.
#' 
#' **Answer:** Hurricanes caused the most economic damage in 2024 (about $`r round(damage_by_type["Hurricane (Typhoon)", "total_millions"] / 1000, 1)` billion), followed by Flash Floods (about $`r round(damage_by_type["Flash Flood", "total_millions"] / 1000, 1)` billion), Tropical Storms (about $`r round(damage_by_type["Tropical Storm", "total_millions"] / 1000, 1)` billion), and Tornadoes (about $`r round(damage_by_type["Tornado", "total_millions"] / 1000, 1)` billion). How often an event happens does not predict how much it costs. Hurricanes had only `r damage_by_type["Hurricane (Typhoon)", "events"]` events, while Thunderstorm Wind, the most common event type with `r damage_by_type["Thunderstorm Wind", "events"]` events, ranks only `r which(damage_by_type$EVENT_TYPE == "Thunderstorm Wind")`th in damage. The event types that cost the most are mostly not the ones that harm the most people. Flash Flood and Tornado are the only event types in the top four of both rankings. Heat caused the most deaths and injuries but has almost no recorded damage, and missing estimates do not explain this. Of its `r damage_by_type["Heat", "events"]` events, `r heat_zero_damage` were recorded with $0 in property damage, and only `r damage_by_type["Heat", "no_estimate"]` have no estimate. NOAA's damage columns measure harm to property and crops, so they don't capture costs of heat that fall outside those two areas.
#' 
#' ### Checking related event types
#' 
#' In the Data Processing section, I combined Heat and Excessive Heat but kept NOAA's other event types as they are. Two other pairs describe related hazards: Flood and Flash Flood, and Hurricane (Typhoon) and Tropical Storm. To see whether keeping them separate changed my answers, I pulled each event type's health total from Question 1 and damage total from Question 4, then added up each pair.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `pairs` stores the four event types, with each pair next to each other.
#' 2. 2nd to 4th lines: `data.frame()` builds a small table with one row per event type. `health_by_type[pairs, "health_total"]` uses the row names from Question 1 to pull each type's health total, and `damage_by_type[pairs, "total_millions"]` does the same for damage. The table is saved as `pair_check`.
#' 3. 5th to 7th lines: `knitr::kable()` prints `pair_check` with readable headings and a caption.
#' 4. 8th line: `[1:2]` keeps the first two rows (Flood and Flash Flood), and `sum()` adds their health totals.
#' 5. 9th line: `[3:4]` does the same for Tropical Storm and Hurricane (Typhoon).
#' 6. 10th and 11th lines: add up the damage totals for each pair the same way.
#' 
## ----pair-check--------------------------------------------------------------------------------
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

#' 
#' Combined, Flood and Flash Flood have 172 deaths and injuries, and Tropical Storm and Hurricane (Typhoon) have 192. Both would rank below Heat (745), Tornado (711), and Thunderstorm Wind (214), so the top three in Question 1 would not change. In Question 4, the hurricane pair would still rank first (about $9.0 billion) and the flood pair second (about $3.9 billion). Keeping these pairs separate does not change the top results of either question, so I kept NOAA's categories. Heat is the only pair where combining changes which event type ranks first, which is why I list that choice as a limitation below.
#' 
#' ### Where people died
#' 
#' Question 1 showed which event types killed the most people. The fatalities file adds where each person died, which matters for prevention, because a manager can only protect people in the places where they are at risk. This file has one row per person who died, so I joined it to each event's type from the details table using `EVENT_ID`. Each death belongs to exactly one event, so this join does not repeat rows the way the three-file join did. I kept the five most common locations, grouped the rare ones (such as Under Tree, Boating, and Camping) into Other, and kept Unknown as its own group. Figure 5 shows the share of deaths in each location for the six event types with the most deaths.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `fatal_types <-` saves the result, and `%>%` passes `fatalities` to the next step.
#' 2. 2nd line: `select()` keeps only `EVENT_ID` and `EVENT_TYPE` from `details`, and `left_join()` adds each death's event type by matching `EVENT_ID`. `details` already has Heat and Excessive Heat combined.
#' 3. 3rd to 6th lines: `mutate()` creates `LOCATION`. `ifelse()` keeps the location if it is one of the six listed with `%in%`, and otherwise uses "Other".
#' 4. 7th line: `c()` puts the number of rows before and after the join side by side. They should match, which shows the join did not repeat any rows.
#' 5. 8th line: `arrange(desc(deaths))` sorts `health_by_type` by deaths, `$EVENT_TYPE` takes the event type names, and `head(..., 6)` keeps the six deadliest types. They're saved as `top6_deadly`.
#' 6. 9th and 10th lines: `filter()` with `%in%` keeps only deaths from the six deadliest event types, saved as `fig5_deaths`.
#' 7. 11th line: `table()` takes two variables, event type and location, and counts the deaths for each pair. `as.data.frame()` turns that table into a data frame with one row per pair, with the count in a column named `Freq`. This is the same approach as the Question 2 table.
#' 8. 12th line: `rename()` gives the columns clear names.
#' 9. 13th line: `group_by(EVENT_TYPE)` groups the rows by event type.
#' 10. 14th and 15th lines: `mutate()` creates two new variables. Because the data are grouped by event type, `sum(deaths)` adds up only that type's deaths, which is saved as `total`. `percent` divides each location's deaths by that sum and multiplies by 100. This is the same step that made the percent column in Question 2.
#' 11. 16th line: `as.data.frame()` turns the grouped result back into a plain data frame.
#' 12. 17th line: prints the number of deaths in the fatalities file.
#' 13. 18th line: adds up direct and indirect deaths in the details file, to compare with the line above.
#' 
## ----fatality-locations------------------------------------------------------------------------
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

#' 
#' The join kept all `r nrow(fatal_types)` rows. The fatalities file lists `r nrow(fatalities)` deaths and the details file counts `r sum(details$DEATHS_DIRECT + details$DEATHS_INDIRECT)`, so the two files agree almost exactly. The two files are recorded separately, so the totals in Figure 5 can differ from Table 2 by about one death.
#' 
#' **Code explanation:**
#' 
#' 1. Chunk options: `fig.width = 10, fig.height = 5` set the size of the figure in inches.
#' 2. 1st line: `table()` counts the deaths for every event type in `fatal_types`, and `[top6_deadly]` keeps the six deadliest in order. They're saved as `fig5_totals`.
#' 3. 2nd line: `paste()` builds a label for each event type with its number of deaths, such as "Tornado (54 deaths)". `sep = ""` joins the pieces with no extra spaces.
#' 4. 3rd and 4th lines: builds the same label for every row of `fig5_data`. `factor()` with `levels = rev(type_labels)` sets the order of the bars. `coord_flip()` draws the first level at the bottom, so reversing the order puts the deadliest type at the top.
#' 5. 5th to 7th lines: `factor()` sets the order of the locations. ggplot2 stacks the last level closest to the axis, so this order puts Outside/Open Areas at the start of each bar and Unknown at the end.
#' 6. 8th line: `ggplot()` starts the plot with `fig5_data`. `aes()` maps the event type labels to the x-axis, `percent` to the y-axis, and `LOCATION` to the fill color.
#' 7. 9th line: `geom_col()` draws the stacked bars using the actual values in the data. `color = "white"` draws a thin white line between the pieces so neighboring colors are easy to tell apart.
#' 8. 10th and 11th lines: `geom_text()` prints the percent on each piece that is at least 10% of its bar. `ifelse()` gives smaller pieces an empty label so their numbers don't crowd. `round()` drops the decimals, and `position_stack(vjust = 0.5)` centers each label in its piece.
#' 9. 12th line: `coord_flip()` rotates the plot 90 degrees so the bars run sideways and the labels read left to right.
#' 10. 13th to 17th lines: `scale_fill_manual()` sets a color for each location. Other and Unknown are gray so the known locations stand out. `breaks` sets the order of the legend.
#' 11. 18th and 19th lines: `labs()` sets the title, the axis label, and the legend title.
#' 12. 20th line: `theme_minimal()` removes the heavy gray background for a cleaner look.
#' 13. 21st line: `theme(plot.title = element_text(hjust = 0.5))` centers the title.
#' 
## ----fatality-plot, fig.width=10, fig.height=5-------------------------------------------------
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

#' 
#' **Figure 5.** Where people died, as a percent of each event type's deaths, for the six event types with the most deaths in the U.S. in 2024. The number after each event type is its total deaths in the fatalities file, and pieces of at least 10% are labeled. Each event type has its own pattern. Most tornado deaths (`r round(fig5_data$percent[fig5_data$EVENT_TYPE == "Tornado" & fig5_data$LOCATION == "Mobile/Trailer Home"])`%) happened in mobile or trailer homes, and nearly all rip current deaths (`r round(fig5_data$percent[fig5_data$EVENT_TYPE == "Rip Current" & fig5_data$LOCATION == "In Water"])`%) happened in the water. Tropical storm deaths happened most often in permanent homes (`r round(fig5_data$percent[fig5_data$EVENT_TYPE == "Tropical Storm" & fig5_data$LOCATION == "Permanent Home"])`%). Flash flood deaths were spread across permanent homes (`r round(fig5_data$percent[fig5_data$EVENT_TYPE == "Flash Flood" & fig5_data$LOCATION == "Permanent Home"])`%), vehicles (`r round(fig5_data$percent[fig5_data$EVENT_TYPE == "Flash Flood" & fig5_data$LOCATION == "Vehicle/Towed Trailer"])`%), and outdoor areas (`r round(fig5_data$percent[fig5_data$EVENT_TYPE == "Flash Flood" & fig5_data$LOCATION == "Outside/Open Areas"])`%). The location is unknown for `r round(fig5_data$percent[fig5_data$EVENT_TYPE == "Heat" & fig5_data$LOCATION == "Unknown"])`% of heat deaths, so the heat bar says little about where heat deaths happen. Of the heat deaths with a known location, most happened outdoors.
#' 
#' **Takeaway:** The deadliest event types kill people in different places, so preventing deaths takes a different plan for each one. Tornado deaths point to mobile and trailer homes, rip current deaths point to beaches, and flash flood deaths point to homes, roads, and outdoor areas. Heat is the exception. NOAA records no location for most heat deaths, so this data cannot show where to focus heat prevention.
#' 
#' ## Limitations
#' 
#' This analysis covers 2024 only, so the rankings and seasonal patterns may differ in other years. Weather varies a lot from one year to the next. Hurricane damage in this report comes from only `r damage_by_type["Hurricane (Typhoon)", "events"]` events, so a year with fewer or weaker hurricanes reaching land could rank very differently. Longer-term changes in climate, such as rising temperatures, could also change how often events like heat and drought happen over time. Growth in population and building in areas exposed to storms can raise damage costs even when the weather itself does not change.
#' 
#' Some results depend on choices I made during cleaning. Heat ranks first in Question 1 only because I combined Heat and Excessive Heat. Kept separate, each has fewer deaths and injuries than tornadoes (`r heat_check$health_total[heat_check$EVENT_TYPE == "Heat"]` and `r heat_check$health_total[heat_check$EVENT_TYPE == "Excessive Heat"]`, compared with `r heat_check$health_total[heat_check$EVENT_TYPE == "Tornado"]`). The health total also counts a death and an injury the same way, so it does not reflect how much more serious a death is. Damage totals count only events with a reported estimate. Of the `r nrow(details)` events, `r sum(is.na(details$PROPERTY_DMG))` have no property damage estimate and `r sum(is.na(details$CROP_DMG))` have no crop damage estimate, so the true costs are likely higher. This applies even to hurricanes, since `r damage_by_type["Hurricane (Typhoon)", "no_estimate"]` of the `r damage_by_type["Hurricane (Typhoon)", "events"]` hurricane events have no property damage estimate. Questions 2 and 3 count how often each event type occurred, not how much harm it caused, so a state's most common event type or a type's peak month is not necessarily where or when it is most dangerous. The counts are also not adjusted for state size or population, so states that record more events overall, such as Texas, appear more often in Figure 2. In Figure 5, the location is unknown for `r round(fig5_data$percent[fig5_data$EVENT_TYPE == "Heat" & fig5_data$LOCATION == "Unknown"])`% of heat deaths, so the location results do not apply to heat. NOAA continues to revise its records after publication, and these results reflect the version of the files created on November 19, 2026.
#' 
#' ## Session Information
#' 
#' To support reproducibility, I recorded the R version, operating system, and package versions used to produce this report. Packages change over time, and a newer version of dplyr or readr could print different messages or handle the data differently. With this record, anyone rerunning the report can match my setup or explain a difference in their results.
#' 
#' **Code explanation:**
#' 
#' 1. 1st line: `sessionInfo()` records the details of the active R session automatically, instead of them being written down by hand. It prints the R version, the operating system, and the version of every package loaded in the current session.
#' 
## ----session-info------------------------------------------------------------------------------
sessionInfo()

#' 
#' 
#' 
#' 
