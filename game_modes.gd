extends RefCounted
## Numeric IDs belong to version 1 maps, snapshots and activity records.
## Reordering or translating the menu must never change these values.
enum Id { CRYSTAL = 0, CAPTURE = 1, DEFENSE = 2, TRANSPORT = 3, FREE = 4 }
const TITLES = ["水晶争夺", "城堡占点", "泡泡塔防", "建材运输", "自由世界"]
const ROUTES = {
	"task0": Id.CRYSTAL, "task1": Id.CAPTURE, "task2": Id.DEFENSE,
	"task3": Id.TRANSPORT, "task4": Id.FREE,
}
