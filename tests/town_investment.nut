print("Network brackets, stalled towns and credits\n");
CheckEqual("no brackets keeps the flat rate", RailRoadCharge(310, 4, 0, 0).amount, 1240);
CheckEqual("allowance cannot exceed the network", RailRoadCharge(10, 4, 20, 100).free, 10);
CheckEqual("first bracket starts after free pieces", RailRoadCharge(110, 4, 10, 100).amount, 400);
CheckEqual("second bracket is marginal", RailRoadCharge(111, 4, 10, 100).amount, 405);
CheckEqual("second bracket ends at 125%", RailRoadCharge(210, 4, 10, 100).amount, 900);
CheckEqual("last bracket tops out at 150%", RailRoadCharge(310, 4, 10, 100).amount, 1500);
CheckEqual("round the total premium down once", RailRoadCharge(4, 1, 0, 1).extra, 1);
local bill = CalculateTaxBill(60, 40, 1.0, 0.25, 1, 1.0, 2, 10, 50, 25, 80);
CheckEqual("growth rebate comes before credit", bill.rebate, 20);
CheckEqual("credit only covers the remaining balance", bill.credit, 55);
CheckEqual("credit cannot pay out cash", bill.total, 0);
foreach (credit in [0, 1, 19, 20, 49, 1000]) {
    local b = CalculateTaxBill(19, 31, 1.0, 0, 0, 1.0, 1, 7, 100, 0, credit);
    Check("buckets balance after credit " + credit,
          b.stations >= 0 && b.network >= 0 && b.total == b.network + b.stations && b.total + b.credit == 43);
}

// Save data cannot hold floats and CheckEqual treats 5.0 as 5; empty containers fail too.
function SavesIntegers(value)
{
    if (typeof value != "table" && typeof value != "array") return typeof value == "integer";
    foreach (item in value)
        if (!SavesIntegers(item)) return false;
    return value.len() > 0;
}

local game = MainClass();
::SettingsTable = { wallclock_timekeeping = 0, randomization = Randomization.INDUSTRY_ASC,
                    use_town_sign = false, display_cargo = false, cargo_6_category = false, category_min_pop = [0] };
::stub_settings = { tax_enable = 1, tax_rate = 4, tax_canal_rate = 10, tax_dock_rate = 50,
    tax_free_pieces_per_town = 10, tax_bracket_size = 100, tax_neglect_surcharge = 25,
    tax_priorities = 1, tax_growth_boost = 10, tax_rankings = 1, tax_public_works = 1,
    tax_subsidy_credit_months = 2, tax_news = 1, supply_impacting_part = 50, limit_min_transport = 0,
    limiter_delay = 0, eternal_love = 0, goal_scale_factor = 100 };
::stub_infra = { [0] = [200, 110, 5] };
::stub_stations = { [0] = [1, 0] };
::stub_valid_companies = { [0] = true, [1] = true };
::stub_payments = [];
::stub_news = [];
::stub_population[92] <- 600;
::stub_population[93] <- 200;
::stub_ratings[92] <- 100;
::stub_ratings[93] <- 1000;
local town = { id = 92, contributor = 0, is_monitored = true, allowGrowth = false, funding_applied = 2 };
local other = { id = 93, contributor = 0, is_monitored = true, allowGrowth = true, funding_applied = 1 };
local company = TestCompany(0);
local towns = { [0] = [town] };
for (local i = 1; i <= 3; ++i) {
    ::stub_month = i;
    ChargeTaxes([company], towns, ::stub_date);
    CheckEqual("no neglect charge in month " + i, company.tax.last_month, 1600);
}
::CompanyDataTable[0] = company.SavingCompanyData();
company = Company(0, true);
::stub_month = 4;
ChargeTaxes([company], towns, ::stub_date);
CheckEqual("fourth month across reload charges network and stations", company.tax.last_month, 2000);
CheckTable("bill records free pieces, base premium and neglect percent", [company.tax.history.top().adjustments], [[10, 300, 25]]);
local stalled_save = company.SavingCompanyData();
Check("saved stall streaks are integers", SavesIntegers(stalled_save.stalled));
Check("saved bill adjustments are integers", SavesIntegers(stalled_save.tax_history.top().adjustments));
CheckEqual("stopped towns get no funding", AllocateTaxFunding([company], towns, {}).len(), 0);
CheckEqual("lost contributor clears the streak", UpdateStalls(company, [], 25), 0);
CheckEqual("return starts a new streak", UpdateStalls(company, [town], 25), 0);
CheckEqual("streak starts at one", company.tax.stalled[92], 1);
other.allowGrowth = false;
company.tax.stalled = { [92] = 3, [93] = 4 };
CheckEqual("neglect is capped independently", UpdateStalls(company, [town, other], 75), 100);
town.allowGrowth = true;
other.allowGrowth = true;
CheckEqual("recovery clears the charge", UpdateStalls(company, [town, other], 25), 0);
CheckEqual("no inactive streaks in save", company.tax.stalled.len(), 0);

print("Company funding picker\n");
class GSTile { static function GetClosestTown(tile) { return tile; } }
class GSEventStoryPageTileSelect { static function Convert(event) { return event; } }
function PickTown(game, company, town, player = 0) {
    local click = PageButton(player, company.tax.funding_page, company.tax.funding_layout.buttons[4]);
    click.GetTile <- function() { return town; };
    click.GetEventType <- function() { return GSEvent.ET_STORYPAGE_TILE_SELECT; };
    GSEventController.queue.append(click);
    game.HandleEvents();
    return click;
}
local editor = StoryEditor();
game.story_editor = editor;
game.companies = [company];
game.towns = [town, other];
editor.CreateNewCompanyStoryBook(company);
CheckEqual("history shows adjustments for each affected bill", PageTexts(company.tax.history_page, GSText.STR_SB_TAX_ADJUSTMENTS).len(), 4);
CheckEqual("funding uses a tile selector", ::stub_story_elements[company.tax.funding_layout.buttons[4]].type, GSStoryPage.SPET_BUTTON_TILE);
PickTown(game, company, 92, 1);
CheckEqual("foreign company cannot pick", company.tax.fund_weights.len(), 0);
local stale = PickTown(game, company, 92);
CheckEqual("first pick triples weight", company.tax.fund_weights[92], 3);
CheckEqual("selection feedback shows new weight", PageTexts(company.tax.funding_page, GSText.STR_SB_TAX_WEIGHT)[0].values[1], 3);
editor.HandleFundingPick([company], game.towns, stale);
CheckEqual("stale button does not cycle again", company.tax.fund_weights[92], 3);
towns[0] = game.towns;
local split = AllocateTaxFunding([company], towns, {})[0];
CheckEqual("equal shares become 3:1", split[0].portion, 1500);
CheckEqual("directed split spends the bill once", SumPortions(split), 2000);
::stub_settings.tax_split_mode <- TaxSplit.UNDERDOG;
CheckEqual("priority multiplies the configured weight", AllocateTaxFunding([company], towns, {})[0][0].portion, 1000);
::stub_story_commands = 0;
PickTown(game, company, 92);
CheckEqual("cycling the weight only updates its feedback line", ::stub_story_commands, 1);
CheckEqual("paused share moves to the other town", AllocateTaxFunding([company], towns, {})[0][0].portion, 2000);
PickTown(game, company, 93);
CheckEqual("other town starts on priority too", company.tax.fund_weights[93], 3);
PickTown(game, company, 93);
CheckEqual("all paused leaves the tax unallocated", AllocateTaxFunding([company], towns, {}).len(), 0);
PickTown(game, company, 92);
Check("third pick removes the override", !company.tax.fund_weights.rawin(92));
other.contributor = 1;
PickTown(game, company, 93);
CheckEqual("cannot redirect another contributor's town", company.tax.fund_weights[93], 0);
CheckEqual("invalid pick explains why", PageTexts(company.tax.funding_page, GSText.STR_SB_TAX_PICK_ERROR).len(), 1);
other.contributor = 0;
::stub_settings.tax_enable = 0;
editor.CheckParameters([company]);
CheckEqual("archived funding has no live button", company.tax.funding_layout.buttons.len(), 4);
::stub_settings.tax_enable = 1;
editor.CheckParameters([company]);
CheckEqual("reenabling restores the picker", company.tax.funding_layout.buttons.len(), 5);

print("Subsidy identity, awards and seed funding\n");
class GSSubsidy {
    static SPT_TOWN = 1;
    static SPT_INDUSTRY = 0;
    static entries = {};
    static function Create(cargo, type, source, dest_type, destination) {
        if (cargo < 0) return false;
        local id = GSSubsidy.entries.len();
        GSSubsidy.entries[id] <- { cargo = cargo, type = type, source = source, dest_type = dest_type,
                                   destination = destination, winner = -1 };
        return true;
    }
    static function IsValidSubsidy(id) { return GSSubsidy.entries.rawin(id); }
    static function GetCargoType(id) { return GSSubsidy.entries[id].cargo; }
    static function GetSourceType(id) { return GSSubsidy.entries[id].type; }
    static function GetSourceIndex(id) { return GSSubsidy.entries[id].source; }
    static function GetDestinationType(id) { return GSSubsidy.entries[id].dest_type; }
    static function GetDestinationIndex(id) { return GSSubsidy.entries[id].destination; }
    static function IsAwarded(id) { return GSSubsidy.entries[id].winner >= 0; }
    static function GetAwardedTo(id) { return GSSubsidy.entries[id].winner; }
}
function GSSubsidyList() {
    local snapshot = clone GSSubsidy.entries;
    snapshot.setdelegate({ function HasItem(id) { return this.rawin(id); } });
    return snapshot;
}
class GSIndustry { static function GetLocation(id) { return id + 90; } }
class GSEventSubsidyAwarded { static function Convert(event) { return event; } }
class GSEventSubsidyOfferExpired { static function Convert(event) { return event; } }
function SubsidyEvent(game, id, kind = GSEvent.ET_SUBSIDY_AWARDED) {
    GSEventController.queue.append({ function GetEventType() { return kind; }, function GetSubsidyID() { return id; } });
    game.HandleEvents();
}
OfferSubsidy(null, 2, 1, 91, 92);
OfferSubsidy(game.tax_offers, -1, 1, 91, 92);
CheckEqual("failed offers and disabled credits store nothing", game.tax_offers.len(), 0);
OfferSubsidy(game.tax_offers, 2, 1, 91, 92);
Check("tracks new ID rather than an identical earlier route", game.tax_offers.rawin(1) && !game.tax_offers.rawin(0));
GSSubsidy.entries[0].winner = 0;
SubsidyEvent(game, 0);
CheckEqual("native subsidy earns no credit", company.tax.credit, 0);
GSSubsidy.entries[1].winner = 0;
SubsidyEvent(game, 1);
SubsidyEvent(game, 1);
CheckEqual("two months of average bills awarded once", company.tax.credit, 3400);
CheckEqual("available credit updates on award", PageTexts(company.tax.history_page, GSText.STR_SB_TAX_BALANCE)[0].values[0], 3400);
OfferSubsidy(game.tax_offers, 2, 1, 91, 92);
GSSubsidy.entries[2].dest_type = 0;
GSSubsidy.entries[2].winner = 0;
SubsidyEvent(game, 2);
CheckEqual("reused ID with different endpoint type earns nothing", company.tax.credit, 3400);
OfferSubsidy(game.tax_offers, 2, 1, 91, 92);
SubsidyEvent(game, 3, GSEvent.ET_SUBSIDY_OFFER_EXPIRED);
CheckEqual("expired ID removed even when another subsidy already occupies it", game.tax_offers.len(), 0);
delete GSSubsidy.entries[3];
::stub_settings.subsidies_type <- SubsidiesType.CARGO;
GSGameSettings.GetValue <- function(name) { return 1; };
DebugSortedTowns <- function(sorted, towns) {};
DebugSubsidies <- function(subsidies) {};
GetNotProvidedCargo <- function(indices, towns) {
    return [{cargo_id = 8, providing_industry_id = 1, accepting_industry_id = 3}];
};
class GSBase { static function RandRange(limit) { return 0; } }
CreateSubsidies(game.towns, game.companies, game.tax_offers);
CheckEqual("annual cargo offers are tracked for credit", game.tax_offers[3].cargo, 8);
::stub_month = 5;
ChargeTaxes([company], { [0] = [town] }, ::stub_date);
CheckEqual("credit zeroes debit", company.tax.last_month, 0);
CheckEqual("unused credit carries", company.tax.credit, 1800);
CheckEqual("credit does not inflate growth rebate", company.tax.rebate_last_month, 0);
CheckEqual("covered bill has no cash movement", ::stub_payments.len(), 4);
editor.UpdateTaxHistoryPage(company);
CheckEqual("history reports applied credit", PageTexts(company.tax.history_page, GSText.STR_SB_TAX_CREDIT)[0].values[0], 1600);
CheckEqual("seed waits for paid funding", company.tax.seed_days[92], 1);
local credit_save = company.SavingCompanyData();
foreach (name in ["tax_credit", "fund_weights", "seed_days"])
    Check("saved " + name + " holds integers", SavesIntegers(credit_save[name]));
Check("saved bill credit is an integer", SavesIntegers(credit_save.tax_history.top().credit));

print("Public works, rankings and reload\n");
::work_actions <- [];
GSTown.ChangeRating <- function(town, owner, amount) { ::work_actions.append([town, owner, amount]); return true; };
GSTown.ExpandTown <- function(town, houses) { ::work_actions.append([town, houses]); return true; };
::league_commands <- 0;
class GSLeagueTable {
    static LINK_COMPANY = 1;
    static LINK_TOWN = 2;
    static boards = [];
    static rows = {};
    static function New(title, header, footer) {
        ++::league_commands;
        GSLeagueTable.boards.append(title);
        return GSLeagueTable.boards.len() - 1;
    }
    static function IsValidLeagueTable(id) { return id >= 0 && id < GSLeagueTable.boards.len(); }
    static function IsValidLeagueTableElement(id) { return GSLeagueTable.rows.rawin(id); }
    static function NewElement(board, score, company, label, text, link, target) {
        local id = ++::league_commands;
        GSLeagueTable.rows[id] <- { score = score, company = company, label = label, link = link, target = target };
        return id;
    }
    static function UpdateElementScore(id, score, text) {
        ++::league_commands;
        GSLeagueTable.rows[id].score = score;
        return true;
    }
    static function RemoveElement(id) { delete GSLeagueTable.rows[id]; return true; }
}
::stub_month = 6;
::stub_infra[0][0] = 400;
ChargeTaxes([company], { [0] = [town] }, ::stub_date);
CheckEqual("partial credit leaves the net bill", company.tax.last_month, 1000);
local days = {};
local funding = AllocateTaxFunding([company], towns, days);
CheckEqual("destination gets one seed day", days[0][92], 11);
CheckEqual("seed day consumed once", company.tax.seed_days.len(), 0);
RecordTownInvestments([company], { [92] = town }, funding, game.tax_boards, ::stub_year, ::stub_month);
CheckTable("first tier benefits the payer", ::work_actions, [[92, 0, 50]]);
Check("saved public works are integers", SavesIntegers(company.SavingCompanyData().works));
CheckEqual("milestone news links the town", ::stub_news.top().reference, 92);
CheckTable("next milestone Goal shows cumulative progress", [::stub_goal_progress[company.tax.works_goal].values], [[1000, 2000]]);
local boards = game.tax_boards;
CheckEqual("two rankings, two rows", ::league_commands, 4);
local paid = boards.paid.rows[0].id;
local funded = boards.funded.rows[92].id;
CheckEqual("company ranking uses net cash paid", GSLeagueTable.rows[paid].score, 7800);
CheckEqual("town ranking uses allocated money", GSLeagueTable.rows[funded].score, 1000);
CheckEqual("town link survives contributor switches", GSLeagueTable.rows[funded].target, 92);
CheckEqual("town row is neutral", GSLeagueTable.rows[funded].company, GSCompany.COMPANY_INVALID);
company.tax.credit = 10;
game.towns = [];
game.gs_init_done = true;
local saved = game.Save();
local restored = MainClass();
restored.Load(1400, saved);
company = Company(0, true);
CheckEqual("saved credit loaded", company.tax.credit, 10);
CheckEqual("paused weight loaded", company.tax.fund_weights[93], 0);
CheckEqual("public works tier loaded", company.tax.works[92].tier, 1);
CheckEqual("pending industry offer loaded", restored.tax_offers[3].destination, 3);
GSSubsidy.entries[3].winner = 0;
SettleTaxOffer(restored.tax_offers, 3, [company]);
CheckEqual("industry seed goes to nearest town", company.tax.seed_days[93], 1);
RecordTownInvestments([company], { [92] = town }, funding, restored.tax_boards, ::stub_year, ::stub_month);
CheckEqual("replaying the saved month cannot advance works", company.tax.works[92].tier, 1);
CheckEqual("unchanged scores after load send no commands", ::league_commands, 4);
delete GSLeagueTable.rows[funded];
UpdateTaxBoard(restored.tax_boards.funded, GSText.STR_SB_TAX_TOWN_BOARD, false);
CheckEqual("only the missing row is recreated", ::league_commands, 5);
local recovered = restored.tax_boards.funded.rows[92];
recovered.total += 20;
UpdateTaxBoard(restored.tax_boards.funded, GSText.STR_SB_TAX_TOWN_BOARD, false);
CheckEqual("changed score updates the recovered row", GSLeagueTable.rows[recovered.id].score, 1020);
CheckEqual("changed score uses one command", ::league_commands, 6);
UpdatePublicWorks(company, funding[0], 1000, true);
UpdatePublicWorks(company, funding[0], 1000, true);
CheckTable("second tier expands once without repeating rating", ::work_actions, [[92, 0, 50], [92, 3]]);
CheckEqual("completed project clears the goal", company.tax.works_goal, -1);
UpdatePublicWorks(company, [{ town_id = 93, portion = 2000 }], 1000, false);
CheckTable("capped rating cannot block expansion", ::work_actions, [[92, 0, 50], [92, 3], [93, 3]]);
restored.companies = [company];
restored.UpdateCompanyList(0);
Check("company removal retires its ranking", !GSLeagueTable.rows.rawin(paid));
CheckEqual("replacement cannot inherit credit", restored.companies[0].tax.credit, 0);
CheckEqual("replacement cannot inherit works", restored.companies[0].tax.works.len(), 0);
CheckEqual("town investment survives company removal", restored.tax_boards.funded.rows[92].total, 1020);
local failed = restored.companies[0];
failed.tax.credit = 1;
GSCompany.ChangeBankBalance <- function(company, amount, type, tile) { return false; };
ChargeTaxes([failed], {}, ::stub_date);
CheckEqual("failed charge keeps the credit", failed.tax.credit, 1);
CheckEqual("failed charge cannot fund towns", failed.tax.last_month, 0);
CheckEqual("failed charge does not appear as paid", failed.tax.history.len(), 0);

print("Growth funding with base rates production never passes\n");
CheckEqual("negative base rate clamps to zero with daily growth", ApplyGrowthFunding(-10, 4, true), 0);
CheckEqual("negative base rate floors to one without daily growth", ApplyGrowthFunding(-10, 4, false), 1);
CheckEqual("float base rate caps funding at an unrounded half", ApplyGrowthFunding(5.0, 40, false), 2.5);
CheckEqual("float base rate gives a float result", typeof ApplyGrowthFunding(10.0, 4, false), "float");
CheckEqual("float base under one floors to an integer", typeof ApplyGrowthFunding(0.5, 0, false), "integer");
CheckEqual("float base under one survives daily growth", ApplyGrowthFunding(0.5, 0, true), 0.5);
