/*
 * Infrastructure tax. Each month, companies pay a tax scaled by their rail,
 * road and canal network plus their dock and airport stations, with a bonus for
 * each large town they actively serve. Better town ratings reduce taxes. The
 * money is a sink and there is no solvency check, so companies may go into debt.
 *
 * The two buckets are stored under the historic tax_rail_road_* and tax_dock_*
 * names so that savegames from 1.2.0 keep loading.
 */

// Age one is the first billing boundary after the company was founded.
function IntroductoryTaxPercent(age, months)
{
    if (months <= 0 || age >= 2 * months) return 100;
    if (age <= months) return 0;
    return (age - months) * 100 / months;
}

// The second bracket adds 25%, and the rest adds another 25%.
function RailRoadCharge(pieces, rate, allowance, bracket)
{
    local free = pieces < allowance ? pieces : allowance;
    local paid = pieces - free;
    local extra = 0;
    if (bracket > 0 && paid > bracket) {
        local premium = paid - bracket;
        if (paid > 2 * bracket) premium += paid - 2 * bracket;
        extra = premium * rate / 4;
    }
    return { amount = paid * rate + extra, free = free, extra = extra };
}

// Big towns can at most triple the bill, so serving many of them stays worthwhile
const MAX_BIG_TOWN_SURCHARGE = 2.0;

/* Split a month's tax between the network and station buckets. Kept free of GS
 * API calls so tests/ can exercise the arithmetic without a running game.
 */
function CalculateTaxBill(network_base, station_base, difficulty, big_town_bonus,
                          num_big_towns, rating_multiplier, rebate_rate, growth_points, percent = 100,
                          neglect = 0, credit = 0)
{
    local bill = { network = 0, stations = 0, rebate = 0, credit = 0, total = 0 };

    local taxable = network_base + station_base;
    if (taxable <= 0)
        return bill;

    local surcharge = big_town_bonus * num_big_towns;
    if (surcharge > MAX_BIG_TOWN_SURCHARGE)
        surcharge = MAX_BIG_TOWN_SURCHARGE;
    local multiplier = 1.0 + surcharge + neglect / 100.0;
    local gross = (taxable * difficulty * multiplier * rating_multiplier).tointeger();
    if (percent < 100)
        gross = gross * percent / 100;
    if (gross <= 0)
        return bill;

    local rebate = (rebate_rate * difficulty * growth_points).tointeger();
    if (rebate < 0)
        rebate = 0;
    else if (rebate > gross)
        rebate = gross;

    bill.credit = credit < gross - rebate ? credit : gross - rebate;
    local relief = rebate + bill.credit;
    local network_gross = (gross * network_base.tofloat() / taxable).tointeger();
    local station_gross = gross - network_gross;
    local network_rebate = (relief * network_gross.tofloat() / gross).tointeger();
    local station_rebate = relief - network_rebate;

    bill.network = network_gross - network_rebate;
    bill.stations = station_gross - station_rebate;
    bill.rebate = rebate;
    bill.total = bill.network + bill.stations;

    return bill;
}

enum TaxSplit
{
    EQUAL,       // every funded town gets the same share
    POPULATION,  // shares follow population, so big towns get more
    UNDERDOG     // shares follow inverse population, so small towns get more
}

/* Split a company's net tax between the towns it funds. Each entry names a
 * town, its population and whether the growth limiter has stopped it. Stopped
 * towns get nothing and their share moves to the others, so no funding is
 * spent on a town that cannot grow. mode picks the weights (see TaxSplit).
 * Portions are whole currency units that add up to the tax; the odd units go
 * to the heaviest town. Each portion buys growth days at boost_per_1000 per
 * 1000 of tax. Returns rows of { town_id, portion, days }. Kept free of GS
 * API calls so tests/ can exercise the arithmetic without a running game.
 */
function SplitTaxFunding(total_tax, towns, boost_per_1000, mode, priorities = null)
{
    local rows = [];
    if (total_tax <= 0 || boost_per_1000 <= 0)
        return rows;

    local weights = [];
    local total_weight = 0.0;
    local heaviest = -1;
    foreach (town in towns) {
        if (town.stopped)
            continue;
        local priority = priorities != null && priorities.rawin(town.id) ? priorities[town.id] : 1;
        if (priority == 0) continue;
        local population = town.population > 0 ? town.population : 1;
        local weight = 1.0;
        if (mode == TaxSplit.POPULATION)
            weight = population.tofloat();
        else if (mode == TaxSplit.UNDERDOG)
            weight = 1.0 / population;
        weight *= priority;
        weights.append({ town_id = town.id, weight = weight });
        total_weight += weight;
        if (heaviest < 0 || weight > weights[heaviest].weight)
            heaviest = weights.len() - 1;
    }
    if (weights.len() == 0)
        return rows;

    local assigned = 0;
    foreach (entry in weights) {
        local portion = (total_tax * entry.weight / total_weight).tointeger();
        assigned += portion;
        rows.append({ town_id = entry.town_id, portion = portion, days = 0 });
    }
    rows[heaviest].portion += total_tax - assigned;
    foreach (row in rows)
        row.days = (row.portion / 1000.0 * boost_per_1000).tointeger();

    return rows;
}

/* Describe the growth-managed towns for SplitTaxFunding. */
function TownFundingEntries(towns)
{
    local entries = [];
    foreach (town in towns)
        entries.append({ id = town.id, population = GSTown.GetPopulation(town.id), stopped = !town.allowGrowth });
    return entries;
}

/* Apply a tax-funded boost to a town growth rate. The boost shaves days off
 * the rate but can at most halve it, so taxes accelerate growth instead of
 * buying it outright. The rate never drops below 1 day unless 0 day growth
 * is allowed, in which case it floors at 0. Kept free of GS API calls so
 * tests/ can exercise the arithmetic without a running game.
 */
function ApplyGrowthFunding(base_rate, funding, allow_0_days_growth)
{
    if (funding < 0)
        funding = 0;
    if (funding > base_rate / 2)
        funding = base_rate / 2;

    local rate = base_rate - funding;
    if (rate < 0)
        rate = 0;
    if (rate < 1 && !allow_0_days_growth)
        rate = 1;

    return rate;
}

// OpenTTD supplies defaults for omitted settings but returns -1 for unknown names.
function GetTaxSetting(name, fallback = 0)
{
    local value = GSController.GetSetting(name);
    return value < 0 ? fallback : value;
}

/* Combine the per-town rating multipliers into one for the bill. Each town
 * weighs in by population, so a few well-rated villages cannot hide a poorly
 * rated city. Towns without population count as one resident so they still
 * take part. No towns leaves the bill undiscounted. Kept free of GS API calls
 * so tests/ can exercise the arithmetic without a running game.
 */
function CalculateRatingMultiplier(towns)
{
    local weighted = 0.0;
    local total_weight = 0.0;
    foreach (town in towns) {
        local weight = town.weight > 0 ? town.weight : 1;
        weighted += town.multiplier * weight;
        total_weight += weight;
    }

    return total_weight > 0 ? weighted / total_weight : 1.0;
}

function GetTownTaxMultiplier(town_id, company_id, rating_discount)
{
    local rating_class = GSTown.GetRating(town_id, company_id);
    if (rating_class == GSTown.TOWN_RATING_NONE || rating_class == GSTown.TOWN_RATING_INVALID)
        return 1.0;

    local rating = GSTown.GetDetailedRating(town_id, company_id);
    if (rating < 0)
        rating = 0;
    else if (rating > 1000)
        rating = 1000;

    local multiplier = 1.0 - (rating.tofloat() / 1000.0) * rating_discount;
    if (multiplier < 0.0)
        multiplier = 0.0;

    return multiplier;
}

// Keep the original payer until the town picks its next contributor.
function AllocateTaxFunding(companies, towns_by_contributor, days)
{
    local rows = {};
    local boost = GetTaxSetting("tax_growth_boost");
    if (boost == 0) return rows;
    local mode = GetTaxSetting("tax_split_mode");
    local directed = GetTaxSetting("tax_priorities");
    foreach (company in companies) {
        if (company.tax.last_month <= 0 || !towns_by_contributor.rawin(company.id)) continue;
        local entries = TownFundingEntries(towns_by_contributor[company.id]);
        local split = SplitTaxFunding(company.tax.last_month, entries, boost, mode,
                                    directed ? company.tax.fund_weights : null);
        if (split.len() == 0) continue;
        rows[company.id] <- split;
        local by_town = {};
        foreach (row in split) {
            if (row.portion > 0 && company.tax.seed_days.rawin(row.town_id)) {
                row.days += company.tax.seed_days[row.town_id];
                delete company.tax.seed_days[row.town_id];
            }
            if (row.days > 0) by_town[row.town_id] <- row.days;
        }
        days[company.id] <- by_town;
    }
    return rows;
}

// Rebuild from the current payer's stopped towns. Recovery or handoff breaks the streak.
function UpdateStalls(company, towns, rate)
{
    local stalled = {};
    local surcharge = 0;
    foreach (town in towns) {
        if (!town.is_monitored || town.allowGrowth) continue;
        local months = company.tax.stalled.rawin(town.id) ? company.tax.stalled[town.id] + 1 : 1;
        stalled[town.id] <- months;
        if (months > 3) surcharge += rate;
    }
    company.tax.stalled = stalled;
    return surcharge > 100 ? 100 : surcharge;
}

/* Run a new month's taxes: charge, then split the bills between towns. Fills
 * days with the growth days per company and town, and returns the funding rows.
 */
function SettleMonthlyTaxes(companies, towns_by_contributor, date, days)
{
    ChargeTaxes(companies, towns_by_contributor, date);
    // Growth points earn one rebate, so they only reset once every bill is settled
    foreach (company in companies)
        company.points_this_month = 0;
    return AllocateTaxFunding(companies, towns_by_contributor, days);
}

function ChargeTaxes(companies, towns_by_contributor, date)
{
    local enabled = GetTaxSetting("tax_enable");
    local neglect_rate = enabled ? GetTaxSetting("tax_neglect_surcharge") : 0;
    // Clear the previous month's figure first so companies not charged this month show 0
    foreach (company in companies) {
        company.tax.last_month = 0;
        company.tax.rebate_last_month = 0;
        company.tax.rail_road_last_month = 0;
        company.tax.dock_last_month = 0;
        if (neglect_rate == 0 && company.tax.stalled.len() > 0) company.tax.stalled = {};
    }

    if (!enabled)
        return;

    local tax_rate = GetTaxSetting("tax_rate");
    local dock_tax_rate = GetTaxSetting("tax_dock_rate");
    local airport_tax_rate = GetTaxSetting("tax_airport_rate");
    local canal_tax_rate = GetTaxSetting("tax_canal_rate");
    local has_rates = tax_rate > 0 || dock_tax_rate > 0 || airport_tax_rate > 0 || canal_tax_rate > 0;
    if (!has_rates && !neglect_rate) return;
    local free_pieces = GetTaxSetting("tax_free_pieces_per_town");
    local bracket = GetTaxSetting("tax_bracket_size");

    // Reuse the same difficulty knob as cargo requirements
    local difficulty = GetTaxSetting("goal_scale_factor", 100) / 100.0;
    local big_town_bonus = GetTaxSetting("tax_big_town_bonus") / 100.0;
    local rating_discount = GetTaxSetting("tax_rating_discount") / 100.0;
    local rebate_rate = GetTaxSetting("tax_growth_rebate");
    local year = GSDate.GetYear(date);
    local month = GSDate.GetMonth(date);
    local holiday = GetTaxSetting("tax_holiday_months");
    local news = GetTaxSetting("tax_news");

    foreach (company in companies) {
        if (GSCompany.ResolveCompanyID(company.id) == GSCompany.COMPANY_INVALID)
            continue;

        local neglect = 0;
        if (neglect_rate > 0) {
            local towns = towns_by_contributor.rawin(company.id) ? towns_by_contributor[company.id] : [];
            neglect = UpdateStalls(company, towns, neglect_rate);
        }
        if (!has_rates) continue;
        local age = year * 12 + month - company.tax.founded_month;
        local percent = IntroductoryTaxPercent(age, holiday);
        if (percent == 0) {
            company.tax.RecordHistory(year, month, 0, 0, 0, 0);
            continue;
        }

        // Whole-map network pieces and the terminal stations the company owns
        local infra = GSInfrastructure.GetInfrastructurePieceCount(company.id, GSInfrastructure.INFRASTRUCTURE_RAIL)
                    + GSInfrastructure.GetInfrastructurePieceCount(company.id, GSInfrastructure.INFRASTRUCTURE_ROAD);
        local canals = GSInfrastructure.GetInfrastructurePieceCount(company.id, GSInfrastructure.INFRASTRUCTURE_CANAL);
        local docks = 0;
        local airports = 0;
        {
            local dummy = GSCompanyMode(company.id);
            docks = GSStationList(GSStation.STATION_DOCK).Count();
            airports = GSStationList(GSStation.STATION_AIRPORT).Count();
        }
        local holiday_ended = holiday > 0 && age == holiday + 1;
        if (infra <= 0 && canals <= 0 && docks <= 0 && airports <= 0 && !(news && holiday_ended)) {
            company.tax.RecordHistory(year, month, 0, 0, 0, percent);
            continue;
        }

        // Bonus for each large town the company actively serves (monitored, above the raw-food threshold),
        // and the population-weighted rating discount across those towns
        local num_big_towns = 0;
        local rated_towns = [];
        local tile = GSCompany.GetCompanyHQ(company.id);
        if (towns_by_contributor.rawin(company.id)) {
            foreach (town in towns_by_contributor[company.id]) {
                if (!town.is_monitored)
                    continue;
                local population = GSTown.GetPopulation(town.id);
                if (population > 500)
                    ++num_big_towns;
                rated_towns.append({
                    multiplier = GetTownTaxMultiplier(town.id, company.id, rating_discount),
                    weight = population
                });
                if (!GSMap.IsValidTile(tile))
                    tile = GSTown.GetLocation(town.id);
            }
        }
        local rating_multiplier = CalculateRatingMultiplier(rated_towns);

        local rail = RailRoadCharge(infra, tax_rate, rated_towns.len() * free_pieces, bracket);
        local network_base = rail.amount + canal_tax_rate * canals;
        local station_base = dock_tax_rate * docks + airport_tax_rate * airports;
        local bill = CalculateTaxBill(network_base, station_base, difficulty, big_town_bonus,
                                      num_big_towns, rating_multiplier, rebate_rate,
                                      company.points_this_month, percent, neglect, company.tax.credit);
        if (bill.total > 0 && !GSCompany.ChangeBankBalance(company.id, -bill.total, GSCompany.EXPENSES_OTHER, tile))
            continue;

        company.tax.credit -= bill.credit;
        company.tax.rebate_last_month = bill.rebate;
        company.tax.rail_road_last_month = bill.network;
        company.tax.dock_last_month = bill.stations;
        company.tax.last_month = bill.total;
        company.tax.RecordHistory(year, month, bill.network, bill.stations, bill.rebate, percent);
        local entry = company.tax.history.top();
        if (rail.free || rail.extra || neglect)
            entry.adjustments <- [rail.free, rail.extra, neglect];
        if (bill.credit > 0) entry.credit <- bill.credit;
        if (news && holiday_ended)
            GSNews.Create(GSNews.NT_ECONOMY, GSText(GSText.STR_NEWS_TAX_RESUMES, percent, bill.total),
                          company.id, GSNews.NR_NONE, 0);
        else if (news && bill.total > 0 && company.tax.paid == 0)
            GSNews.Create(GSNews.NT_ECONOMY, GSText(GSText.STR_NEWS_TAX_FIRST, bill.total),
                          company.id, GSNews.NR_NONE, 0);
        if (bill.total <= 0)
            continue;

        company.tax.rail_road_paid += bill.network;
        company.tax.dock_paid += bill.stations;
        company.tax.paid += bill.total;

        Log.Info(GSCompany.GetName(company.id) + " paid " + bill.total + " infrastructure tax (network: "
                 + bill.network + ", stations: " + bill.stations + ", pieces: " + infra + ", canals: "
                 + canals + ", dock stations: " + docks + ", airports: " + airports + ", big towns: "
                 + num_big_towns + ", rating: x" + rating_multiplier + ", rebate: " + bill.rebate + ")",
                 Log.LVL_DEBUG);
    }
}
