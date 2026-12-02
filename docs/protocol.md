# Wire protocol v1

Addon messages with prefix `CDBazaar`, sent as `WHISPER` only. One message is one addon message of at most 255 bytes:

```
TYPE|version|field1|field2|...
```

- Empty field = absent. `|` inside a value is written `~p`, `~` is written `~t`.
- Numbers are decimal. Prices are integer copper. Times are server epoch seconds (`GetServerTime()`).
- Booleans are `1` / `0`.
- Readers ignore fields they don't know, so new fields go at the end. A breaking change bumps the version.

| Type | Fields | Sent when |
|---|---|---|
| `HELLO` | `cacheHash`, `count` | after login or a new offer, to players seen in the presence channel |
| `LIST` | `owner`, `cd`, `price`, `bundle`, `nextReady`, `slotsFree`, `expires`, `share` | in answer to a `HELLO` with a different hash |
| `REQ` | `buyer`, `owner`, `cd`, `slots` | a buyer asks a seller for slots |
| `OFFER` | `booking`, `owner`, `buyer`, `cd`, `slots`, `price`, `first` | the seller proposes a booking |
| `ACCEPT` | `booking` | the buyer accepts |
| `CANCEL` | `booking`, `reason` | either party cancels |
| `DELIVERED` | `booking`, `slot` | the seller mailed one slot's result |

`owner` and `buyer` are `Name-Realm`. `cd` is an id from `Cooldowns.lua`. `cacheHash` is a djb2 hash over the sorted listing ids with their `nextReady` and price.

Limits to respect: 255 bytes per message, 16-character prefix, about 10 messages in a burst per prefix then 1 per second. `Comm.lua` sends at most one queued message per 1.1 s.
