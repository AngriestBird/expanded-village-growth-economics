print("Tax settings and contributor handoffs\n");
local game = MainClass();
::SettingsTable.use_town_sign <- false;
::SettingsTable.randomization <- Randomization.INDUSTRY_ASC;
::stub_valid_companies = { [0] = true, [1] = true };
::stub_infra = { [0] = [100, 0, 0], [1] = [200, 0, 0] };
::stub_stations = { [0] = [0, 0], [1] = [0, 0] };
::stub_population[90] <- 600;
::stub_ratings[90] <- 1000;
::stub_pickups[90] <- 1;
local town = CheckedTown(90, 600, true);
town.contributor = 0;
local first = TestCompany(0);
local next = TestCompany(1);
local settings = clone ::stub_settings;
foreach (name in ["goal_scale_factor", "tax_big_town_bonus", "tax_rating_discount", "tax_growth_rebate"]) {
    ::stub_settings.goal_scale_factor = 100;
    ::stub_settings.tax_big_town_bonus = 0;
    ::stub_settings.tax_rating_discount = 0;
    ::stub_settings.tax_growth_rebate = 0;
    ::stub_settings[name] = -1;
    ChargeTaxes([first], { [0] = [town] }, 1000);
    CheckEqual("unknown " + name + " leaves the base charge intact", first.tax.last_month, 1000);
}
::stub_settings.tax_enable = -1;
ChargeTaxes([first], {}, 1000);
CheckEqual("unknown tax switch is off", first.tax.last_month, 0);
::stub_settings = settings;

first = TestCompany(0);
::stub_settings.tax_growth_boost = 10;
::stub_settings.tax_big_town_bonus = 0;
::stub_settings.tax_rating_discount = 0;
::stub_settings.tax_growth_rebate = 0;
::stub_month = 12;
::stub_year = 2040;
::stub_date = 1300;
game.current_month = 11;
game.current_year = 2040;
game.story_editor = StoryEditor();
game.companies = [first, next];
game.towns = [town];
GSCargoMonitor.GetTownDeliveryAmount <- function(company, cargo, town, keep_monitoring) {
    return keep_monitoring && company == 1 ? 1 : 0;
};
game.ManageTowns();
CheckEqual("new deliveries switch the contributor", town.contributor, 1);
CheckEqual("December funding belongs to the original contributor", first.tax.history[0].funding.applied[0], 10);
CheckEqual("funding reduces the slowest sample", town.tgr_array[0], 90);
Check("new contributor does not also fund December", !next.tax.history[0].rawin("funding"));
ProspectRawIndustry <- function() {};
::stub_month = 1;
::stub_year = 2041;
::stub_date += 31;
game.ManageTowns();
CheckEqual("January tax carries the charge year", next.tax.history[1].year, 2041);
CheckEqual("January tax carries the charge month", next.tax.history[1].month, 1);
CheckEqual("next bill funds the new contributor's town", next.tax.history[1].funding.applied[0], 20);
Check("old contributor no longer funds the town", !first.tax.history[1].rawin("funding"));

::stub_settings.lowest_town_growth_rate = 0;
::stub_settings.supply_impacting_part = 0;
::stub_month = 2;
::stub_date += 31;
game.ManageTowns();
CheckEqual("a zero ceiling with daily growth disabled never reports negative funding",
           next.tax.history[2].funding.applied[0], 0);
::stub_settings.lowest_town_growth_rate = 100;
::stub_settings.supply_impacting_part = 50;

class GSEvent {
    static ET_TOWN_FOUNDED = 1;
    static ET_COMPANY_NEW = 2;
    static ET_COMPANY_BANKRUPT = 3;
    static ET_COMPANY_MERGER = 4;
    static ET_STORYPAGE_BUTTON_CLICK = 5;
    static ET_STORYPAGE_TILE_SELECT = 6;
    static ET_SUBSIDY_AWARDED = 7;
    static ET_SUBSIDY_OFFER_EXPIRED = 8;
}
class GSEventController {
    static queue = [];
    static function IsEventWaiting() { return GSEventController.queue.len() > 0; }
    static function GetNextEvent() { return GSEventController.queue.remove(0); }
}
class GSEventCompanyBankrupt { static function Convert(event) { return event; } }
class GSEventCompanyMerger { static function Convert(event) { return event; } }

// Both events can be queued before the script sees an invalid company slot.
game.story_editor = null;
foreach (kind in [GSEvent.ET_COMPANY_BANKRUPT, GSEvent.ET_COMPANY_MERGER]) {
    town.contributor = 1;
    next.AddPoints(10);
    GSEventController.queue.append({
        function GetEventType() { return kind; },
        function GetCompanyID() { return 1; },
        function GetOldCompanyID() { return 1; }
    });
    GSEventController.queue.append({ function GetEventType() { return GSEvent.ET_COMPANY_NEW; } });
    game.HandleEvents();
    CheckEqual("reused id loses town after event " + kind, town.contributor, -1);
    Check("reused id gets a new company after event " + kind, game.companies.find(next) == null);
    foreach (company in game.companies) if (company.id == 1) next = company;
    ::stub_population[90] += 20;
    game.DailyManageTownPopulation();
    CheckEqual("new company inherits no growth points", next.points, 0);
    CheckEqual("new company inherits no tax history", next.tax.history.len(), 0);
    Check("other company's history survives", game.companies.find(first) != null && first.tax.history.len() == 3);
}

local loading = MainClass();
loading.load_saved_data = true;
::TownDataTable[90] <- SavedTown(600, GetIndustryHash([[5]]));
::TownDataTable[90].is_monitored = true;
::TownDataTable[90].contributor = 5;
::CompanyDataTable[5] <- { points = 10, global_goal = 20, statistics = array(Statistics.END, -1) };
loading.CreateCompanyList();
CheckEqual("load clears a missing company before towns are constructed", ::TownDataTable[90].contributor, -1);
