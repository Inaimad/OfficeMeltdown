class_name Dialogues
## Conversation trees. A tree is {node_id: {"text": ..., "choices": [{"text", "next", "do"}]}}; "next" = "" ends the conversation,
## "do" names a quest action. Which node a conversation starts at can depend on the mission (see start_node).


static func start_node(npc_id: String) -> String:
	if npc_id == "guard":
		if Quest.stage == Quest.Stage.TALK_TO_GUARD:
			return "start"
		return "after" if Quest.stage != Quest.Stage.DONE else "done"
	return "start"


static func run_action(action: String) -> void:
	match action:
		"give_card":
			Quest.give_card()


static func tree(npc_id: String) -> Dictionary:
	match npc_id:
		"guard":
			return _guard()
		"reception":
			return _reception()
		"programmer":
			return _programmer()
	return _worker()


static func _c(text: String, next := "", action := "") -> Dictionary:
	return {"text": text, "next": next, "do": action}


static func _guard() -> Dictionary:
	return {
		"start": {"text": "Halt. Name, floor and purpose of visit. In that order.", "choices": [
			_c("I'm the new hire. First day.", "newhire"),
			_c("I work here. Let me through.", "nowork"),
			_c("[Say nothing and stare at him]", "stare"),
		]},
		"newhire": {"text": "New hire. Of course. Nobody ever tells me anything. Do you have an access card?", "choices": [
			_c("No. That's why I'm talking to you.", "policy"),
			_c("I think HR was supposed to bring it.", "hr"),
		]},
		"hr": {"text": "HR left at noon. HR leaves at noon every day. Even on weekends, somehow.", "choices": [
			_c("So... can you give me a card?", "policy"),
			_c("I'll wait for HR, then.", ""),
		]},
		"nowork": {"text": "Everybody says that. Last week it was a fire inspector. Before that, a man with a very large pizza.", "choices": [
			_c("Okay, honestly: I'm the new hire.", "newhire"),
			_c("Was the pizza good?", "pizza"),
		]},
		"pizza": {"text": "...It was. Don't tell anyone. Now: are you the new hire or the pizza?", "choices": [
			_c("The new hire.", "newhire"),
		]},
		"stare": {"text": "...I can do this all day. I've been doing this for eleven years.", "choices": [
			_c("Okay, okay. I'm the new hire.", "newhire"),
			_c("[Keep staring]", "stare2"),
		]},
		"stare2": {"text": "...", "choices": [
			_c("[Keep staring]", "stare3"),
			_c("Fine. I'm the new hire.", "newhire"),
		]},
		"stare3": {"text": "Fine. FINE. Eleven years and nobody ever stared back. Here, take a card. And never speak of this.", "choices": [
			_c("[Take the card]", "card", "give_card"),
		]},
		"policy": {"text": "Policy says I need a name. Policy says I need a signature. Policy does not say I have to like it. Name?", "choices": [
			_c("Kowalski. Jan Kowalski.", "sign"),
			_c("Put 'Anonymous'.", "anon"),
			_c("What if I just ask nicely?", "nicely"),
		]},
		"anon": {"text": "'Anonymous.' Sure. I'll put it right next to 'Mickey Mouse' and 'Ferdydurke'. Real name, please.", "choices": [
			_c("Kowalski. Jan Kowalski.", "sign"),
		]},
		"nicely": {"text": "Nicely? ...Nobody has ever asked nicely. Alright. Sign here. And here. And initial here.", "choices": [
			_c("[Sign three forms]", "sign"),
		]},
		"sign": {"text": "Kowalski... Kowalski... Yes, you're on the list. Under 'Miscellaneous'. Here is your card.", "choices": [
			_c("[Take the card]", "card", "give_card"),
		]},
		"card": {"text": "It opens the lifts. Your desk is on the open-space floor, east wing, back row: the one with a cactus and a pink sticky note. Don't poke the programmers, they bite.", "choices": [
			_c("Thanks. Where can I get coffee?", "coffee"),
			_c("Thanks. Bye.", ""),
		]},
		"coffee": {"text": "The canteen, down the corridor to the left. The machine on the left makes coffee. The one on the right makes... something else.", "choices": [
			_c("Noted.", ""),
		]},
		"after": {"text": "Back already? The card opens the lifts. Open space, east wing, back row, cactus, pink note.", "choices": [
			_c("Remind me what I'm supposed to do.", "remind"),
			_c("Where's the coffee again?", "coffee"),
			_c("Nothing. Bye.", ""),
		]},
		"remind": {"text": "Go up. Find your desk. Press E on it and do your job. It's called 'work'. Look it up.", "choices": [
			_c("Right. Thanks.", ""),
		]},
		"done": {"text": "You look... different. Are your eyes supposed to be that colour?", "choices": [
			_c("Everything is fine.", ""),
			_c("Have you ever thought about thrones?", "thrones"),
		]},
		"thrones": {"text": "...I'm going to go and check the cameras. Please leave.", "choices": [
			_c("[Leave]", ""),
		]},
	}


static func _reception() -> Dictionary:
	return {
		"start": {"text": "Welcome to Meltdown Industries! Please take a visitor sticker. Or don't. Nobody does.", "choices": [
			_c("I'm new here. Where do I go?", "where"),
			_c("Is it always this loud?", "loud"),
			_c("Who's the guy in the cap?", "guard"),
		]},
		"where": {"text": "Security first - he hands out the access cards. Then the lifts, then the Open Space, then your desk. Then work. Then... well, you'll see.", "choices": [
			_c("That last part worries me.", "worry"),
			_c("Thanks.", ""),
		]},
		"worry": {"text": "It worries everyone. That's what the coffee is for.", "choices": [_c("Fair enough.", "")]},
		"loud": {"text": "That's the sound of productivity. Or the copier. Honestly, it's hard to tell.", "choices": [_c("Right.", "")]},
		"guard": {"text": "Eleven years on the same chair. Don't make eye contact. Whatever you do, don't stare.", "choices": [
			_c("Why not?", "why"),
			_c("Good advice.", ""),
		]},
		"why": {"text": "He cracks. Last time it cost us a fire inspector.", "choices": [_c("[Back away slowly]", "")]},
	}


static func _programmer() -> Dictionary:
	return {
		"start": {"text": "Don't talk to me. I'm in the zone.", "choices": [
			_c("What are you working on?", "project"),
			_c("Nice T-shirt.", "shirt"),
			_c("[Leave him in the zone]", ""),
		]},
		"project": {"text": "A microservice that sends an email to another microservice that sends an email to me. It works on my machine.", "choices": [
			_c("Have you tried turning it off and on again?", "turn"),
			_c("Why?", "why"),
		]},
		"turn": {"text": "...You just broke my concentration. And possibly my Jenkins.", "choices": [_c("Sorry.", "")]},
		"why": {"text": "WHY? Because it's in the ticket. The ticket is from 2019. The ticket has seven sub-tickets. They are all mine.", "choices": [
			_c("I'll leave you to it.", ""),
		]},
		"shirt": {"text": "Thanks. Merge conflicts taught me to wear my feelings on my chest.", "choices": [
			_c("Deep.", ""),
			_c("Do you ever leave this chair?", "chair"),
		]},
		"chair": {"text": "Leave? And lose my cache? Be serious.", "choices": [_c("[Nod and back away]", "")]},
	}


static func _worker() -> Dictionary:
	return {
		"start": {"text": "Oh. Hi. Are you from the audit?", "choices": [
			_c("No, I'm new.", "new"),
			_c("Maybe. Why?", "audit"),
			_c("How's work?", "work"),
		]},
		"new": {"text": "New! Welcome to the Open Space. Rule one: never take the last coffee. Rule two: there is no rule two, but also don't.", "choices": [
			_c("Where can I get coffee, then?", "coffee"),
			_c("Anything else I should know?", "advice"),
			_c("Bye.", ""),
		]},
		"coffee": {"text": "The canteen, off the corridor by the lobby. The left machine makes coffee, the right one makes something else.", "choices": [_c("Thanks.", "")]},
		"advice": {"text": "Don't press the red button in the server room. Don't read the CEO's calendar. And never, ever reply-all.", "choices": [
			_c("What happens if I reply-all?", "replyall"),
			_c("Got it.", ""),
		]},
		"replyall": {"text": "Karen from accounting happens. Four hundred replies of 'Please remove me from this list'.", "choices": [_c("Terrifying.", "")]},
		"audit": {"text": "Then forget everything I said. The numbers are fine. The numbers have always been fine.", "choices": [
			_c("I'll be watching.", "sweat"),
			_c("Relax, I'm joking.", ""),
		]},
		"sweat": {"text": "(He starts sweating.) The spreadsheet balances. Mostly. Look, it balances on Tuesdays.", "choices": [_c("[Leave him to it]", "")]},
		"work": {"text": "Good. Great. Fantastic. Please don't ask me for the status.", "choices": [
			_c("What's the status?", "status"),
			_c("Okay, okay.", ""),
		]},
		"status": {"text": "It's in progress. It's been in progress since March.", "choices": [_c("Of course it has.", "")]},
	}
