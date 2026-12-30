# DUSTOFF

Bring them home. Fly rescue helicopters through 25 missions across five theaters, solo or in local split screen.

## Play

Open `project.godot` in Godot 4.6.3 and press F5. Choose **Campaign → First Light → Launch**.

Fly right to a gold pad and land to board. Hover in blue rings to winch passengers. Touch down on the green HQ pad to unload, repair and refuel. Select **Crew** for local co-op.

| Pilot | Fly | Fire |
| --- | --- | --- |
| P1 | WASD | Space |
| P2 | Arrow keys | Enter |
| Gamepad | Stick or D-pad | A |
| Touch | Left circle | FIRE |

Press Esc, P or Start to pause. In solo play the arrow keys also control P1. In co-op a single gamepad controls P2.

## Check the game

Run these commands from the project directory. The probe flies all campaign routes and eight flight modes without saving scores.

```sh
godot --headless --import --path .
godot --headless --path . res://src/tools/DustoffProbe.tscn
```

## Credits

Inspired by early arcade rescue games and Quinn Dunki’s writing on their design. Noto Sans Condensed Black is distributed under the [SIL Open Font License](assets/fonts/Noto-LICENSE.txt).
