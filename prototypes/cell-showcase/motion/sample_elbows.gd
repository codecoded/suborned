extends SceneTree
func _initialize(): call_deferred("sample")

func sample():
    var stage=load("res://docket/stage.tscn").instantiate()
    root.add_child(stage)
    var cast=stage.cast
    var actors=[cast.fixer,cast.clerk,cast.porter,cast.driver]
    var output=FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE)
    for actor in actors: actor.arms.recording=true
    for frame in roundi(cast.LENGTH*30.)+1:
        cast.show(frame/30.)
        for actor in actors:
            for side in ["Left","Right"]:
                output.store_buffer(actor.arms.sample_input(side).to_byte_array())
    quit()
