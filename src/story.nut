class StoryEditor
{
    supply_impacting_part = null;
    eternal_love = null;
    limit_min_transport = null;
    limiter_delay = null;
    tax_enable = null;

    constructor() {
        this.supply_impacting_part = GSController.GetSetting("supply_impacting_part");
        this.eternal_love = GSController.GetSetting("eternal_love");
        this.limit_min_transport = GSController.GetSetting("limit_min_transport");
        this.limiter_delay = GSController.GetSetting("limiter_delay");
        this.tax_enable = GetTaxSetting("tax_enable");
    }
}

/* Checks if any parameters were changed and modifies the story page to reflect the change */
function StoryEditor::CheckParameters(companies)
{
    local supply_impacting_part = GSController.GetSetting("supply_impacting_part");
    local eternal_love = GSController.GetSetting("eternal_love");
    local limit_min_transport = GSController.GetSetting("limit_min_transport");
    local limiter_delay = GSController.GetSetting("limiter_delay");
    local tax_enable = GetTaxSetting("tax_enable");

    if (this.supply_impacting_part == supply_impacting_part
            && this.eternal_love == eternal_love
            && this.limit_min_transport == limit_min_transport
            && this.limiter_delay == limiter_delay
            && this.tax_enable == tax_enable)
        return;

    local tax_changed = this.tax_enable != tax_enable;
    this.supply_impacting_part = supply_impacting_part;
    this.eternal_love = eternal_love;
    this.limit_min_transport = limit_min_transport;
    this.limiter_delay = limiter_delay;
    this.tax_enable = tax_enable;

    foreach (company in companies) {
        local sp_welcome_elements = GSStoryPageElementList(company.sp_welcome);
        foreach (element, _ in sp_welcome_elements) {
            GSStoryPage.RemoveElement(element);
        }

        this.WelcomePage(company.sp_welcome);
        if (tax_changed) this.SyncTaxPages(company);
    }
}

/* Create a page showing information about this GS */
function StoryEditor::WelcomePage(sp_welcome)
{    
    GSStoryPage.NewElement(sp_welcome, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_WELCOME_DESC));
    
    if (GSText.STR_SB_CUSTOM_END - GSText.STR_SB_CUSTOM_TITLE > 1) {
        GSStoryPage.NewElement(sp_welcome, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_CUSTOM_WELCOME, GSText(GSText.STR_SB_CUSTOM_TITLE)));
    }
    
    GSStoryPage.NewElement(sp_welcome, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_WELCOME_CARGO, GSText(GSText.STR_ECONOMY_NONE + ::Economy), ::CargoCatNum, this.supply_impacting_part));
    GSStoryPage.NewElement(sp_welcome, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_WELCOME_STATISTICS));

    if (this.limit_min_transport > 0) {
        local limiter_cargos = 0;
        foreach (cargo in ::CargoLimiter) {
            limiter_cargos = limiter_cargos | 1 << cargo;
        }

        local limiter_delay_text = this.limiter_delay > 0 ? GSText(GSText.STR_SB_WELCOME_LIMIT_GROWTH_DELAY, this.limiter_delay) : GSText(GSText.STR_STRING, GSText(GSText.STR_EMPTY));
        GSStoryPage.NewElement(sp_welcome, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_WELCOME_LIMIT_GROWTH, limiter_cargos, this.limit_min_transport, limiter_delay_text));
    }

    if (this.eternal_love > 0) {
        GSStoryPage.NewElement(sp_welcome, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_WELCOME_ETERNAL_LOVE, GSText(GSText.STR_ETERNAL_LOVE_OUTSTANDING + this.eternal_love - 1)));
    }

    if (this.tax_enable) {
        GSStoryPage.NewElement(sp_welcome, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_WELCOME_TAX));
    }

    GSStoryPage.NewElement(sp_welcome, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_WELCOME_END));
}

function StoryEditor::SyncTaxPages(company)
{
    if (this.tax_enable || company.tax_history.len() > 0) {
        if (company.sp_tax_history == null || !GSStoryPage.IsValidStoryPage(company.sp_tax_history)) {
            company.sp_tax_history = this.NewStoryPage(company.id, GSText(GSText.STR_SB_TAX_HISTORY_TITLE));
            company.history_layout = null;
            this.UpdateTaxHistoryPage(company);
        }
        if (company.sp_tax_funding == null || !GSStoryPage.IsValidStoryPage(company.sp_tax_funding)) {
            company.sp_tax_funding = this.NewStoryPage(company.id, GSText(GSText.STR_SB_TAX_FUNDING_TITLE));
            company.funding_layout = null;
        }
        this.UpdateTaxFundingPage(company);
    } else {
        foreach (page in [company.sp_tax_history, company.sp_tax_funding]) {
            if (page != null && GSStoryPage.IsValidStoryPage(page)) GSStoryPage.Remove(page);
        }
        company.sp_tax_history = null;
        company.sp_tax_funding = null;
    }
    company.UpdateTaxGoals();
}

function TaxMonth(entry)
{
    // DATE_SHORT uses calendar days, not the 360-day wallclock economy year.
    if (::SettingsTable.wallclock_timekeeping == 1)
        return GSText(GSText.STR_SB_TAX_PERIOD, entry.year + (entry.month < 10 ? "/0" : "/") + entry.month);
    return GSText(GSText.STR_SB_TAX_DATE, GSDate.GetDate(entry.year, entry.month, 1));
}

function TaxGraph(entry, maximum, date)
{
    local position = maximum > 0 ? (entry.total.tofloat() * 20 / maximum + 0.5).tointeger() : 0;
    local line = "";
    for (local j = 0; j <= 20; ++j)
        line += j == position ? "#" : ".";
    if (!entry.rawin("percent")) return GSText(GSText.STR_SB_TAX_HISTORY_LINE, date, line);
    if (entry.percent == 0) return GSText(GSText.STR_SB_TAX_HOLIDAY, date, line);
    return GSText(GSText.STR_SB_TAX_RAMP, date, line, entry.percent);
}

// The live credit balance and funding picker can change without a new bill.
function DrawTaxPage(page, layout, texts, labels, entry, start, maximum, detail = null)
{
    local reuse = layout != null && layout.page == page && layout.rows.len() == texts.len()
                  && layout.buttons.len() == labels.len();
    if (reuse) {
        foreach (id in layout.rows) {
            if (!GSStoryPage.IsValidStoryPageElement(id)) reuse = false;
        }
        foreach (i, id in layout.buttons) {
            if (labels[i] == null ? id != -1 : id == -1 || !GSStoryPage.IsValidStoryPageElement(id))
                reuse = false;
        }
    }
    if (reuse) {
        local same_view = layout.entry == entry && layout.start == start && layout.maximum == maximum;
        if (same_view && layout.detail == detail) return layout;
        // Changing a weight only changes the last line, not the historical split.
        local first = same_view && labels.top() == GSText.STR_SB_TAX_PICK ? texts.len() - 1 : 0;
        for (local i = first; i < texts.len(); ++i) {
            if (!GSStoryPage.UpdateElement(layout.rows[i], 0, texts[i])) {
                reuse = false;
                break;
            }
        }
    }
    if (!reuse) {
        local elements = GSStoryPageElementList(page);
        foreach (id, _ in elements) GSStoryPage.RemoveElement(id);
        layout = { page = page, rows = [], buttons = array(labels.len(), -1) };
        foreach (text in texts)
            layout.rows.append(GSStoryPage.NewElement(page, GSStoryPage.SPET_TEXT, 0, text));
        foreach (i, label in labels) {
            if (label == null) continue;
            if (label == GSText.STR_SB_TAX_PICK) {
                layout.buttons[i] = GSStoryPage.NewElement(page, GSStoryPage.SPET_BUTTON_TILE,
                    GSStoryPage.MakeTileButtonReference(GSStoryPage.SPBC_ORANGE, GSStoryPage.SPBF_NONE,
                                                        GSStoryPage.SPBC_QUERY), GSText(label));
                continue;
            }
            local side = i % 2 == 0 ? GSStoryPage.SPBF_FLOAT_LEFT : GSStoryPage.SPBF_FLOAT_RIGHT;
            layout.buttons[i] = GSStoryPage.NewElement(page, GSStoryPage.SPET_BUTTON_PUSH,
                GSStoryPage.MakePushButtonReference(GSStoryPage.SPBC_ORANGE, side), GSText(label));
        }
    }
    layout.entry <- entry;
    layout.start <- start;
    layout.maximum <- maximum;
    layout.detail <- detail;
    return layout;
}

function StoryEditor::UpdateTaxHistoryPage(company)
{
    if (company.sp_tax_history == null || !GSStoryPage.IsValidStoryPage(company.sp_tax_history))
        return;

    local history = company.tax_history;
    local end = history.len() - company.tax_history_offset;
    if (end < 1) {
        company.tax_history_offset = 0;
        end = history.len();
    }
    local start = end > 12 ? end - 12 : 0;
    local maximum = 0;
    for (local i = start; i < end; ++i) {
        if (history[i].total > maximum)
            maximum = history[i].total;
    }

    local texts = [end == 0 ? GSText(GSText.STR_SB_TAX_HISTORY_EMPTY)
                            : GSText(GSText.STR_SB_TAX_HISTORY_SUMMARY, end - start)];
    if (company.tax_credit > 0) texts.append(GSText(GSText.STR_SB_TAX_BALANCE, company.tax_credit));
    for (local i = end - 1; i >= start; --i) {
        local entry = history[i];
        local date = TaxMonth(entry);
        texts.append(GSText(GSText.STR_SB_TAX_HISTORY_ROW, date,
                            entry.rail_road, entry.docks, entry.rebate, entry.total));
        if (entry.rawin("adjustments")) {
            local amounts = entry.adjustments;
            texts.append(GSText(GSText.STR_SB_TAX_ADJUSTMENTS, amounts[0], amounts[1], amounts[2]));
        }
        if (entry.rawin("credit")) texts.append(GSText(GSText.STR_SB_TAX_CREDIT, entry.credit));
        texts.append(TaxGraph(entry, maximum, date));
    }
    local labels = [start > 0 ? GSText.STR_SB_TAX_HISTORY_OLDER : null,
                    company.tax_history_offset > 0 ? GSText.STR_SB_TAX_HISTORY_NEWER : null];
    company.history_layout = DrawTaxPage(company.sp_tax_history, company.history_layout, texts, labels,
                                         end > 0 ? history[end - 1] : null, start, maximum, company.tax_credit);
    company.tax_history_previous_button = company.history_layout.buttons[0];
    company.tax_history_next_button = company.history_layout.buttons[1];
}

function StoryEditor::UpdateTaxFundingPage(company)
{
    if (company.sp_tax_funding == null || !GSStoryPage.IsValidStoryPage(company.sp_tax_funding))
        return;

    local funded = [];
    local maximum = 0;
    foreach (entry in company.tax_history) {
        if (!entry.rawin("funding") || entry.funding.towns.len() == 0)
            continue;
        funded.append(entry);
        if (entry.total > maximum)
            maximum = entry.total;
    }
    if (company.tax_funding_offset < 0 || company.tax_funding_offset >= funded.len())
        company.tax_funding_offset = 0;
    local entry = funded.len() == 0 ? null : funded[funded.len() - 1 - company.tax_funding_offset];
    local count = entry == null ? 0 : entry.funding.towns.len();
    if (company.tax_funding_town_offset < 0 || company.tax_funding_town_offset >= count)
        company.tax_funding_town_offset = 0;
    local start = company.tax_funding_town_offset;
    local end = start + 20;
    if (end > count)
        end = count;

    local texts = [];
    if (entry == null) {
        texts.append(GSText(GSText.STR_SB_TAX_FUNDING_EMPTY));
    } else {
        local date = TaxMonth(entry);
        texts.append(GSText(GSText.STR_SB_TAX_FUNDING_MONTH, date, entry.total, count));
        texts.append(TaxGraph(entry, maximum, date));
    }
    local funding = entry == null ? null : entry.funding;
    local has_applied = funding != null && funding.rawin("applied");
    for (local i = start; i < end; ++i) {
        local portion = funding.portions[i];
        local percent = entry.total > 0
                        ? (portion.tofloat() * 100 / entry.total + 0.5).tointeger() : 0;
        // Months recorded before the applied days were tracked keep the shorter line
        local text = has_applied
            ? GSText(GSText.STR_SB_TAX_FUNDING_TOWN_APPLIED, funding.towns[i], percent,
                     portion, funding.days[i], funding.applied[i])
            : GSText(GSText.STR_SB_TAX_FUNDING_TOWN, funding.towns[i], percent, portion, funding.days[i]);
        texts.append(text);
    }
    local labels = [company.tax_funding_offset + 1 < funded.len() ? GSText.STR_SB_TAX_HISTORY_OLDER : null,
                    company.tax_funding_offset > 0 ? GSText.STR_SB_TAX_HISTORY_NEWER : null,
                    start > 0 ? GSText.STR_SB_TAX_FUNDING_PREVIOUS_TOWNS : null,
                    end < count ? GSText.STR_SB_TAX_FUNDING_MORE_TOWNS : null];
    local detail = null;
    if (this.tax_enable && GetTaxSetting("tax_priorities")) {
        labels.append(GSText.STR_SB_TAX_PICK);
        local town = company.selected_town;
        if (town == -2) {
            texts.append(GSText(GSText.STR_SB_TAX_PICK_ERROR));
            detail = -2;
        } else if (town >= 0 && GSTown.IsValidTown(town)) {
            local weight = company.fund_weights.rawin(town) ? company.fund_weights[town] : 1;
            texts.append(GSText(GSText.STR_SB_TAX_WEIGHT, town, weight));
            detail = town * 4 + weight;
        }
    }
    company.funding_layout = DrawTaxPage(company.sp_tax_funding, company.funding_layout, texts, labels,
                                         entry, start, maximum, detail);
    company.tax_funding_previous_button = company.funding_layout.buttons[0];
    company.tax_funding_next_button = company.funding_layout.buttons[1];
    company.tax_funding_previous_towns_button = company.funding_layout.buttons[2];
    company.tax_funding_next_towns_button = company.funding_layout.buttons[3];
}

function StoryEditor::HandleFundingPick(companies, towns, event)
{
    if (!GetTaxSetting("tax_enable") || !GetTaxSetting("tax_priorities") || !GSMap.IsValidTile(event.GetTile())) return;
    foreach (company in companies) {
        if (company.id != event.GetCompanyID() || company.sp_tax_funding != event.GetStoryPageID()) continue;
        local layout = company.funding_layout;
        if (layout == null || layout.buttons.len() != 5 || layout.buttons[4] != event.GetElementID()
                || !GSStoryPage.IsValidStoryPageElement(event.GetElementID())) return;
        local id = GSTile.GetClosestTown(event.GetTile());
        company.selected_town = -2;
        foreach (town in towns) {
            if (town.id != id || !town.is_monitored || town.contributor != company.id) continue;
            if (!company.fund_weights.rawin(id)) company.fund_weights[id] <- 3;
            else if (company.fund_weights[id] == 3) company.fund_weights[id] = 0;
            else delete company.fund_weights[id];
            company.selected_town = id;
            break;
        }
        this.UpdateTaxFundingPage(company);
        return;
    }
}

function StoryEditor::HandleTaxButton(companies, event)
{
    event = GSEventStoryPageButtonClick.Convert(event);
    foreach (company in companies) {
        if (company.id != event.GetCompanyID())
            continue;

        if (company.sp_tax_funding == event.GetStoryPageID()) {
            local element = event.GetElementID();
            if (element == company.tax_funding_previous_towns_button)
                company.tax_funding_town_offset -= 20;
            else if (element == company.tax_funding_next_towns_button)
                company.tax_funding_town_offset += 20;
            else {
                if (element == company.tax_funding_previous_button)
                    ++company.tax_funding_offset;
                else if (element == company.tax_funding_next_button)
                    --company.tax_funding_offset;
                else
                    return;
                company.tax_funding_town_offset = 0;
            }
            this.UpdateTaxFundingPage(company);
            return;
        }
        if (company.sp_tax_history != event.GetStoryPageID())
            continue;

        if (event.GetElementID() == company.tax_history_previous_button)
            company.tax_history_offset += 12;
        else if (event.GetElementID() == company.tax_history_next_button)
            company.tax_history_offset -= 12;
        else
            return;

        this.UpdateTaxHistoryPage(company);
        return;
    }
}

/* Create a page showing informations about cargo categories. */
function StoryEditor::CargoInfoPage(sp_cargo)
{
    // Creation of the page
    local rand_type = 0; // 0 = NONE, 1 = FIXED, 2 = RANGE
    local rand_1, rand_2;

    switch (::SettingsTable.randomization) {
        case Randomization.FIXED_1:
        case Randomization.FIXED_2:
        case Randomization.FIXED_3:
            rand_1 = ::SettingsTable.randomization - Randomization.FIXED_1 + 1;
            rand_type = 1;
            break;
        case Randomization.FIXED_5:
            rand_1 = 5;
            rand_type = 1;
            break;
        case Randomization.FIXED_7:
            rand_1 = 7;
            rand_type = 1;
            break;

        case Randomization.RANGE_1_2:
            rand_1 = 1;
            rand_2 = 2;
            rand_type = 2;
            break;
        case Randomization.RANGE_1_3:
            rand_1 = 1;
            rand_2 = 3;
            rand_type = 2;
            break;
        case Randomization.RANGE_2_3:
            rand_1 = 2;
            rand_2 = 3;
            rand_type = 2;
            break;
        case Randomization.RANGE_3_5:
            rand_1 = 3;
            rand_2 = 5;
            rand_type = 2;
            break;
        case Randomization.RANGE_3_7:
            rand_1 = 3;
            rand_2 = 7;
            rand_type = 2;
            break;
    }

    switch (rand_type) {
        case 1: // FIXED
            GSStoryPage.NewElement(sp_cargo, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_EXPLAIN_2, GSText(GSText.STR_SB_EXPLAIN_RANDOM_0, rand_1, GSText(GSText.STR_EMPTY))));
            break;
        case 2: // RANGE
            GSStoryPage.NewElement(sp_cargo, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_EXPLAIN_2, GSText(GSText.STR_SB_EXPLAIN_RANDOM_2, rand_1, rand_2)));
            break;
        default:
            GSStoryPage.NewElement(sp_cargo, GSStoryPage.SPET_TEXT, 0, GSText(GSText.STR_SB_EXPLAIN_1));
    }

    // Adding elements per categories
    for (local i = 0; i < ::CargoCatNum; i++) {
        local bit_sum = 0;
        if (::SettingsTable.randomization != Randomization.INDUSTRY_DESC
         && ::SettingsTable.randomization != Randomization.INDUSTRY_ASC) {
            for (local j = 0; j < ::CargoCat[i].len(); j++) {
                bit_sum += 1 << ::CargoCat[i][j];
            }
        }

        GSStoryPage.NewElement(sp_cargo, GSStoryPage.SPET_TEXT, 0,
                       GSText(GSText["STR_SB_CARGOCAT_"+i],
                         GSText(GSText.STR_SB_CARGOCAT_CAT), i+1,
                         GSText(GSText["STR_CARGOCAT_LABEL_"+::CargoCatList[i]]),
                         GSText(GSText.STR_SB_CARGOCAT_POP), ::CargoMinPopDemand[i],
                         GSText(GSText.STR_SB_CARGOCAT_DECAY), (::CargoDecay[i]*100).tointeger(),
                         GSText(GSText.STR_SB_CARGOCAT_CARGOT), bit_sum));
    }
}

/* Create a page showing custom information like server rules. */
function StoryEditor::CustomPage(sp_custom)
{
    for (local i = GSText.STR_SB_CUSTOM_TITLE + 1; i < GSText.STR_SB_CUSTOM_END; i++) {
        GSStoryPage.NewElement(sp_custom, GSStoryPage.SPET_TEXT, 0, GSText(i));
    }
}

/* Create the StoryBook if it still doesn't exist. This function is
 * called only when (re)initializing all data, because the existing
 * storybook is stored by OTTD.
 */
function StoryEditor::CreateStoryBook(companies, num_towns, init_error)
{
    // Remove any eventual previous existent storypage, for every company and global
    for (local c = GSCompany.COMPANY_FIRST; c <= GSCompany.COMPANY_LAST; c++) {
        if (GSCompany.ResolveCompanyID(c) == GSCompany.COMPANY_INVALID)
            continue;
        local sb_list = GSStoryPageList(c);
        foreach (page, _ in sb_list) GSStoryPage.Remove(page);
    }
    local sb_global = GSStoryPageList(GSCompany.COMPANY_INVALID);
    foreach (page, _ in sb_global) GSStoryPage.Remove(page);

    if (!init_error) {
        // Create basic cargo informations page
        local sp_cargo = this.NewStoryPage(GSCompany.COMPANY_INVALID, GSText(GSText.STR_SB_TITLE_1));
        this.CargoInfoPage(sp_cargo);

        // Create custom page
        if (GSText.STR_SB_CUSTOM_END - GSText.STR_SB_CUSTOM_TITLE > 1) {
            local sp_custom = this.NewStoryPage(GSCompany.COMPANY_INVALID, GSText(GSText.STR_SB_CUSTOM_TITLE));
            this.CustomPage(sp_custom);
        }

        foreach (company in companies)
            this.CreateNewCompanyStoryBook(company);
    }

    local warning_text = null;
    switch (init_error) {
        // Issue a warning if there are more towns on the map than the GS can save
        case InitError.TOWN_NUMBER:
            warning_text = GSText(GSText.STR_SB_WARNING_1, num_towns, SELF_MAX_TOWNS);
            break;
        // Issue a warning that the cargo list initialization has failed
        case InitError.CARGO_LIST:
            warning_text = GSText(GSText.STR_SB_WARNING_2);
            break;
        // Issue a warning that the cargo list initialization has failed
        case InitError.INDUSTRY_LIST:
            warning_text = GSText(GSText.STR_SB_WARNING_3);
            break;
        case InitError.TOWN_GROWTH_RATE:
            warning_text = GSText(GSText.STR_SB_WARNING_4);
            break;
    }

    if (warning_text != null) {
        local sp_warning = this.NewStoryPage(GSCompany.COMPANY_INVALID, GSText(GSText.STR_SB_WARNING_TITLE));
        GSStoryPage.NewElement(sp_warning, GSStoryPage.SPET_TEXT, 0, warning_text);
        GSStoryPage.Show(sp_warning);
    }
}

function StoryEditor::CreateNewCompanyStoryBook(company)
{
    // Create welcome page
    company.sp_welcome = this.NewStoryPage(company.id, GSText(GSText.STR_SB_WELCOME_TITLE, SELF_MAJORVERSION, SELF_MINORVERSION));
    this.WelcomePage(company.sp_welcome);
    this.SyncTaxPages(company);
    GSStoryPage.Show(company.sp_welcome);
}

/* Wrapper that creates a new StoryPage but disable date output. */
function StoryEditor::NewStoryPage(company, text)
{
    local value = GSStoryPage.New(company, text);
    if (value != GSStoryPage.STORY_PAGE_INVALID) GSStoryPage.SetDate(value, GSDate.DATE_INVALID);
    return value;
}
