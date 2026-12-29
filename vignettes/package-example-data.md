Package example data
================

The four workflow guides use the same dataset, `news_example`. This
guide shows what is saved in each part, how the archive records became a
pool of eligible articles, and how two readers can share a page. You can
run the entire guide offline.

## Load the example and inspect the totals

The example covers 26 August 2026 UTC. It includes a single reader who
draws five articles and a separate sample of three readers who draw
five, four and three articles respectively.

The package includes the day’s inventory and recorded results in
`news_example`. After `library(newsdragger)`, you can inspect the data
offline. Run `?news_example` for the dataset documentation.

``` r
library(newsdragger)
# An optional local RDS holds the original responses, including text.
stopifnot(!(params$live && nzchar(params$recording)))
saved_run <- if (nzchar(params$recording)) readRDS(params$recording) else news_example
# Inspect the four parts of the bundled list before choosing one.
names(news_example)
```

    ## [1] "inventory"  "totals"     "individual" "sample"

``` r
news_example$totals
```

    ##       urls publishers
    ##      56370       5033

The [data preparation
script](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/data-raw/news_example.R)
uses `build_inventory()` to read all 96 quarter-hour GDELT archives for
26 August 2026 UTC. It counts URLs mentioning the US, then keeps the
URLs from Fox News and CNN for these examples.

The `inventory` and `totals` describe the inputs. The `individual` and
`sample` objects contain the recorded results for the two workflows.

## Inventory for the day

``` r
names(news_example$inventory)
```

    ## [1] "day"      "country"  "coverage" "articles"

``` r
news_example$inventory[c("day", "country")]
```

    ## $day
    ## [1] "2026-08-26"
    ##
    ## $country
    ## [1] "US"

``` r
head(news_example$inventory$coverage, 1)
```

    ##       archive_id matches
    ## 1 20260826000000     659

``` r
# Print the first article as a list so the full URL fits on its own line.
as.list(news_example$inventory$articles[1, ])
```

    ## $archive_id
    ## [1] "20260826001500"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/entertainment/dolly-parton-all-american-heart-country-icon-forged-special-bond-us-military"

`coverage` counts all US matches in each archive. The first quarter-hour
had 659 matches. The first URL from either selected outlet appears in
the next archive, at 00:15 UTC.

## How the draw works

The `archive_id` comes from the archive filename. For example,
`20260826001500.gkg.csv.zip` identifies the 00:15 UTC archive on 26
August 2026. Each URL keeps its first matching archive ID. The timestamp
records archive inclusion, not publication time.

**We sample distinct URLs across the entire day.** We combine the
location matches from all 96 archives, remove duplicate URLs and apply
each reader’s diet. We never draw archives or impose a quota per
archive. By default, each eligible URL has the same chance on each draw
while it remains in the pool. Each reader starts with a fresh pool.

## Individual results

Each row of `individual` represents one draw. The package records the
first paragraph, the complete character count and any error. Here is the
first row of the bundled metadata. The complete records follow below.

``` r
as.list(news_example$individual[1, ])
```

    ## $archive_id
    ## [1] "20260826010000"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5864
    ##
    ## $first_paragraph
    ## [1] "Arizona GOP U.S. congressional candidate Dr. Zuhdi Jasser discusses the harmful rhetoric of Michigan U.S. Senate candidate Abdul El-Sayed and New York City Mayor Zohran Mamdani on ‘Life, Liberty & Levin.’"

## Sample assignments and pages

The sample stores two tables linked by `url`. Select the first page and
find every reader who drew it.

``` r
group <- news_example$sample
names(group)
```

    ## [1] "assignments" "pages"

``` r
page <- group$pages[1, ]
assigned <- group$assignments[group$assignments$url == page$url, ]
# Check the URL and both assignments.
unique(assigned$url)
```

    ## [1] "https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing"

``` r
assigned
```

    ##   reader draw     archive_id   publisher
    ## 1      A    1 20260826233000 foxnews.com
    ## 8      B    3 20260826233000 foxnews.com
    ##                                                                                                    url
    ## 1 https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing
    ## 8 https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing

The two assignments point to one row in `pages`.

``` r
as.list(page)
```

    ## $url
    ## [1] "https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 7088
    ##
    ## $first_paragraph
    ## [1] "Dolly Parton, the Grammy-winning singer, songwriter and philanthropist whose career spanned over six decades, has died at age 80."

Reader A drew this page first and reader B drew it third. Both share the
same retrieval result of 7,088 characters. An `NA` in `error` means the
extraction returned paragraphs.

## Inspect the retrieval records

The two runs used different seeds and selected 16 distinct pages. The
default display includes the first paragraph from each page. To read
full paragraphs, use a local recording or set `live = TRUE` to request
those pages.

``` r
recorded <- saved_run$individual
shared_pages <- saved_run$sample$pages
if (params$live) {
  # Only request URLs that were actually selected in the example.
  recorded <- fetch_articles(recorded[c("archive_id", "publisher", "url")])
  recorded$characters <- nchar(recorded$text)
  shared_pages <- fetch_sample(group$assignments)$pages
  shared_pages$characters <- nchar(shared_pages$text)
}
```

## Read every field from the retrieval

**Extraction backend.** NewsDragger uses R’s `xml2` package and its
libxml2 parser. `fetch_articles()` reads the HTML with
`xml2::read_html()`. `article_text()` selects paragraphs inside article
elements with XPath `//article//p`. If none exist, it uses `//p` across
the page. It trims whitespace, drops empty paragraphs and joins the rest
with blank lines. JavaScript does not run. Captions and other page
content can appear in the output.

The bundled `first_paragraph` is the first paragraph returned by the
extractor for each URL. `characters` counts the complete extraction.
Live runs and [local
recordings](https://github.com/AI-Pop-Up-Lab/newsdragger#read-the-complete-extracted-text)
use `cat(row$text)` to print the full response with its paragraph
breaks.

``` r
for (i in seq_len(nrow(recorded))) {
  row <- recorded[i, ]
  if ("text" %in% names(row)) {
    print(as.list(row[setdiff(names(row), "text")]))
    cat(row$text, "\n")
  } else {
    print(as.list(row))
  }
}
```

    ## $archive_id
    ## [1] "20260826010000"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5864
    ##
    ## $first_paragraph
    ## [1] "Arizona GOP U.S. congressional candidate Dr. Zuhdi Jasser discusses the harmful rhetoric of Michigan U.S. Senate candidate Abdul El-Sayed and New York City Mayor Zohran Mamdani on ‘Life, Liberty & Levin.’"
    ##
    ## $archive_id
    ## [1] "20260826101500"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/opinion/aoc-says-woke-1-crazy-democrats-owe-voters-explanation"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5711
    ##
    ## $first_paragraph
    ## [1] "Justine Brooke Murray joins guest host Paul Gleiser on Fox Across America to give her take on why the Democratic Party's embrace of socialist policies and ideas will ultimately hurt them in November's midterm elections. "
    ##
    ## $archive_id
    ## [1] "20260826210000"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/media/wounded-marines-relive-harrowing-kabul-airport-attack-explosive-fox-nation-documentary"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5005
    ##
    ## $first_paragraph
    ## [1] "‘The Ambush at Abbey Gate: The Afghanistan Withdrawal’ is now streaming on Fox Nation."
    ##
    ## $archive_id
    ## [1] "20260826200000"
    ##
    ## $publisher
    ## [1] "cnn.com"
    ##
    ## $url
    ## [1] "https://us.cnn.com/2026/08/26/politics/guillotine-near-us-capitol-philan-tam-duy-le"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 3956
    ##
    ## $first_paragraph
    ## [1] "A man arrested with a guillotine in the bed of his pickup truck near the US Capitol told officers it was “the real deal,” according to an affidavit."
    ##
    ## $archive_id
    ## [1] "20260826101500"
    ##
    ## $publisher
    ## [1] "foxnews.com"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/food-drink/dog-treat-founder-eats-her-own-products-even-packs-them-her-kids-lunches"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5412
    ##
    ## $first_paragraph
    ## [1] "Sarah Goldberger, New York-based founder and CEO of Lord Jameson, tells Fox News Digital how ingredients like blueberries create colorful canine snacks and demonstrates the quality of the products by eating one herself."

The same extraction backend handles the distinct URLs shared by readers.

``` r
for (i in seq_len(nrow(shared_pages))) {
  row <- shared_pages[i, ]
  if ("text" %in% names(row)) {
    print(as.list(row[setdiff(names(row), "text")]))
    cat(row$text, "\n")
  } else {
    print(as.list(row))
  }
}
```

    ## $url
    ## [1] "https://www.foxnews.com/opinion/why-dolly-parton-could-bring-together-americans-agree-almost-nothing"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 7088
    ##
    ## $first_paragraph
    ## [1] "Dolly Parton, the Grammy-winning singer, songwriter and philanthropist whose career spanned over six decades, has died at age 80."
    ##
    ## $url
    ## [1] "https://radio.foxnews.com/2026/08/26/is-foreign-cash-influencing-influencers/"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 1275
    ##
    ## $first_paragraph
    ## [1] "A sweeping crackdown on hidden foreign funding could soon force social media influencers to expose who is paying them to shape American politics following newly introduced House legislation.Congresswoman Anna Paulina Luna (R-FL)joins to discuss the Foreign Agents Registration Act and how overseas adversaries manufacture political polarization, why her new bill has gained strong bipartisan support, and how the Department of Justice plans to enforce compliance."
    ##
    ## $url
    ## [1] "https://edition.cnn.com/2026/08/25/science/spacex-launch-site-louisiana"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5325
    ##
    ## $first_paragraph
    ## [1] "SpaceX on Tuesday unveiled plans to construct a massive, $100 billion spaceport in Louisiana, where the company plans to launch its gargantuan Starship rocket thousands of times per year."
    ##
    ## $url
    ## [1] "https://www.foxnews.com/politics/democratic-newcomer-scores-runoff-upset-oklahoma-vows-impeach-trump-elected"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 4076
    ##
    ## $first_paragraph
    ## [1] "Rep. John James, R-Mich., joins 'Saturday in America' to discuss Michigan Senate candidate Abdul El-Sayed's controversial comments and state charges against noncitizens who voted."
    ##
    ## $url
    ## [1] "https://www.cnn.com/2026/08/26/middleeast/former-israeli-hostage-evyatar-david-hamas-captivity-intl"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5811
    ##
    ## $first_paragraph
    ## [1] "One year ago, Evyatar David appeared in a Hamas propaganda video, weak and skeletal, gripping a shovel in a concrete tunnel and digging what he said was his own grave."
    ##
    ## $url
    ## [1] "https://www.foxnews.com/us/illegal-immigrant-charged-abusing-kids-setting-fire-house-mental-health-defense"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 4937
    ##
    ## $first_paragraph
    ## [1] "Meliza Campos-Sanchez was arrested on arson, child abuse and child neglect charges after a fire at her Miami, Florida home. (Instagram / @melizacsanchez)"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/entertainment/dolly-parton-life-own-words-smoky-mountains-poverty-country-music-immortality"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 12202
    ##
    ## $first_paragraph
    ## [1] "Fox News senior national correspondent William La Jeunesse goes through the legacy of country music legend Dolly Parton on 'The Story.'"
    ##
    ## $url
    ## [1] "https://www.foxnews.com/outkick-analysis/newly-released-texts-confirm-anthony-fauci-other-experts-always-knew-mask-mandates-wouldnt-work"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 9286
    ##
    ## $first_paragraph
    ## [1] "Newly obtained text messages from Dr. Anthony Fauci's device reveal private concerns about the safety of the COVID-19 vaccine during pregnancy, according to Sen. Ron Johnson. The documents contradict Fauci's public claims that the vaccine was safe and effective."
    ##
    ## $url
    ## [1] "https://edition.cnn.com/science/ganges-shark-indonesia-spc-c2e"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 7911
    ##
    ## $first_paragraph
    ## [1] "EDITOR’S NOTE:  Call to Earth is a CNN editorial series committed to reporting on the environmental challenges facing our planet, together with the solutions. Rolex’s Perpetual Planet Initiative has partnered with CNN to drive awareness and education around key sustainability issues and to inspire positive action."
    ##
    ## $url
    ## [1] "https://us.cnn.com/2026/08/26/business/iran-sanctions-treasury-economic-outcast"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 5519
    ##
    ## $first_paragraph
    ## [1] "Iran’s status as an economic outcast is nothing new. It’s been a pariah in the eyes of much of the world for literally decades."
    ##
    ## $url
    ## [1] "https://www.cnn.com/2026/08/25/politics/south-carolina-georgia-oklahoma-takeaways"
    ##
    ## $error
    ## [1] NA
    ##
    ## $characters
    ## [1] 7666
    ##
    ## $first_paragraph
    ## [1] "President Donald Trump demonstrated his might with Republican primary voters Tuesday in South Carolina, as Darline Graham — the sister of the late Sen. Lindsey Graham and the president’s pick in the state’s special Senate primary runoff — claimed the GOP nomination."

## Reproduce this guide

For all extracted paragraphs, follow the [local recording
instructions](https://github.com/AI-Pop-Up-Lab/newsdragger#read-the-complete-extracted-text).
Pass the absolute file path as `params = list(recording = path)` to
render the same responses without new publisher requests.

With newsdragger 0.1.6 or later, knitr, rmarkdown and Pandoc installed,
run
`rmarkdown::render("vignettes/package-example-data.Rmd", "github_document")`
from the repository root.
