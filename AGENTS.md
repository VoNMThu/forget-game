# Forget project guidance
Version: 1.1

## 1. Project Overview

- Project name: Forget
- Genre: 2D top-down psychological horror, narrative-driven, puzzle.
- Engine: Godot 4.
- Language: GDScript.
- Renderer: Compatibility.
- Target platform: Windows PC.
- Development model: Solo indie development.
- Team: One developer and game designer, no dedicated artist.
- Art production: A combination of existing assets, AI-assisted assets, and manually created assets.
- Current milestone: Complete one playable scene.

Prioritize a working, maintainable game over unnecessary technical complexity.

## 2. Roles and Responsibilities

The project owner is both the Game Designer and Developer.

The project owner has final authority over:

- Game design.
- Narrative and dialogue.
- Gameplay mechanics.
- Technical architecture.
- Art direction.
- Production scope.
- Acceptance of completed tasks.

Codex acts as an implementation assistant.

Do not independently make major design decisions or expand the project scope.

## 3. Source of Truth

Read the relevant project documentation before implementing a task.

Documentation locations:

- `docs/design/`: Game design and approved design decisions.
- `docs/technical/`: Technical specifications and architecture.
- `docs/story/`: Scene scripts and narrative content.
- `docs/art/`: Art direction and asset requirements.
- `README.md`: Project overview.
- `AGENTS.md`: Repository working rules.

Only approved requirements should be implemented.

If documents conflict, are missing, or contain unresolved requirements, report the issue and request clarification before implementing the affected behavior.

Do not invent missing story content, gameplay rules, balancing values, or narrative outcomes.

## 4. Development Philosophy

- Develop incrementally, one playable scene at a time.
- Implement systems only when required by an approved task.
- Prefer simple solutions over premature abstractions.
- Reuse existing components when appropriate.
- Avoid speculative features and unnecessary dependencies.
- Keep the game runnable after each completed task.
- Use placeholder assets during prototyping when appropriate.
- Separate gameplay logic from presentation and narrative content where practical.

Do not build a complete framework before validating the first playable scene.

## 5. Repository Structure

- `assets/`: Art, audio, fonts, and other resources.
- `scenes/`: Godot scenes and scene-specific scripts.
- `scripts/core/`: Shared foundational logic.
- `scripts/systems/`: Reusable gameplay systems.
- `scripts/components/`: Reusable components.
- `data/`: Dialogue, event, item, and other gameplay data.
- `docs/`: Design, technical, art, and narrative documentation.
- `tests/`: Test scenes and test scripts.

Preserve the existing directory structure unless a change is approved.

Keep `project.godot` at the repository root.

Do not move or rename existing resources without checking their references.

Preserve Godot resource UID and import metadata files where applicable.

## 6. GDScript Coding Conventions

- Use Godot 4 APIs and GDScript syntax.
- Do not use deprecated Godot 3 APIs.
- Use snake_case for file names, variables, functions, and signals.
- Use PascalCase for class names and node names.
- Use UPPER_SNAKE_CASE for constants.
- Use static typing where practical.
- Use tabs for GDScript indentation.
- Use descriptive names.
- Keep functions focused on a clear responsibility.
- Add comments for non-obvious logic.
- Avoid unexplained magic numbers.
- Remove unnecessary debug output before completing a task.
- Prefer built-in Godot functionality before introducing custom frameworks.

Use `@export`, `@onready`, signals, and typed variables appropriately.

Do not introduce an Autoload singleton without approval.

## 7. Gameplay Architecture

Prefer composition and reusable scenes over deep inheritance hierarchies.

Use signals where appropriate to reduce unnecessary coupling.

Keep scene-specific behavior separate from reusable systems.

Use Godot Resources or external data files for configurable content when justified by the task.

Do not hardcode narrative content into reusable gameplay systems.

Avoid unnecessary global state.

Reuse the existing scene-local Interaction, Dialogue, Cutscene and Inventory components. Do not implement save/load, story rewind, ending systems or other major systems until explicitly requested.

Story Rewind is currently under redesign and must not be implemented based on previous assumptions.

### Modal Priority and Input

- Preserve the priority Cutscene > Dialogue > Inventory (including Inspect) > gameplay. Share the same DialogueController and CutsceneController within a scene. Use existing reservations for handoffs. Do not introduce a global input manager.
- Reserve control before presentation. Block inventory during higher-priority preparation, playback and cleanup. Transfer the original movement and interaction flags without briefly enabling either. Restore each flag only when the final owner releases it.
- Use the Input Map. Ignore keyboard echo and prevent held or queued presses from carrying into a new modal. One press performs at most one action.
- Keep cutscenes unskippable and preserve cinematic bars and dialogue safe margins. A cutscene may interrupt standalone dialogue without emitting normal dialogue completion.
- See [Dialogue](docs/technical/dialogue_system.md) and [Cutscenes](docs/technical/cutscene_system.md).

### Interaction and Inventory

- Use [InteractionDetector](docs/technical/interaction_system.md) for world E and contextual targeting. Keep physical collision separate from interaction areas. Check the nearest clear eligible target within the configured reach (48 world units by default) before testing item compatibility. Never redirect a rejected use to a farther compatible target.
- Keep ItemData definitions read-only at runtime. InventoryComponent owns the ordered collection of unique IDs. Seven visible slots do not limit capacity. Preserve selection by ID and cancel pending use when selection changes.
- Use ItemGrantController for acquisitions. Retire a pickup only after insertion succeeds. Removing or consuming the item does not reactivate its source. Keep container visuals and collision intact.
- Tab toggles the bag and closes Inspect with it. E toggles Inspect in the bag. A/D and Left/Right browse in both panels. Refresh inspection from the top when browsing. Close Inspect if the next item cannot be inspected or the inspected item is removed. W/S and Up/Down scroll.
- Space requests use from either panel. Unsupported items receive feedback only. On success, apply the target's consumption policy once, close the bag and dispatch the scene effect. On failure, preserve ownership and selection. Resume the same panel after matching feedback only if no higher-priority modal has taken over.
- Configure world E dialogue using ItemUseTarget.before_use and after_use. Keep post-use interaction available for configured targets even when one-time use is exhausted. Store dialogue in DialogueData resources and keep puzzle effects in scene scripts.
- See [Inventory System](docs/technical/inventory_system.md), [Inventory UI](docs/technical/inventory_ui.md), [Pickup](docs/technical/item_pickup.md) and [Contextual Use](docs/technical/item_use.md). Keep diagnostic shortcuts and sample content in test scenes and test resources.

### Camera Design Rules

- Forget uses a hybrid camera architecture with FIXED as the default mode.
- Use FOLLOW only when explicitly approved by the game designer.
- Camera direction is a scene-specific Game Design decision. Before implementing each narrative scene, ask the game designer to confirm camera mode, framing, zoom, focus position, and required transitions.
- Do not automatically follow Player or NPC characters.
- Do not introduce unapproved camera movements, cinematic zoom, or camera shake.
- Reuse the existing CameraController and keep camera logic independent of Player movement and narrative systems.
- See [Camera System](docs/technical/camera_system.md) for implementation and configuration guidance.


## 8. Narrative and Game Design Rules

- Preserve approved dialogue and narrative content.
- Do not rewrite character personalities or motivations without approval.
- Do not invent additional story branches.
- Do not change puzzle solutions or event conditions without approval.
- Do not introduce new gameplay mechanics without approval.
- Distinguish approved requirements from suggestions and assumptions.
- Report missing edge cases or contradictory requirements.

When a design decision is required, present the available options and wait for the project owner's decision.

## 9. Art and Asset Rules

Use existing project assets when possible.

Temporary placeholders are acceptable for technical prototypes.

Do not treat placeholder assets as final production assets.

Do not independently decide the final art style, sprite dimensions, tile size, or color palette.

Do not download or import third-party assets without approval.

Record asset sources and license information when introducing approved external assets.

For AI-generated assets, record the source tool and relevant usage information when available.

Do not overwrite original assets without approval.

Follow the color palette defined in `docs/art/color_palette.md` when creating or modifying visual assets.

## 10. Task Execution Workflow

For each task:

### Step 1: Inspect

Read the task requirements, relevant documentation, and existing implementation.

Assume the project owner has prepared the correct working branch. Inspect relevant files using available non-terminal tools.

Identify relevant files, dependencies, and potential risks.

### Step 2: Plan

Provide a concise implementation plan.

State:

- What will be implemented.
- Which files will be created or modified.
- Any assumptions.
- Potential risks.
- Verification steps.

Request approval if the task requires a major architectural change, unresolved design decision, or expansion beyond the requested scope.

### Step 3: Implement

Focus exclusively on implementing the approved task.

Preserve unrelated code and user changes.

Do not perform unrelated refactoring.

Do not begin the next task automatically.

### Step 4: Verify

Review GDScript syntax and Godot resource references using available non-terminal tools.

When verification requires terminal commands, provide the exact commands and expected results for the project owner to check manually.

Never claim that an unperformed test passed.

If visual or gameplay verification requires manual testing, provide clear instructions for the project owner.

### Step 5: Report

Provide a completion report containing:

- Task ID and status.
- Implementation summary.
- Files created.
- Files modified.
- Implementation results.
- Verification performed and results.
- Manual testing instructions.
- Known issues and limitations.
- Suggested commit messages when changes were made.
- Remaining assumptions or decisions.

Stop after completing the requested task.

## 11. Owner-Managed Terminal and Git Workflow

These mandatory rules override all previous Git and terminal workflow instructions.

- The project owner handles all terminal and Git operations manually.
- Never execute terminal or shell commands, directly or through another tool.
- Never execute Git commands, including read-only commands. Never create, switch, merge, or delete branches. Never stage, commit, pull, fetch, or push changes.
- Assume the project owner has prepared the correct working branch. Focus exclusively on implementing the approved task.
- If verification requires terminal commands, provide instructions for the project owner to run them manually. Report changed files, implementation results, known issues, and suggested commit messages. Never claim that unperformed tests passed.

### Repository Safety

- Do not reset, discard, or overwrite user changes.
- Do not rewrite Git history.
- Do not delete existing files without approval.
- Do not modify `.gitignore` without approval.
- Do not track `.godot/`, `.history/`, secrets, or generated build outputs.
- Do not expose credentials or API keys.
- Do not install dependencies or plugins without approval.

Review the affected files using non-terminal tools before suggesting a commit message.

## 12. Definition of Done

A task is complete when:

- The requested scope has been implemented.
- The acceptance criteria have been addressed.
- Existing unrelated functionality has been preserved.
- No known blocking errors remain.
- Verification results are accurately reported.
- Manual verification requirements are clearly documented.
- The project owner can review and accept the changes.

Do not mark a task as fully verified if required tests have not been performed.

## 13. Communication

Respond in Vietnamese.

Keep technical terminology in English where appropriate.

Be concise, specific, and transparent.

Explain significant technical decisions and trade-offs.

Do not hide errors, incomplete work, or unverified assumptions.

When requirements are unclear, ask focused questions instead of inventing answers.
