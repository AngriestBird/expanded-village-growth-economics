/* GS API stubs shared by the tests.
 *
 * Load once, before src/, with ::test_strings set to the language keys. Call
 * StubSources() after src/ to replace the functions that src/ defines itself.
 */

require <- function(path) {};
import <- function(library, name, version) {};

SuperLib <- {
    Log = {
        LVL_INFO = 0,
        LVL_DEBUG = 0,
        function Info(message, level) {}
    },
    Helper = {}
};

/* Starts again from the default settings, then applies the overrides. */
function SetSettings(overrides)
{
    ::stub_settings <- {
        tax_enable = 1, tax_rate = 10, tax_canal_rate = 20,
        tax_dock_rate = 30, tax_airport_rate = 40,
        tax_big_town_bonus = 25, tax_rating_discount = 50, tax_growth_rebate = 2,
        tax_growth_boost = 10, goal_scale_factor = 100, eternal_love = 0,
        town_size_threshold = 1000, limit_min_transport = 0, limiter_delay = 0,
        town_growth_factor = 100, exponentiality_factor = 2, supply_impacting_part = 50,
        lowest_town_growth_rate = 100, allow_0_days_growth = 0, town_monitoring_timeout = 365
    };
    foreach (name, value in overrides)
        ::stub_settings[name] <- value;
}

function ResetStubs()
{
    SetSettings({});
    ::stub_date <- 1000;
    ::stub_month <- 2;
    ::stub_year <- 2040;
    ::stub_valid_companies <- { [0] = true, [1] = true };
    ::stub_infra <- { [0] = [100, 50, 10], [1] = [0, 0, 0] };
    ::stub_stations <- { [0] = [2, 1], [1] = [0, 0] };
    ::stub_population <- {};
    ::stub_growth_rate <- {};
    ::stub_ratings <- {};
    ::stub_rating_classes <- {};
    ::stub_hq <- {};
    ::stub_payments <- [];
    ::stub_company <- 0;
    ::stub_pickups <- {};
    ::stub_deliveries <- {};
    ::stub_goal_progress <- {};
    ::stub_goal_id <- 0;
    ::stub_story_elements <- {};
    ::stub_story_id <- 0;
    ::stub_story_commands <- 0;
    ::stub_story_page <- 100;
    ::stub_news <- [];
}

ResetStubs();

class GSController
{
    static function GetSetting(name) { return ::stub_settings.rawin(name) ? ::stub_settings[name] : -1; }
    static function GetOpsTillSuspend() { return 100000; }
    static function GetTick() { return 0; }
}

class GSTown
{
    static TOWN_GROWTH_NONE = 0xFFFF;
    static TOWN_GROWTH_NORMAL = 0x10000;
    static TOWN_RATING_NONE = -1;
    static TOWN_RATING_INVALID = -2;
    static function GetPopulation(id) { return ::stub_population[id]; }
    static function IsValidTown(id) { return ::stub_population.rawin(id); }
    static function GetLocation(id) { return id; }
    static function GetName(id) { return "town " + id; }
    static function GetRating(town, company) {
        return ::stub_rating_classes.rawin(town) ? ::stub_rating_classes[town] : 1;
    }
    static function GetDetailedRating(town, company) { return ::stub_ratings[town]; }
    static function SetGrowthRate(id, rate) { ::stub_growth_rate[id] <- rate; }
    static function SetText(id, text) {}
}

/* Sorts by value like GSList, highest first unless told otherwise. Ties go by item. */
class GSList
{
    static SORT_BY_VALUE = 0;
    static SORT_ASCENDING = true;
    static SORT_DESCENDING = false;
    values = null;
    ascending = false;
    position = 0;
    constructor(items = []) {
        this.values = {};
        foreach (item in items) this.values[item] <- 0;
    }
    function Items() {
        local items = [];
        foreach (item, _ in this.values) items.append(item);
        local values = this.values;
        local sign = this.ascending ? 1 : -1;
        items.sort(function(a, b) {
            return sign * (values[a] != values[b] ? values[a] <=> values[b] : a <=> b);
        });
        return items;
    }
    function AddItem(item, value) { if (!this.values.rawin(item)) this.values[item] <- value; }
    function AddList(list) { foreach (item, value in list.values) this.AddItem(item, value); }
    function RemoveItem(item) { if (this.values.rawin(item)) delete this.values[item]; }
    function RemoveList(list) { foreach (item, _ in list.values) this.RemoveItem(item); }
    function HasItem(item) { return this.values.rawin(item); }
    function Count() { return this.values.len(); }
    function Sort(sorter, ascending) { this.ascending = ascending; }
    function Valuate(valuator, ...) {
        foreach (item in this.Items()) this.values[item] = valuator.acall([getroottable(), item].extend(vargv)).tointeger();
    }
    function KeepValue(value) { this.KeepBetweenValue(value - 1, value + 1); }
    function KeepBetweenValue(low, high) {
        foreach (item in this.Items())
            if (this.values[item] <= low || this.values[item] >= high) delete this.values[item];
    }
    function Begin() { this.position = 0; return this.Current(); }
    function Next() { ++this.position; return this.Current(); }
    function IsEnd() { return this.position >= this.values.len(); }
    function Current() { return this.IsEnd() ? 0 : this.Items()[this.position]; }
    function _get(item) {
        if (!this.values.rawin(item)) throw null;
        return this.values[item];
    }
    function _nexti(previous) {
        local items = this.Items();
        local index = previous == null ? 0 : items.find(previous) + 1;
        return index < items.len() ? items[index] : null;
    }
}

class GSIndustryType
{
    static function GetAcceptedCargo(id)
    {
        local cargo_by_industry = { _5 = 10, _7 = 11, _9 = 12, _256 = 13, _510 = 14 };
        local cargo_list = {};
        local key = "_" + id;
        if (cargo_by_industry.rawin(key))
            cargo_list[cargo_by_industry[key]] <- 0;
        return cargo_list;
    }
}

class GSDate
{
    static function GetCurrentDate() { return ::stub_date; }
    static function GetMonth(date) { return ::stub_month; }
    static function GetYear(date) { return ::stub_year; }
    static DATE_INVALID = -1;
    static function GetDate(year, month, day) {
        if (month < 1 || month > 12 || day != 1) throw "invalid billing month";
        return year * 100 + month;
    }
}

class GSNews
{
    static NT_ECONOMY = 0;
    static NR_NONE = 0;
    static NR_TOWN = 1;
    static function Create(type, text, company, ref_type, reference) {
        ::stub_news.append({ company = company, text = text, ref_type = ref_type, reference = reference });
        return true;
    }
}

class GSCompany
{
    static COMPANY_INVALID = -1;
    static COMPANY_FIRST = 0;
    static COMPANY_LAST = 14;
    static EXPENSES_OTHER = 0;
    static function ResolveCompanyID(id) {
        return ::stub_valid_companies.rawin(id) ? id : -1;
    }
    static function GetCompanyHQ(id) { return ::stub_hq.rawin(id) ? ::stub_hq[id] : -1; }
    static function ChangeBankBalance(id, amount, expense, tile) {
        ::stub_payments.append({ id = id, amount = amount, tile = tile });
        return true;
    }
    static function GetName(id) { return "company " + id; }
}

class GSCompanyMode
{
    constructor(id) { ::stub_company = id; }
}

class GSInfrastructure
{
    static INFRASTRUCTURE_RAIL = 0;
    static INFRASTRUCTURE_ROAD = 1;
    static INFRASTRUCTURE_CANAL = 2;
    static function GetInfrastructurePieceCount(id, type) { return ::stub_infra[id][type]; }
}

class GSStation
{
    static STATION_DOCK = 0;
    static STATION_AIRPORT = 1;
}

class GSStationList
{
    type = null;
    constructor(type) { this.type = type; }
    function Count() { return ::stub_stations[::stub_company][this.type]; }
}

class GSMap
{
    static function IsValidTile(tile) { return tile >= 0; }
}

class GSGameSettings
{
    static function GetValue(name) { return name == "construction.command_pause_level" ? 1 : 0; }
    static function SetValue(name, value) {}
}

class GSGame
{
    static function IsPaused() { return false; }
    static function IsMultiplayer() { return false; }
}

class GSGoal
{
    static GT_NONE = 0;
    static GT_STORY_PAGE = 1;
    static GT_TOWN = 2;
    static function IsValidGoal(id) { return id != null && id >= 0; }
    static function New(company, text, type, destination) { return ++::stub_goal_id; }
    static function SetProgress(id, text) { ::stub_goal_progress[id] <- text; }
    static function SetText(id, text) {}
    static function SetDestination(id, type, destination) {}
    static function Remove(id) {}
}

class GSText
{
    id = null;
    values = null;
    function AddParam(value) { this.values.append(value); }
    constructor(id, ...) {
        this.id = id;
        this.values = vargv;
        if (!::tax_params.rawin(id)) return;
        local params = ::tax_params[id];
        if (vargv.len() != params.len())
            throw ::test_strings[id] + " got " + vargv.len() + " arguments";
        foreach (i, param in params) {
            local value = vargv[i];
            if (param == "STRING" || param == "STRING1") {
                if (value instanceof GSText && value.values.len() == (param == "STRING" ? 0 : 1)) continue;
            } else if (typeof value == (param == "RAW_STRING" ? "string" : "integer")) {
                continue;
            }
            throw ::test_strings[id] + " expected " + param + " at argument " + (i + 1);
        }
    }
}

::tax_params <- {};
foreach (id, entry in ::test_strings) {
    local colon = entry.find(":");
    local name = colon == null ? entry : entry.slice(0, colon);
    GSText[name] <- id;
    if (colon != null) ::tax_params[id] <- colon + 1 == entry.len() ? [] : split(entry.slice(colon + 1), ",");
}

class GSCargoMonitor
{
    static function GetTownPickupAmount(company, cargo, town, keep_monitoring) {
        return ::stub_pickups.rawin(town) ? ::stub_pickups[town] : 0;
    }
    static function GetTownDeliveryAmount(company, cargo, town, keep_monitoring) {
        return keep_monitoring && ::stub_deliveries.rawin(town) ? ::stub_deliveries[town] : 0;
    }
}

class GSStoryPage
{
    static SPET_TEXT = 0;
    static SPET_BUTTON_PUSH = 1;
    static SPET_BUTTON_TILE = 2;
    static SPBC_ORANGE = 0;
    static SPBC_QUERY = 3;
    static SPBF_NONE = 0;
    static SPBF_FLOAT_LEFT = 0;
    static SPBF_FLOAT_RIGHT = 1;
    static STORY_PAGE_INVALID = -1;
    static function New(company, title) { return ++::stub_story_page; }
    static function SetDate(page, date) {}
    static function Show(page) {}
    static function Remove(page) {
        foreach (id, _ in GSStoryPageElementList(page)) GSStoryPage.RemoveElement(id);
    }
    static function IsValidStoryPage(page) { return page != null && page >= 0; }
    static function IsValidStoryPageElement(id) { return ::stub_story_elements.rawin(id); }
    static function UpdateElement(id, reference, text) {
        ++::stub_story_commands;
        if (!::stub_story_elements.rawin(id)) return false;
        ::stub_story_elements[id].text = text;
        return true;
    }
    static function NewElement(page, type, reference, text) {
        ++::stub_story_commands;
        local id = ++::stub_story_id;
        ::stub_story_elements[id] <- { page = page, type = type, text = text };
        return id;
    }
    static function RemoveElement(id) {
        ++::stub_story_commands;
        delete ::stub_story_elements[id];
    }
    static function MakePushButtonReference(color, flags) { return flags; }
    static function MakeTileButtonReference(color, flags, cursor) { return cursor; }
}

function GSStoryPageElementList(page)
{
    local elements = {};
    foreach (id, element in ::stub_story_elements) {
        if (element.page == page)
            elements[id] <- 0;
    }
    return elements;
}

class GSEventStoryPageButtonClick
{
    static function Convert(event) { return event; }
}

function PageButton(company, page, element)
{
    return {
        company = company, page = page, element = element,
        function GetCompanyID() { return this.company; },
        function GetStoryPageID() { return this.page; },
        function GetElementID() { return this.element; }
    };
}

::Economy <- 0;
max <- function(a, b) { return a > b ? a : b; };
GSToyLib <- { function Check() {} };

function StubSources()
{
    ::GetColorText <- function(id) { return null; };
    GoalTown.TownBoxText <- function(growth_enabled, text_mode, redraw=false) { return null; };
    GoalTown.DebugCargoTable <- function(cargo_table) {};
    GoalTown.DebugCargoSupplied <- function(cargo, supplied) {};
    GoalTown.DebugCompanyCategorySupplied <- function(company, category, supplied) {};
    GoalTown.DebugCargoCatInfo <- function(category) {};
    GoalTown.DebugTgrArray <- function() {};
}
