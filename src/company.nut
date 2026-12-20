enum Statistics
{
    GROWTH_POINTS,
    BIGGEST_TOWN,
    FASTEST_GROWING_TOWN,
    AVERAGE_CATEGORY,
    NUM_TOWNS,
    NUM_NOT_GROWING_TOWNS,
    TAX_PAID,
    TAX_PAID_LAST_MONTH,
    TAX_REBATE_LAST_MONTH,
    TAX_RAIL_ROAD_PAID,
    TAX_DOCK_PAID,
    TAX_RAIL_ROAD_LAST_MONTH,
    TAX_DOCK_LAST_MONTH,
    TAX_HISTORY,
    TAX_FUNDING,
    TAX_DAYS,
    END
}

/* Layout of the tax data inside each company's save table. Bump it when the
 * layout changes and teach LoadTaxHistory the old shape, so a tax-only change
 * never needs the global save version (which resets every town and company).
 *   1: tax_history entries carry town_funding as an array of row tables
 *      ({ town_id, portion, days, applied }); also what saves without a
 *      tax_schema field hold
 *   2: tax_history entries carry funding as parallel integer arrays
 *      ({ towns, portions, days, applied }, applied only when recorded). The
 *      in-memory history already has this shape, so Save hands it over as it
 *      is and costs no per-row work under the save opcode budget
 *   3: optional introductory percent on bills, founding month and applied days
 *   4: optional bill adjustments, company credits and town investment data
 */
const TAX_SCHEMA_VERSION = 4;

class Company
{
    id = null;              // company id
    points = null;          // achieved points from growing towns
    tax_paid = null;        // cumulative infrastructure tax paid
    tax_last_month = null;  // infrastructure tax charged in the most recent month
    tax_rebate_last_month = null; // infrastructure tax rebate in the most recent month
    tax_rail_road_paid = null;
    tax_dock_paid = null;
    tax_rail_road_last_month = null;
    tax_dock_last_month = null;
    tax_history = null;
    founded_month = null;
    tax_days = 0;
    tax_credit = 0;
    fund_weights = null;
    selected_town = -1;
    stalled = null;
    seed_days = null;
    works = null;
    works_goal = -1;
    history_layout = null;
    funding_layout = null;
    points_this_month = null; // population gained by contributed towns this month
    statistics = null;      // contains texts for statistics in goal gui
    global_goal = null;     // global goal showing achieved points in the goal gui
    sp_welcome = null;      // story page welcome
    sp_tax_history = null;
    sp_tax_funding = null;
    tax_history_offset = 0;
    tax_history_previous_button = -1;
    tax_history_next_button = -1;
    tax_funding_offset = 0;
    tax_funding_town_offset = 0;
    tax_funding_previous_button = -1;
    tax_funding_next_button = -1;
    tax_funding_previous_towns_button = -1;
    tax_funding_next_towns_button = -1;

    constructor(id, load_data)
    {
        this.id = id;
        this.fund_weights = {};
        this.stalled = {};
        this.seed_days = {};
        this.works = {};
        local date = GSDate.GetCurrentDate();
        this.founded_month = GSDate.GetYear(date) * 12 + GSDate.GetMonth(date);

        if (!load_data)
        {
            this.points = 0;
            this.tax_paid = 0;
            this.tax_last_month = 0;
            this.tax_rebate_last_month = 0;
            this.tax_rail_road_paid = 0;
            this.tax_dock_paid = 0;
            this.tax_rail_road_last_month = 0;
            this.tax_dock_last_month = 0;
            this.tax_history = [];
            this.points_this_month = 0;
            this.InitGUIGoals();
        }
        else
        {
            local company_data = ::CompanyDataTable[this.id];
            if (company_data.rawin("founded_month")) this.founded_month = company_data.founded_month;
            if (company_data.rawin("tax_days")) this.tax_days = company_data.tax_days;
            foreach (name in ["tax_credit", "fund_weights", "stalled", "seed_days", "works", "works_goal"]) {
                if (company_data.rawin(name)) this[name] = company_data[name];
            }
            this.points = company_data.points;
            this.tax_paid = company_data.rawin("tax_paid") ? company_data.tax_paid : 0;
            this.tax_last_month = company_data.rawin("tax_last_month") ? company_data.tax_last_month : 0;
            this.tax_rebate_last_month = company_data.rawin("tax_rebate_last_month") ? company_data.tax_rebate_last_month : 0;
            this.tax_rail_road_paid = company_data.rawin("tax_rail_road_paid") ? company_data.tax_rail_road_paid : 0;
            this.tax_dock_paid = company_data.rawin("tax_dock_paid") ? company_data.tax_dock_paid : 0;
            this.tax_rail_road_last_month = company_data.rawin("tax_rail_road_last_month") ? company_data.tax_rail_road_last_month : 0;
            this.tax_dock_last_month = company_data.rawin("tax_dock_last_month") ? company_data.tax_dock_last_month : 0;
            this.tax_history = LoadTaxHistory(company_data);
            this.points_this_month = company_data.rawin("points_this_month") ? company_data.points_this_month : 0;
            this.global_goal = company_data.global_goal;
            this.statistics = company_data.statistics;
            // Older saves predate newer statistics slots; pad so they can be created lazily instead of indexing out of range
            while (this.statistics.len() < Statistics.END)
                this.statistics.append(-1);
        }
    }
}

function Company::SavingCompanyData()
{
    local company_data = {};
    company_data.points <- this.points;
    company_data.founded_month <- this.founded_month;
    company_data.tax_days <- this.tax_days;
    if (this.tax_credit > 0) company_data.tax_credit <- this.tax_credit;
    if (this.works_goal != -1) company_data.works_goal <- this.works_goal;
    foreach (name in ["fund_weights", "stalled", "seed_days", "works"]) {
        if (this[name].len() > 0) company_data[name] <- this[name];
    }
    company_data.tax_paid <- this.tax_paid;
    company_data.tax_last_month <- this.tax_last_month;
    company_data.tax_rebate_last_month <- this.tax_rebate_last_month;
    company_data.tax_rail_road_paid <- this.tax_rail_road_paid;
    company_data.tax_dock_paid <- this.tax_dock_paid;
    company_data.tax_rail_road_last_month <- this.tax_rail_road_last_month;
    company_data.tax_dock_last_month <- this.tax_dock_last_month;
    company_data.tax_schema <- TAX_SCHEMA_VERSION;
    // By reference: the history is already packed, so Save walks nothing
    company_data.tax_history <- this.tax_history;
    company_data.points_this_month <- this.points_this_month;
    company_data.global_goal <- this.global_goal;
    company_data.statistics <- this.statistics;

    return company_data;
}

/* Pack funding rows into parallel integer arrays. A row table costs a key
 * string per field on top of each value, and there is one row per funded town
 * per month, so rows would dominate the tax data and the save. Parallel arrays
 * keep one key per month. The applied array is written when any row carries
 * it, with 0 for rows that lack it.
 */
function PackTaxFunding(rows)
{
    local funding = { towns = [], portions = [], days = [] };
    local has_applied = false;
    foreach (row in rows) {
        funding.towns.append(row.town_id);
        funding.portions.append(row.portion);
        funding.days.append(row.days);
        if (row.rawin("applied"))
            has_applied = true;
    }
    if (has_applied) {
        local applied = [];
        foreach (row in rows)
            applied.append(row.rawin("applied") ? row.applied : 0);
        funding.applied <- applied;
    }
    return funding;
}

/* Rebuild the in-memory history from a company's save table. Schema 2 saves
 * already hold the packed shape, so they are used as they are. Schema 1 saves
 * (and development saves before the schema existed) hold row tables, which are
 * converted once here; this runs in the Company constructor, not under the
 * save opcode budget.
 */
function LoadTaxHistory(company_data)
{
    if (!company_data.rawin("tax_history"))
        return [];

    local schema = company_data.rawin("tax_schema") ? company_data.tax_schema : 1;
    if (schema >= 2)
        return company_data.tax_history;

    local history = [];
    foreach (saved in company_data.tax_history) {
        local entry = {
            year = saved.year, month = saved.month, rail_road = saved.rail_road,
            docks = saved.docks, rebate = saved.rebate, total = saved.total
        };
        if (saved.rawin("town_funding") && saved.town_funding.len() > 0)
            entry.funding <- PackTaxFunding(saved.town_funding);
        history.append(entry);
    }
    return history;
}

function Company::InitGUIGoals()
{
    // In multiplayer, pause level cannot be changed, so skip initialization of Goals GUI
    local pause_level = GSGameSettings.GetValue("construction.command_pause_level");
    if (GSGame.IsPaused() && GSGame.IsMultiplayer() && pause_level < 1)
        return false;

    // If it is not set, temporarily allow all non-construction actions during pause
    if (pause_level < 1)
        GSGameSettings.SetValue("construction.command_pause_level", 1);

    // global goal
    this.global_goal = GSGoal.New(GSCompany.COMPANY_INVALID, GSText(GSText.STR_STATISTICS_GROWTH_POINTS, GetColorText(this.id), this.id), GSGoal.GT_NONE, 0);
    GSGoal.SetProgress(this.global_goal, GSText(GSText.STR_NUM, this.points));

    // statistics
    this.statistics = array(Statistics.END, -1);

    this.statistics[Statistics.GROWTH_POINTS] = GSGoal.New(this.id, GSText(GSText.STR_STATISTICS_GROWTH_POINTS, GetColorText(this.id), this.id), GSGoal.GT_NONE, 0);
    GSGoal.SetProgress(this.statistics[Statistics.GROWTH_POINTS], GSText(GSText.STR_NUM, this.points));

    this.statistics[Statistics.AVERAGE_CATEGORY] = GSGoal.New(this.id, GSText(GSText.STR_STATISTICS_AVERAGE_CATEGORY), GSGoal.GT_NONE, 0);
    GSGoal.SetProgress(this.statistics[Statistics.AVERAGE_CATEGORY], GSText(GSText.STR_COMMA, 0));

    this.statistics[Statistics.NUM_TOWNS] = GSGoal.New(this.id, GSText(GSText.STR_STATISTICS_NUM_TOWNS), GSGoal.GT_NONE, 0);
    GSGoal.SetProgress(this.statistics[Statistics.NUM_TOWNS], GSText(GSText.STR_NUM, 0));

    this.statistics[Statistics.NUM_NOT_GROWING_TOWNS] = GSGoal.New(this.id, GSText(GSText.STR_STATISTICS_NOT_GROWING), GSGoal.GT_NONE, 0);
    GSGoal.SetProgress(this.statistics[Statistics.NUM_NOT_GROWING_TOWNS], GSText(GSText.STR_NUM, 0));

    // Reset to previous settings
    GSGameSettings.SetValue("construction.command_pause_level", pause_level);

    return true;
}

function Company::UpdateTaxStatistic(statistic, text, progress)
{
    if (!GSGoal.IsValidGoal(this.statistics[statistic]))
        this.statistics[statistic] = GSGoal.New(this.id, GSText(text), GSGoal.GT_NONE, 0);
    GSGoal.SetProgress(this.statistics[statistic], progress);
}

function Company::RemoveGUIGoals()
{
    if (this.global_goal != null && GSGoal.IsValidGoal(this.global_goal))
        GSGoal.Remove(this.global_goal);
    if (this.works_goal != -1 && GSGoal.IsValidGoal(this.works_goal)) GSGoal.Remove(this.works_goal);
}

function Company::AddPoints(points)
{
    local gain = points > 0 ? points : 0;
    this.points += gain;
    this.points_this_month += gain;
}

function Company::RecordTaxHistory(year, month, rail_road, docks, rebate, percent = 100)
{
    this.tax_history.append({
        year = year,
        month = month,
        rail_road = rail_road,
        docks = docks,
        rebate = rebate,
        total = rail_road + docks
    });

    if (percent < 100) this.tax_history.top().percent <- percent;
    if (this.tax_history.len() > 36)
        this.tax_history.remove(0);
}

/* Attach this month's funding rows ({ town_id, portion, days, applied }, the
 * SplitTaxFunding rows plus the days each town took off its growth sample) to
 * the history entry ChargeTaxes just recorded.
 */
function Company::RecordTaxFunding(year, month, rows)
{
    if (this.tax_history.len() == 0)
        return false;

    // ChargeTaxes only appends a history entry for companies that were
    // processed this month, so a mismatched tail means this call is stale
    local entry = this.tax_history[this.tax_history.len() - 1];
    if (entry.year != year || entry.month != month || rows.len() == 0 || entry.rawin("funding"))
        return false;
    entry.funding <- PackTaxFunding(rows);
    if (entry.funding.rawin("applied")) {
        foreach (days in entry.funding.applied) this.tax_days += days;
    }
    return true;
}

function Company::MonthlyUpdateGUIGoals(towns)
{
    // Check if Goals GUI is initialized and can be initialized
    if (this.statistics == null || this.global_goal == null) {
        if (!this.InitGUIGoals()) {
            return;
        }
    }

    local biggest_town = -1;
    local biggest_town_population = 0;
    local fastest_growth_town = -1;
    local fastest_growth = 1000;
    local average_category_total = 0;
    local num_towns = 0;
    local num_not_growing_towns = 0;

    foreach (town in towns) {
        local population = GSTown.GetPopulation(town.id);
        if (population > biggest_town_population) {
            biggest_town_population = population;
            biggest_town = town.id;
        }

        if (town.tgr_average != null && town.tgr_average >= 0 && town.tgr_average < fastest_growth && town.allowGrowth) {
            fastest_growth = town.tgr_average;
            fastest_growth_town = town.id;
        }

        local max_cat = 0;
        while (max_cat < ::CargoCatNum-1) {
            if (town.town_goals_cat[max_cat + 1] == 0) break;
            max_cat++;
        }
        average_category_total += max_cat + 1;

        ++num_towns;
        if (!town.allowGrowth)
            ++num_not_growing_towns;
    }

    // Global
    GSGoal.SetText(this.global_goal, GSText(GSText.STR_STATISTICS_GROWTH_POINTS, GetColorText(this.id), this.id));
    GSGoal.SetProgress(this.global_goal, GSText(GSText.STR_NUM, this.points));

    // Statistics
    GSGoal.SetText(this.statistics[Statistics.GROWTH_POINTS], GSText(GSText.STR_STATISTICS_GROWTH_POINTS, GetColorText(this.id), this.id));
    GSGoal.SetProgress(this.statistics[Statistics.GROWTH_POINTS], GSText(GSText.STR_NUM, this.points));

    if (GSTown.IsValidTown(biggest_town)) {
        if (!GSGoal.IsValidGoal(this.statistics[Statistics.BIGGEST_TOWN]))
            this.statistics[Statistics.BIGGEST_TOWN] = GSGoal.New(this.id, GSText(GSText.STR_STATISTICS_BIGGEST_TOWN, biggest_town), GSGoal.GT_NONE, 0);
        else
            GSGoal.SetText(this.statistics[Statistics.BIGGEST_TOWN], GSText(GSText.STR_STATISTICS_BIGGEST_TOWN, biggest_town));
        GSGoal.SetProgress(this.statistics[Statistics.BIGGEST_TOWN], GSText(GSText.STR_NUM, biggest_town_population));
    }
    else if (GSGoal.IsValidGoal(this.statistics[Statistics.BIGGEST_TOWN])) {
        GSGoal.Remove(this.statistics[Statistics.BIGGEST_TOWN]);
        this.statistics[Statistics.BIGGEST_TOWN] = -1;
    }

    if (GSTown.IsValidTown(fastest_growth_town)) {
        if (!GSGoal.IsValidGoal(this.statistics[Statistics.FASTEST_GROWING_TOWN]))
            this.statistics[Statistics.FASTEST_GROWING_TOWN] = GSGoal.New(this.id, GSText(GSText.STR_STATISTICS_GROWTH_TOWN, fastest_growth_town), GSGoal.GT_NONE, 0);
        else
            GSGoal.SetText(this.statistics[Statistics.FASTEST_GROWING_TOWN], GSText(GSText.STR_STATISTICS_GROWTH_TOWN, fastest_growth_town));
        GSGoal.SetProgress(this.statistics[Statistics.FASTEST_GROWING_TOWN], GSText(GSText.STR_NUM, fastest_growth));
    }
    else if (GSGoal.IsValidGoal(this.statistics[Statistics.FASTEST_GROWING_TOWN])) {
        GSGoal.Remove(this.statistics[Statistics.FASTEST_GROWING_TOWN]);
        this.statistics[Statistics.FASTEST_GROWING_TOWN] = -1;
    }

    local average_category = num_towns > 0 ? (average_category_total.tofloat() / num_towns * 1000).tointeger() : 0;
    GSGoal.SetProgress(this.statistics[Statistics.AVERAGE_CATEGORY], GSText(GSText.STR_COMMA, average_category));
    GSGoal.SetProgress(this.statistics[Statistics.NUM_TOWNS], GSText(GSText.STR_NUM, num_towns));
    GSGoal.SetProgress(this.statistics[Statistics.NUM_NOT_GROWING_TOWNS], GSText(GSText.STR_NUM, num_not_growing_towns));
    this.UpdateTaxGoals();
}

function Company::UpdateTaxGoals()
{
    if (this.statistics == null) return;
    if (!GetTaxSetting("tax_enable") && this.tax_history.len() == 0) {
        for (local i = Statistics.TAX_PAID; i < Statistics.END; ++i) {
            if (this.statistics[i] == -1) continue;
            if (GSGoal.IsValidGoal(this.statistics[i])) GSGoal.Remove(this.statistics[i]);
            this.statistics[i] = -1;
        }
        return;
    }
    this.UpdateTaxStatistic(Statistics.TAX_PAID, GSText.STR_STATISTICS_TAX_PAID,
                            GSText(GSText.STR_CURRENCY, this.tax_paid));
    this.UpdateTaxStatistic(Statistics.TAX_PAID_LAST_MONTH, GSText.STR_STATISTICS_TAX_LAST_MONTH,
                            GSText(GSText.STR_CURRENCY, this.tax_last_month));
    this.UpdateTaxStatistic(Statistics.TAX_REBATE_LAST_MONTH, GSText.STR_STATISTICS_TAX_REBATE,
                            GSText(GSText.STR_CURRENCY, this.tax_rebate_last_month));
    this.UpdateTaxStatistic(Statistics.TAX_RAIL_ROAD_PAID, GSText.STR_STATISTICS_TAX_RAIL_ROAD_PAID,
                            GSText(GSText.STR_CURRENCY, this.tax_rail_road_paid));
    this.UpdateTaxStatistic(Statistics.TAX_DOCK_PAID, GSText.STR_STATISTICS_TAX_DOCK_PAID,
                            GSText(GSText.STR_CURRENCY, this.tax_dock_paid));
    this.UpdateTaxStatistic(Statistics.TAX_RAIL_ROAD_LAST_MONTH, GSText.STR_STATISTICS_TAX_RAIL_ROAD_LAST_MONTH,
                            GSText(GSText.STR_CURRENCY, this.tax_rail_road_last_month));
    this.UpdateTaxStatistic(Statistics.TAX_DOCK_LAST_MONTH, GSText.STR_STATISTICS_TAX_DOCK_LAST_MONTH,
                            GSText(GSText.STR_CURRENCY, this.tax_dock_last_month));
    if (this.tax_days > 0)
        this.UpdateTaxStatistic(Statistics.TAX_DAYS, GSText.STR_STATISTICS_TAX_DAYS,
                                GSText(GSText.STR_NUM, this.tax_days));
    this.UpdateTaxStatistic(Statistics.TAX_HISTORY, GSText.STR_STATISTICS_TAX_HISTORY,
                            GSText(GSText.STR_STATISTICS_TAX_HISTORY_OPEN));
    if (this.sp_tax_history != null && GSStoryPage.IsValidStoryPage(this.sp_tax_history))
        GSGoal.SetDestination(this.statistics[Statistics.TAX_HISTORY], GSGoal.GT_STORY_PAGE, this.sp_tax_history);
    this.UpdateTaxStatistic(Statistics.TAX_FUNDING, GSText.STR_STATISTICS_TAX_FUNDING,
                            GSText(GSText.STR_STATISTICS_TAX_FUNDING_OPEN));
    if (this.sp_tax_funding != null && GSStoryPage.IsValidStoryPage(this.sp_tax_funding))
        GSGoal.SetDestination(this.statistics[Statistics.TAX_FUNDING], GSGoal.GT_STORY_PAGE, this.sp_tax_funding);
}

function GetColorText(company_id)
{
    if (GSCompany.ResolveCompanyID(company_id) == GSCompany.COMPANY_INVALID)
        return GSText(GSText.STR_SILVER);

    local dummy = GSCompanyMode(company_id);
    local color = GSCompany.GetPrimaryLiveryColour(GSCompany.LS_DEFAULT);
    switch (color)
    {
        case GSCompany.COLOUR_DARK_BLUE:
            return GSText(GSText.STR_DARK_BLUE);
        case GSCompany.COLOUR_PALE_GREEN:
            return GSText(GSText.STR_PALE_GREEN);
        case GSCompany.COLOUR_PINK:
            return GSText(GSText.STR_PINK);
        case GSCompany.COLOUR_YELLOW:
            return GSText(GSText.STR_YELLOW);
        case GSCompany.COLOUR_RED:
            return GSText(GSText.STR_RED);
        case GSCompany.COLOUR_LIGHT_BLUE:
            return GSText(GSText.STR_LIGHT_BLUE);
        case GSCompany.COLOUR_GREEN:
            return GSText(GSText.STR_GREEN);
        case GSCompany.COLOUR_DARK_GREEN:
            return GSText(GSText.STR_DARK_GREEN);
        case GSCompany.COLOUR_BLUE:
            return GSText(GSText.STR_BLUE);
        case GSCompany.COLOUR_CREAM:
            return GSText(GSText.STR_CREAM);
        case GSCompany.COLOUR_MAUVE:
            return GSText(GSText.STR_MAUVE);
        case GSCompany.COLOUR_PURPLE:
            return GSText(GSText.STR_PURPLE);
        case GSCompany.COLOUR_ORANGE:
            return GSText(GSText.STR_ORANGE);
        case GSCompany.COLOUR_BROWN:
            return GSText(GSText.STR_BROWN);
        case GSCompany.COLOUR_GREY:
            return GSText(GSText.STR_GREY);
        case GSCompany.COLOUR_WHITE:
            return GSText(GSText.STR_WHITE);
        default:
            return GSText(GSText.STR_SILVER);
    }
}