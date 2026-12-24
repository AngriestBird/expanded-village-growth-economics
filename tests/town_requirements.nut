/* Per-town cargo selection, the transport limiter and minimum ratings.
 * Uses the random and cargo stubs from industries.nut and economies.nut.
 */

print("Randomized cargo requirements\n");
ResetStubs();
SetSettings({ force_economy = 0 });
GSGameSettings.GetValue <- function(name) { return name == "construction.command_pause_level" ? 1 : 0; };
class GSBase
{
    static function RandRange(limit) {
        ::stub_random = (::stub_random * 1103515245 + 12345) & 0x7fffffff;
        return limit > 0 ? (::stub_random >> 8) % limit : 0;
    }
    static function Chance(out, max) { return GSBase.RandRange(max) < out; }
}
::SettingsTable <- { randomization = Randomization.NONE, category_min_pop = array(6, -1),
                     display_cargo = false, use_town_sign = false, cargo_6_category = false };
::stub_labels = EconomyLabels(Economies.FIRS3__TROPIC_BASIC);
InitCargoLists();
::stub_population[96] <- 600;
local all_cargos = TableToString(::CargoCat);
CheckEqual("without randomization a town takes every cargo",
           TableToString(GoalTown(96, false, 0, null, 0).town_cargo_cat), all_cargos);

/* Draws many towns. Returns what broke the size limits or "", and the sizes seen in category II. */
function DrawTowns(mode, sizes, near, chance)
{
    ::SettingsTable.randomization = mode;
    ::stub_random = 1;
    local seen = {};
    for (local i = 0; i < 60; ++i) {
        local town = GoalTown(96, false, 0, near, chance);
        foreach (index, cargos in town.town_cargo_cat) {
            local pool = ::CargoCat[index];
            local size = index == 0 ? [pool.len(), pool.len()] : sizes(index);
            local low = size[0] < pool.len() ? size[0] : pool.len();
            local high = size[1] < pool.len() ? size[1] : pool.len();
            if (cargos.len() < low || cargos.len() > high)
                return { problem = cargos.len() + " cargos in category " + (index + 1), seen = seen };
            foreach (position, cargo in cargos) {
                if (pool.find(cargo) == null) return { problem = "cargo " + cargo + " is from another category", seen = seen };
                if (cargos.find(cargo) != position) return { problem = "cargo " + cargo + " is picked twice", seen = seen };
            }
            if (index == 1) seen[cargos.len()] <- true;
            local loaded = GetCargoTable(town.cargo_hash)[index];
            local sorted = clone cargos;
            sorted.sort();
            loaded.sort();
            if (TableToString([sorted]) != TableToString([loaded]))
                return { problem = "category " + (index + 1) + " changes when loaded", seen = seen };
        }
    }
    return { problem = "", seen = seen };
}
local modes = [];
foreach (name, count in { FIXED_1 = 1, FIXED_2 = 2, FIXED_3 = 3, FIXED_5 = 5, FIXED_7 = 7 })
    modes.append([name, count, count]);
foreach (name, range in { RANGE_1_2 = [1, 2], RANGE_1_3 = [1, 3], RANGE_2_3 = [2, 3], RANGE_3_5 = [3, 5], RANGE_3_7 = [3, 7] })
    modes.append([name, range[0], range[1]]);
local near = [[], [3, 15], [18], [], [7]];
foreach (mode in modes) {
    local low = mode[1];
    local high = mode[2];
    foreach (chance in [0, 50, 100]) {
        local result = DrawTowns(getconsttable().Randomization[mode[0]], function(index) { return [low, high]; }, near, chance);
        CheckEqual(mode[0] + " with " + chance + "% nearby", result.problem, "");
        CheckEqual(mode[0] + " with " + chance + "% nearby uses its whole range", result.seen.len(), high - low + 1);
    }
}
CheckEqual("ascending asks for one more cargo per category",
           DrawTowns(Randomization.ASCENDING, function(index) { return [index + 1, index + 1]; }, near, 50).problem, "");
CheckEqual("descending asks for one less cargo per category",
           DrawTowns(Randomization.DESCENDING, function(index) { return [5 - index, 5 - index]; }, near, 50).problem, "");
::SettingsTable.randomization = Randomization.FIXED_2;
local picked = GoalTown(96, false, 0, near, 100).town_cargo_cat;
picked[1].sort();
CheckTable("a certain nearby pick takes every nearby cargo first", [picked[1]], [[3, 15]]);
Check("a certain nearby pick fills up with other cargos", picked[2].len() == 2 && picked[2][0] == 18);
CheckEqual("drawing towns leaves the shared categories alone", TableToString(::CargoCat), all_cargos);

print("Transport limiter\n");
::stub_transported <- [0, 0, 0];
GSTown.GetLastMonthTransportedPercentage <- function(town, cargo) { return ::stub_transported[cargo]; };
::stub_population[97] <- 1000;
local town = GoalTown(97, false, 0, near, 0);
function Limit(town, passengers, mail, minimum = 40, delay = 2)
{
    ::stub_transported = [passengers, 0, mail];
    town.ManageTownLimiting(1000, minimum, delay);
    return (town.allowGrowth ? "grows" : "stops") + ", short of " + town.limit_transported + ", month " + town.limit_delay;
}
CheckEqual("a town at the size threshold is not limited", Limit(town, 0, 0), "grows, short of 0, month 0");
::stub_population[97] = 1001;
CheckEqual("no minimum disables the limiter", Limit(town, 0, 0, 0), "grows, short of 0, month 0");
CheckEqual("good service keeps the town growing", Limit(town, 40, 40), "grows, short of 0, month 0");
CheckEqual("the average counts, but weak cargos are named", Limit(town, 60, 20), "grows, short of 4, month 0");
CheckEqual("the first poor month only warns", Limit(town, 50, 20), "grows, short of 4, month 1");
CheckEqual("a good month clears the warning", Limit(town, 50, 50), "grows, short of 0, month 0");
Limit(town, 10, 10);
CheckEqual("the delay is still a warning", Limit(town, 10, 10), "grows, short of 5, month 2");
CheckEqual("the month after the delay stops growth", Limit(town, 10, 10), "stops, short of 5, month 0");
CheckEqual("a stopped town stays stopped", Limit(town, 10, 10), "stops, short of 5, month 1");
CheckEqual("recovery is immediate", Limit(town, 40, 40), "grows, short of 0, month 0");
CheckEqual("no delay stops growth at once", Limit(town, 0, 0, 40, 0), "stops, short of 5, month 0");
::stub_population[97] = 900;
CheckEqual("shrinking below the threshold lifts the limit", Limit(town, 0, 0), "grows, short of 0, month 0");

print("Eternal love\n");
GSTown.TOWN_RATING_OUTSTANDING <- 7;
::stub_valid_companies = { [0] = true };
::stub_changes <- [];
GSTown.ChangeRating <- function(town, company, amount) { ::stub_changes.append(amount); return true; };
function Love(rating, minimum, rating_class = 1)
{
    ::stub_ratings[97] <- rating;
    ::stub_rating_classes[97] <- rating_class;
    ::stub_changes = [];
    town.EternalLove(minimum);
    return ::stub_changes.len() == 0 ? 0 : ::stub_changes[0];
}
CheckEqual("a low rating is raised to the minimum", Love(-300, 400), 700);
CheckEqual("a rating at the minimum is left alone", Love(400, 400), 0);
CheckEqual("a better rating is never lowered", Love(600, 400), 0);
CheckEqual("an outstanding rating is left alone", Love(900, 1000, GSTown.TOWN_RATING_OUTSTANDING), 0);
CheckEqual("a company without a rating gets none", Love(0, 400, GSTown.TOWN_RATING_NONE), 0);
Love(0, 400);
CheckEqual("only existing companies are rated", ::stub_changes.len(), 1);
