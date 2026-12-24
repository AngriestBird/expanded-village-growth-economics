/* Renders Story Book pages and town texts from fixed data, with page elements in order.
 * tools/run_tests.py compares the "@golden" lines with tests/golden/ and formats
 * each record through its English template. Load this file last: it replaces
 * ::SettingsTable and the cargo tables, which the other tests build up in order.
 */

/* A GSText prints as a JSON array of its string name and parameters. */
function GoldenValue(value)
{
    if (value instanceof GSText) {
        local entry = ::test_strings[value.id];
        local colon = entry.find(":");
        local record = "[\"" + (colon == null ? entry : entry.slice(0, colon)) + "\"";
        foreach (param in value.values)
            record += ", " + GoldenValue(param);
        return record + "]";
    }
    if (typeof value == "string") return "\"" + value + "\"";
    // Squirrel prints the float 1.0 as 1, so other types have to be rejected here
    if (typeof value != "integer") throw "GSText parameter of type " + typeof value;
    return value.tostring();
}

function GoldenPage(name, page)
{
    local types = ["text", "push_button", "tile_button"];    // indexed by GSStoryPage.SPET_*
    local ids = [];
    foreach (id, element in ::stub_story_elements) {
        if (element.page == page)
            ids.append(id);
    }
    ids.sort();
    print("@golden " + name + "\n");
    foreach (id in ids) {
        local element = ::stub_story_elements[id];
        print("@golden " + name + " " + types[element.type] + " " + GoldenValue(element.text) + "\n");
    }
}

function GoldenTexts(name, texts)
{
    print("@golden " + name + "\n");
    foreach (text in texts)
        print("@golden " + name + " text " + GoldenValue(text) + "\n");
}

function GoldenWelcome(name, settings)
{
    ResetStubs();
    SetSettings(settings);
    ::Economy <- 1;
    ::CargoCatNum <- 5;
    ::CargoLimiter <- [0, 2];
    StoryEditor().WelcomePage(1);
    GoldenPage(name, 1);
}

GoldenWelcome("welcome", { tax_enable = 0, supply_impacting_part = 60 });
GoldenWelcome("welcome_all_features", { limit_min_transport = 40, limiter_delay = 3, eternal_love = 2 });
GoldenWelcome("welcome_limiter_no_delay", { tax_enable = 0, limit_min_transport = 40 });

function GoldenCargo(name, randomization, categories)
{
    ResetStubs();
    ::SettingsTable <- { randomization = randomization };
    ::CargoCatNum <- categories;
    ::CargoCat <- [[0, 2], [5], [8, 11], [1], [3, 4], [6]];
    ::CargoCatList <- [0, 1, 2, 3, 4, 16];
    ::CargoMinPopDemand <- [0, 500, 1000, 4000, 8000, 16000];
    ::CargoDecay <- [0.5, 0.25, 0.125, 0.75, 0.375, 0.625];
    StoryEditor().CargoInfoPage(1);
    GoldenPage(name, 1);
}

GoldenCargo("cargo_categories", Randomization.NONE, 6);
GoldenCargo("cargo_categories_fixed", Randomization.FIXED_2, 3);
GoldenCargo("cargo_categories_range", Randomization.RANGE_1_3, 3);

function GoldenTaxCompany(history)
{
    local company = Company(0, false);
    company.tax.history = history;
    company.tax.history_page = 1;
    company.tax.funding_page = 2;
    return company;
}

function GoldenTaxHistory(name, history, credit)
{
    ResetStubs();
    ::SettingsTable <- { wallclock_timekeeping = 0 };
    local company = GoldenTaxCompany(history);
    company.tax.credit = credit;
    StoryEditor().UpdateTaxHistoryPage(company);
    GoldenPage(name, 1);
}

GoldenTaxHistory("tax_history_empty", [], 0);
// Oldest first: a holiday, a ramp month, then a full bill with adjustments and credit
GoldenTaxHistory("tax_history", [
    { year = 2040, month = 1, rail_road = 0, docks = 0, rebate = 0, total = 0, percent = 0 },
    { year = 2040, month = 2, rail_road = 300, docks = 100, rebate = 20, total = 380, percent = 50 },
    { year = 2040, month = 3, rail_road = 1200, docks = 400, rebate = 100, total = 1500,
      adjustments = [10, 300, 25], credit = 200 }
], 800);

// Enough towns and months for all four paging buttons, dated by wallclock period
ResetStubs();
::SettingsTable <- { wallclock_timekeeping = 1 };
local towns = [];
for (local id = 0; id < 41; ++id)
    towns.append(id);
local funded = GoldenTaxCompany([
    { year = 2040, month = 1, total = 500, funding = { towns = [1], portions = [500], days = [5] } },
    { year = 2040, month = 2, total = 4100,
      funding = { towns = towns, portions = array(41, 100), days = array(41, 1) } },
    { year = 2040, month = 3, total = 200, funding = { towns = [1], portions = [200], days = [2] } }
]);
funded.tax.funding_offset = 1;
funded.tax.funding_town_offset = 20;
StoryEditor().UpdateTaxFundingPage(funded);
GoldenPage("tax_funding", 2);

ResetStubs();
SetSettings({ tax_priorities = 1 });
::SettingsTable <- { wallclock_timekeeping = 0 };
::stub_population[2] <- 600;
local applied = GoldenTaxCompany([
    { year = 2040, month = 3, total = 1000,
      funding = { towns = [1, 2], portions = [750, 250], days = [7, 2], applied = [3, 2] } }
]);
applied.tax.selected_town = 2;
applied.tax.fund_weights[2] <- 3;
StoryEditor().UpdateTaxFundingPage(applied);
GoldenPage("tax_funding_applied", 2);

ResetStubs();
SetSettings({ tax_priorities = 1 });
local unfunded = GoldenTaxCompany([]);
unfunded.tax.selected_town = -2;
StoryEditor().UpdateTaxFundingPage(unfunded);
GoldenPage("tax_funding_empty", 2);

dofile("src/strings.nut", true);
function GoldenTown()
{
    ResetStubs();
    ::stub_population[1] <- 1234;
    ::SettingsTable <- { randomization = Randomization.NONE, display_cargo = false, use_town_sign = false,
                         wallclock_timekeeping = 0 };
    ::CargoCatNum <- 6;
    ::CargoCat <- [[0, 2], [5], [8, 11], [1], [3, 4], [6]];
    ::CargoCatList <- [0, 1, 2, 3, 4, 16];
    ::CargoLimiter <- [0, 2];
    local town = GoalTown(1, false, 0, null, 0);
    town.allowGrowth = true;
    town.town_goals_cat = [10, 20, 30, 0, 0, 0];
    town.town_supplied_cat = [1, 2, 3, 4, 5, 6];
    return town;
}

// Modes 2 to 5 are categories, cargos, combined and all cargos
local town = GoldenTown();
local texts = [town.TownBoxText(false, 0)];
foreach (mode in [2, 3, 4, 5]) texts.append(town.TownBoxText(true, mode));
town.contributor = 0;
texts.append(town.TownBoxText(true, 2));
GoldenTexts("town_box_modes", texts);

texts = [];
foreach (mode in [2, 3]) {
    town = GoldenTown();
    town.funding_applied = 4;
    texts.append(town.TownBoxText(true, mode));
    town.limit_transported = 5;
    texts.append(town.TownBoxText(true, mode));
    town.limit_delay = 1;
    texts.append(town.TownBoxText(true, mode));
    town.allowGrowth = false;
    texts.append(town.TownBoxText(true, mode));
}
GoldenTexts("town_box_limiter", texts);

texts = [];
for (local count = 1; count <= 6; ++count) {
    town = GoldenTown();
    ::CargoCatNum = count;
    town.town_goals_cat = array(count, 10);
    foreach (mode in [2, 3, 4]) texts.append(town.TownBoxText(true, mode));
}
GoldenTexts("town_box_categories", texts);

town = GoldenTown();
::SettingsTable.randomization = Randomization.FIXED_2;
::SettingsTable.display_cargo = true;
GoldenTexts("town_box_cargos_from_start", [town.TownBoxText(false, 0), town.TownBoxText(true, 3), town.TownBoxText(true, 4)]);

texts = [];
foreach (wallclock in [0, 1]) {
    town = GoldenTown();
    ::SettingsTable.wallclock_timekeeping = wallclock;
    foreach (rate in [0, 300, 301, 360, 361, 880, 881]) texts.append(town.TownSignText(rate));
    town.funding_applied = 4;
    texts.append(town.TownSignText(50));
}
GoldenTexts("town_sign", texts);
