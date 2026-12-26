/* Prints a save made by the src/ in the working directory, for tests/saves/.
 * Run by tools/run_tests.py --record-save, which passes this directory and the language keys.
 */

local tests = vargv.remove(0);
::test_strings <- vargv;
dofile(tests + "/stubs.nut", true);
dofile(tests + "/world.nut", true);
local settings = clone ::ALL_TAXES;
settings.tax_holiday_months <- 1;
settings.cargo_randomization <- getconsttable().Randomization.RANGE_1_3;
print("return " + SaveText(RecordSave(settings)) + ";\n");
