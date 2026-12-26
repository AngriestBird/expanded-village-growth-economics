/* Starts whole games through MainClass::Start, new and from saves.
 * Load this file last: world.nut loads src/ again and replaces the stubs that earlier files changed.
 */

dofile("tests/world.nut", true);

/* Lists what is wrong after a year of play, or "". */
function GameProblems(run)
{
    if (run.problem != "") return run.problem;
    local game = run.game;
    if (!game.gs_init_done) return "startup failed";
    if (::stub_paused) return "the game stays paused";
    if (game.towns.len() != ::stub_population.len()) return game.towns.len() + " towns";
    foreach (town in game.towns) {
        if (town.town_cargo_cat.len() != ::CargoCatNum) return town.town_cargo_cat.len() + " categories in town " + town.id;
        local contributor = ::stub_served.rawin(town.id) ? ::stub_served[town.id] : -1;
        if (town.contributor != contributor) return "town " + town.id + " belongs to " + town.contributor;
        if (town.is_monitored != (contributor != -1)) return "wrong monitoring in town " + town.id;
    }
    foreach (company in game.companies) {
        if (company.tax.history.len() != 12) return company.tax.history.len() + " bills for company " + company.id;
        // Welcome, tax history and tax funding
        if (GSStoryPageList(company.id).len() != 3) return "wrong pages for company " + company.id;
    }
    return "";
}

print("Starting new games\n");
foreach (name, mode in getconsttable().Randomization) {
    foreach (chance in [0, 100]) {
        local label = name + " and " + chance + "% nearby";
        ResetWorld(ALL_TAXES);
        ::stub_settings.cargo_randomization = mode;
        ::stub_settings.near_cargo_probability = chance;
        local run = PlayMonths(12);
        CheckEqual("a year with " + label, GameProblems(run), "");
        // A save holds everything the script needs, so loading and saving again changes nothing
        local saved = SaveText(run.game.Save());
        local loaded = PlayMonths(0, compilestring("return " + saved)());
        CheckEqual("loading " + label, loaded.problem, "");
        CheckEqual("saving again with " + label, SaveText(loaded.game.Save()), saved);
    }
}
// Sets that stopped 1.4.0 at startup or in the first month, as industry types per number of accepted cargos
foreach (counts in [[3, 0, 0, 3, 3], [0, 2, 4, 0, 3], [0, 6, 4, 6, 0]]) {
    local problems = "";
    for (local seed = 1; seed <= 10; ++seed) {
        ResetWorld({ tax_enable = 1, cargo_randomization = Randomization.INDUSTRY_ASC, near_cargo_probability = 50 });
        ::stub_random = seed;
        ::stub_types = [];
        foreach (group, count in counts)
            for (local i = 0; i < count; ++i) ::stub_types.append(group == 0 ? i + 1 : group * 10 + i);
        ::stub_industries = {};
        foreach (i, type in ::stub_types) ::stub_industries[i] <- { type = type, tile = 100 + i * 40 };
        problems += GameProblems(PlayMonths(12));
    }
    CheckEqual("a year with industry types " + TableToString([counts]), problems, "");
}
CheckEqual("the cargo page is the only page for everyone", GSStoryPageList(GSCompany.COMPANY_INVALID).len(), 1);
ResetWorld(ALL_TAXES);
::stub_settings.force_economy = Economies.END;
CheckEqual("a year with generated categories", GameProblems(PlayMonths(12)), "");
foreach (landscape, name in { [1] = "arctic", [2] = "tropical" }) {
    ResetWorld({});
    ::stub_game_settings["game_creation.landscape"] <- landscape;
    foreach (id, _ in ::stub_population) ::stub_cargo_goals[id] <- 1;
    PlayMonths(0);
    local goals = 0;
    foreach (goal in ::stub_cargo_goals) goals += goal;
    CheckEqual("the " + name + " climate drops its own town goals", goals, 0);
}

print("Startup failures\n");
local warnings = [];
function FailedStart(name, prepare)
{
    ResetWorld(ALL_TAXES);
    prepare();
    local run = PlayMonths(1);
    CheckEqual(name + " ends the script cleanly", run.problem, "");
    Check(name + " does not finish startup", !run.game.gs_init_done);
    Check(name + " leaves the game running", !::stub_paused);
    CheckEqual(name + " is logged", GSLog.errors.len(), 1);
    CheckEqual(name + " leaves town growth alone", ::stub_growth_rate.len(), 0);
    CheckEqual(name + " shows one page", ::stub_pages.len(), 1);
    foreach (element in ::stub_story_elements) warnings.append(element.text);
}
FailedStart("disabled town growth", function() { ::stub_game_settings.town_growth_rate = 0; });
FailedStart("a cargo list without processed cargos", function() { ::stub_labels = ["PASS", "X001", "MAIL"]; });
// Like the original temperate industries, which accept too few cargos for this option
FailedStart("too few industry types", function() {
    ::stub_settings.cargo_randomization = Randomization.INDUSTRY_ASC;
    ::stub_types = [10, 11, 12, 13, 14, 30];
});
local max_towns = SELF_MAX_TOWNS;
SELF_MAX_TOWNS = 4;
FailedStart("too many towns", function() {});
SELF_MAX_TOWNS = max_towns;
GoldenTexts("startup_warnings", warnings);

print("Multiplayer start\n");
function StartServer()
{
    ResetWorld(ALL_TAXES);
    ::stub_multiplayer = true;
    ::stub_game_settings["construction.command_pause_level"] = 0;    // a script cannot change this on a server
}
StartServer();
CheckEqual("a year on a server", GameProblems(PlayMonths(12)), "");
local server_growth = SaveText(::stub_growth_rate);
StartServer();
local paused = PlayMonths(0).game;
CheckEqual("goals wait until the game runs", paused.companies[0].statistics, null);
local early = compilestring("return " + SaveText(paused.Save()))();
local resumed = PlayMonths(12, early);
CheckEqual("a save from before the first goals loads", resumed.problem, "");
CheckEqual("that save plays like an uninterrupted game", SaveText(::stub_growth_rate), server_growth);
if (resumed.problem == "") Check("the goals follow after loading", resumed.game.companies[0].statistics != null);
StartServer();
::stub_valid_companies = {};
early = compilestring("return " + SaveText(PlayMonths(0).game.Save()))();
PlayMonths(1, early);
CheckEqual("an unserved town stops growing after loading an empty server", ::stub_growth_rate.rawin(4), true);

print("Events in a running game\n");
foreach (name, mode in { cargos = Randomization.FIXED_2, industries = Randomization.INDUSTRY_ASC }) {
    ResetWorld(ALL_TAXES);
    ::stub_settings.cargo_randomization = mode;
    ::stub_industries[7] <- { type = 22, tile = 600 };
    ::stub_daily = function(game) {
        if (::stub_date != GSDate.GetDate(2040, 5, 10)) return;
        ::stub_population[6] <- 600;
        ::stub_ratings[6] <- 0;
        ::stub_served[6] <- 2;
        SendEvent(GSEvent.ET_TOWN_FOUNDED, { TownID = 6 });
        ::stub_infra[2] <- [100, 0, 0];
        ::stub_stations[2] <- [0, 0];
        ::stub_valid_companies[2] <- true;
        SendEvent(GSEvent.ET_COMPANY_NEW, {});
        delete ::stub_valid_companies[1];
        delete ::stub_served[3];
        SendEvent(GSEvent.ET_COMPANY_BANKRUPT, { CompanyID = 1 });
    };
    local run = PlayMonths(6);
    CheckEqual("a changing map runs with random " + name, run.problem, "");
    local founded = run.game.towns.top();
    CheckEqual("a founded town joins with random " + name, founded.id, 6);
    CheckEqual("a founded town gets every category with random " + name, founded.town_cargo_cat.len(), ::CargoCatNum);
    CheckEqual("a new company serves the founded town", founded.contributor, 2);
    CheckTable("the companies follow the map", [run.game.companies.map(function(company) { return company.id; })], [[0, 2]]);
    CheckEqual("a new company is taxed from the next month", run.game.companies[1].tax.history.len(), 4);
    CheckEqual("a bankrupt company leaves its town", run.game.towns[2].contributor, -1);
}

print("Company colors\n");
::stub_valid_companies = {};
CheckEqual("a missing company is silver", GetColorText(0).id, GSText.STR_SILVER);
foreach (id, name in ::COLOURS) {
    ::stub_valid_companies[id] <- true;
    CheckEqual("company color " + name, GetColorText(id).id, GSText["STR_" + name]);
}

print("Saves from older releases\n");
foreach (version in ["1.4.0"]) {
    local record = dofile("tests/saves/" + version + ".nut", true);
    local run = LoadRecord(record);
    CheckEqual("a " + version + " save loads", run.problem, "");
    // The older release loaded the same save and played the same month
    CheckEqual("a month after a " + version + " save matches that release", SaveText(run.game.Save()), SaveText(record.next));
    local company = run.game.companies[0];
    GoldenPage("save_" + version + "_tax_history", company.tax.history_page);
    GoldenPage("save_" + version + "_tax_funding", company.tax.funding_page);
    GoldenTexts("save_" + version + "_tax_goals", company.statistics.slice(Statistics.TAX_PAID).map(function(goal) {
        return ::stub_goal_progress[goal];
    }));
}
