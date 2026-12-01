# Chess for Dumb People — Godot 4.0 integration build

This is the Godot 4 3D physics artillery game updated with the rigged 3D Pawn and its eight tested animation states. The existing arena, catapults, rigid-body physics, aiming, turn flow, game modes and HUD are retained.

## Open the project

1. Extract this folder.
2. Open Godot 4.7.2 (or a compatible Godot 4.x release) and import `project.godot`.
3. Let Godot finish importing the character FBX files.
4. In the FileSystem dock, select `assets/pawn/pawn_idle.fbx`. In the Import dock, keep **Import As = Scene** and ensure animation import is enabled, then click **Reimport** if you change anything.
5. For every FBX in `assets/pawn/animations/`, select it and set **Import As = Animation Library**, then click **Reimport**.
6. Run the game with F5.

The seven motion-only FBXs must be AnimationLibrary resources. The master `pawn_idle.fbx` must stay a Scene; its embedded idle clip and skeleton are the animation target.

## Pawn animation mapping

| Animation | Trigger |
|---|---|
| Idle | Default / waiting |
| Run | Moving from the board to the catapult |
| Catapult launch | Immediately after firing |
| Falling | Mid-flight and when struck by another unit |
| Landing | When physics settles |
| Get Up | After landing upright |
| Losing | After landing toppled, or when the match is lost |
| Victory | When the Pawn's team wins |

The game keeps the original RigidBody3D and CapsuleShape3D for each Pawn. The imported rigged character is its visual child, so collision, mass, selection and projectile physics remain managed by the existing `BattlePiece` script. The model scene is scaled by 10x, matching the working scale established in the animation lab.

## What changed in this build

- Replaced the Pawn's old Sprite3D character image with the rigged FBX model.
- Added all seven motion-only animation libraries to the Pawn's AnimationPlayer at runtime.
- Connected movement, launch, impact, landing, get-up, victory and losing states to gameplay events.
- Kept the existing illustrated visuals for Knight, Bishop, Rook, Queen and King.
- Preserved existing arena, catapult, aim, projectile, physics, turn logic, solo/local modes and HUD layout.
- Updated project and in-game branding to **Chess for Dumb People**.

## Important validation note

The Pawn animations were confirmed by the user to play in the separate animation lab. This integration package has been assembled and its scripts inspected, but it has not been run inside the Godot editor in this environment. The first Godot launch is therefore the integration test. If a clip fails to load, check that its FBX import type is Animation Library and review the Output panel for the warning naming that file.
