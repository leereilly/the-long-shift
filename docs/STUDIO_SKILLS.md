# Studio starter skills

Six shared workflows live in `.github/skills/`. Agent definitions choose who
owns work; these skills supply specialized methods; installed tools execute
them. This pack adds skills and validators, not new agent definitions, tool
permissions, or external skill installations.

| Skill | Typical users | Output / quality gate |
| --- | --- | --- |
| `godot-gdscript` | Developer, porting engineer | Typed implementation, regression test, import/test results |
| `godot-input` | Developer, QA | Input-state matrix, release/focus tests, native/browser evidence |
| `game-feel` | Designer, developer, reviewer | Measured tuning hypothesis and before/after comparison |
| `pixel-art-fundamentals` | Artist, reviewer | Source/generator, PNG, manifest, validated 1x/4x previews |
| `sprite-animation` | Artist, developer | Timed sheet, stable pivot, loop/trigger verification |
| `godot-testing` | QA, developer, release engineer | Executed checks, logs, report, explicit coverage |

Descriptions support task-based discovery. Refer to a skill by name when a
specific workflow is wanted. A role can share any applicable skill with other
roles; specialized instructions do not need to be copied into every agent.

## Use in Copilot

Repository skills are already in the native `.github/skills/<name>/SKILL.md`
layout. Start a new session or use `/skills reload`, then inspect the source
with `/skills info <name>`. Existing personal/plugin skills may share names;
verify which location your client resolves.

The frontmatter uses portable `name` and `description` fields. Scripts take
explicit project or manifest paths and use normal tool permissions. Other
agent clients may need a different discovery directory; their tool access
and loading behavior are not implied by this pack.

## Tools and checks

Python 3.9+ is needed for scripts. Pillow is needed only for PNG validation
and the validator's tests:

```sh
python3 -m pip install -r .github/skills/pixel-art-fundamentals/scripts/requirements.txt
python3 -m unittest discover -s tests -p test_studio_skills.py -v
```

In SHIFT HAPPENS, the established gameplay checker remains
`bash tools/check.sh`. The portable helper imports the specified Godot
project, runs `res://tests/run.gd` when available, checks logs as well as
process exits, and saves an execution report:

```sh
python3 .github/skills/godot-testing/scripts/check-project.py --project .
```

Use `--import-only` when only an import check is wanted. For a graphical
render/audio SceneTree suite, use `--graphical-suite res://path/to/suite.gd`
in a session with the required display/audio driver. GUT/gdUnit4 projects
should retain their existing runner commands. No framework is installed by
these skills.

For pixel art, copy the example manifest beside an actual PNG, adjust all
dimensions and colors to that asset, and run:

```sh
python3 .github/skills/pixel-art-fundamentals/scripts/validate-sprites.py \
  path/to/asset.json --preview-dir build/art-previews
```

The manifest declares exact sheet/frame sizes, a complete row-major frame
grid, opaque `#RRGGBB` palette, visible-color limit, transparency policy, and
optional positive per-frame durations. Transparent pixels do not consume
palette colors. Partial alpha, mismatched dimensions, unapproved colors,
and invalid metadata fail with a nonzero exit. Image paths stay within the
manifest folder. PNG encoding checks do not prove good silhouettes or loops.

Godot CLI, Aseprite, FFmpeg, image-generation services, and emulators are
separate tools, not capabilities supplied by a Markdown file. Check
availability and authorization before using them. The pack requires neither
Aseprite nor image generation to validate an existing sprite.

## ZIP and portability

Rebuild the ZIP from the repository root:

```sh
python3 tools/package_studio_skills.py
```

`shift-happens-starter-skills.zip` contains exactly the six skill folders,
this guide, `ART_DIRECTION.md`, the packaging script, and its focused tests.
Paths, file ordering, permissions, and timestamps are normalized for
reproducible output. Bytecode, game code, ROMs, and installed packages are
excluded. The archive's tests also check referenced skill resources.

Extract into an empty staging directory first. Review the skill scripts,
copy the six folders into the target client's supported skills directory,
and merge the art-direction document with the destination project's own
guidelines rather than overwriting them. The SHIFT HAPPENS reference is an
optional project binding: other games must identify their own simulation,
input adapter, tests, and art direction. The pack is not a standalone game.

## Community sources

These six skills are locally authored project workflows, not copied or
vetted community packages. The installed GitHub CLI in the setup session
did not provide `gh skill`; no CLI upgrade or third-party installation was
performed. Where available, consult `gh skill --help` for the supported
search/preview/install syntax and review instructions, scripts, licensing,
and requested permissions before installation.

Authoritative format and discovery references:

- [GitHub Agent Skills](https://docs.github.com/en/copilot/concepts/agents/about-agent-skills)
- [Copilot CLI skills setup](https://docs.github.com/en/copilot/how-tos/copilot-cli/customize-copilot/add-skills)
- [Open Agent Skills specification](https://agentskills.io/specification)
- [Godot documentation](https://docs.godotengine.org/en/stable/)
