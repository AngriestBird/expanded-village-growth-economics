                *****************************************
                *  Expanded Village Growth + Economics  *
                *       A GameScript for OpenTTD        *
                *****************************************

Version: 1.4.0

Useful URLs:
- forum topic: https://www.tt-forums.net/viewtopic.php?f=65&t=87052
- github: https://github.com/AngriestBird/expanded-village-growth-economics
- docs: https://angriestbird.github.io/expanded-village-growth-economics/
- changelog: https://angriestbird.github.io/expanded-village-growth-economics/changelog/


Content:
* 1. How the script works
* 2. Settings
* 3. Requirements
* 4. License
* 5. Credits
* 6. FAQ


1. How the script works

Expanded Village Growth + Economics (EVGE) is a game script which changes the way towns
grow in OTTD. Various cargo requirements and passenger/mail percentage
transported are defined - monthly - for each town. Towns only grow
if those requirements are - partially or completely - satisfied. EVGE
supports all industry sets.

The script only defines requirements for towns who are exchanging
passengers (meaning that a delivery of passengers coming from a town
is detected). Unless a town exchange passengers, it is not monitored
and you will not see any cargo requirement. The check is done
monthly. When a town stops exchanging passengers for longer than the
"Monitoring" timeout setting (365 days by default, 0 = never), it
gets out from the list of monitored towns. Towns under 100 population grow
normally, but still run the monitoring check and have no Contributor.

If passenger delivery is detected, the script defines some cargo
requirements for the ongoing month. Cargo requirements are not defined
by cargo types but by more general cargo categories, each of them
containing several cargo types. For example, cargo category 1 contains
Passengers and Mail cargo types. To achieve a cargo category
requirement, you can deliver to the town any of the category's cargo
type (for category 1, you can deliver interchangeably Passengers or
Mail). If you delivery more cargo than necessary, the surplus is
stockpiled to be consumed next month (towns can stockpile a quantity
of 10 * cargotype requirement). Note that the cargo requirements
originally defined in the Arctic and Tropical climate (food and
water/food) are disabled by the script.

Depending on the used industry set, there are 3 to 5 categories.
Here are the basic categories:
*For baseset industries (all climate):*
- Cat 1: Public services
- Cat 2: Raw materials
- Cat 3: Products (processed raw materials)
*For FIRS, ECS and YETI:*
- Cat 1: Public services (includes also ECS Tourists)
- Cat 2: Raw food (includes: livestock, coffee, fruit...)
- Cat 3: Raw materials (includes: goods, petrol, building material...)
- Cat 4: Processed materials (includes: chemicals, lumber, engineering supplies...)
- Cat 5: Final products (includes: vehicles, building materials, food, goods...)
Notes about categories:
- In the storybook, you can find a comprehensive list of cargotypes
  for each category and some other data.
- You can select a randomization, so every town will have randomly selected
  cargos per category. More on it in the Settings.
- There is also added a special randomization, that selects industries instead
  of cargos so that the category is defined as inputs to a specific industry type

Cargo category requirements increase relatively to town population, in
two ways:
- for each cargo category, requirement increases linearly depending on
town size. The bigger a town is, bigger is the requirement for a given
category.
- each category starts being required only on a defined town
size. Passengers and mail are required whatever the town's size is,
while Raw food cargos are required only for towns bigger
500. Raw materials cargos, for towns bigger than 1500.
Hence, little towns only need Cat.1 cargos (Public services) to
grow, while towns with at least 500 inhabitants also need increasingly
- raw food. When cities grow more, other categories come in play. That
means, that in the end, you can only expect to have a full - and long
term - city growth when developing some local industry, to which
deliver raw and transformed industrial materials. For details about
each industry set watch at src/cargo.nut.

Each town decides on a new Contributor at the start of a new month. This
Contributor is chosen by the level of contribution to the categories of
the town. The contributor then receives points for this town for the
next month based on its growth and is displayed in the player's
statistics.
Example of deciding on the Contributor:
Player 1 supplies category 1 to 80%, category 2 to 40% and category 3 to 0%.
Player 2 supplies category 1 to 100%, category 2 to 20% and category 3 to 15%.
Player 1 contributes 120%, Player 2 contributes 135% and is the Contributor.

The script gives this information:
- Under each town name, a text indicates the actual town growth
  rate, only for the monitored towns; the number indicates how many
  days will you'll have to wait between each town expansion.
- In townboxes, there are four parts:
    - Largest population - the maximum achieved population of that town
    - Contributor - company name that contributed the most to the town
    - Limiter - information about the cargo that limits the growth
    - Categories - cargo categories and their supplied/required info
  Note that the town window only displays information for cargo
  categories which are required in a given town at a given
  moment. Thus, in little towns, it is normal to only see an
  indication for category 1.
- There are five possible modes of showing the townboxes:
    - Automatic
    - Category deliveries
    - Cargo list
    - Combined
    - Full cargo list
  See "Town info display mode" GS setting.
- The StoryBook also gives information:
    - Cargo page - there you can find a general description of
      the categories used in the game, according to your settings.
      It also gives you some additional information, such as the
      population limit at which each category becomes necessary for
      towns to grow.
    - Welcome page - shows description how this GS works and where
      to find more information.
    - Custom page - if enabled, shows custom information like server
      rules.
- The Goals display statistics of a player containing:
    - Growth points - receive a point for every new resident of a town
                      over the maximum achieved town size
    - Average town category - average of number of categories of
                              contributed towns
    - Number of contributed towns
    - Number of not growing towns
    - Biggest town - population
    - Fastest growing town in days

Each month, for each town, a new town growth rate is recalculated. Its
level depends on the part of required cargo which have been
supplied. If you deliver all the required cargo, you will have the
maximum growth rate for a town (its maximum growth rate depends on its
size). If you deliver only a part of cargo, growth rate will be
lower. If you only deliver 50% of the requirements, town growth rate
is arbitrarily set to minimum. If you deliver a larger part of
requirements, the town growth rate increases exponentially. Hence, the
town growth rate is at the same time progressive and exponential.

The town growth rate calculated each month for a town is not used as
it: the script uses a moving average of the town growth rates from the
last 8 months. This feature allows to avoid big gaps in town's growth
rate. Changes in towns growth rates are smoothened and progressive.

The town growth is stopped completely for that month if the required
percentage of passengers and/or mails is not fulfilled.

Finally, note that towns data (goals, supplies, stockpiles, growth
rates...) are saved, so that you can safely reload the game without
losses. This release supports up to 2000 towns to be saved.

Have fun !


2. Settings

Normal settings:
- "Town info display mode": changes the mode of displaying town
  information
    - Automatic - switches between pages at 3s interval
    (higher town count can increase this interval)
    - Category deliveries - displays passengers/mails transported /
    required and cargo categories required / supplied / stockpiled
    - Cargo list - displays accepted cargo per category
    - Combined - displays cargo categories and accepted cargo per category
    - Full cargo list - displays all categories of accepted cargo
- "Difficulty level": a general factor for calculating cargo
  requirement. The higher it is, the higher are cargo requirements.
- "Show growth rate text under town names": disabling this allows to
  discard the signs under town names, which show growth rate. On big
  games, disabling those signs can significantly reduce gamescript's
  load. (locked on start)
- "Eternal love from towns": Every month, change the rating of all
  local authorities to be at least of the set level
- "Debug": allows you to define the amount of information that is
  printed in GS' log. Set it to 2 if you want to see current cargo
  labels and their index numbers. Set it to 3 if you want check
  details about calculations.

Cargo settings:
- "Cargo: Use 6 cargo categories for supported economies": supported
  economies are: AXIS 2.2 Steel City and Tropical Paradise, AXIS 2.3
  Extreme Classic, FIRS4/5 Steeltown
- "Cargo: Force economy (instead of auto detection)": override the
  economy detection. 0 auto detects (default), values in between pick a
  specific supported economy, and the last value forces the procedurally
  generated categories. A forced economy still has to match the game's
  cargo list exactly; on mismatch the script logs an error and falls
  back to auto detection. Useful when detection is ambiguous (for
  example two industry sets with identical cargo lists) or to run the
  generated categories on a supported set.

Randomization settings:
- "Randomization: Type": all towns will have randomly selected
  cargos/industries per category based on selection (locked on start)
    - None - no randomization, all cargos per category are accepted
    - Industry ascending/descending - each category represent an industry
    - 1,2,3,5,7 per category - fixed amount of cargos per category
    - 1-2, 1-3, 2-3, 3-5, 3-7 - minimum to maximum amount of cargos
      per category
    - Descending/ascending - the number of cargo types per category
      is ascending (1 to 5) or descending (5 to 1)
- "Randomization: Probability to use nearby cargo types [%]": when selecting
  cargos for each category, specifies probability of using a cargo belonging
  to that category that is accepted by an existing nearby industry
- "Randomization: Show town cargos from start": if selected, all randomized
  cargos can be visible for each town, otherwise only reached
  categories are displayed (locked on start)

Industry stabilizer:
- "Raw industry density": maintain a set amount of raw industries on
  the map by funding new. Can be used to start a map with only raw
  industries.

Limit growth settings:
- "Minimum Percentage of transported cargo from town": how much of the
  cargo generated by the town that month must be transported
- "Minimum size of town before the limit rules kicks in": at what
  population of the town the growth limitation will start
- "Monitoring timeout": how many days a town stays monitored after no
  more passengers are picked up from it
- "Stop growth after set amount of months": keep growing for the amount
  of months after limiter stops the growth

Subsidies:
- "Subsidies: Create subsidies for contributed towns": enable/disable/select
  which type of subsidy should be generated. Passenger subsidy creates a link
  from biggest town to a closest unclaimed town. Cargo subsidy creates link
  from unused industry to a contributed town's industry.

Taxes:
These settings add a monthly infrastructure tax. The tax is a money sink
and has no solvency check, so companies can go into debt.
The four rates use currency units per owned piece or station per month,
from 0 to 1000 in steps of 1. Each defaults to 3. Changing "Difficulty
level" scales the bill, not the rate settings. The multiplier is the
selected level / 100 before surcharges, rating discounts and rebates.
- "Taxes: Monthly infrastructure tax": enable/disable the tax. Off by
  default for every difficulty. Hosts can toggle it during play with no
  penalty. If it is off when the script runs the monthly billing pass, that
  month's bill is skipped with no catch-up charge.
- "Taxes: New company tax holiday [months]": set before starting a game.
  Choose 0 (off, the default) to 60 months. With 4, the first four month
  changes after a company starts are free. The next four bills use 25%,
  50%, 75% and 100% of the usual rate, before the growth rebate. Rates
  round down to whole percentages. Only tax actually paid funds towns.
  Time still counts while tax is off. Loading a save from before 1.4
  counts the load month as the starting month for existing companies.
- "Taxes: Announce billing and public works milestones": company news,
  off by default. If your first payment coincides with the end of the tax
  holiday, you get one message. Public works notices link to the town.
- "Taxes: Rate per rail/road piece": base charge per rail and
  road infrastructure piece the company owns. The total is also scaled by the
  "Difficulty level" setting.
- "Taxes: Free rail/road pieces per served town": each monitored town of
  at least 100 people where you are the contributor adds to one company
  allowance. It covers rail and road together, not canals or stations.
  Set 0 (default) to charge for every piece.
- "Taxes: Rail/road pieces per bracket (100/125/150%)": after the
  allowance, charge the usual rate for the first bracket, 125% for the
  second and 150% for the rest. With a bracket of 100 and 250 taxable
  pieces, only the last 50 cost 150%. The premium rounds down once before
  difficulty and other modifiers. Set 0 (default) for a flat rate.
- "Taxes: Rate per dock station": base charge per dock station the company
  owns, regardless of how many docks share that station.
- "Taxes: Rate per airport station": charged once per station with an
  airport, not per tile. A station with both a dock and an airport pays
  each rate once.
- "Taxes: Rate per canal/lock piece": base charge per canal and lock piece the
  company owns, counted the same way as rail and road.
- "Taxes: Extra per town over 500 population [%]": adds this percentage to the
  bill for each town the company actively serves (still monitored) that is
  larger than 500 population. The total for large towns cannot exceed 200%,
  so they can at most triple the base bill. Defaults to 5%.
- "Taxes: Extra per town stopped over 3 months [%]": from the fourth
  consecutive month the transport limiter stops a town, its contributor
  pays this percentage extra. The total for stopped towns cannot exceed
  100% of the base bill. The large-town surcharge is separate. Recovery,
  losing the town or switching off the tax or this setting resets the
  streak at the next billing pass. Off by default.
- "Taxes: Maximum town rating discount [%]": rating determines
  a reduction to each month's tax, with excellent towns giving a large rebate
  when this is set (for example 30 for a 30% maximum discount at top rating).
  Only towns the company currently serves (still monitored) count, and each
  town weighs in by its population, so a few well-rated villages cannot hide
  a poorly rated city. Defaults to 30% for every difficulty.
- "Taxes: Rebate per growth point": currency units of rebate per growth point
  earned since the last month change. Each new resident above a town's
  previous maximum earns one point for the contributor on that day. The
  company keeps those points even if it stops serving the town. The rebate
  is also scaled by "Difficulty level" / 100 and cannot exceed the bill.
  Off by default (0) for every difficulty.
- "Taxes: Growth days per 1000 tax per town": the tax a
  company pays each month is split between its contributed towns that are
  still monitored and have at least 100 population. Each share gives that
  town faster growth (days off its growth rate). A share can at most halve the
  town's growth rate, so taxes accelerate growth instead of buying it
  outright. The company still pays the full bill; this only changes what
  the money buys. Towns the growth limiter has stopped get nothing and their
  share goes to the others. The value is days per 1000 currency units of
  that town's share, not the company's whole bill. Off by default (0) for
  every difficulty.
- "Taxes: Split funding between towns": "Equal shares"
  gives every funded town the same amount. "By population" gives bigger towns
  more, so a city pulls ahead. "Smallest towns first" weights by inverse
  population, so villages catch up. The Tax funding page shows each town's
  share whichever mode is chosen.

Town investment options:
Set these before starting a game. All four default to off.
- "Taxes: Let companies change town funding weights": open Tax funding
  in the Story Book, press Pick a town and click near its center. Pick a
  monitored town where you are the contributor. The first pick triples
  its weight, the next pauses its funding and the third restores the
  normal weight. These choices multiply the split weights above. With two
  equal towns, giving one priority changes a 50/50 split to 75/25. Pausing
  every town stops funding but does not reduce your tax. Picks affect
  future payments only and stay with your company if you lose the town.
- "Taxes: Public company and town rankings": two league tables show
  each company's lifetime tax paid and the total funding each town has
  received since 1.4. Click a row to open the company or town. Only towns
  that have received money appear. Turning tax off keeps the tables.
- "Taxes: Credit per script subsidy [months]": win a subsidy offered by
  this script while tax is on. Each month of credit is worth the average
  of your last 12 recorded bills, or all bills if you have fewer. Zero
  bills count. With no bills yet, the credit is zero. Credit applies after
  the growth rebate. Unused credit carries over and never pays out cash.
  Tax history shows the balance and amounts used. The next time your
  company funds the destination town, it also requests one extra growth
  day under the usual cap. For cargo routes this is the town nearest the
  receiving industry. OpenTTD's own subsidies do not qualify.
- "Taxes: Funding per public works tier [thousands]": set 10 for a
  milestone every 10,000 currency units your company allocates to a town.
  The first milestone adds up to 50 local rating points. The second asks
  the town to build three houses. Space and layout can limit construction.
  Each reward applies once per company and town, without another charge.
  A Goal links to the closest milestone among towns you funded this month.
  Priorities, public works and the town ranking need a positive growth
  boost to receive funding. Older saves start with no investment progress.

The bill is split into two buckets: network (rail, road, canals) and stations
(docks, airports). Each company's Goal statistics show the total plus both
buckets, along with last month's breakdown and rebate. The Tax history Goal
opens a Story Book page with up to 36 bills. It shows the charge month
(year/month with wallclock timekeeping), tax holidays and introductory
rates. For example, a January bill includes growth points banked
since the December billing pass. Use Older and Newer to browse bills.
The Tax funding Goal opens a Story Book page that
breaks down, town by town, what percentage of each month's tax funded that
town's growth, the growth days that share bought and how many of them were
applied. A share can take at most half the days off a town's growth rate, and
the result is one sample in the town's 8-month moving average, so the applied
figure can be lower than the days bought and the effect on the displayed
growth rate builds up over several months. When funding stops, each funded
sample still counts until eight newer samples replace it. The page shows
one funded month and up to 20 towns at a time. Use Older/Newer for months
and Previous towns/More towns for the remaining rows.
All funded rows in the 36-month history remain available. No new funding is
recorded while the "Growth days per 1000 tax per town" setting is 0.
Tax pages and Goals stay hidden until you enable the tax. Turning it off
keeps existing bills and their pages available.

When funding helps a town, its sign shows the growth interval and a tag
such as [-3d]. This means three days off this month's sample, not three
more days off the average. The town window shows the same reduction unless
it needs to show a transport warning. The company that paid gets credit
even if another company takes over deliveries. Its Goals count the days
actually applied since 1.4, not the days requested or an estimate of houses.

Category settings:
These settings change the cargo category values and can only be changed
before the game start.
- "category_X_min_pop": change the minimum population at which the demand
  for that category starts. The categories are sorted based on selected
  values. Choosing value -1 uses the economy's default value.

Expert settings:
These settings are for people who want finely tweak the script
behaviour. Most people shouldn't change them and can just change
requirements level with the "Difficulty level" setting described
above. Expert settings should only be changed when having a decent
understanding of their impact. Changing them is harmless though and
they can safely be changed while the game is running:
- "town growth factor": this value changes the maximum town growth
  rate of a town. Increasing it will result in slower town growth
  and decreasing it will result in faster town growth. The value
  represents the maximum town growth at 0 population.
- "minimum fulfilled percentage for TGR growth": this value specifies the
  minimum fulfillment percentage of cargo categories for which
  the growth rate is calculated. When this percentage is not fulfilled,
  the lowest growth rate is used. The growth is still scaled to 100% of
  the fulfillment.
- "TGR growth exponentiality factor": when the script scales the town
  growth rate to the percentage of achieved requirement, this relation
  is not linear but exponential. By increasing this setting you can
  increase exponentiality. To put it simply: the higher is this
  number, the more you need to approach a 100% supply to have a decent
  growth.
- "lowest TGR if requirements are not met": for some reason, when
  requirements are not met at all for a town, but this still is under
  active monitoring (because exchanging passengers), it is better not
  disabling completely town growth but setting it to an extremely low
  rate. The default is 550 (which means that a new house is created
  only each 550 days). It can be increased until 880.
- "allow_0_days_growth": the town growth rate can go to zero days.


3. Requirements

- OpenTTD, v. 14.x or newer.
- GS SuperLib, v. 40, ToyLib v. 2, Script Communication for GS v. 45
  (you can find them on BaNaNaS, also accessible through OTTD's "Online
  Content").
- Industry sets: you can use any industry NewGRF
    - these are specifically supported industry NewGRF: Baseset
    (all climates), FIRS 1.4, 2, 3, 4.3, 5.2 (all economies),
    FIRS Forked: Oil Town, ECS 1.2 (any combination), YETI 0.1.6
    (all except Simplified), NAIS 1.0.6, ITI 1.6, 2.17, XIS 0.6,
    AXIS 2.2, 2.3, OTIS 05, IOTC 0.1, LJI 0.1, WRBI 1200, Real Beta,
    Minimalist, PIRS 2022, Default Industries Plus (temperate).
  Using EVGE with any other unsupported industry set will contain
  procedurally generated categories


4. License

Expanded Village Growth + Economics is free software; you can redistribute it and/or
modify it under the terms of the GNU General Public License as
published by the Free Software Foundation, version 2 of the License
(see file license.txt).


5. Credits

Author: AngriestBird

Renewed Village Growth was originally created by Firrel. This version
continues that work.

Thanks to:
- Firrel for the original Renewed Village Growth GS
- keoz for the Renewed City Growth GS
- Sylf for the City Growth Limiter GS

Contributors:
- rmnvgr
- pr0saic
- audunmaroey
- SuperCirno
- qamil95
- 2TallTyler
- pvillaverde
- pnkrtz
- fmang
- Elarcis
- lezzano000
- WenSimEHRP
- Shkarlatov
- JGRennison
- bigyihsuan
- rhoun
- skye0e
- mortiy

6. FAQ

Q: Where do I have to deliver the required cargo?
A: Some of the cargo types are accepted by the towns, so they can be
   directly delivered there. Other cargo types need to be delivered
   to a industry which accepts it. The station accepting the cargo
   needs to be near the town. The best indicator is that if the name
   of the station is same as the town, the cargo will be counted
   towards that town.

Q: What to do when no industry accepts that cargo near the town?
A: If no industry accepts the cargo, the industry has to be funded
   near the town. The best way to place the industry is to firstly
   place down a few stations and if the stations have the same name
   as the town, the industry placed there will be near enough the town.

Q: What to do when procedural cargo generation fails?
A: Some economies cannot be procedurally created. You can choose from more
   than 30 supported economies or submit issue to github/tt-forums stating
   the unsupported economy. Another cause is that an industry is not
   considered raw until it is placed on the map. Having at least
   one of each raw industry on map will improved procedural generation.

Q: What to do when procedural industry generation fails?
A: Some economies cannot be procedurally industry generated. This can be
   due to not enough industries with specific number of outputs to create
   industry randomization list or economy with not specified raw/processing
   industries. Another cause is that an industry is not considered raw
   until it is placed on the map. Having at least one of each raw industry
   on map will improved procedural generation.
