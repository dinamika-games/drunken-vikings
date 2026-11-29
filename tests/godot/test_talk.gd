extends SceneTree

## Check the screen of the card "Talk" in a port (see PortScreens): a villager
## tells the news, with a painted face (a woman with braids, a man without),
## and the screen keeps all the contracts of a screen of choices (see
## end2end/contracts.gd, whose checks we reuse).
##
## $GODOT --headless --path . --script tests/godot/test_talk.gd -- --no-camera

const Contracts := preload("res://tests/godot/end2end/contracts.gd")

## Talk this many times, so that both villagers speak (each half the time).
const TALKS := 40

## The saves of the test, apart from the journeys of the players.
const DIRECTORY := "user://test_talk"

var _failures := 0


func _initialize() -> void:
    _run.call_deferred()


func _check(ok: bool, what: String) -> void:
    if not ok:
        _failures += 1
        print("FAIL: " + what)


func _run() -> void:
    var state: Node = root.get_node("/root/GameState")
    _check(state.error == "", "the data loads: " + state.error)
    state.saves_dir = DIRECTORY
    state.settings_path = DIRECTORY + "/settings.cfg"
    state.save_path = DIRECTORY + "/voyage.json"
    DirAccess.remove_absolute(state.save_path)
    state.new_voyage()

    # NOTE: The test hears nothing: the sounds would stay with the audio
    # server at exit.
    root.get_node("/root/AudioService")._muted = true
    var world: Node = load("res://scenes/world/world.tscn").instantiate()
    root.add_child(world)
    world.process_mode = Node.PROCESS_MODE_DISABLED

    var contracts := Contracts.new()
    contracts.restart(state.day)
    var seen := {}
    for i in range(TALKS):
        world._dock("market")
        world._screens._rng.seed = i
        world._screens._talk()
        var panel: ChoicePanel = world._panel
        contracts.check_screen(panel)
        var picture := str(panel.face.get("picture", ""))
        var braids := bool(panel.face.get("braids", false))
        _check(
            picture == ("villager_woman" if braids else "villager_man"),
            (
                (
                    "the villager who talks shows the face which matches the braids "
                    + "(braids %s, picture '%s')"
                )
                % [braids, picture]
            )
        )
        _check(panel.text != "", "the villager tells some news")
        seen[picture] = true
    for violation in contracts.violations():
        _check(false, violation)
    for picture in ["villager_woman", "villager_man"]:
        _check(seen.has(picture), "the villager %s talks now and then" % picture)

    world.free()
    root.get_node("/root/AudioService").silence()
    DirAccess.remove_absolute(state.save_path)
    DirAccess.remove_absolute(state.settings_path)
    DirAccess.remove_absolute(DIRECTORY)
    print("PASS test_talk" if _failures == 0 else "FAIL test_talk (%d)" % _failures)
    quit(0 if _failures == 0 else 1)
