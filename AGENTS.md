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
- Never add automatic schema migrations for save databases.
- If a schema changes, handle it by explicit reset/recreation workflow, not by in-code migration at startup.
- Do not add runtime fallbacks for legacy save schemas. Saves are expected to be deleted/recreated for each new version.
- No element from the `docs/` directory must appear in code. If the user points to an element in this directory, it is likely meant to be added to the database when it contains data.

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
