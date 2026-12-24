# Wire protocol v1

Addon messages with prefix `CDBazaar`, sent as `WHISPER` only. One message is one addon message of at most 255 bytes:

```
TYPE^version^field1^field2^...
```

- Empty field = absent. `^` inside a value is written `~c`, `~` is written `~t`. (Not `|`: the game uses it for its own escape codes.)
- Numbers are whole and decimal. Prices are copper. Times are server epoch seconds (`GetServerTime()`).
- Booleans are `1` / `0`.
- Readers ignore fields they don't know, so new fields go at the end. A breaking change bumps the version.

## Listings

| Type | Fields | Sent when |
|---|---|---|
| `HELLO` | `cacheHash`, `count`, `reply` | comparing notes with a player who is online |
| `LIST` | `owner`, `cd`, `price`, `bundle`, `nextReady`, `slotsFree`, `expires`, `share`, `bundlePrice`, `updated` | after a `HELLO` with a different hash, or when our own offer changed |
| `UNLIST` | `cd` | the seller removed an offer |

`bundle` slots together cost `bundlePrice`. `updated` is when the seller last changed the listing. A `HELLO` with `reply` set is never answered with another `HELLO`.

## Bookings

| Type | Fields | Sender | Means |
|---|---|---|---|
| `REQ` | `mid`, `booking`, `cd`, `slots`, `price`, `note` | buyer | asks for slots; `price` is what the listing said |
| `OFFER` | `mid`, `booking`, `price`, `first` | seller | the binding total price and the first slot's time |
| `ACCEPT` | `mid`, `booking` | buyer | booked |
| `MATS` | `mid`, `booking` | buyer | mats are in the mail |
| `DELIVERED` | `mid`, `booking`, `slot` | seller | results 1 to `slot` were mailed COD |
| `RECEIVED` | `mid`, `booking` | buyer | everything arrived, done |
| `CANCEL` | `mid`, `booking`, `reason` | either | called off |
| `ACK` | `mid` | receiver | got the message with this `mid` |

The receiver always answers with `ACK`, also when it ignores the message, or it would keep coming.

Players are named `First Last`, as the game shows them; Forever names have no realm. The sender is always taken from the game, never from a field. `cd` is an id from `Cooldowns.lua`. `cacheHash` is a djb2 hash over the sorted listing ids with their `updated` time.

`Comm.lua` sends at most one queued message per 1.1 s, bookings before listings, and waits 10 s when the game says it is throttled.
