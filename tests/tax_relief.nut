print("Tax holidays, news and funding displays\n");
::stub_year = 2040;
::stub_month = 12;
::stub_settings = {
    tax_enable = 1, tax_holiday_months = 2, tax_news = 1, tax_growth_boost = 10,
    tax_rate = 10, tax_dock_rate = 100, goal_scale_factor = 100, tax_growth_rebate = 2,
    limit_min_transport = 0, limiter_delay = 0, eternal_love = 0, supply_impacting_part = 50
};
::SettingsTable = { wallclock_timekeeping = 0, use_town_sign = true, randomization = Randomization.INDUSTRY_ASC,
                    display_cargo = false };
::stub_infra = { [0] = [100, 0, 0], [1] = [0, 0, 0] };
::stub_stations = { [0] = [2, 0], [1] = [0, 0] };
::stub_valid_companies = { [0] = true, [1] = true };
::stub_payments = [];
::stub_news = [];
::stub_story_elements = {};
::TownDataTable = {};
CheckEqual("no holiday means full tax immediately", IntroductoryTaxPercent(0, 0), 100);
CheckEqual("one free month", IntroductoryTaxPercent(1, 1), 0);
CheckEqual("one-month ramp reaches full rate", IntroductoryTaxPercent(2, 1), 100);
CheckEqual("first rate rounds down", IntroductoryTaxPercent(7, 6), 16);
CheckEqual("last month of the longest ramp", IntroductoryTaxPercent(120, 60), 100);
foreach (rate in [0, 16, 50, 99, 100]) {
    foreach (points in [0, 1, 17, 1000]) {
        local bill = CalculateTaxBill(137, 63, 1.0, 0, 0, 1.0, 3, points, rate);
        Check("bill balances at " + rate + "% with " + points + " growth points",
              bill.network >= 0 && bill.stations >= 0 && bill.rebate >= 0
              && bill.network + bill.stations == bill.total && bill.total + bill.rebate == 2 * rate);
    }
}
local company = Company(0, false);
local legacy = TestCompany(1);
CheckEqual("legacy company starts at load month", legacy.tax.founded_month, 2040 * 12 + 12);
local editor = StoryEditor();
editor.CreateNewCompanyStoryBook(company);
CheckEqual("enabled tax starts with empty history", PageTexts(company.tax.history_page, GSText.STR_SB_TAX_HISTORY_EMPTY).len(), 1);
::stub_year = 2041;
::stub_month = 1;
ChargeTaxes([company], {}, ::stub_date);
CheckEqual("January after December founding is free", company.tax.history[0].percent, 0);
CheckEqual("no notional funding during holiday", AllocateTaxFunding([company], { [0] = [{ id = 9 }] }, {}).len(), 0);
::CompanyDataTable[0] <- company.SavingCompanyData();
::stub_month = 2;
company = Company(0, true);
CheckEqual("load keeps original founding month", company.tax.founded_month, 2040 * 12 + 12);
ChargeTaxes([company], {}, ::stub_date);
CheckEqual("second month still free", company.tax.last_month, 0);
CheckEqual("holiday creates no debits", ::stub_payments.len(), 0);
CheckEqual("holiday creates no monthly news", ::stub_news.len(), 0);
::stub_month = 3;
company.points_this_month = 50;
ChargeTaxes([company, legacy], {}, ::stub_date);
CheckEqual("gross reduced before the rebate", company.tax.last_month, 500);
CheckEqual("the discounted bill is debited", ::stub_payments[0].amount, -500);
CheckEqual("the rebate still uses all points", company.tax.rebate_last_month, 100);
CheckEqual("the rate is saved", company.tax.history[2].percent, 50);
CheckEqual("one holiday notice per company including zero bills", ::stub_news.len(), 2);
CheckEqual("holiday notice targets the payer", ::stub_news[0].company, 0);
CheckEqual("holiday notice replaces simultaneous first payment", ::stub_news[0].text.id, GSText.STR_NEWS_TAX_RESUMES);
CheckTable("notice has effective rate and net amount", [::stub_news[0].text.values], [[50, 500]]);
CheckEqual("second company sees only its own zero bill", ::stub_news[1].text.values[1], 0);
local rows = [{ town_id = 1, portion = 500, days = 5, applied = 3 }];
company.tax.RecordFunding(2041, 3, rows);
company.tax.RecordFunding(2041, 3, rows);
CheckEqual("count applied days once", company.tax.days, 3);
::CompanyDataTable[0] <- company.SavingCompanyData();
company = Company(0, true);
CheckEqual("load keeps applied days", company.tax.days, 3);
Check("new save fields are integers", typeof company.tax.founded_month == "integer" && typeof company.tax.days == "integer"
      && typeof company.tax.history[2].percent == "integer");
Check("render cache is transient", company.tax.funding_layout == null);
editor.SyncTaxPages(company);
CheckEqual("both holiday months are marked", PageTexts(company.tax.history_page, GSText.STR_SB_TAX_HOLIDAY).len(), 2);
CheckEqual("ramp appears after loading", PageTexts(company.tax.history_page, GSText.STR_SB_TAX_RAMP)[0].values[2], 50);
CheckEqual("funding shows the same ramp", PageTexts(company.tax.funding_page, GSText.STR_SB_TAX_RAMP)[0].values[2], 50);
::stub_month = 4;
::stub_infra[1][0] = 10;
company.points_this_month = 0;
ChargeTaxes([company, legacy], {}, ::stub_date);
CheckEqual("full rate after ramp", company.tax.last_month, 1200);
CheckEqual("only the first payment sends news", ::stub_news.len(), 3);
CheckEqual("delayed first bill targets correct payer", ::stub_news[2].company, 1);
CheckEqual("first payment has its own headline", ::stub_news[2].text.id, GSText.STR_NEWS_TAX_FIRST);
::stub_settings.tax_news = 0;
::stub_settings.tax_holiday_months = 0;
local quiet = TestCompany(0);
ChargeTaxes([quiet], {}, ::stub_date);
CheckEqual("no holiday keeps the usual first bill", quiet.tax.last_month, 1200);
CheckEqual("news can be disabled", ::stub_news.len(), 3);
::SettingsTable.wallclock_timekeeping = 1;
local period = TaxMonth(company.tax.history[0]);
CheckEqual("wallclock uses the economy period", period.values[0], "2041/01");
CheckEqual("wallclock period fits the history date slot", TaxGraph(company.tax.history[0], 0, period).values[0].id,
           GSText.STR_SB_TAX_PERIOD);
::SettingsTable.wallclock_timekeeping = 0;

print("Tax page visibility and command counts\n");
::stub_settings.tax_enable = 0;
editor = StoryEditor();
local inactive = Company(1, false);
editor.CreateNewCompanyStoryBook(inactive);
Check("no tax pages without tax or history", inactive.tax.history_page == null && inactive.tax.funding_page == null);
CheckEqual("no empty tax goals", inactive.statistics[Statistics.TAX_PAID], -1);
::stub_settings.tax_enable = 1;
editor.CheckParameters([inactive]);
Check("enabling tax adds both pages", inactive.tax.history_page != null && inactive.tax.funding_page != null);
Check("enabling tax adds goals", GSGoal.IsValidGoal(inactive.statistics[Statistics.TAX_HISTORY]));
::stub_settings.tax_enable = 0;
editor.CheckParameters([inactive]);
Check("turning tax off removes empty pages", inactive.tax.history_page == null && inactive.tax.funding_page == null);
CheckEqual("turning tax off removes empty goals", inactive.statistics[Statistics.TAX_HISTORY], -1);
local history_page = company.tax.history_page;
editor.SyncTaxPages(company);
CheckEqual("turning tax off keeps bills accessible", company.tax.history_page, history_page);
Check("turning tax off keeps goals for history", GSGoal.IsValidGoal(company.statistics[Statistics.TAX_HISTORY]));
for (local month = 1; month <= 12; ++month) {
    company.tax.RecordHistory(2042, month, 300000, 0, 0);
    company.tax.RecordFunding(2042, month, FundingRows(300, 1000, 10));
}
editor.UpdateTaxFundingPage(company);
local more = company.tax.funding_next_towns_button;
company.tax.RecordHistory(2043, 1, 600000, 0, 0);
company.tax.RecordFunding(2043, 1, FundingRows(300, 2000, 20));
::stub_story_commands = 0;
editor.UpdateTaxFundingPage(company);
print("  funding changed month commands (300 towns): " + ::stub_story_commands + "\n");
CheckEqual("changed month updates only the 22 text rows", ::stub_story_commands, 22);
CheckEqual("same layout keeps the paging button", company.tax.funding_next_towns_button, more);
CheckEqual("refreshed row has new amount", PageTexts(company.tax.funding_page, GSText.STR_SB_TAX_FUNDING_TOWN)[0].values[2], 2000);
GSStoryPage.RemoveElement(company.tax.funding_layout.rows[1]);
editor.UpdateTaxFundingPage(company);
CheckEqual("missing graph recovers", PageTexts(company.tax.funding_page, GSText.STR_SB_TAX_HISTORY_LINE).len(), 1);
CheckEqual("recovery does not duplicate towns", PageTexts(company.tax.funding_page, GSText.STR_SB_TAX_FUNDING_TOWN).len(), 20);

print("Town funding text and sign cache\n");
dofile("src/strings.nut", true);
function GoalTown::DebugCargoTable(cargo_table) {}
::CargoCatList = [0, 1, 2];
::CargoCatNum = 3;
::stub_signs <- [];
GSTown.GetGrowthRate <- function(id) { return 50; };
class GSSign {
    static function IsValidSign(id) { return id == 1; }
    static function BuildSign(tile, text) { ::stub_signs.append(text); return 1; }
    static function SetName(id, text) { ::stub_signs.append(text); return true; }
}
local town = CheckedTown(91, 500, true);
town.funding_applied = 3;
town.UpdateSignText();
town.UpdateSignText();
CheckEqual("unchanged funding sign is not redrawn", ::stub_signs.len(), 1);
CheckEqual("funded sign uses short text", ::stub_signs[0].id, GSText.STR_TOWNSIGN_FUNDED);
CheckEqual("funded sign shows applied days", ::stub_signs[0].values[2], 3);
CheckEqual("town categories show applied days", town.TownBoxText(true, 2).values[1].values[0], 3);
CheckEqual("cargo view shows funding", town.TownBoxText(true, 3).values[1].id, GSText.STR_TOWNBOX_CARGO_FUNDED);
::TownDataTable[91] <- town.SavingTownData();
CheckEqual("town keeps the reduction through reload", GoalTown(91, true, 0, null, 0).funding_applied, 3);
town.limit_transported = 1;
CheckEqual("transport warning takes precedence", town.TownBoxText(true, 2).values[1].id, GSText.STR_TOWNBOX_CATEGORY_LOW);
CheckEqual("a stopped town never shows a funded sign", town.TownSignText(0xffff).id, GSText.STR_TOWNSIGN_NOTGROWING);
town.funding_applied = 0;
town.UpdateSignText();
CheckEqual("unchanged interval removes last month's tag", ::stub_signs[1].id, GSText.STR_TOWNSIGN_GROWTHRATE);
Check("zero days need no save field", !town.SavingTownData().rawin("funding_applied"));
