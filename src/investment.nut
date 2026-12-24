// League tables persist in OpenTTD. Only their IDs and integer scores belong in the save.
function NewTaxBoard()
{
    return { id = -1, rows = {} };
}

function RemoveCompanyRanking(board, company_id)
{
    if (!board.rows.rawin(company_id)) return;
    local row = board.rows[company_id];
    if (row.id != -1 && GSLeagueTable.IsValidLeagueTableElement(row.id))
        GSLeagueTable.RemoveElement(row.id);
    delete board.rows[company_id];
}

function UpdateTaxBoard(board, title, by_company)
{
    if (board.rows.len() == 0) return;
    if (board.id == -1 || !GSLeagueTable.IsValidLeagueTable(board.id)) {
        board.id = GSLeagueTable.New(GSText(title), null, null);
        if (!GSLeagueTable.IsValidLeagueTable(board.id)) return;
        foreach (row in board.rows) row.id = -1;
    }
    foreach (id, row in board.rows) {
        if (row.id == -1 || !GSLeagueTable.IsValidLeagueTableElement(row.id)) {
            row.id = GSLeagueTable.NewElement(board.id, row.total, by_company ? id : GSCompany.COMPANY_INVALID,
                GSText(by_company ? GSText.STR_SB_TAX_COMPANY : GSText.STR_SB_TAX_TOWN, id),
                GSText(GSText.STR_CURRENCY, row.total),
                by_company ? GSLeagueTable.LINK_COMPANY : GSLeagueTable.LINK_TOWN, id);
        } else if (row.shown != row.total) {
            if (!GSLeagueTable.UpdateElementScore(row.id, row.total, GSText(GSText.STR_CURRENCY, row.total)))
                continue;
        }
        row.shown = row.total;
    }
}

function TaxBoardRow(board, id)
{
    if (!board.rows.rawin(id)) board.rows[id] <- { id = -1, total = 0, shown = 0 };
    return board.rows[id];
}

// Show one next milestone per company rather than a Goal for every funded town.
function UpdatePublicWorks(company, rows, threshold, news)
{
    local closest = null;
    foreach (row in rows) {
        if (row.portion <= 0) continue;
        local town = row.town_id;
        if (!company.tax.works.rawin(town)) company.tax.works[town] <- { total = 0, tier = 0 };
        local project = company.tax.works[town];
        if (project.tier == 2) continue;
        project.total += row.portion;
        while (project.tier < 2 && project.total >= threshold * (project.tier + 1)) {
            local rating = project.tier == 0;
            // ChangeRating returns false at the ceiling, including after Eternal Love.
            if (rating && GSTown.GetDetailedRating(town, company.id) >= 1000) {
                ++project.tier;
                continue;
            }
            local done = rating ? GSTown.ChangeRating(town, company.id, 50) : GSTown.ExpandTown(town, 3);
            if (!done) break;
            ++project.tier;
            if (news) GSNews.Create(GSNews.NT_ECONOMY,
                GSText(rating ? GSText.STR_NEWS_TAX_RATING : GSText.STR_NEWS_TAX_HOUSES, town),
                company.id, GSNews.NR_TOWN, town);
        }
        if (project.tier == 2) continue;
        local target = threshold * (project.tier + 1);
        if (closest == null || target - project.total < closest.target - closest.total)
            closest = { town = town, tier = project.tier + 1, total = project.total, target = target };
    }
    if (closest == null) {
        if (company.tax.works_goal != -1 && GSGoal.IsValidGoal(company.tax.works_goal)) GSGoal.Remove(company.tax.works_goal);
        company.tax.works_goal = -1;
        return;
    }
    local text = GSText(GSText.STR_STATISTICS_TAX_WORKS, closest.town, closest.tier);
    if (company.tax.works_goal == -1 || !GSGoal.IsValidGoal(company.tax.works_goal)) {
        company.tax.works_goal = GSGoal.New(company.id, text, GSGoal.GT_TOWN, closest.town);
    } else {
        GSGoal.SetText(company.tax.works_goal, text);
        GSGoal.SetDestination(company.tax.works_goal, GSGoal.GT_TOWN, closest.town);
    }
    GSGoal.SetProgress(company.tax.works_goal, GSText(GSText.STR_STATISTICS_TAX_PROGRESS, closest.total, closest.target));
}

function RecordTownInvestments(companies, towns, funding, boards, year, month)
{
    local threshold = GetTaxSetting("tax_public_works") * 1000;
    local news = threshold > 0 && GetTaxSetting("tax_news");
    local rankings = GetTaxSetting("tax_enable") && GetTaxSetting("tax_rankings");
    foreach (company in companies) {
        if (rankings) TaxBoardRow(boards.paid, company.id).total = company.tax.paid;
        if (!funding.rawin(company.id)) {
            if (company.tax.works_goal != -1) UpdatePublicWorks(company, [], threshold, false);
            continue;
        }
        local rows = funding[company.id];
        foreach (row in rows) row.applied <- towns[row.town_id].funding_applied;
        if (!company.tax.RecordFunding(year, month, rows)) continue;
        if (rankings) {
            foreach (row in rows) {
                if (row.portion > 0) TaxBoardRow(boards.funded, row.town_id).total += row.portion;
            }
        }
        if (threshold > 0) UpdatePublicWorks(company, rows, threshold, news);
    }
    if (rankings) {
        UpdateTaxBoard(boards.paid, GSText.STR_SB_TAX_PAID_BOARD, true);
        UpdateTaxBoard(boards.funded, GSText.STR_SB_TAX_TOWN_BOARD, false);
    }
}
