Single persona example, step by step
================

Follow one reader who draws five articles from Fox News and CNN on 26
August 2026. **Single persona** means the five draws belong to one
reader. **Step by step** means we call the functions behind
`collect_news()` separately, so you can check archive coverage, inspect
the eligible URLs and see how weighting changes the draw.

We finish by comparing the result with the one-call workflow and
inspecting the retrieval outcome for every selected URL.

This guide uses the bundled day of news and runs offline by default. See
[Package example
data](https://github.com/AI-Pop-Up-Lab/newsdragger/blob/main/vignettes/package-example-data.md)
for a tour of `news_example` and the recorded results.

## Run the workflow

We’ll build one reader’s daily pool, verify the inputs, then draw five
URLs. We’ll compare two weighting choices before retrieving any pages.

We pool distinct URLs across all 96 archives for the UTC day. Each
reader draws uniformly without replacement from their eligible URLs by
default. The `archive_id` records the first matching archive for each
URL.

### 1. Define the reader and time window

Start with the two domains and check the first and last archive
filenames.

``` r
library(newsdragger)
# Use an alternative recording only if a path is supplied.
stopifnot(!(params$live && nzchar(params$recording)))
saved_run <- if (nzchar(params$recording)) readRDS(params$recording) else news_example
day <- "2026-08-26"
# The diet lists allowed domains. It sets no quota for either outlet.
reader <- list(country = "US", diet = c("foxnews.com", "cnn.com"), k = 5L)
archives <- archive_urls(day)
# Check both ends of the window before downloading anything.
basename(archives[c(1, length(archives))])
```

    ## [1] "20260826000000.gkg.csv.zip" "20260826234500.gkg.csv.zip"

### 2. Read the metadata

The next block rebuilds the example from GDELT. Enable live mode to
download about 501 MiB of compressed metadata. The first call reads all
96 archives. The second inspects one cached ZIP with the same parser.
Neither call visits publishers.

``` r
if (params$live) {
  # Choose a persistent directory so a second run can reuse completed ZIPs.
  cache <- file.path(path.expand("~"), "gdelt-cache")
  inventory <- build_inventory(day, reader$country, cache)
  first <- read_gkg(file.path(cache, basename(archives[1])), reader$country)
  # Inspect the first quarter-hour separately from the whole day.
  print(c(first_archive = nrow(first), distinct_urls = nrow(inventory$articles),
          sources = nrow(publishers(inventory))))
}
```

``` r
if (!params$live) {
  # These counts come from the original metadata run.
  news_example$inventory$coverage[1, ]
  news_example$totals
}
```

    ##       urls publishers
    ##      56370       5033

The parser takes the publisher from field 4 and the URL from field 5. It
looks for a literal `#US#` in field 11. An international page that
mentions the US can qualify. We keep the first occurrence of each URL.

For offline use the package ships all 96 match counts and **only the 207
URLs in this reader’s diet**. The offline branch leaves a live inventory
untouched.

``` r
if (!params$live) {
  # The inventory contains the metadata used for sampling.
  inventory <- news_example$inventory
}
```

Check the first three counts from the inventory we just loaded.

``` r
head(inventory$coverage, 3)
```

    ##       archive_id matches
    ## 1 20260826000000     659
    ## 2 20260826001500     657
    ## 3 20260826003000     660

### 3. Check every archive

Compare the actual timestamps with the expected sequence, then plot the
number of matching rows per archive to see when coverage was busiest.

``` r
coverage <- inventory$coverage
# Compare timestamps in order. A count of 96 alone could hide duplicates.
stopifnot(identical(coverage$archive_id, substr(basename(archives), 1, 14)))
c(archives_checked = nrow(coverage), matching_rows = sum(coverage$matches))
```

    ## archives_checked    matching_rows
    ##               96            56370

``` r
plot((seq_along(archives) - 1) / 4, coverage$matches, type = "h",
     xlab = "Hour (UTC)", ylab = "Matching rows", col = "#176967", lwd = 2)
```

<figure>
<img src="steps_files/figure-gfm/coverage-1.png"
alt="US metadata matches per quarter-hour, before restricting publishers." />
<figcaption aria-hidden="true">US metadata matches per quarter-hour,
before restricting publishers.</figcaption>
</figure>

### 4. Inspect the reader’s choices

Find the exact domain for Fox News, then count how many distinct URLs
each source contributes to the reader’s pool.

``` r
# Search is forgiving. Eligibility uses the exact domain shown in the result.
publishers(inventory, "Fox News")
```

    ##     publisher count
    ## 1 foxnews.com   105

``` r
pool <- candidates(inventory, reader$diet)
table(pool$publisher)
```

    ##
    ##     cnn.com foxnews.com
    ##         102         105

Fox News supplies 105 of 207 URLs. Its chance on the first draw is
105/207, about 51%. The second draw depends on which URL left the pool.

### 5. Draw five URLs

Use a fixed seed so you can compare this draw with the master function.

``` r
# Set the seed immediately before the draw, as in the one-call guide.
set.seed(26)
draw <- sample_articles(inventory, reader$diet, reader$k)
stopifnot(nrow(draw) == reader$k, !anyDuplicated(draw$url))
```

#### Check the draw

Check the number of draws and the column types before retrieving the
articles.

``` r
dim(draw)
```

    ## [1] 5 3

``` r
vapply(draw, typeof, character(1))
```

    ##  archive_id   publisher         url
    ## "character" "character" "character"

``` r
draw$archive_id
```

    ## [1] "20260826010000" "20260826101500" "20260826210000" "20260826200000"
    ## [5] "20260826101500"

Draws 2 and 5 both came from the 10:15 UTC archive. Their URLs differ,
so both count toward this reader’s five distinct articles.

#### Compare the two ways to draw

Reset the seed before the one-call version. An exact match checks the
archive IDs, publishers, URLs and their order.

``` r
set.seed(26)
direct <- collect_news(day, reader$diet, reader$k, country = reader$country,
                       inventory = inventory)
# The one-call result adds reader and draw identifiers to the metadata.
# Ignore the inventory row names when comparing the selected columns.
rownames(draw) <- NULL
identical(draw, direct$selections[names(draw)])
```

    ## [1] TRUE

``` r
is.null(direct$pages)
```

    ## [1] TRUE

The sample contains four Fox News URLs and one CNN URL. When comparable
article view counts are available, use them as `popularity_weights`.
Each article’s chance is its share of all remaining eligible views.
Summing those chances by publisher gives the publisher’s share.

The package does not include view counts. This optional example gives
one URL four times the weight of each other URL to illustrate the
effect. It leaves the recorded draw unchanged and makes no web requests.

``` r
scores <- setNames(rep(1, nrow(pool)), pool$url)
scores[1] <- 4
# Compare the chance of each publisher on the first draw.
tapply(scores / sum(scores), pool$publisher, sum)
```

    ##     cnn.com foxnews.com
    ##   0.4857143   0.5142857

``` r
set.seed(26)
alternative <- sample_articles(inventory, reader$diet, reader$k,
                               popularity_weights = scores)
alternative[c("publisher", "url")]
```

    ##       publisher
    ## 1   foxnews.com
    ## 62  foxnews.com
    ## 183 foxnews.com
    ## 167     cnn.com
    ## 67  foxnews.com
    ##                                                                                                                      url
    ## 1     https://www.foxnews.com/entertainment/dolly-parton-all-american-heart-country-icon-forged-special-bond-us-military
    ## 62                                https://www.foxnews.com/opinion/aoc-says-woke-1-crazy-democrats-owe-voters-explanation
    ## 183 https://www.foxnews.com/media/wounded-marines-relive-harrowing-kabul-airport-attack-explosive-fox-nation-documentary
    ## 167                                  https://us.cnn.com/2026/08/26/politics/guillotine-near-us-capitol-philan-tam-duy-le
    ## 67           https://www.foxnews.com/food-drink/dog-treat-founder-eats-her-own-products-even-packs-them-her-kids-lunches

### 6. Retrieve the five articles

The offline table uses the stored responses for the original seed-26
draw. A live run measures the current pages instead.

``` r
if (params$live) {
  recorded <- fetch_articles(draw, timing = TRUE)
} else {
  # Check that the saved results belong to this draw.
  recorded <- saved_run$individual
  stopifnot(identical(draw$url, recorded$selections$url))
}
names(recorded)
```

    ## [1] "selections" "pages"

``` r
recorded$selections
```

    ##       reader draw     archive_id   publisher
    ## 1 individual    1 20260826010000 foxnews.com
    ## 2 individual    2 20260826101500 foxnews.com
    ## 3 individual    3 20260826210000 foxnews.com
    ## 4 individual    4 20260826200000     cnn.com
    ## 5 individual    5 20260826101500 foxnews.com
    ##                                                                                                                     url
    ## 1 https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb
    ## 2                                https://www.foxnews.com/opinion/aoc-says-woke-1-crazy-democrats-owe-voters-explanation
    ## 3  https://www.foxnews.com/media/wounded-marines-relive-harrowing-kabul-airport-attack-explosive-fox-nation-documentary
    ## 4                                   https://us.cnn.com/2026/08/26/politics/guillotine-near-us-capitol-philan-tam-duy-le
    ## 5           https://www.foxnews.com/food-drink/dog-treat-founder-eats-her-own-products-even-packs-them-her-kids-lunches

The five distinct URLs each have one row in `pages`. Match on `url` to
link the text or error to the corresponding draw.

``` r
print(recorded$pages)
```

    ##                                                                                                                     url
    ## 1 https://www.foxnews.com/media/california-school-district-sued-field-trip-mosque-students-allegedly-donned-muslim-garb
    ## 2                                https://www.foxnews.com/opinion/aoc-says-woke-1-crazy-democrats-owe-voters-explanation
    ## 3  https://www.foxnews.com/media/wounded-marines-relive-harrowing-kabul-airport-attack-explosive-fox-nation-documentary
    ## 4                                   https://us.cnn.com/2026/08/26/politics/guillotine-near-us-capitol-philan-tam-duy-le
    ## 5           https://www.foxnews.com/food-drink/dog-treat-founder-eats-her-own-products-even-packs-them-her-kids-lunches
    ##   error
    ## 1  <NA>
    ## 2  <NA>
    ## 3  <NA>
    ## 4  <NA>
    ## 5  <NA>
    ##                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     text
    ## 1                                                                                  A group of multi-faith parents has filed a joint lawsuit against Palo Alto Unified School District in California and Palo Alto High School's principal Brent Kline over a field trip to a local mosque last year.\nAccording to the August 7 lawsuit, as part of the school's Social Justice Pathway curriculum, students took a tour of a mosque hosted by the Muslim Community Association and took part in several religious activities and were allegedly encouraged to don religious garb without parental consent.\n"During the Fall 2025 mosque visit, students who were minors allegedly were provided with Muslim religious attire and encouraged to wear it while on site," the complaint read. "During that visit, students allegedly were provided with Qurans and taught that Islam, in particular, promotes social justice."\nTEXAS TEEN TELLS CONGRESS HE RECEIVED DEATH THREATS AFTER REVEALING ISLAMIC BOOTH AT HIGH SCHOOL\n"The field-trip activities allegedly included observation of a Dhuhr prayer, discussion of the meaning of worship, and engagement with participants in the Noor Hifz Academy, the host institution’s religious youth program in which Islamic students memorize the Quran," the complaint continued. "Female students were provided hijabs to wear and that all students were gifted Qurans to take home for personal use."\nThe lawsuit, which was filed by a group of Jewish, Hindu and Zoroastrian parents, also claimed that students spoke to Zahra Billoo, the executive director of the Bay Area office of the Council on American-Islamic Relations, who has come under controversy for making allegedly antisemitic statements in the past.\nIn a comment to Fox News Digital, David Rosenberg-Wohl, who is representing the parents, said that the issue at hand is a public school like Palo Alto High School specifically promoting Islam in its Social Justice Pathway curriculum.\n"In effect, kids are being told that if they are progressive and interested in social justice, Islam is the faith for them. That is not the business of a public school. It's not an issue of religion v. religion. It's an American one. The separation of church and state is a bedrock issue here," Rosenberg-Wohl said.\nFORT WORTH PRINCIPAL PICK FACES BACKLASH, INVESTIGATION OVER SOCIAL MEDIA POSTS DEFENDING SHARIA LAW\nThe Muslim Community Association stood by its original statement, saying that the organization was "deeply concerned" over the lawsuit.\n"Treating students' exposure to ordinary Muslim faith and practice as inherently coercive or threatening risks reinforcing the very Islamophobia and misunderstanding that that educational engagement should help overcome," the group told Fox News Digital.\nPalo Alto Unified Superintendent Jason Glass informed Fox News Digital that he is reviewing the allegations but "will not comment further on pending litigation."\nThough some parents were upset by the field trip, some students appeared to defend the outing, suggesting that the grievances were exaggerated.\nStudent newspaper "The Paly Voice" editor-in-chief Juni Thurston disputed claims that female students were forced to don hijabs and that students were indoctrinated with Islamic beliefs on these trips.\nDEARBORN SCHOOLS APOLOGIZE AFTER 200-PLUS STUDENTS MISTAKENLY SERVED PORK DURING RAMADAN\n"The vast majority of the people demonizing the teachers who arranged and chaperoned this field trip simply don’t know them," Thurston wrote in an op-ed for the campus newspaper. "The idea that they would be working to indoctrinate students into Islam, or any religion, is an idea extremely foreign to me as a student who has had them as my teachers for the past two years. But this narrative is nonetheless dominating media coverage of the event."\nHowever, she acknowledged concerns over Billoo's presence on the field trip and agreed that she should not have been part of the experience, though her role was "limited."\nIn a comment to Fox News Digital, the Foundation for Individual Rights and Expression (FIRE) Vice President of Strategic Initiatives Adam Goldstein said that if students were compelled to don religious garb, this would be in violation of the First Amendment.\nCLICK HERE TO DOWNLOAD THE FOX NEWS APP\n"Just as the First Amendment prevents public schools from forcing students to pledge allegiance to the flag, it prevents those schools from compelling them to wear religious attire. If students were required to do that as part of a curricular field trip, it would conflict with the First Amendment's bar on compelled speech," Goldstein said.
    ## 2 "Woke 1 was crazy."\nNew York Democrat Rep. Alexandria Ocasio-Cortez recently borrowed the phrase from New York City Councilman Chi Ossé to describe the politics of 2020. "Woke 1" gives Democrats a convenient way to put ideas such as defunding the police and abolishing prisons in the past. That was then. This is now. There’s a psychological term for this kind of separation: compartmentalization.\nConsider how compartmentalization works in ordinary life. A married man can have a wife and children at home and a girlfriend on the side, keeping the two lives separate enough that he rarely confronts the contradiction. Compartmentalization allows us to separate conflicting parts of our lives rather than reconcile them.\nALEXANDRIA OCASIO-CORTEZ SHRUGS OFF PAST 'DEFUND THE POLICE' COMMENTS, JOKING 'WOKE 1 WAS CRAZY'\nThat appears to be what Democrats are trying to do with 2020. There is the Democratic Party of 2020, when progressive ideas that once sat outside the mainstream suddenly gained influence. Then there is the Democratic Party of 2026, talking about affordability, economic populism and winning back voters who recoiled from the cultural politics of the past several years. "Woke 1" puts a neat dividing line between them. Changing your mind requires confronting what you once believed. Compartmentalization doesn’t.\nMany political beliefs in 2020 became tests of character. They didn’t just say what you believed. They said what kind of person you were. If people you dismissed six years ago turned out to have a point, you have more to reconsider than a policy. Maybe you were too certain. Maybe you mistook disagreement for prejudice.\nOr you can call the whole thing "Woke 1."\nExcept 2020 didn’t simply happen to the Democratic Party. Politicians embraced ideas, activists pushed them, and institutions decided which arguments deserved a hearing and which could be dismissed. People who challenged the prevailing views sometimes paid a price for it. Calling all of this "Woke 1" makes those choices sound like the product of a strange moment everyone has since outgrown.\nAOC'S ATTEMPT TO DISMISS 'WOKE 1' AS 'CRAZY' DRAWS CRITICISM FROM LEFT-LEANING OUTLETS\nIf Democrats now reject positions they embraced or tolerated in 2020, voters can reasonably expect an explanation. The key question is whether Democrats changed their minds or discovered that voters had.\nThere is nothing shameful about changing your mind. Real change requires connecting what you believed then with what you believe now and acknowledging where you got it wrong. Without that reckoning, voters are left to wonder whether the beliefs changed or the incentives did.\nDNC’S 192-PAGE AUTOPSY SOUNDS LIKE BAD THERAPY. DEMOCRATS STILL HAVE A BIG PROBLEM\nDemocrats can compartmentalize 2020. Voters don’t have to.\nA candidate may regard a six-year-old position as ancient history, but an opponent can revive it with an old interview, campaign questionnaire or social media post. "That was then" invites an obvious response: Yes, but that was you.\nDEMOCRATIC SENATE CANDIDATE CALLED FOR MASS RELEASE OF CRIMINALS DURING PRISON ABOLITION WEBINAR\nDemocrats aren’t unique in doing this. Every political party finds ways to distance itself from positions that become inconvenient. But 2020 poses a particular problem because so many political beliefs became tied to moral identity. Giving up a position can feel like admitting something about yourself, not just admitting that a policy was wrong.\nIf Democrats now reject positions they embraced or tolerated in 2020, voters can reasonably expect an explanation. The key question is whether Democrats changed their minds or discovered that voters had.\nThere is a way out. Democrats could acknowledge that 2020 drew attention to genuine problems while also producing bad ideas. They could concede that some rhetoric went too far and that some people were treated unfairly for challenging the prevailing consensus. That doesn’t require abandoning concern about racism, police misconduct or inequality. It requires admitting that you can feel morally certain and still be wrong.\nCLICK HERE FOR MORE FOX NEWS OPINION\nThe familiar Democratic argument is about whether the party should move left or toward the center. "Woke 1" raises a more interesting question: Before Democrats decide where they are going, can they explain what they now think about where they have been?\nCLICK HERE TO DOWNLOAD THE FOX NEWS APP\n"Woke 1 was crazy" sounds like a confession. But it isn’t quite one. A confession names what you got wrong. Compartmentalization puts it somewhere you no longer have to look.
    ## 3                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            Five years after the deadly explosion at Kabul International Airport in Afghanistan, Fox Nation takes an exclusive look at the harrowing incident and the ramifications it had on the U.S. military and American foreign policy.\n"Ambush at Abbey Gate: The Afghanistan Withdrawal," a new 40-minute documentary, aims to uncover the mistakes made that led to the suicide bombing at Abbey Gate, a major entrance to Hamid Karzai International Airport.\nRetired U.S. Marine Corps Sgt. Tyler Vargas-Andrews, who lost his right and left leg in the explosion, spoke out about the terrifying experience with the show's host, Joey Jones.\n"Staff Sergeant Darren 'Taylor' Hoover was killed next to me," he said. "My whole abdomen, you know, had been ripped open. I took 150 ball bearings into my body, lost my left kidney. I lost 157 centimeters, large and small intestine."\nRetired U.S. Marine Corps Cpl. Kelsee Lainhart was also hurt in the surprise attack, describing the ordeal as damaging several different parts of her body.\nDOLLY PARTON'S ‘ALL-AMERICAN HEART’: HOW COUNTRY ICON FORGED SPECIAL BOND WITH US MILITARY\n"Different shrapnel and ball bearings hit me in the blast," she said. "I have a ball bearing in my skull, a few other parts of my body, and then the shrapnel hit my vertebrae."\nThe incident killed 11 Marines, one sailor and one soldier on that fateful day in August 2021. Among the dead were 45 injured American service members, many with severe injuries. More than 160 Afghan civilians were also killed in the blast.\nVargas-Andrews vowed he and his fellow soldiers impacted by the Kabul attack would never let the memory of the day fade away.\n"We'll never be forgotten," he said. "[This] mentally wounded the entirety of the 'GWOT' [Global War on Terrorism] generation."\nThe documentary traces not only the Kabul attack itself, but also the injured soldiers' inspirations for joining the U.S. military, despite many criticizing the chaotic withdrawal from Afghanistan as an "absolute disaster," Jones said.\nDAKOTA MEYER TALKS SERVICE, BLASTS CONTROVERSIAL DESIGN FOR GLOBAL WAR ON TERROR MEMORIAL\n"I remember going up to my mom's room, and I was, like, 'Hey, I'm going to join the Marine Corps.'" Vargas-Andrews said. "I knew it was a place that I could hopefully go and become a man and help those less fortunate. And still to this day, enlisting in the Marine Corps is the best decision I've ever made in my life."\nFormer Army aviator Rep. Matt Van Epps, R-Tenn., recently blasted the Biden administration over the controversial U.S. withdrawal from Afghanistan.\n"The Biden-Harris administration absolutely failed to withdraw from Afghanistan, and it didn't have to be that way," Van Epps told Fox News Digital. "And it's important for the American people to remember what the Biden-Harris administration did in that abject failure, withdrawing from Afghanistan."\nThe congressman also introduced a resolution marking the fifth anniversary of the shocking bombing at Hamid Karzai International Airport.\nTo uncover more about the somber legacy of the Kabul bombing and America's tumultuous exit from Afghanistan, tune into "Ambush at Abbey Gate: The Afghanistan Withdrawal," now streaming on Fox Nation.\nCLICK HERE TO SUBSCRIBE TO FOX NATION\nFox Nation programs are viewable on demand and from your mobile device app but only for FOX Nation subscribers. Go to Fox Nation to start a free trial and watch the extensive library of your favorite FOX Nation personalities.\nFox News politics reporter Elizabeth Elkind contributed to this report.
    ## 4                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                   A man arrested with a guillotine in the bed of his pickup truck near the US Capitol told officers it was “the real deal,” according to an affidavit.\nPhilan-Tam-Duy Le, 35, of Julian, California, was arrested Tuesday and charged with carrying a dangerous weapon, US Capitol Police said in a news release. Le appeared in court Wednesday and pleaded not guilty, according to online court records.\nPolice said officers spotted the pickup truck shortly after 3 p.m., parked illegally along the East Capitol Street, a small street that runs next to the Supreme Court and steps from the US Capitol building. USCP shared photos showing the massive guillotine.\nAccording to court documents, Le said the 10-foot-tall wooden guillotine with a metal blade was the “the real deal” when asked by an officer if the weapon was fully functioning.\nLe stated he “wasn’t there for any specific reason” and “didn’t have issues with specific members of Congress,” the affidavit said.\nLawmakers were not at the Capitol when Le was arrested as Congress is in recess. But the arrest comes amid concerns around the rising threats of violence to members of Congress and the US government.\nIn 2025, Capitol Police responded to nearly 15,000 “concerning statements, behaviors, and communications directed against Members of Congress, their families, staff, and the Capitol Complex,” according to a January press release. This was a more than a 57% increase from 2024.\nPolice said Le drove from California to Washington, DC. They are going through his background to learn more about his motivation to come to the nation’s capital.\nCNN has reached to an attorney listed for Le for comment. A status hearing in the case is set for September 24.\nAn Instagram story posted early Tuesday afternoon from an account that appears to belong to Le showed a video of a man sitting down with a guillotine behind him.\n“Outside the FBI building, just eating some cheese pizza,” the man said in the video, which was captioned with the words “Guillotine adventures,” and “Capital hill next.”\nThe account features other politically charged videos of the same man, including a post on August 12, showing the man with the guillotine, which he says he built. In the video, which contains references to conspiracy theories, he goes after “unelected officials making all the decisions of this place and getting us involved in international conflicts and forever wars,” and so-called “people above” them, whose names “our government decided to redact.”\n“I am not okay with not knowing who these people are, and you shouldn’t be either,” he says. “The last few months, however, I’ve been working on a solution. I built a guillotine. I’m gonna drive this f**ker to Washington, DC.”\nHe goes on to to say the guillotine is “strictly for self-defense purposes … I harbor no ill will or intentions of violence towards anyone.”\nLast month, police arrested a man at the north barricade of the Capitol who they said had a handgun, which is prohibited on the grounds.\nLe’s brother, Kelvin Le, told the Los Angeles Times that the guillotine was a “symbol of disapproval,” adding that Le was unhappy with Democrats and Republicans, and disliked both President Donald Trump and California Gov. Gavin Newsom.\n“I don’t think he’d hurt anyone,” said Kelvin Le, who told the LA Times he was surprised to learn of the arrest.\nWhether Le’s actions could be protected by the First Amendment “depends on specific factual circumstances,” said CNN senior legal analyst Elie Honig.\n“Generally speaking, a person has broad rights under the First Amendment, including speech that is aggressive, distasteful or controversial,” Honig said, adding, “The decisive question is going to be was the object operational or a symbol. Could a person actually have been harmed? How did he display it? And what did he say about it?”\nCNN’s Jordan Budney contributed to this report.\nThis story was updated with additional details.
    ## 5                                                                                                                                                                                                                                                                                                                                               It's National Dog Day, and one dog treat creator thinks dogs should be included in the Make America Healthy Again (MAHA) initiative, which emphasizes whole, nutrient-dense foods.\n"We have never used anything artificial," Sarah Goldberger, New York-based founder and CEO of organic dog treat company Lord Jameson, told Fox News Digital.\n"We've never used fake food coloring. We've never used fake flavoring. All of our bright, beautiful colors come from real fruits and vegetables."\nCHEAP, HEALTHY FOOD IS REJECTED BY MOST AMERICANS EVEN AS MAHA MOVEMENT PUSHES IT\nSince becoming an official federal initiative in February 2025, the MAHA Commission has promoted a greater focus on whole, nutrient-dense foods while calling for reductions in refined carbohydrates, added sugars and certain artificial additives.\nGoldberger believes those nutritional priorities will "translate into the pet space."\n"My hope is that as a brand, we can inspire other pet brands to make better choices to really impact the lives and the health and wellness of dogs," she said.\nGoldberger started Lord Jameson in 2019, inspired by her late dog, Jameson, after noticing what she described as a void in the market for healthier dog treats.\nHERE'S WHY DOGS DON'T NEED 'HUMAN FOOD,' SAYS VIRGINIA VETERINARIAN: 'NO REASON FOR IT'\n"Jameson had gone through a pretty serious medical issue, and the medication he was being given actually created toxicity in his body," Goldberger said.\nGoldberger said she wanted to offer treats made with "completely clean ingredients, organic, gluten-free, no preservatives, no toxins, no artificial colors or flavors."\n"So we started working with a homeopathic vet, and we were reminded of the power of plant-based medicine. A lot of the formulas, especially in our wellness products, are meant to serve dogs during a time of needed healing with plant-based products, more herbs and botanicals."\nCLICK HERE FOR MORE LIFESTYLE NEWS\nWhen she set out to create the brand, Goldberger said she surveyed more than 1,000 pet parents and found that many reported their dogs had allergies or sensitivities to various animal proteins, preservatives and food colorings.\nGoldberger said she wanted to offer treats made with "completely clean ingredients, organic, gluten-free, no preservatives, no toxins, no artificial colors or flavors."\nDespite not using preservatives, the treats have an 18-month shelf life, which Goldberger said is "very difficult to achieve in production" and is "another key selling point for us."\nLord Jameson, Goldberger said, has "truly reimagined what dog treats can be and should be."\nCLICK HERE TO SIGN UP FOR OUR LIFESTYLE NEWSLETTER\nShe said she eats the treats herself and even puts them in her children's lunchboxes.\nThey've been a hit with pet owners for a variety of reasons, including what Goldberger described as their effect on dogs' digestive systems.\n"As a dog mom myself, I know the frustration when you go to the store, you buy food or a treat, you bring it home and all of a sudden they have diarrhea," she said.\n"Because we're using whole-food ingredients and no preservatives, you're going to get a nice firm poop after they eat. It sounds funny to say, but this is something you'll see in a lot of our reviews."\nGoldberger also said the treats can be suitable for some dogs with colitis, diabetes or other specialized dietary needs.\nTEST YOURSELF WITH OUR LATEST LIFESTYLE QUIZ\nLord Jameson has since launched a line of "protein-inspired" flavors as part of its Love Puffs line, made with organic sorghum, a whole grain that contains protein and fiber.\nAnother feature that sets Lord Jameson apart, Goldberger said, is that the brand is "completely vertically integrated," with its manufacturing operations, including its kitchen, warehouse and fulfillment center, based in Boulder, Colorado.\n"We've had no price increase for three or four years, no issues with any tariffs because everything is sourced primarily in North America," Goldberger said.\nCLICK HERE TO DOWNLOAD THE FOX NEWS APP\nLord Jameson treats are sold at 5,500 independent pet retailers in the United States, as well as at some grocery stores, and are available internationally in four countries.\nKelly McGreal of Fox News Digital contributed to this report.

### Retrieval time

The five pages were retrieved one at a time. In the bundled run, setup
took **5.04 seconds** before the first request. Downloading and
extracting the five articles took another **1.65 seconds**, or **0.33
seconds per article** on average. The full call took **6.69 seconds**.
These times exclude the earlier GDELT lookup.

``` r
# Read the measurements saved with the articles. In live mode these
# come from the request above, so the numbers can change.
clock <- attr(recorded$pages, "timing")
pages <- clock$pages
duration <- pages$download_seconds + pages$extract_seconds

# All times are in seconds. Each row corresponds to one draw.
round(data.frame(download = pages$download_seconds,
                 extraction = pages$extract_seconds,
                 total = duration), 3)
```

    ##   download extraction total
    ## 1    0.156      0.040 0.197
    ## 2    0.150      0.087 0.236
    ## 3    0.073      0.037 0.109
    ## 4    0.766      0.149 0.915
    ## 5    0.144      0.046 0.191

``` r
round(c(setup = clock$setup_seconds, average_per_page = mean(duration),
        total_including_setup = clock$elapsed_seconds), 2)
```

    ##                 setup      average_per_page total_including_setup
    ##                  5.04                  0.33                  6.69

## Reproduce this guide

The saved responses render without new requests. Set
`params = list(live = TRUE)` to repeat the extraction.

To regenerate this page from the repository root with newsdragger 0.4.0,
knitr, rmarkdown and Pandoc installed, run
`rmarkdown::render("vignettes/steps.Rmd", "github_document")`. Live mode
will download missing archives and request selected pages.

## How the text was extracted

R downloads the HTML from each publisher. Trafilatura 2.4.0 runs locally
through `reticulate` and returns the article text with reader comments
excluded. The first live run may install Python and its dependencies.
The saved example works offline.
