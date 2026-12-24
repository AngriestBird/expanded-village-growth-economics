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

// Save keys are older than the ledger, so they keep their own names
TAX_SAVE_KEYS <- {
    founded_month = "founded_month",
    tax_days = "days",
    tax_paid = "paid",
    tax_last_month = "last_month",
    tax_rebate_last_month = "rebate_last_month",
    tax_rail_road_paid = "rail_road_paid",
    tax_dock_paid = "dock_paid",
    tax_rail_road_last_month = "rail_road_last_month",
    tax_dock_last_month = "dock_last_month"
};

/* A company's taxes: bills, credits, town funding and the state of its tax pages. */
class TaxLedger
{
    founded_month = null;       // first month of the introductory rate
    paid = 0;                   // cumulative infrastructure tax paid
    last_month = 0;             // infrastructure tax charged in the most recent month
    rebate_last_month = 0;      // infrastructure tax rebate in the most recent month
    rail_road_paid = 0;
    dock_paid = 0;
    rail_road_last_month = 0;
    dock_last_month = 0;
    history = null;             // last 36 bills, oldest first
    days = 0;                   // growth days that funding took off, since 1.4
    credit = 0;

    fund_weights = null;        // town id -> funding priority, when not 1
    seed_days = null;           // town id -> extra growth days waiting for a paid bill
    stalled = null;             // town id -> months stopped
    works = null;               // town id -> public works progress
    works_goal = -1;

    // Page state is not saved, because the Story Book is rebuilt after loading
    selected_town = -1;
    history_page = null;
    history_layout = null;
    history_offset = 0;
    history_previous_button = -1;
    history_next_button = -1;
    funding_page = null;
    funding_layout = null;
    funding_offset = 0;
    funding_town_offset = 0;
    funding_previous_button = -1;
    funding_next_button = -1;
    funding_previous_towns_button = -1;
    funding_next_towns_button = -1;

    constructor(company_data = null)
    {
        local date = GSDate.GetCurrentDate();
        this.founded_month = GSDate.GetYear(date) * 12 + GSDate.GetMonth(date);
        this.history = [];
        this.fund_weights = {};
        this.seed_days = {};
        this.stalled = {};
        this.works = {};
        if (company_data == null)
            return;

        foreach (key, field in TAX_SAVE_KEYS) {
            if (company_data.rawin(key)) this[field] = company_data[key];
        }
        if (company_data.rawin("tax_credit")) this.credit = company_data.tax_credit;
        foreach (name in ["fund_weights", "stalled", "seed_days", "works", "works_goal"]) {
            if (company_data.rawin(name)) this[name] = company_data[name];
        }
        this.history = LoadTaxHistory(company_data);
    }
}

/* Add the tax fields to a company's save table. */
function TaxLedger::Save(company_data)
{
    foreach (key, field in TAX_SAVE_KEYS)
        company_data[key] <- this[field];
    if (this.credit > 0) company_data.tax_credit <- this.credit;
    if (this.works_goal != -1) company_data.works_goal <- this.works_goal;
    foreach (name in ["fund_weights", "stalled", "seed_days", "works"]) {
        if (this[name].len() > 0) company_data[name] <- this[name];
    }
    company_data.tax_schema <- TAX_SCHEMA_VERSION;
    // By reference: the history is already packed, so Save walks nothing
    company_data.tax_history <- this.history;
}

function TaxLedger::RecordHistory(year, month, rail_road, docks, rebate, percent = 100)
{
    this.history.append({
        year = year,
        month = month,
        rail_road = rail_road,
        docks = docks,
        rebate = rebate,
        total = rail_road + docks
    });

    if (percent < 100) this.history.top().percent <- percent;
    if (this.history.len() > 36)
        this.history.remove(0);
}

/* Attach this month's funding rows ({ town_id, portion, days, applied }, the
 * SplitTaxFunding rows plus the days each town took off its growth sample) to
 * the history entry ChargeTaxes just recorded.
 */
function TaxLedger::RecordFunding(year, month, rows)
{
    if (this.history.len() == 0)
        return false;

    // ChargeTaxes only appends a history entry for companies that were
    // processed this month, so a mismatched tail means this call is stale
    local entry = this.history[this.history.len() - 1];
    if (entry.year != year || entry.month != month || rows.len() == 0 || entry.rawin("funding"))
        return false;
    entry.funding <- PackTaxFunding(rows);
    if (entry.funding.rawin("applied")) {
        foreach (days in entry.funding.applied) this.days += days;
    }
    return true;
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
 * converted once here; this runs in the TaxLedger constructor, not under the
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
