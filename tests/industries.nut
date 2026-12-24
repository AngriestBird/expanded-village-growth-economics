/* Industry requirements, prospecting and the search for subsidies.
 * Loads before tax_lifecycle.nut and town_investment.nut, which replace some of
 * the functions tested here.
 */

// InitIndustryLists rewrites the cargo tables that later files build on
local shared_tables = {};
foreach (name in ["CargoCatNum", "CargoCatList", "CargoMinPopDemand", "CargoPermille", "CargoDecay",
                  "CargoLimiter", "CargoIDList", "Economy"])
    shared_tables[name] <- getroottable()[name];
ResetStubs();
SuperLib.Log.LVL_SUB_DECISIONS <- 0;
SuperLib.Log.Warning <- function(message, level) {};
foreach (name in ["DebugIndustryLists", "DebugTownIndustries", "DebugNearTownIndustryTypes"])
    getroottable()[name] <- function(...) {};

// Industry types: raw below 10, then the tens digit is the number of accepted cargos
::stub_types <- [1, 2, 3, 4, 10, 11, 12, 13, 20, 21, 22, 23, 30, 31, 32, 33, 40, 41, 42, 43];
::stub_industries <- {};    // id -> { type, tile, transported }
::stub_unbuildable <- [];   // types whose NewGRF refuses to build them
::stub_prospects <- [];
::stub_game_settings <- {};
::stub_random <- 1;

function GSIndustryTypeList() { return GSList(::stub_types); }
function GSIndustryList() {
    local list = GSList();
    foreach (id, _ in ::stub_industries) list.AddItem(id, 0);
    return list;
}
GSIndustryType.GetName <- function(type) { return "industry " + type; };
GSIndustryType.IsRawIndustry <- function(type) { return type < 10; };
GSIndustryType.CanProspectIndustry <- function(type) { return true; };
GSIndustryType.ProspectIndustry <- function(type) {
    ::stub_prospects.append(type);
    if (::stub_unbuildable.find(type) == null)
        ::stub_industries[1000 + ::stub_prospects.len()] <- { type = type, tile = 0 };
    return true;
};
local shared_accepted_cargo = GSIndustryType.GetAcceptedCargo;
GSIndustryType.GetAcceptedCargo <- function(type) {
    local cargos = [0, 2];    // passengers and mail never count
    for (local i = 0; i < (type < 10 ? 1 : type / 10); ++i) cargos.append(3 + (type + i * 7) % 28);
    return GSList(cargos);
};
class GSIndustry
{
    static function GetIndustryType(id) { return ::stub_industries[id].type; }
    static function GetLocation(id) { return ::stub_industries[id].tile; }
    static function GetDistanceManhattanToTile(id, tile) { return abs(::stub_industries[id].tile - tile); }
    static function GetLastMonthTransported(id, cargo) { return ::stub_industries[id].transported; }
    static function IsCargoAccepted(id, cargo) { return ::stub_industries[id].accepts == cargo; }
}
class GSCargo { static function GetCargoLabel(id) { return id < 31 ? "X" + id : null; } }
class GSBase
{
    static function RandRange(limit) {
        ::stub_random = (::stub_random * 1103515245 + 12345) & 0x7fffffff;
        return limit > 0 ? (::stub_random >> 8) % limit : 0;
    }
    static function Chance(out, max) { return GSBase.RandRange(max) < out; }
    static function RandItem(item) { return GSBase.RandRange(1000); }
}
class GSError { static function GetLastErrorString() { return "ERR_NONE"; } }

print("Industry requirements\n");
SetSettings({ force_economy = Economies.END });
::SettingsTable <- { randomization = Randomization.INDUSTRY_ASC, category_min_pop = array(6, -1),
                     display_cargo = false, use_town_sign = false, cargo_6_category = false };
Check("enough industry types initialize", InitIndustryLists());
CheckTable("types are grouped by accepted cargos",
           [::industries_raw, ::industries_1, ::industries_2, ::industries_3, ::industries_4].map(function(list) {
               list.sort();
               return list;
           }), [[1, 2, 3, 4], [10, 11, 12, 13], [20, 21, 22, 23], [30, 31, 32, 33], [40, 41, 42, 43]]);
CheckEqual("types with four cargos add a fifth category", ::CargoCatNum, 5);

function IndustryProblems(town, near)
{
    local table = GetIndustryTable(town.cargo_hash);
    if (town.town_cargo_cat.len() != ::CargoCatNum) return town.town_cargo_cat.len() + " categories";
    local seen = {};
    foreach (index, types in table) {
        if (types.len() == 0) return "category " + (index + 2) + " is empty";
        foreach (type in types) {
            if (type in seen) return "industry " + type + " is picked twice";
            seen[type] <- true;
        }
    }
    if (TableToString(town.town_cargo_cat) != TableToString(GetCargoCatFromIndustryCat(table)))
        return "saved industries give other cargos";
    foreach (type in near) if (!(type in seen)) return "nearby industry " + type + " is not picked";
    return "";
}
::stub_population[95] <- 600;
foreach (mode, name in { [Randomization.INDUSTRY_ASC] = "ascending", [Randomization.INDUSTRY_DESC] = "descending" }) {
    ::SettingsTable.randomization = mode;
    foreach (chance in [0, 50, 100]) {
        local problems = "";
        ::stub_random = 1;
        for (local i = 0; i < 50 && problems == ""; ++i) {
            local town = GoalTown(95, false, 0, [[], [12], [22], [32], [42]], chance);
            problems = IndustryProblems(town, chance == 100 ? [12, 22, 32, 42] : []);
        }
        CheckEqual(name + " industries with " + chance + "% nearby", problems, "");
    }
}
::SettingsTable.randomization = Randomization.INDUSTRY_ASC;
local all_types = ::stub_types;
// When a group is small, a simpler industry can join in. Position 1 is category III.
foreach (name, set in {
    ["one cargo and raw"] = { position = 1, types = [1, 2, 3, 4, 10, 11, 12, 13, 20, 21, 30, 31, 32, 33, 40, 41, 42, 43] },
    ["one cargo twice"] = { position = 1, types = [10, 11, 12, 13, 20, 21, 30, 31, 32, 33, 40, 41, 42, 43] },
    ["one and two cargos"] = { position = 2, types = [1, 2, 3, 4, 10, 11, 12, 13, 20, 21, 22, 23, 30, 31, 40, 41, 42, 43] },
    ["one and three cargos"] = { position = 3, types = [1, 2, 3, 4, 10, 11, 12, 13, 20, 21, 22, 23, 30, 31, 32, 33, 34, 35, 40] }
}) {
    ::stub_types = set.types;
    Check("the set for " + name + " initializes", InitIndustryLists());
    ::stub_random = 1;
    local problems = "";
    local pairs = 0;
    for (local i = 0; i < 100 && problems == ""; ++i) {
        local town = GoalTown(95, false, 0, [[], [], [], [], []], 0);
        problems = IndustryProblems(town, []);
        if (GetIndustryTable(town.cargo_hash)[set.position].len() == 2) ++pairs;
    }
    CheckEqual("industries with " + name + " are valid", problems, "");
    Check("industries with " + name + " are combined", pairs > 0 && pairs < 100);
}
::stub_types = all_types;
InitIndustryLists();
CheckTable("ascending starts with the simplest industry",
           GetIndustryTable(GoalTown(95, false, 0, [[], [12], [22], [32], [42]], 100).cargo_hash), [[12], [22], [32], [42]]);
::SettingsTable.randomization = Randomization.INDUSTRY_DESC;
CheckTable("descending starts with the most complex industry",
           GetIndustryTable(GoalTown(95, false, 0, [[], [12], [22], [32], [42]], 100).cargo_hash), [[42], [32], [22], [12]]);

::stub_industries = { [1] = { type = 1, tile = 5 }, [2] = { type = 12, tile = 6 }, [3] = { type = 12, tile = 7 },
                      [4] = { type = 41, tile = 500 } };
class GSTile { static function GetClosestTown(tile) { return tile < 100 ? 1 : 2; } }
function GSTownList() { return GSList([1, 2]); }
local nearby = GetTownsNearbyIndustryPerCategory();
CheckTable("nearby types are listed once per category", nearby[1], [[1], [12], [], [], []]);
CheckTable("a founded town finds the same industries", GetTownNearbyIndustryPerCategory(1), nearby[1]);
CheckTable("industries belong to their closest town", GetTownNearbyIndustryPerCategory(2), [[], [], [], [], [41]]);

::stub_types = [1, 10, 20, 21, 30, 31, 40, 41, 42];
Check("too few complex industry types cannot initialize", !InitIndustryLists());

print("Industry sets of every size\n");
/* Builds a set with counts[n] types in group n. Returns whether startup accepts it. */
function UseIndustrySet(counts)
{
    ::stub_types = [];
    foreach (group, count in counts)
        for (local i = 0; i < count; ++i) ::stub_types.append(group * 10 + i);
    return InitIndustryLists();
}
/* Returns the first problem in towns with this set, or "". */
function IndustrySetProblem(counts)
{
    ::stub_random = 1;
    foreach (chance in [0, 0, 0, 0, 50, 50, 100, 100]) {
        local near = [::industries_raw, ::industries_1, ::industries_2, ::industries_3, ::industries_4].map(function(list) {
            return clone list;
        });
        local problem = "";
        try {
            problem = IndustryProblems(GoalTown(95, false, 0, near, chance), []);
        } catch (error) {
            problem = error;
        }
        if (problem != "") return "[" + TableToString([counts]) + "]: " + problem;
    }
    return "";
}
::SettingsTable.randomization = Randomization.INDUSTRY_ASC;
local accepted = 0;
local failed = 0;
local first_problem = "";
foreach (raw in [0, 1, 2, 3, 10]) foreach (one in [0, 1, 2, 3, 6]) foreach (two in [0, 1, 2, 3, 4])
    foreach (three in [0, 1, 2, 3, 6, 7]) foreach (four in [0, 1, 2, 3]) {
        local counts = [raw, one, two, three, four];
        if (!UseIndustrySet(counts)) continue;
        ++accepted;
        local problem = IndustrySetProblem(counts);
        if (problem == "") continue;
        ++failed;
        if (first_problem == "") first_problem = problem;
    }
Check("the sweep covers many industry sets", accepted > 900);
CheckEqual("accepted industry sets that break a town", failed, 0);
CheckEqual("first problem", first_problem, "");
Check("two simple industries cannot replace missing 2-cargo types", !UseIndustrySet([1, 1, 0, 3, 3]));
Check("three simple industries can replace missing 2-cargo types", UseIndustrySet([3, 0, 0, 3, 3]));
Check("one simple industry cannot replace missing 3-cargo types", !UseIndustrySet([0, 1, 3, 0, 3]));
Check("two simple industries can replace missing 3-cargo types", UseIndustrySet([0, 2, 3, 0, 3]));

UseIndustrySet([0, 6, 4, 6, 0]);
CheckEqual("six 3-cargo and six simple types make four categories", ::CargoCatNum, 4);
local oversized = SavedTown(600, GetIndustryHash([[10], [20], [30], [11, 31]]));
foreach (name in ["town_goals_cat", "town_supplied_cat", "town_stockpiled_cat"]) oversized[name] = array(4, 0);
oversized.is_monitored = true;
::TownDataTable <- { [95] = oversized };
local loaded = GoalTown(95, true, 0, null, 0);
CheckEqual("a saved town drops the category the game does not use", loaded.town_cargo_cat.len(), 4);
loaded.MonthlyManageTown({ d_factor = 1.0, g_factor = 100, e_factor = 2, sup_imp_part = 0.5, lowest_tgr = 100,
                           allow_0_days_growth = false, valid_companies = [0], tax_funding = {}, info_mode = 1 });
CheckEqual("the loaded town gets its monthly update", loaded.tgr_sample_count, 1);
::stub_types = all_types;

print("Raw industry prospecting\n");
local shared_get_value = GSGameSettings.GetValue;
local shared_set_value = GSGameSettings.SetValue;
GSGameSettings.GetValue <- function(name) { return ::stub_game_settings[name]; };
GSGameSettings.SetValue <- function(name, value) { ::stub_game_settings[name] = value; };
GSMap.GetMapSizeX <- function() { return 512; };
GSMap.GetMapSizeY <- function() { return 256; };
function Prospect(density, unbuildable)
{
    SetSettings({ raw_industry_density = density });
    ::stub_industries = { [1] = { type = 12, tile = 0 } };
    ::stub_unbuildable = unbuildable;
    ::stub_prospects = [];
    ::stub_game_settings = { ["construction.command_pause_level"] = 1, ["construction.raw_industry_construction"] = 0 };
    ProspectRawIndustry();
    return ::stub_prospects;
}
function KeepsSettings()
{
    return ::stub_game_settings["construction.command_pause_level"] == 1
        && ::stub_game_settings["construction.raw_industry_construction"] == 0;
}
CheckEqual("funding only prospects nothing", Prospect(0, []).len(), 0);
CheckTable("minimal density builds one of each raw type", [Prospect(1, [])], [[1, 2, 3, 4]]);
Check("prospecting restores the construction settings", KeepsSettings());
ProspectRawIndustry();
CheckEqual("a map with enough raw industries gets no more", ::stub_prospects.len(), 4);
// 55 on a 256x256 map, twice the area, 4 raw types out of 20
CheckEqual("normal density follows map size and the share of raw types", Prospect(4, []).len(), 22);
CheckTable("a type that never appears is dropped after four tries", [Prospect(1, [1])], [[1, 1, 1, 1, 2, 3, 4, 2]]);
CheckEqual("prospecting ends when no type can be built", Prospect(1, [1, 2, 3, 4]).len(), 16);
Check("failed prospecting restores the construction settings", KeepsSettings());
local prospect = GSIndustryType.ProspectIndustry;
GSIndustryType.ProspectIndustry <- function(type) { ::stub_prospects.append(type); return false; };
CheckEqual("prospecting gives up after four errors", Prospect(1, []).len(), 4);
Check("giving up restores the construction settings", KeepsSettings());
GSIndustryType.ProspectIndustry <- prospect;
GSGame.IsPaused <- function() { return true; };
GSGame.IsMultiplayer <- function() { return true; };
CheckEqual("a paused multiplayer game prospects nothing", Prospect(1, []).len(), 0);
GSGame.IsPaused <- function() { return false; };
GSGame.IsMultiplayer <- function() { return false; };
GSGameSettings.GetValue <- shared_get_value;
GSGameSettings.SetValue <- shared_set_value;

print("Subsidy search\n");
GSTown.GetDistanceManhattanToTile <- function(town, tile) { return abs(town - tile); };
::stub_subsidies <- [];    // [source type, source, destination]
class GSSubsidy
{
    static function GetSourceType(id) { return ::stub_subsidies[id][0]; }
    static function GetSourceIndex(id) { return ::stub_subsidies[id][1]; }
    static function GetDestinationIndex(id) { return ::stub_subsidies[id][2]; }
}
function GSSubsidyList() {
    local list = GSList();
    foreach (id, _ in ::stub_subsidies) list.AddItem(id, 0);
    return list;
}
CheckEqual("the closest unserved town gets the subsidy", FindClosestTown([10, 45, 60], 50), 45);
::stub_subsidies = [[1, 50, 45], [1, 7, 60], [0, 50, 10]];
CheckEqual("a town already subsidized from there is skipped", FindClosestTown([10, 45, 60], 50), 60);
CheckEqual("no unserved towns means no subsidy", FindClosestTown([], 50), null);

::CargoCatNum <- 3;
::stub_industries = { [1] = { type = 12, tile = 0, accepts = 5, transported = 0 },
                      [2] = { type = 1, tile = 100, accepts = -1, transported = 0 } };
function GSIndustryList_CargoProducing(cargo) { return GSList(cargo == 5 ? [2] : []); }
GSTile.GetClosestTown <- function(tile) { return 1; };
function MissingCargo(changes)
{
    local town = { id = 1, town_goals_cat = [1, 1, 0], town_stockpiled_cat = [0, 0, 0], town_cargo_cat = [[0, 2], [4, 5], []] };
    foreach (name, value in changes) {
        if (name in town) town[name] = value;
        else ::stub_industries[2][name] = value;
    }
    local missing = GetNotProvidedCargo([0], [town]);
    ::stub_industries[2].tile = 100;
    ::stub_industries[2].transported = 0;
    return missing.len() == 0 ? "none" : missing[0].cargo_id + ": " + missing[0].providing_industry_id + " to " + missing[0].accepting_industry_id;
}
CheckEqual("an unserved producer in range is offered", MissingCargo({}), "5: 2 to 1");
CheckEqual("a served producer is not offered", MissingCargo({ transported = 1 }), "none");
CheckEqual("a producer 50 tiles away is too close", MissingCargo({ tile = 50 }), "none");
CheckEqual("a producer 51 tiles away is in range", MissingCargo({ tile = 51 }), "5: 2 to 1");
CheckEqual("a producer 500 tiles away is too far", MissingCargo({ tile = 500 }), "none");
CheckEqual("a stockpiled category needs no subsidy", MissingCargo({ town_stockpiled_cat = [0, 3, 0] }), "none");
CheckEqual("a category the town has not reached is ignored", MissingCargo({ town_goals_cat = [1, 0, 0] }), "none");

foreach (name, value in shared_tables) getroottable()[name] = value;
GSIndustryType.GetAcceptedCargo <- shared_accepted_cargo;
ResetStubs();
