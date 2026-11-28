extends Node

signal currency_changed(new_amount: float)
signal party_changed

const MAX_PARTY_SIZE := 4

var roster: Array[HeroData] = [] # every hero the player owns
var party: Array[HeroData] = [] # selected heroes, index 0 = front
var currency: float = 0.0
var income_per_second: float = 1.0
var is_scrolling: bool = true


func _ready() -> void:
	var knight: HeroData = load("res://data/heroes/knight.tres")
	roster = [knight]
	party = [knight]


func _process(delta: float) -> void:
	add_currency(income_per_second * delta)


func set_party(new_party: Array[HeroData]) -> void:
	party = new_party.slice(0, MAX_PARTY_SIZE)
	party_changed.emit()


func add_currency(amount: float) -> void:
	currency += amount
	currency_changed.emit(currency)
