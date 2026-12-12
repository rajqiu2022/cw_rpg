extends "res://scripts/autoload/quest_rewards_runtime.gd"


func accept(qid: StringName) -> bool:
	return PlatformBridge.is_quest_allowed(qid) and super.accept(qid)


func complete(qid: StringName) -> bool:
	return PlatformBridge.is_quest_allowed(qid) and super.complete(qid)
