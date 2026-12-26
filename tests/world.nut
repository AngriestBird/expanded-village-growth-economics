/* A small game that runs MainClass::Start: five towns, two companies, an industry set
 * and a calendar with 30-day months. Needs only tests/stubs.nut and loads src/ itself, so
 * tests/record_save.nut can play it with the src/ of an older release.
 */

// Like in OpenTTD, main.nut loads the other files after its own enums exist
require <- function(path) { dofile("src/" + path, true); };

::ALL_TAXES <- { tax_enable = 1, tax_growth_boost = 10, tax_rankings = 1, tax_priorities = 1, tax_public_works = 5,
                 tax_subsidy_credit_months = 2, tax_neglect_surcharge = 25, tax_free_pieces_per_town = 10,
                 tax_bracket_size = 500, tax_news = 1 };
::DAYS_A_YEAR <- 360;
SuperLib.Log.LVL_SUB_DECISIONS <- 0;
SuperLib.Log.Warning <- function(message, level) {};
SuperLib.Helper.ClearAllSigns <- function() {};
SuperLib.Helper.GetPAXCargo <- function() { return 0; };
GSLog <- { errors = [], function Error(message) { this.errors.append(message); } };
class GSToyLib
{
    constructor(library) {}
    static function Check() {}
}

GSDate.GetSystemTime <- function() { return ::stub_date * 2; };
GSDate.GetYear <- function(date) { return date / ::DAYS_A_YEAR; };
GSDate.GetMonth <- function(date) { return date % ::DAYS_A_YEAR / 30 + 1; };
GSDate.GetDate <- function(year, month, day) { return year * ::DAYS_A_YEAR + (month - 1) * 30 + day - 1; };
// Every pause of the script is a day here. The script never ends by itself, so the last day throws.
GSController.Sleep <- function(ticks) {
    if (++::stub_date >= ::stub_end) throw "the end";
    ::stub_population[1] += 2;
    if (::stub_daily != null) ::stub_daily(::stub_game);
};

GSGameSettings.IsValid <- function(name) { return true; };
GSGameSettings.GetValue <- function(name) { return ::stub_game_settings.rawin(name) ? ::stub_game_settings[name] : 0; };
GSGameSettings.SetValue <- function(name, value) { ::stub_game_settings[name] <- value; };
GSGame.Pause <- function() { ::stub_paused = true; };
GSGame.Unpause <- function() { ::stub_paused = false; };
GSGame.IsPaused <- function() { return ::stub_paused; };
GSGame.IsMultiplayer <- function() { return ::stub_multiplayer; };
GSGame.LT_TEMPERATE <- 0;
GSGame.LT_ARCTIC <- 1;
GSGame.LT_TROPIC <- 2;
GSGame.LT_TOYLAND <- 3;
GSGame.GetLandscape <- function() { return GSGame.LT_TEMPERATE; };

::COLOURS <- ["DARK_BLUE", "PALE_GREEN", "PINK", "YELLOW", "RED", "LIGHT_BLUE", "GREEN", "DARK_GREEN",
              "BLUE", "CREAM", "MAUVE", "PURPLE", "ORANGE", "BROWN", "GREY", "WHITE"];
foreach (id, name in ::COLOURS) GSCompany["COLOUR_" + name] <- id;
GSCompany.LS_DEFAULT <- 0;
GSCompany.GetPrimaryLiveryColour <- function(scheme) { return ::stub_company; };
GSCompany.ChangeBankBalance <- function(id, amount, expense, tile) {
    ::stub_payments.append({ id = id, amount = amount, tile = tile });
    return true;
};

// Towns lie 100 tiles apart
function GSTownList()
{
    local list = GSList();
    foreach (id, _ in ::stub_population) list.AddItem(id, 0);
    return list;
}
GSTown.TOWN_RATING_OUTSTANDING <- 7;
GSTown.GetLocation <- function(id) { return id * 100; };
GSTown.GetDistanceManhattanToTile <- function(id, tile) { return abs(id * 100 - tile); };
GSTown.GetGrowthRate <- function(id) { return ::stub_growth_rate[id]; };
GSTown.GetCargoGoal <- function(id, effect) { return ::stub_cargo_goals.rawin(id) ? ::stub_cargo_goals[id] : 0; };
GSTown.SetCargoGoal <- function(id, effect, goal) { ::stub_cargo_goals[id] <- goal; };
GSTown.GetLastMonthTransportedPercentage <- function(id, cargo) { return id == 2 ? 10 : 80; };
GSTown.ChangeRating <- function(id, company, amount) { ::stub_ratings[id] += amount; return true; };
GSTown.ExpandTown <- function(id, houses) { return true; };
class GSTile
{
    static function GetClosestTown(tile) {
        local closest = -1;
        foreach (id, _ in ::stub_population)
            if (closest == -1 || abs(id * 100 - tile) < abs(closest * 100 - tile)) closest = id;
        return closest;
    }
    static function GetCargoAcceptance(tile, cargo, width, height, radius) { return cargo == 5 ? 8 : 0; }
}
class GSSign
{
    static function IsValidSign(id) { return id > 0; }
    static function BuildSign(tile, text) { return tile; }
    static function SetName(id, text) { return true; }
    static function RemoveSign(id) { return true; }
}

GSCargoMonitor.GetTownPickupAmount <- function(company, cargo, town, keep_monitoring) {
    return ::stub_served.rawin(town) && ::stub_served[town] == company ? 20 : 0;
};
GSCargoMonitor.GetTownDeliveryAmount <- function(company, cargo, town, keep_monitoring) {
    return keep_monitoring ? GSCargoMonitor.GetTownPickupAmount(company, cargo, town, true) : 0;
};

// Industry types: raw below 10, then the tens digit is the number of accepted cargos
function GSCargoList()
{
    local list = GSList();
    foreach (id, label in ::stub_labels) if (label != null) list.AddItem(id, 0);
    return list;
}
/* Any number gives a cargo besides passengers and mail. Label lists can have gaps. */
function PickCargo(number)
{
    local cargos = GSCargoList();
    cargos.RemoveItem(0);
    cargos.RemoveItem(2);
    return cargos.Items()[number % cargos.Count()];
}
class GSCargo
{
    static TE_WATER = 3;
    static TE_FOOD = 4;
    static function GetCargoLabel(id) { return id < ::stub_labels.len() ? ::stub_labels[id] : null; }
    static function GetName(id) { return "cargo " + id; }
    static function IsValidCargo(id) { return GSCargo.GetCargoLabel(id) != null; }
}
class GSIndustryType
{
    static function GetName(type) { return "industry " + type; }
    static function IsRawIndustry(type) { return type < 10; }
    static function GetAcceptedCargo(type) {
        local cargos = [0, 2];
        for (local i = 0; i < (type < 10 ? 1 : type / 10); ++i) cargos.append(PickCargo(type + i * 7));
        return GSList(cargos);
    }
    static function GetProducedCargo(type) { return GSList([PickCargo(type * 3)]); }
}
class GSIndustry
{
    static function GetName(id) { return "industry " + id; }
    static function GetIndustryType(id) { return ::stub_industries[id].type; }
    static function GetLocation(id) { return ::stub_industries[id].tile; }
    static function GetDistanceManhattanToTile(id, tile) { return abs(::stub_industries[id].tile - tile); }
    static function GetLastMonthTransported(id, cargo) { return 0; }
    static function IsCargoAccepted(id, cargo) { return GSCargoList_IndustryAccepting(id).HasItem(cargo); }
}
function GSCargoList_IndustryAccepting(id) { return GSIndustryType.GetAcceptedCargo(::stub_industries[id].type); }
function GSIndustryTypeList() { return GSList(::stub_types); }
function GSIndustryList()
{
    local list = GSList();
    foreach (id, _ in ::stub_industries) list.AddItem(id, 0);
    return list;
}
function GSIndustryList_CargoProducing(cargo)
{
    local list = GSList();
    foreach (id, industry in ::stub_industries)
        if (GSIndustryType.GetProducedCargo(industry.type).HasItem(cargo)) list.AddItem(id, 0);
    return list;
}
class GSBase
{
    static function RandRange(limit) {
        ::stub_random = (::stub_random * 1103515245 + 12345) & 0x7fffffff;
        return limit > 0 ? (::stub_random >> 8) % limit : 0;
    }
    static function Chance(out, max) { return GSBase.RandRange(max) < out; }
    static function RandItem(item) { return GSBase.RandRange(1000); }
}

class GSSubsidy
{
    static SPT_INDUSTRY = 0;
    static SPT_TOWN = 1;
    static function Create(cargo, type, source, destination_type, destination) {
        ::stub_subsidies[::stub_subsidies.len()] <- { cargo = cargo, type = type, source = source,
                                                      destination = destination, winner = -1 };
        return true;
    }
    static function IsValidSubsidy(id) { return ::stub_subsidies.rawin(id); }
    static function GetCargoType(id) { return ::stub_subsidies[id].cargo; }
    static function GetSourceType(id) { return ::stub_subsidies[id].type; }
    static function GetSourceIndex(id) { return ::stub_subsidies[id].source; }
    static function GetDestinationType(id) { return ::stub_subsidies[id].type; }
    static function GetDestinationIndex(id) { return ::stub_subsidies[id].destination; }
    static function IsAwarded(id) { return ::stub_subsidies[id].winner >= 0; }
    static function GetAwardedTo(id) { return ::stub_subsidies[id].winner; }
}
function GSSubsidyList()
{
    local list = GSList();
    foreach (id, _ in ::stub_subsidies) list.AddItem(id, 0);
    return list;
}

class GSLeagueTable
{
    static LINK_COMPANY = 1;
    static LINK_TOWN = 2;
    static function New(title, header, footer) { return ::stub_leagues++; }
    static function IsValidLeagueTable(id) { return id >= 0 && id < ::stub_leagues; }
    static function IsValidLeagueTableElement(id) { return id >= 0 && id < ::stub_league_rows; }
    static function NewElement(board, score, company, label, text, link, target) { return ::stub_league_rows++; }
    static function UpdateElementScore(id, score, text) { return true; }
    static function RemoveElement(id) { return true; }
}

GSStoryPage.New <- function(company, title) {
    ::stub_pages[++::stub_story_page] <- { company = company, title = title };
    return ::stub_story_page;
};
GSStoryPage.Remove <- function(page) {
    foreach (id, _ in GSStoryPageElementList(page)) delete ::stub_story_elements[id];
    delete ::stub_pages[page];
};
function GSStoryPageList(company)
{
    local pages = {};
    foreach (id, page in ::stub_pages) if (page.company == company) pages[id] <- 0;
    return pages;
}

class GSEvent
{
    static ET_TOWN_FOUNDED = 1;
    static ET_COMPANY_NEW = 2;
    static ET_COMPANY_BANKRUPT = 3;
    static ET_COMPANY_MERGER = 4;
    static ET_STORYPAGE_BUTTON_CLICK = 5;
    static ET_STORYPAGE_TILE_SELECT = 6;
    static ET_SUBSIDY_AWARDED = 7;
    static ET_SUBSIDY_OFFER_EXPIRED = 8;
}
class GSEventController
{
    static function IsEventWaiting() { return ::stub_events.len() > 0; }
    static function GetNextEvent() { return ::stub_events.remove(0); }
}
foreach (name in ["TownFounded", "CompanyBankrupt", "CompanyMerger", "StoryPageButtonClick", "StoryPageTileSelect",
                  "SubsidyAwarded", "SubsidyOfferExpired"])
    getroottable()["GSEvent" + name] <- { function Convert(event) { return event; } };

/* Queues an event. The fields become its getters. */
function SendEvent(type, fields)
{
    local event = { function GetEventType() { return type; } };
    foreach (name, value in fields) {
        local result = value;
        event["Get" + name] <- function() { return result; };
    }
    ::stub_events.append(event);
}

dofile("src/main.nut", true);

/* Starts a new map in March 2040. Company 0 serves towns 1 and 2, company 1 serves town 3. */
function ResetWorld(settings)
{
    ResetStubs();
    SetSettings({ town_info_mode = 1, use_town_sign = 1, cargo_randomization = 1, display_cargo = 0,
                  cargo_6_category = 0, force_economy = 0, near_cargo_probability = 50,
                  raw_industry_density = 0, subsidies_type = 1, limit_min_transport = 40, limiter_delay = 1 });
    foreach (name, value in settings) ::stub_settings[name] <- value;
    ::stub_date <- GSDate.GetDate(2040, 3, 10);
    ::stub_daily <- null;
    ::stub_game_settings <- { town_growth_rate = 2, ["construction.command_pause_level"] = 1,
                              ["difficulty.subsidy_duration"] = 1 };
    ::stub_paused <- false;
    ::stub_multiplayer <- false;
    ::stub_population <- { [1] = 5000, [2] = 1700, [3] = 900, [4] = 300, [5] = 80 };
    ::stub_served <- { [1] = 0, [2] = 0, [3] = 1 };
    ::stub_ratings <- { [1] = 600, [2] = -200, [3] = 300, [4] = 0, [5] = 0 };
    ::stub_cargo_goals <- {};
    ::stub_infra <- { [0] = [900, 400, 10], [1] = [0, 300, 0] };
    ::stub_stations <- { [0] = [2, 1], [1] = [0, 0] };
    ::stub_types <- [1, 2, 3, 4, 10, 11, 12, 13, 20, 21, 22, 23, 30, 31, 32, 33, 40, 41, 42, 43];
    ::stub_industries <- { [1] = { type = 1, tile = 420 }, [2] = { type = 2, tile = 510 }, [3] = { type = 12, tile = 120 },
                           [4] = { type = 23, tile = 190 }, [5] = { type = 31, tile = 310 }, [6] = { type = 42, tile = 90 } };
    ::stub_labels <- GetEconomyCargoList(getconsttable().Economies.FIRS5__TEMPERATE_BASIC, []);
    ::stub_random <- 1;
    ::stub_subsidies <- {};
    ::stub_leagues <- 0;
    ::stub_league_rows <- 0;
    ::stub_pages <- {};
    ::stub_events <- [];
    GSLog.errors = [];
}

/* Runs the script on the current map, from a save if there is one. Returns the
 * MainClass instance and the error that stopped the script, "" for none.
 */
function PlayMonths(months, saved = null)
{
    local game = MainClass();
    if (saved != null) game.Load(SELF_VERSION, saved);
    ::stub_game <- game;
    ::stub_end <- ::stub_date + months * 30 + 2;    // startup sleeps twice, so 0 months only runs Init
    local problem = "";
    try {
        game.Start();
    } catch (error) {
        if (error != "the end") problem = error;
    }
    return { game = game, problem = problem };
}

/* Plays 14 months in which company 0 favours town 1 and wins a subsidy. Returns the save,
 * the map it belongs to and the save that the same version makes one month later.
 */
function RecordSave(settings)
{
    ResetWorld(settings);
    ::stub_daily = function(game) {
        if (::stub_date == GSDate.GetDate(2040, 6, 15)) {
            foreach (id, element in ::stub_story_elements) {
                if (element.type == GSStoryPage.SPET_BUTTON_TILE && ::stub_pages[element.page].company == 0)
                    SendEvent(GSEvent.ET_STORYPAGE_TILE_SELECT,
                              { CompanyID = 0, StoryPageID = element.page, ElementID = id, Tile = 100 });
            }
        }
        if (::stub_date == GSDate.GetDate(2041, 1, 20)) {
            ::stub_subsidies[0].winner = 0;
            SendEvent(GSEvent.ET_SUBSIDY_AWARDED, { SubsidyID = 0 });
        }
    };
    local run = PlayMonths(14);
    if (run.problem != "") throw run.problem;
    local record = { save = run.game.Save(), settings = settings, map = {} };
    foreach (name in ["date", "population", "ratings", "random", "subsidies", "leagues", "league_rows", "goal_id"])
        record.map[name] <- getroottable()["stub_" + name];
    record = compilestring("return " + SaveText(record))();
    record.next <- LoadRecord(record).game.Save();
    return record;
}

/* Loads a recorded save on its map and plays one month. */
function LoadRecord(record)
{
    local copy = compilestring("return " + SaveText(record))();
    ResetWorld(copy.settings);
    foreach (name, value in copy.map) getroottable()["stub_" + name] = value;
    return PlayMonths(1, copy.save);
}

/* Prints save data as a Squirrel literal with sorted keys, so equal saves give equal text. */
function SaveText(value, indent = "\n")
{
    if (typeof value == "string") return "\"" + value + "\"";
    if (typeof value == "null") return "null";
    if (typeof value != "table" && typeof value != "array") {
        if (typeof value != "integer" && typeof value != "bool") throw "save data of type " + typeof value;
        return value.tostring();
    }
    local keys = [];
    foreach (key, _ in value) keys.append(key);
    keys.sort();
    local line = "";
    local block = "";
    foreach (i, key in keys) {
        local name = typeof value == "array" ? "" : (typeof key == "integer" ? "[" + key + "]" : key) + " = ";
        local entry = name + SaveText(value[key], indent + "  ");
        line += (i == 0 ? "" : ", ") + entry;
        block += (i == 0 ? "" : ",") + indent + "  " + entry;
    }
    local text = line.len() < 110 && line.find("\n") == null ? line : block + indent;
    return typeof value == "array" ? "[" + text + "]" : "{" + text + "}";
}
