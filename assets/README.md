# assets/README.md

Put all local art assets here.

## Suggested structure
```text
assets/
├── tiles/
├── characters/
├── ui/
├── effects/
└── data/
```

## Recommended naming

### Tiles
- `tile_floor.png`
- `tile_desk.png`
- `tile_highlight.png`

### Characters
- `teacher_idle.png`
- `student_01.png`
- `student_02.png`

### UI
- `panel_skill.png`
- `button_end_turn.png`
- `icon_grade.png`
- `icon_attention.png`
- `icon_motivation.png`

### Effects
- `fx_plus_grade.png`
- `fx_encouragement.png`

## Recommendations
- Prefer consistent dimensions
- Keep transparent backgrounds where useful
- Use simple filenames without spaces
- If sprites are not ready yet, placeholders are acceptable

## Important
The code should not crash if one or more files are missing.  
Fallback placeholders should be used during development.
