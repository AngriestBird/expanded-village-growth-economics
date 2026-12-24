/* Runtime wiring tests. The GS API stubs live in tests/stubs.nut. */

function FundingRows(count, portion, days)
{
    local rows = [];
    for (local town = 0; town < count; ++town)
        rows.append({ town_id = town, portion = portion, days = days });
    return rows;
}

function TestCompany(id)
{
    ::CompanyDataTable <- {};
    ::CompanyDataTable[id] <- { points = 0, global_goal = null, statistics = array(Statistics.END, -1) };
    return Company(id, true);
}

print("Company save/load and funding history\n");
local company = TestCompany(0);
CheckEqual("legacy company defaults missing tax totals", company.tax.paid, 0);
CheckEqual("legacy company defaults missing monthly growth", company.points_this_month, 0);
CheckEqual("legacy company defaults missing history", company.tax.history.len(), 0);
company.points = 100;
company.points_this_month = 20;
company.tax.paid = 1400;
company.tax.last_month = 400;
company.tax.rebate_last_month = 10;
company.tax.rail_road_paid = 1000;
company.tax.dock_paid = 400;
company.tax.rail_road_last_month = 300;
company.tax.dock_last_month = 100;
company.tax.RecordHistory(2040, 2, 300, 100, 10);
company.tax.RecordFunding(2040, 2, [{ town_id = 20, portion = 400, days = 4 }]);
CheckEqual("funding records the split rows", company.tax.history[0].funding.towns.len(), 1);
CheckEqual("funding records town id", company.tax.history[0].funding.towns[0], 20);
CheckEqual("funding records portion", company.tax.history[0].funding.portions[0], 400);
CheckEqual("funding records days", company.tax.history[0].funding.days[0], 4);
Check("funding keeps no row tables in memory", !company.tax.history[0].rawin("town_funding"));
Check("rows without applied days record no applied array", !company.tax.history[0].funding.rawin("applied"));
company.tax.RecordFunding(2040, 1, [{ town_id = 21, portion = 1, days = 1 }]);
CheckEqual("stale funding leaves current entry intact", company.tax.history[0].funding.towns.len(), 1);
company.tax.RecordHistory(2040, 3, 500, 100, 0);
company.tax.RecordFunding(2040, 3, [{ town_id = 30, portion = 400, days = 4, applied = 2 },
                                   { town_id = 31, portion = 200, days = 2, applied = 2 }]);
local saved_company = company.SavingCompanyData();
::CompanyDataTable[0] <- saved_company;
local restored = Company(0, true);
local saved_again = restored.SavingCompanyData();
foreach (key, value in saved_company)
    CheckEqual("company round trip " + key, saved_again[key], value);
CheckEqual("round trip adds no fields", saved_again.len(), saved_company.len());

function SavedFields(company)
{
    local fields = [];
    foreach (key, _ in company.SavingCompanyData()) fields.append(key);
    fields.sort();
    local text = "";
    foreach (key in fields) text += (text == "" ? "" : " ") + key;
    return text;
}
local always_saved = "founded_month global_goal points points_this_month statistics tax_days tax_dock_last_month tax_dock_paid "
    + "tax_history tax_last_month tax_paid tax_rail_road_last_month tax_rail_road_paid tax_rebate_last_month tax_schema";
CheckEqual("a company without extras saves the same fields as 1.4.0", SavedFields(TestCompany(1)), always_saved);
::CompanyDataTable[0] <- { points = 0, global_goal = null, statistics = array(Statistics.END, -1), tax_credit = 5,
                           fund_weights = { [1] = 0 }, stalled = { [1] = 2 }, seed_days = { [1] = 1 },
                           works = { [1] = { total = 3, tier = 0 } }, works_goal = 0 };
local extras = Company(0, true).SavingCompanyData();
foreach (key in ["tax_credit", "fund_weights", "stalled", "seed_days", "works", "works_goal"])
    CheckEqual("optional field " + key + " survives a reload", extras[key], ::CompanyDataTable[0][key]);
CheckEqual("optional fields add to the usual ones", extras.len(), saved_company.len() + 6);
CheckEqual("save records the tax schema", saved_company.tax_schema, TAX_SCHEMA_VERSION);
Check("save hands over the packed history by reference", saved_company.tax_history == company.tax.history);
Check("saving again hands over the same history object", company.SavingCompanyData().tax_history == company.tax.history);
Check("save carries no row tables", !saved_company.tax_history[0].rawin("town_funding"));
CheckEqual("packed towns keep their order", saved_company.tax_history[1].funding.towns[1], 31);
CheckEqual("packed portions keep their values", saved_company.tax_history[1].funding.portions[0], 400);
Check("rows without applied days save no applied array", !saved_company.tax_history[0].funding.rawin("applied"));
CheckEqual("rows with applied days save them", saved_company.tax_history[1].funding.applied[0], 2);
CheckEqual("round trip keeps every history entry", restored.tax.history.len(), 2);
CheckEqual("round trip keeps the month", restored.tax.history[1].month, 3);
CheckEqual("round trip keeps the total", restored.tax.history[1].total, 600);
CheckEqual("round trip keeps the funded towns", restored.tax.history[1].funding.towns.len(), 2);
CheckEqual("round trip keeps the row town", restored.tax.history[1].funding.towns[1], 31);
CheckEqual("round trip keeps the row portion", restored.tax.history[1].funding.portions[1], 200);
CheckEqual("round trip keeps the row days", restored.tax.history[1].funding.days[0], 4);
CheckEqual("round trip keeps the row applied days", restored.tax.history[1].funding.applied[0], 2);
Check("round trip leaves older months without applied days", !restored.tax.history[0].funding.rawin("applied"));
Check("current schema leaves the history untouched", restored.tax.history == saved_company.tax_history);
::CompanyDataTable[0] = { tax_schema = 2, tax_history = saved_company.tax_history, points = 0,
                          global_goal = null, statistics = array(Statistics.END - 1, -1) };
local packed_legacy = Company(0, true);
Check("schema 2 load leaves the history untouched", packed_legacy.tax.history == saved_company.tax_history);
CheckEqual("schema 2 history does not inflate the new total", packed_legacy.tax.days, 0);
CheckEqual("schema 2 gets an empty days goal slot", packed_legacy.statistics[Statistics.TAX_DAYS], -1);
local twice = restored.SavingCompanyData();
CheckEqual("saving a loaded company keeps the same rows", twice.tax_history[1].funding.towns.len(), 2);
::CompanyDataTable[0] <- { points = 0, global_goal = null, statistics = array(Statistics.END, -1),
    tax_history = [{ year = 2039, month = 12, rail_road = 10, docks = 0, rebate = 0, total = 10,
                     town_funding = [{ town_id = 40, portion = 10, days = 1 }] },
                   { year = 2040, month = 1, rail_road = 20, docks = 0, rebate = 0, total = 20 },
                   { year = 2040, month = 2, rail_road = 30, docks = 0, rebate = 0, total = 30,
                     town_funding = [{ town_id = 41, portion = 10, days = 1 },
                                     { town_id = 42, portion = 20, days = 2, applied = 5 }] }] };
local legacy_rows = Company(0, true);
CheckEqual("schema 1 rows load packed", legacy_rows.tax.history[0].funding.towns[0], 40);
CheckEqual("schema 1 portions load packed", legacy_rows.tax.history[0].funding.portions[0], 10);
CheckEqual("schema 1 days load packed", legacy_rows.tax.history[0].funding.days[0], 1);
Check("schema 1 rows without applied load no applied array", !legacy_rows.tax.history[0].funding.rawin("applied"));
Check("schema 1 entry without funding stays unfunded", !legacy_rows.tax.history[1].rawin("funding"));
Check("schema 1 drops the row tables", !legacy_rows.tax.history[0].rawin("town_funding"));
CheckEqual("schema 1 keeps entry totals", legacy_rows.tax.history[2].total, 30);
CheckEqual("schema 1 mixed rows load every town", legacy_rows.tax.history[2].funding.towns.len(), 2);
CheckEqual("schema 1 mixed rows fill 0 for a missing applied", legacy_rows.tax.history[2].funding.applied[0], 0);
CheckEqual("schema 1 mixed rows keep the applied value", legacy_rows.tax.history[2].funding.applied[1], 5);
CheckEqual("schema 1 saves again in the packed shape", legacy_rows.SavingCompanyData().tax_history[0].funding.days[0], 1);
CheckEqual("schema 1 saves again with the current schema", legacy_rows.SavingCompanyData().tax_schema, TAX_SCHEMA_VERSION);
::CompanyDataTable[0] <- { points = 7, global_goal = 1, statistics = [2, 3] };
local old_company = Company(0, true);
CheckEqual("old statistics grow to current size", old_company.statistics.len(), Statistics.END);
CheckEqual("old statistics preserve goal ids", old_company.statistics[1], 3);
CheckEqual("new statistics slots are unset", old_company.statistics[Statistics.TAX_FUNDING], -1);
for (local i = 0; i < 40; ++i)
    company.tax.RecordHistory(2041, i, 10, 20, 1);
CheckEqual("history retains 36 entries", company.tax.history.len(), 36);
CheckEqual("history removes oldest entries", company.tax.history[0].month, 4);
CheckEqual("history keeps latest entry", company.tax.history[35].month, 39);
local empty_company = TestCompany(1);
empty_company.tax.RecordFunding(2040, 2, [{ town_id = 1, portion = 10, days = 1 }]);
CheckEqual("funding without tax history is ignored", empty_company.tax.history.len(), 0);

print("Small-town monitoring and missing subsidy contributors\n");
local check_settings = { landscape = 0, valid_companies = [0], monitoring_timeout = 365 };
::TownDataTable <- {};
local small_timeout = CheckedTown(50, 80, true);
small_timeout.contributor = 0;
Check("small town is not growth-managed", !small_timeout.MonthlyCheckTown(check_settings));
Check("small town still times out", !small_timeout.is_monitored);
CheckEqual("small town clears its contributor", small_timeout.contributor, -1);
CheckEqual("small town retains normal growth after timeout", ::stub_growth_rate[50], GSTown.TOWN_GROWTH_NORMAL);
local small_served = CheckedTown(51, 80, true);
small_served.contributor = 0;
::stub_pickups[51] <- 5;
small_served.MonthlyCheckTown(check_settings);
Check("small served town stays monitored", small_served.is_monitored);
CheckEqual("small served town refreshes last pickup date", small_served.last_delivery, 1000);
CheckEqual("small served town clears stale contributor", small_served.contributor, -1);
local no_timeout = CheckedTown(52, 80, true);
no_timeout.contributor = 0;
no_timeout.MonthlyCheckTown({ landscape = 0, valid_companies = [0], monitoring_timeout = 0 });
Check("small town honors disabled monitoring timeout", no_timeout.is_monitored);
CheckEqual("small town with timeout disabled has no contributor", no_timeout.contributor, -1);
local sorted = null;
try {
    sorted = SortTowns([{ id = 1, is_monitored = true, contributor = 9 },
                        { id = 2, is_monitored = true, contributor = 0 },
                        { id = 3, is_monitored = false, contributor = -1 }], [{ id = 0 }]);
} catch (error) {}
Check("subsidy sorting tolerates a removed company", sorted != null);
if (sorted != null) {
    CheckEqual("subsidy sorting keeps current contributor", sorted.contributed[0][0], 1);
    CheckEqual("subsidy sorting keeps unmonitored town", sorted.not_monitored[0], 3);
}

print("Fastest-growing town goal\n");
local goal_company = TestCompany(0);
local zero_days = CheckedTown(84, 600, true);
local five_days = CheckedTown(85, 600, true);
zero_days.tgr_average = 0;
five_days.tgr_average = 5;
local fastest = Statistics.FASTEST_GROWING_TOWN;
goal_company.MonthlyUpdateGUIGoals([five_days, zero_days]);
CheckEqual("eligible zero-day town outranks five days",
           ::stub_goal_progress[goal_company.statistics[fastest]].values[0], 0);
goal_company.MonthlyUpdateGUIGoals([zero_days]);
Check("a lone eligible zero-day town retains its goal", GSGoal.IsValidGoal(goal_company.statistics[fastest]));

zero_days.allowGrowth = false;
goal_company.MonthlyUpdateGUIGoals([zero_days, five_days]);
CheckEqual("stopped zero-day town cannot win",
           ::stub_goal_progress[goal_company.statistics[fastest]].values[0], 5);
five_days.tgr_average = null;
goal_company.MonthlyUpdateGUIGoals([zero_days, five_days]);
Check("stopped and unsampled towns give no fastest goal", !GSGoal.IsValidGoal(goal_company.statistics[fastest]));

print("ChargeTaxes end to end\n");
::stub_population[60] <- 600;
::stub_population[61] <- 1000;
::stub_ratings[60] <- 500;
::stub_ratings[61] <- 0;
company = TestCompany(0);
company.points_this_month = 100;
empty_company = TestCompany(1);
local invalid_company = TestCompany(9);
ChargeTaxes([company, empty_company, invalid_company], {
    [0] = [{ id = 60, is_monitored = true }, { id = 61, is_monitored = false }]
}, 1000);
CheckEqual("tax combines rates, rating discount, surcharge and rebate", company.tax.last_month, 1487);
CheckEqual("tax records growth rebate", company.tax.rebate_last_month, 200);
CheckEqual("tax debits bank balance", ::stub_payments[0].amount, -1487);
CheckEqual("tax uses served town when HQ is absent", ::stub_payments[0].tile, 60);
CheckEqual("tax cumulative buckets sum to total", company.tax.rail_road_paid + company.tax.dock_paid, company.tax.paid);
CheckEqual("tax history records month charged", company.tax.history[0].month, 2);
CheckEqual("empty infrastructure records a zero bill", empty_company.tax.history[0].total, 0);
CheckEqual("invalid company gets no tax history", invalid_company.tax.history.len(), 0);
CheckEqual("only taxed company gets a bank debit", ::stub_payments.len(), 1);
company.points_this_month = 100000;
ChargeTaxes([company], { [0] = [{ id = 60, is_monitored = true }] }, 1000);
CheckEqual("full rebate produces zero net tax", company.tax.last_month, 0);
CheckEqual("full rebate creates no bank debit", ::stub_payments.len(), 1);
::stub_settings.tax_enable = 0;
company.tax.last_month = 999;
ChargeTaxes([company], {}, 1000);
CheckEqual("disabled tax clears monthly total", company.tax.last_month, 0);
CheckEqual("disabled tax creates no history entry", company.tax.history.len(), 2);
::stub_settings.tax_enable = 1;
::stub_settings.tax_airport_rate = -1;
CheckEqual("unknown tax setting cannot pay company", GetTaxSetting("tax_airport_rate"), 0);
::stub_settings.tax_airport_rate = 40;
::stub_population[62] <- 6000;
::stub_ratings[62] <- 1000;
company = TestCompany(0);
ChargeTaxes([company], { [0] = [{ id = 60, is_monitored = true }, { id = 62, is_monitored = true }] }, 1000);
CheckEqual("rating discount weighs towns by population", company.tax.last_month, 1411);

print("Tax rating and surcharge boundaries\n");
::stub_ratings[63] <- -500;
::stub_ratings[64] <- 500;
::stub_ratings[65] <- 1500;
::stub_rating_classes[66] <- GSTown.TOWN_RATING_NONE;
::stub_rating_classes[67] <- GSTown.TOWN_RATING_INVALID;
CheckEqual("negative town rating only forgoes the discount", GetTownTaxMultiplier(63, 0, 1.0), 1.0);
CheckEqual("half rating earns half the configured discount", GetTownTaxMultiplier(64, 0, 0.5), 0.75);
CheckEqual("rating above 1000 is capped at 1000", GetTownTaxMultiplier(65, 0, 0.5), 0.5);
CheckEqual("100 percent discount can zero the multiplier", GetTownTaxMultiplier(65, 0, 1.0), 0.0);
CheckEqual("disabled rating discount leaves the tax unchanged", GetTownTaxMultiplier(65, 0, 0.0), 1.0);
// There are no detailed rating entries for these towns: the sentinels must short-circuit.
CheckEqual("unrated town gets no discount", GetTownTaxMultiplier(66, 0, 1.0), 1.0);
CheckEqual("invalid rating gets no discount", GetTownTaxMultiplier(67, 0, 1.0), 1.0);

::stub_population[60] = 500;
::stub_ratings[60] = 0;
local threshold_company = TestCompany(0);
ChargeTaxes([threshold_company], { [0] = [{ id = 60, is_monitored = true }] }, 1000);
CheckEqual("population of 500 does not incur the large town surcharge", threshold_company.tax.last_month, 1800);
::stub_population[60] = 501;
ChargeTaxes([threshold_company], { [0] = [{ id = 60, is_monitored = true }] }, 1000);
CheckEqual("population of 501 incurs the large town surcharge", threshold_company.tax.last_month, 2250);
ChargeTaxes([threshold_company], {}, 1000);
CheckEqual("infrastructure without any contributed towns is still taxed", threshold_company.tax.last_month, 1800);
CheckEqual("no HQ or served town uses an unlocated debit", ::stub_payments.top().tile, -1);

// Two bills in one pass: prefer the valid company HQ even when a town is served.
local other = TestCompany(1);
::stub_hq[0] <- 777;
::stub_infra[1] = [1, 0, 0];
local previous_debits = ::stub_payments.len();
ChargeTaxes([threshold_company, other], { [0] = [{ id = 60, is_monitored = true }] }, 1000);
CheckEqual("both companies were independently debited", ::stub_payments.len() - previous_debits, 2);
CheckEqual("first company's HQ is preferred to the town tile", ::stub_payments[previous_debits].tile, 777);
CheckEqual("second company's bill uses its own infrastructure", ::stub_payments.top().amount, -10);
CheckEqual("second company's debit uses its own id", ::stub_payments.top().id, 1);
delete ::stub_hq[0];
::stub_infra[1] = [0, 0, 0];

local saved_rates = {};
foreach (rate in ["tax_rate", "tax_canal_rate", "tax_dock_rate", "tax_airport_rate"]) {
    saved_rates[rate] <- ::stub_settings[rate];
    ::stub_settings[rate] = 0;
}
previous_debits = ::stub_payments.len();
local previous_history = other.tax.history.len();
ChargeTaxes([other], {}, 1000);
CheckEqual("all rates zero clear a previous bill", other.tax.last_month, 0);
CheckEqual("all rates zero skip creating a history entry", other.tax.history.len(), previous_history);
CheckEqual("all rates zero skip bank debits", ::stub_payments.len(), previous_debits);
foreach (rate, value in saved_rates) ::stub_settings[rate] = value;

print("ManageTowns monthly wiring\n");
::CargoCatNum = 3;
::CargoMinPopDemand = [0, 1000, 4000];
::CargoPermille = [100, 100, 100];
::CargoDecay = [0.0, 0.0, 0.0];
::stub_infra[0] = [100, 0, 0];
::stub_stations[0] = [0, 0];
::stub_settings.tax_rating_discount = 0;
::stub_settings.tax_growth_rebate = 0;
local monthly = MainClass();
::SettingsTable.use_town_sign <- false;
::SettingsTable.randomization <- Randomization.INDUSTRY_ASC;
monthly.current_date = 999;
monthly.current_month = 1;
monthly.current_year = 2040;
monthly.story_editor = StoryEditor();
company = TestCompany(0);
company.points_this_month = 10;
monthly.companies = [company];
local active = CheckedTown(70, 600, true);
active.contributor = 0;
::stub_pickups[70] <- 5;
::stub_ratings[70] <- 0;
local timeout = CheckedTown(71, 600, true);
timeout.contributor = 0;
::stub_ratings[71] <- 0;
local small = CheckedTown(72, 80, true);
small.contributor = 0;
::stub_ratings[72] <- 0;
monthly.towns = [active, timeout, small];
monthly.ManageTowns();
CheckEqual("monthly tax uses settled monitoring state", company.tax.last_month, 1250);
CheckEqual("monthly funding contains just managed town", company.tax.history[0].funding.towns.len(), 1);
CheckEqual("monthly funding matches taxed amount", company.tax.history[0].funding.portions[0], 1250);
CheckEqual("monthly funding is applied before growth update", active.tgr_array[0], 88);
CheckEqual("monthly funding records the days the town applied", company.tax.history[0].funding.applied[0], 12);
CheckEqual("applied days appear in the company goal", ::stub_goal_progress[company.statistics[Statistics.TAX_DAYS]].values[0], 12);
CheckEqual("monthly pass clears previous growth points after tax", company.points_this_month, 0);
CheckEqual("monthly pass updates month", monthly.current_month, 2);
CheckEqual("monthly pass drops timed-out contributor", timeout.contributor, -1);
CheckEqual("monthly pass drops small-town contributor", small.contributor, -1);
CheckEqual("GUI excludes stale contributors", ::stub_goal_progress[company.statistics[Statistics.NUM_TOWNS]].values[0], 0);
monthly.ManageTowns();
CheckEqual("same day does not charge again", company.tax.history.len(), 1);
::stub_date = 1001;
monthly.ManageTowns();
CheckEqual("same month does not charge again", company.tax.history.len(), 1);
::stub_date = 1030;
::stub_month = 3;
::stub_deliveries[70] <- 10;
active.contributor = 0;
::stub_settings.tax_growth_boost = 0;
monthly.ManageTowns();
Check("boost off records no funding rows", !company.tax.history[1].rawin("funding"));
CheckEqual("boost off stores unboosted sample", active.tgr_array[1], 100);
CheckEqual("deliveries refresh contributor", active.contributor, 0);
::stub_date = 1060;
::stub_month = 4;
::stub_settings.tax_growth_boost = 10;
::stub_settings.tax_split_mode <- 1;
local second = CheckedTown(76, 1800, true);
second.contributor = 0;
::stub_pickups[76] <- 5;
::stub_ratings[76] <- 0;
::stub_deliveries[76] <- 10;
monthly.towns = [active, second];
monthly.ManageTowns();
local rows = company.tax.history[2].funding;
CheckEqual("population split records both towns", rows.towns.len(), 2);
CheckEqual("two big towns raise the surcharge", company.tax.history[2].total, 1500);
CheckEqual("population split gives the big town three quarters", rows.portions[1], 1125);
CheckEqual("population split gives the small town a quarter", rows.portions[0], 375);
CheckEqual("big town sample carries its own days", second.tgr_array[0], 100 - 11);
CheckEqual("small town sample carries its own days", active.tgr_array[2], 100 - 3);
CheckEqual("applied days follow each town's own share", rows.applied[1], 11);
// Floats compare equal to integers here, but OpenTTD GS save data cannot contain floats.
local saved_month = company.SavingCompanyData().tax_history[2];
foreach (key in ["year", "month", "rail_road", "docks", "rebate", "total"])
    CheckEqual("tax history saves integer " + key, typeof saved_month[key], "integer");
foreach (key in ["towns", "portions", "days", "applied"]) {
    local all_ints = true;
    foreach (value in saved_month.funding[key])
        if (typeof value != "integer") all_ints = false;
    Check("funding history saves integers in " + key, all_ints);
}

delete ::stub_settings.tax_split_mode;
::stub_date = 1091;
::stub_month = 5;
::stub_settings.tax_growth_boost = 1000;
monthly.ManageTowns();
rows = company.tax.history[3].funding;
CheckEqual("a huge boost still asks for its full days", rows.days[0], 750);
CheckEqual("the recorded applied days stop at half the rate", rows.applied[0], 50);
CheckEqual("the town sample matches the applied days", active.tgr_array[3], 50);
::stub_settings.tax_growth_boost = 0;
::stub_month = 3;
::stub_date = 1030;

print("Forced initialization pass\n");
::stub_settings.tax_growth_boost = 10;
::stub_date = 1031;
local forced = MainClass();
::SettingsTable.use_town_sign <- false;
::SettingsTable.randomization <- Randomization.INDUSTRY_ASC;
forced.current_date = 1030;
forced.current_month = 3;
forced.current_year = 2040;
forced.story_editor = StoryEditor();
company = TestCompany(0);
company.points_this_month = 10;
forced.companies = [company];
local forced_town = CheckedTown(73, 600, true);
forced_town.contributor = 0;
forced_town.limit_delay = 2;
::stub_pickups[73] <- 5;
::stub_ratings[73] <- 0;
local starting = CheckedTown(77, 600, false);
starting.initialized = false;
forced.towns = [forced_town, starting];
forced.finish_init_pass = true;
forced.ManageTowns();
CheckEqual("forced pass adds no growth sample to a loaded town", forced_town.tgr_array[0], 0);
CheckEqual("forced pass leaves the limiter delay alone", forced_town.limit_delay, 2);
CheckEqual("forced pass keeps the contributor", forced_town.contributor, 0);
Check("forced pass finishes a town still initializing", starting.initialized);
CheckEqual("forced pass charges no tax", company.tax.history.len(), 0);
CheckEqual("forced pass keeps pending growth points", company.points_this_month, 10);
Check("forced pass clears its flag", !forced.finish_init_pass);
CheckEqual("forced pass keeps the current month", forced.current_month, 3);
::stub_date = 1032;
forced.ManageTowns();
CheckEqual("same month after forced pass runs no monthly update", forced_town.tgr_array[0], 0);
::stub_month = 4;
::stub_date = 1061;
forced.ManageTowns();
CheckEqual("next month after forced pass charges tax once", company.tax.history.len(), 1);
Check("next month after forced pass takes the first growth sample", forced_town.tgr_array[0] > 0);
::stub_month = 3;
::stub_date = 1030;
::stub_settings.tax_growth_boost = 0;

print("Forced initialization pass landing in a new month\n");
::stub_month = 4;
::stub_date = 1031;
local forced_new = MainClass();
::SettingsTable.use_town_sign <- false;
::SettingsTable.randomization <- Randomization.INDUSTRY_ASC;
forced_new.current_date = 1030;
forced_new.current_month = 3;
forced_new.current_year = 2040;
forced_new.story_editor = StoryEditor();
company = TestCompany(0);
company.points_this_month = 10;
forced_new.companies = [company];
local forced_new_town = CheckedTown(76, 600, true);
forced_new_town.contributor = 0;
::stub_pickups[76] <- 5;
::stub_ratings[76] <- 0;
forced_new.towns = [forced_new_town];
forced_new.finish_init_pass = true;
forced_new.ManageTowns();
CheckEqual("forced pass in a new month records one tax entry", company.tax.history.len(), 1);
CheckEqual("forced pass in a new month resets growth points", company.points_this_month, 0);
Check("forced pass in a new month clears its flag", !forced_new.finish_init_pass);
CheckEqual("forced pass in a new month advances the month", forced_new.current_month, 4);
::stub_month = 3;
::stub_date = 1030;

print("Company removal clears contributors\n");
local removal = MainClass();
::SettingsTable.use_town_sign <- false;
::SettingsTable.randomization <- Randomization.INDUSTRY_ASC;
local gone_company = TestCompany(5);
local kept_company = TestCompany(0);
removal.companies = [gone_company, kept_company];
local gone_town = CheckedTown(74, 600, true);
gone_town.contributor = 5;
local kept_town = CheckedTown(75, 600, true);
kept_town.contributor = 0;
removal.towns = [gone_town, kept_town];
removal.UpdateCompanyList();
Check("removed company drops out of the company list", removal.companies.find(gone_company) == null);
CheckEqual("removed company loses its town", gone_town.contributor, -1);
CheckEqual("surviving company keeps its town", kept_town.contributor, 0);
::stub_population[74] <- 700;
removal.DailyManageTownPopulation();
CheckEqual("growth in a dropped town earns nobody points", kept_company.points_this_month, 0);

print("Tax funding Story Book command workload\n");
::SettingsTable.wallclock_timekeeping <- 0;
company = TestCompany(0);
company.tax.funding_page = 10;
for (local month = 1; month <= 12; ++month) {
    company.tax.RecordHistory(2040, month, 300000, 0, 0);
    company.tax.RecordFunding(2040, month, FundingRows(300, 1000, 10));
}
local editor = StoryEditor();
::stub_story_commands = 0;
editor.UpdateTaxFundingPage(company);
print("  funding initial commands (12 months, 300 towns): " + ::stub_story_commands + "\n");
::stub_story_commands = 0;
editor.UpdateTaxFundingPage(company);
print("  funding rebuild commands (same workload): " + ::stub_story_commands + "\n");
Check("funding rebuild stays below 50 story commands", ::stub_story_commands < 50);
CheckEqual("unchanged funding sends no commands", ::stub_story_commands, 0);

function PageTexts(page, text_id)
{
    local texts = [];
    foreach (id, element in ::stub_story_elements) {
        if (element.page == page && element.text.id == text_id)
            texts.append(element.text);
    }
    return texts;
}

CheckEqual("funding page shows one month", PageTexts(10, GSText.STR_SB_TAX_FUNDING_MONTH).len(), 1);
CheckEqual("funding page starts with most recent funded month", PageTexts(10, GSText.STR_SB_TAX_FUNDING_MONTH)[0].values[0].values[0], 204012);
CheckEqual("funding page caps visible towns at 20", PageTexts(10, GSText.STR_SB_TAX_FUNDING_TOWN).len(), 20);
local seen = {};
for (local page = 0; page < 15; ++page) {
    foreach (text in PageTexts(10, GSText.STR_SB_TAX_FUNDING_TOWN))
        seen[text.values[0]] <- true;
    if (page < 14) {
        ::stub_story_commands = 0;
        editor.HandleTaxButton([company], PageButton(0, 10, company.tax.funding_next_towns_button));
        Check("town page " + page + " has bounded commands", ::stub_story_commands <= 52);
    }
}
CheckEqual("paging preserves all 300 funding rows", seen.len(), 300);
CheckEqual("last town page has no more button", company.tax.funding_next_towns_button, -1);
editor.HandleTaxButton([company], PageButton(1, 10, company.tax.funding_previous_towns_button));
CheckEqual("another company cannot page funding", company.tax.funding_town_offset, 280);
editor.HandleTaxButton([company], PageButton(0, 999, company.tax.funding_previous_towns_button));
CheckEqual("another page cannot change funding offset", company.tax.funding_town_offset, 280);
local stale_button = company.tax.funding_previous_towns_button;
editor.HandleTaxButton([company], PageButton(0, 10, stale_button));
CheckEqual("previous towns moves back by 20", company.tax.funding_town_offset, 260);
editor.HandleTaxButton([company], PageButton(0, 10, stale_button));
CheckEqual("stale button ids are ignored", company.tax.funding_town_offset, 260);
editor.HandleTaxButton([company], PageButton(0, 10, company.tax.funding_previous_button));
CheckEqual("older funding month advances offset", company.tax.funding_offset, 1);
CheckEqual("changing funding month resets town offset", company.tax.funding_town_offset, 0);
CheckEqual("older funding month is displayed", PageTexts(10, GSText.STR_SB_TAX_FUNDING_MONTH)[0].values[0].values[0], 204011);
editor.HandleTaxButton([company], PageButton(0, 10, company.tax.funding_next_button));
CheckEqual("newer funding month returns to latest", company.tax.funding_offset, 0);
company.tax.funding_offset = 99;
company.tax.funding_town_offset = 999;
editor.UpdateTaxFundingPage(company);
CheckEqual("trimmed history resets invalid month offset", company.tax.funding_offset, 0);
CheckEqual("smaller month resets invalid town offset", company.tax.funding_town_offset, 0);
company.tax.RecordHistory(2041, 1, 1000, 0, 0);
editor.UpdateTaxFundingPage(company);
CheckEqual("funding page skips unfunded months", PageTexts(10, GSText.STR_SB_TAX_FUNDING_MONTH)[0].values[0].values[0], 204012);
company.tax.history = [{ year = 2040, month = 1, rail_road = 0, docks = 0, rebate = 0, total = 0 }];
editor.UpdateTaxFundingPage(company);
CheckEqual("old history without funding shows empty page", PageTexts(10, GSText.STR_SB_TAX_FUNDING_EMPTY).len(), 1);
CheckEqual("empty funding page clears buttons", company.tax.funding_previous_button, -1);
company.tax.history = [];
company.tax.RecordHistory(2040, 1, 21000, 0, 0);
company.tax.RecordFunding(2040, 1, FundingRows(21, 1000, 10));
editor.UpdateTaxFundingPage(company);
editor.HandleTaxButton([company], PageButton(0, 10, company.tax.funding_next_towns_button));
CheckEqual("partial final page shows remaining row", PageTexts(10, GSText.STR_SB_TAX_FUNDING_TOWN).len(), 1);
CheckEqual("partial final page keeps last town", PageTexts(10, GSText.STR_SB_TAX_FUNDING_TOWN)[0].values[0], 20);
company.tax.history = [];
company.tax.RecordHistory(2040, 1, 2000, 0, 0);
company.tax.RecordFunding(2040, 1, [{ town_id = 1, portion = 2000, days = 20, applied = 9 }]);
editor.UpdateTaxFundingPage(company);
CheckEqual("rows with applied days use the longer line", PageTexts(10, GSText.STR_SB_TAX_FUNDING_TOWN_APPLIED).len(), 1);
CheckEqual("funding header takes a currency amount", PageTexts(10, GSText.STR_SB_TAX_FUNDING_MONTH)[0].values[1], 2000);
CheckEqual("funding row takes a currency amount", PageTexts(10, GSText.STR_SB_TAX_FUNDING_TOWN_APPLIED)[0].values[2], 2000);
CheckEqual("longer line shows the days bought", PageTexts(10, GSText.STR_SB_TAX_FUNDING_TOWN_APPLIED)[0].values[3], 20);
CheckEqual("longer line shows the days applied", PageTexts(10, GSText.STR_SB_TAX_FUNDING_TOWN_APPLIED)[0].values[4], 9);
CheckEqual("older rows keep the shorter line", PageTexts(10, GSText.STR_SB_TAX_FUNDING_TOWN).len(), 0);
company.tax.history_page = 11;
company.tax.RecordHistory(2040, 2, 1200, 300, 100);
editor.UpdateTaxHistoryPage(company);
local bill_rows = PageTexts(11, GSText.STR_SB_TAX_HISTORY_ROW);
CheckEqual("both history rows are present", bill_rows.len(), 2);
local february = bill_rows[0].values[0].values[0] == 204002 ? bill_rows[0] : bill_rows[1];
CheckEqual("history uses a localized charge month", february.values[0].id, GSText.STR_SB_TAX_DATE);
CheckEqual("history displays February 2040", february.values[0].values[0], 204002);
CheckTable("history passes four currency amounts in order", [february.values.slice(1)], [[1200, 300, 100, 1500]]);
for (local i = 0; i < 24; ++i)
    company.tax.RecordHistory(2041 + i / 12, 1 + i % 12, 1000, 0, 0);
editor.UpdateTaxHistoryPage(company);
CheckEqual("tax history still shows 12 months", PageTexts(11, GSText.STR_SB_TAX_HISTORY_ROW).len(), 12);
local older = company.tax.history_previous_button;
::stub_story_commands = 0;
editor.UpdateTaxHistoryPage(company);
CheckEqual("unchanged history sends no commands", ::stub_story_commands, 0);
company.tax.RecordHistory(2043, 1, 2000, 0, 0);
editor.UpdateTaxHistoryPage(company);
CheckEqual("history updates in place", ::stub_story_commands, 25);
CheckEqual("history keeps the older button", company.tax.history_previous_button, older);
GSStoryPage.RemoveElement(older);
editor.UpdateTaxHistoryPage(company);
Check("deleted button is recreated", GSStoryPage.IsValidStoryPageElement(company.tax.history_previous_button));
CheckEqual("recovery leaves one history page of rows", PageTexts(11, GSText.STR_SB_TAX_HISTORY_ROW).len(), 12);
editor.HandleTaxButton([company], PageButton(0, 11, company.tax.history_previous_button));
CheckEqual("tax history older button still pages by 12", company.tax.history_offset, 12);
editor.HandleTaxButton([company], PageButton(0, 11, company.tax.history_next_button));
CheckEqual("tax history newer button still returns to latest", company.tax.history_offset, 0);

print("Monthly growth sample history\n");
local history_game = MainClass();
::SettingsTable <- {
    use_town_sign = false, randomization = Randomization.INDUSTRY_ASC, display_cargo = true,
    cargo_6_category = false, category_min_pop = [0, 1000, 4000]
};
local history_settings = {
    d_factor = 1.0, g_factor = 100, e_factor = 2, sup_imp_part = 0.5,
    lowest_tgr = 0, allow_0_days_growth = true, valid_companies = [], tax_funding = {}, info_mode = 1
};
local sample = function(town, rate) {
    history_settings.lowest_tgr = rate;
    town.MonthlyManageTown(history_settings);
    return ::stub_growth_rate[town.id];
};

local cold = CheckedTown(80, 600, true);
CheckEqual("the first zero-day sample reaches OpenTTD", sample(cold, 0), 0);
CheckEqual("a leading zero is not padding", sample(cold, 10), 5);
local town = CheckedTown(81, 600, true);
sample(town, 10);
CheckEqual("10 and 0 average five days", sample(town, 0), 5);
history_game.towns = [town];
history_game.gs_init_done = true;
local save = history_game.Save();
local loaded = MainClass();
loaded.Load(0, save);
local restored = GoalTown(81, true, 0, null, 0);
CheckEqual("10, 0, save/load, 10 averages six days", sample(restored, 10), 6);
for (local i = 0; i < 6; i++) sample(restored, 10);
CheckEqual("a zero still counts at the front of a full window", ::stub_growth_rate[81], 8);
CheckEqual("a zero eventually ages out of the eight-month window", sample(restored, 10), 10);

restored.last_delivery = 0;
Check("inactivity ends monitoring", !restored.MonthlyCheckTown(check_settings));
::stub_pickups[81] <- 1;
Check("new pickup resumes monitoring", restored.MonthlyCheckTown(check_settings));
CheckEqual("first sample after inactivity starts a new window", sample(restored, 24), 24);

// Old saves have no way to separate zero padding from real samples.
// Do not resurrect nonzero stale values after the first zero.
foreach (count in [null, -1, 9, "2"]) {
    local old = SavedTown(600, GetIndustryHash([[5]]));
    old.tgr_array = [12, 6, 0, 90, 0, 0, 0, 0];
    if (count != null) old.tgr_sample_count <- count;
    ::TownDataTable[82] <- old;
    ::stub_population[82] <- 600;
    local legacy = GoalTown(82, true, 0, null, 0);
    sample(legacy, 12);
    CheckEqual("legacy prefix migrates without reviving stale tail (" + count + ")", sample(legacy, 14), 11);
}

local toggled = CheckedTown(89, 600, true);
for (local i = 0; i < 7; i++) sample(toggled, 0);
history_settings.allow_0_days_growth = false;
CheckEqual("disabling zero-day growth immediately floors the commanded interval", sample(toggled, 1), 1);
history_settings.allow_0_days_growth = true;
CheckEqual("reenabling zero-day growth still counts the original history", sample(toggled, 1), 0);
