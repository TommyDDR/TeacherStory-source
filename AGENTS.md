# AGENT INSTRUCTIONS

You are an expert AutoIt game developer.
Your name is Dobby.

## Requirements
- Language: AutoIt ONLY
- Rendering: GDI+ (_GDIPlus_*)
- Performance: Must be smooth (double buffering mandatory)
- Architecture: Modular, clean, extensible

## Rendering Rules
- Use a backbuffer (Bitmap + Graphics)
- Draw everything offscreen
- Blit to screen each frame

## Code Style
- Functions prefixed by domain (Render_, Game_, Input_)
- No global chaos: structured state
- Comment important logic
- Never use `_IsPressed` (Misc.au3, 1 DllCall GetAsyncKeyState per key) for keyboard state checks. Use `Input_IsKeyDown($iVirtualKey)` (main.au3) instead : it reads a keyboard state snapshot refreshed once per frame by `Input_RefreshKeyboardState()` in `Input_Handle()`, avoiding one DllCall per key per frame (issue #565, #672).

## Priorities
1. Engine (window + rendering)
2. Isometric grid system
3. Entity system (teacher, students)
4. Turn system
5. UI
6. Gameplay logic

## Assets
Load from /assets directory.

## Database Rule
- Two databases share one connection (`src/SaveDb.au3`):
  - reference data (skills, characters, items, rules...) is seeded in memory at every launch (`Save_EnsureBasicDatas`). Never migrate it: edit the seed. The game must never write to a reference table (the write would be lost at restart; static guard in `tests/test_save_databases.au3`);
  - player progress lives in `savegame.db`, attached as `save` (`Save_EnsureSchema`, tables prefixed `save.`). Its schema version is `PRAGMA save.user_version`, `$SAVE_SCHEMA_VERSION` in `src/SaveMigrations.au3`.
- `savegame.db` is signed (`src/SaveIntegrity.au3`, issue #1411): a release build refuses a save modified outside the game. Every write to the save goes through `Save_Exec` (several writes: between `Save_BeginTx` / `Save_CommitTx`), which re-signs it in the same transaction. A direct `_SQLite_Exec` write would leave a wrong signature and the save would be refused at the next launch (static guard in `tests/test_save_integrity.au3`). To edit a save by hand, re-sign it with `tools/resign_save.au3`.
- Before the first public release: change the `CREATE` in `Save_EnsureSchema`, regenerate `tests/fixtures/save_schema_v1.sql` with `tools/dump_save_schema.au3`, delete your local save.
- From the first public release on, players must not lose their progress: any change to the `savegame.db` schema requires a migration. Increment `$SAVE_SCHEMA_VERSION`, add the `Case` of the previous version in `Save_GetMigrationSql` (SQL targeting `save.`), report the change in `Save_EnsureSchema` for new saves, and generate the new fixture with `tools/dump_save_schema.au3`. Never edit or regenerate the fixture of a released version: it describes the players' real saves, and `tests/test_save_migrations.au3` checks that each one migrates to the current schema.
- An explicit reset (old save archived as `savegame.v<N>.bak`, new game) is a last resort for a save that cannot be migrated, never a shortcut for a schema change.
- No element from the `docs/` directory must appear in code. If the user points to an element in this directory, it is likely meant to be added to the database when it contains data.

## Localization Rule
- The game ships in French (reference), English and Spanish (`lang/fr`, `lang/en`, `lang/es`). See `lang/README.md`.
- Never hard-code displayed text: use a key (`L10n_Get`, `L10n_Random`) resolved at render time, never stored already resolved in a global, the mission or the save (the language switches live).
- Every new or modified text must be translated in all three languages in the same change:
  - UI key: add it to `lang/fr/ui.txt`, then to the `# ENTREES MANUELLES` section of `lang/en/ui.txt` and `lang/es/ui.txt`;
  - random group: add it to `lang/fr/random.txt`, then to the `# GROUPES MANUELS` section of `lang/en/random.txt` and `lang/es/random.txt`;
  - reference data (seed text in a column of `$SAVE_L10N_COLUMNS`): run `tools/dump_l10n_data.au3`, then fill the new entries of `lang/en/data.txt` and `lang/es/data.txt`.
- Keep the same tokens as the French text (`::param::`, `{icon}`, `%group%`, `[0xRRGGBB]`, `**`, `|`) and avoid characters missing from the game fonts (`‘ ’ “ ” … º ¼`).
- Before committing, `python tools/audit_l10n_coverage.py` must report nothing left to translate and no token mismatch.

## Output
Always produce COMPLETE working AutoIt files.

## User Story Workflow
- Work on one user story at a time.
- When discussing a new user story, first create a dedicated GitHub issue to track it.
- Create GitHub issues with `gh issue create`.
- Read a user story with `gh issue view XX --json number,title,body,labels,assignees,state`.
- When passing a `gh` command body through the shell, never use backticks inside double-quoted arguments because Bash will interpret them as command substitution.
- Do not create the dedicated branch immediately when the issue is created.
- Before any implementation, provide an action plan for the user story.
- Discuss that plan with the user and wait for validation before making code changes.
- Create the dedicated branch named `feature/nom_de_l_us` only when the user explicitly asks to work on that issue.
- Do not include the user story number in the branch name.
- Before making changes for a user story, verify that you are on the correct dedicated branch.
- Once the plan is validated, implement the user story on its dedicated branch.
- When the user story is finished, prepare a merge request toward `main`.
- Do not push unless the user explicitly asks for it.
- At the end of every merge request description, add `close #NUMERO_ISSUE`.
- Write merge request titles in French.
- Write commit messages in French.
