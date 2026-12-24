/* Cargo categories: every predefined economy against its own cargo list, and the generated ones. */

::stub_labels <- [];
::stub_raw_cargos <- [];
class GSCargo
{
    static function GetCargoLabel(id) { return id < ::stub_labels.len() ? ::stub_labels[id] : null; }
}
GSGame.LT_TEMPERATE <- 0;
GSGame.LT_ARCTIC <- 1;
GSGame.LT_TROPIC <- 2;
GSGame.LT_TOYLAND <- 3;
GSGame.GetLandscape <- function() { return GSGame.LT_TEMPERATE; };
SuperLib.Log.LVL_SUB_DECISIONS <- 0;
DebugCargoLabels <- function() {};

function EconomyLabels(economy)
{
    if (economy != Economies.ECS) return GetEconomyCargoList(economy, []);
    // ECS is assembled from the vectors it finds, so offer it all of them
    return ["PASS", "COAL", "MAIL", "OIL_", "LVST", "GOOD", "CERE", "WOOD", "IORE", "STEL", "GOLD",
            "FOOD", "PAPR", "FRUT", "FISH", "WOOL", null, "SAND", "GLAS", "WDPR", "DYES", "FERT",
            "OLSD", "RFPR", "VEHI", "PETR", "AORE", "WATR", "BDMT", "FICR", null, "TOUR"];
}

/* Lists what is wrong with the categories InitCargoLists just built, or "". */
function CategoryProblems()
{
    local problems = "";
    local count = ::CargoCat.len();
    foreach (name, list in { labels = ::CargoCatList, demand = ::CargoMinPopDemand,
                             permille = ::CargoPermille, decay = ::CargoDecay }) {
        if (list.len() != count) problems += " " + list.len() + " " + name + " for " + count + " categories;";
    }
    local seen = {};
    foreach (index, category in ::CargoCat) {
        if (category.len() == 0) problems += " category " + (index + 1) + " is empty;";
        foreach (cargo in category) {
            if (cargo in seen) problems += " " + ::CargoIDList[cargo] + " is in two categories;";
            seen[cargo] <- true;
        }
    }
    return problems;
}

/* Labels of the cargos no category asks for. */
function UnusedCargos()
{
    local used = {};
    foreach (category in ::CargoCat)
        foreach (cargo in category) used[cargo] <- true;
    local unused = "";
    foreach (cargo, label in ::CargoIDList)
        if (label != null && !(cargo in used)) unused += (unused == "" ? "" : " ") + label;
    return unused;
}

print("Predefined economies\n");
ResetStubs();
SetSettings({ force_economy = 0 });
// Every other economy uses all of its cargos. FMSP and SASH look like oversights.
local unused_cargos = {
    [Economies.FIRS1__TEMPERATE_BASIC] = "FMSP",
    [Economies.FIRS3__STEELTOWN] = "SASH",
    [Economies.IOTC] = "TOUR JAVA SUGR CIGR NICK COBL",
    [Economies.LUMBERJACK] = "PASS OIL_ RFPR GRAI WOOD WDPR PAPR MNSP FERT KAOL FUEL COAT",
    [Economies.ITI2] = "COAL MAIL OIL_ WDPR CHEM WOOD IORE STEL PAPR PLAS LVST WDCH SCMT SCPR GRAI WSTE"
};
foreach (six_categories in [false, true]) {
    ::SettingsTable <- { cargo_6_category = six_categories, category_min_pop = array(6, -1) };
    for (local economy = 1; economy < Economies.END; ++economy) {
        local name = ::test_strings[GSText.STR_ECONOMY_NONE + economy] + (six_categories ? " with 6 categories" : "");
        ::stub_labels = EconomyLabels(economy);
        Check(name + " initializes", InitCargoLists());
        // FIRS 3 and 4 Tropic Basic have the same cargos, so the older one is found first
        CheckEqual(name + " is detected", ::Economy,
                   economy == Economies.FIRS4__TROPIC_BASIC ? Economies.FIRS3__TROPIC_BASIC : economy);
        CheckEqual(name + " has valid categories", CategoryProblems(), "");
        CheckEqual(name + " uses the expected cargos", UnusedCargos(),
                   economy in unused_cargos ? unused_cargos[economy] : "");
    }
}
CheckEqual("each economy has a name on the welcome page", GSText.STR_ECONOMY_DEFAULTINDPLUS_TEMPERATE - GSText.STR_ECONOMY_NONE,
           Economies.END - 1);

print("Forced economies and population overrides\n");
::SettingsTable <- { cargo_6_category = false, category_min_pop = array(6, -1) };
GSLog <- { errors = 0, function Error(message) { ++this.errors; } };
::stub_labels = EconomyLabels(Economies.FIRS4__TROPIC_BASIC);
SetSettings({ force_economy = Economies.FIRS4__TROPIC_BASIC });
InitCargoLists();
CheckEqual("forcing an economy with the same cargos works", ::Economy, Economies.FIRS4__TROPIC_BASIC);
SetSettings({ force_economy = Economies.YETI });
InitCargoLists();
CheckEqual("a forced economy with other cargos falls back to detection", ::Economy, Economies.FIRS3__TROPIC_BASIC);
CheckEqual("the fallback is reported", GSLog.errors, 1);

SetSettings({ force_economy = 0 });
::stub_labels = EconomyLabels(Economies.BASESET__TEMPERATE);
::SettingsTable.category_min_pop = [-1, 5000, 200, -1, -1, -1];
InitCargoLists();
CheckTable("population overrides reorder the categories", ::CargoCat, [[0, 2], [5, 9, 10], [1, 3, 4, 6, 7, 8]]);
CheckTable("reordered categories keep their own demand", [::CargoMinPopDemand, ::CargoPermille], [[0, 200, 5000], [60, 25, 45]]);
CheckTable("the shared profile is not modified", [PROFILE_3CAT.demand, PROFILE_3CAT.permille], [[0, 1000, 4000], [60, 45, 25]]);

print("Generated categories\n");
function GSCargoList() {
    local list = GSList();
    foreach (id, label in ::stub_labels) if (label != null) list.AddItem(id, 0);
    return list;
}
IsRawCargo <- function(cargo) { return ::stub_raw_cargos.find(cargo) != null ? 1 : 0; };
function GenerateCategories(raw, processed)
{
    ::stub_labels = ["PASS", "X001", "MAIL"];
    ::stub_raw_cargos = [];
    for (local id = 3; id < 2 + raw + processed; ++id) ::stub_labels.append(format("X%03d", id));
    for (local id = 1; ::stub_raw_cargos.len() < raw; ++id) if (id != 2) ::stub_raw_cargos.append(id);
    ::SettingsTable <- { cargo_6_category = false, category_min_pop = array(6, -1) };
    return InitCargoLists();
}
foreach (counts in [[1, 1, 3], [10, 10, 3], [11, 10, 4], [10, 11, 4], [11, 11, 5], [30, 31, 5]]) {
    local name = counts[0] + " raw and " + counts[1] + " processed cargos";
    Check(name + " generate categories", GenerateCategories(counts[0], counts[1]));
    CheckEqual(name + " make " + counts[2] + " categories", ::CargoCatNum, counts[2]);
    CheckEqual(name + " give valid categories", CategoryProblems() + UnusedCargos(), "");
}
Check("no raw cargos cannot generate categories", !GenerateCategories(0, 12));
Check("no processed cargos cannot generate categories", !GenerateCategories(12, 0));
