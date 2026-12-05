# Test data for tools/lootdata

`snapshot/` is a small snapshot in the format of `build_db.sh` and
`export.py` (`<db>.<table>.tsv`, `meta.json`) that `test_generate.py` reads.
Its rows are taken or derived from [CMaNGOS classic-db](https://github.com/cmangos/classic-db)
(GPL-3.0), so they are **data under GPL-3.0-or-later** (licence text:
`EldoUI_LootData/LICENSE`), like the overrides in `../overrides/`. They are
neither conUI's Apache-2.0 code nor part of the addon.
