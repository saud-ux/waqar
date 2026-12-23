# D242: what the apps do (iPhone and Android, the same rules)

Server: docs/backend/app-config/2026-12-23-live-and-sounds-D242.sql (applied). Project https://oirphxkoynjmqwaloexa.supabase.co,
public key = the publishable key the apps already use for app_config / feedback.

## 1. Live changes while the app is open
- While the app is in the foreground, keep one WebSocket to
  `wss://oirphxkoynjmqwaloexa.supabase.co/realtime/v1/websocket?apikey=<KEY>&vsn=1.0.0`
- On open send (one text frame):
  `{"topic":"realtime:waqar-live","event":"phx_join","ref":"1","payload":{"config":{"broadcast":{"self":false},"presence":{"key":""},"postgres_changes":[{"event":"*","schema":"public","table":"app_config"},{"event":"*","schema":"public","table":"home_backgrounds"},{"event":"*","schema":"public","table":"share_backgrounds"}]},"access_token":"<KEY>"}}`
- Every 25 s send `{"topic":"phoenix","event":"heartbeat","payload":{},"ref":"<n>"}`.
- A frame with `"event":"postgres_changes"` names the table in `payload.data.table`. Wait 1 s (more changes often follow
  one «انشر»), then read that table again the normal way (app_config → the D240 reader; home_backgrounds → the D223
  reader; share_backgrounds → the D186 reader), ignoring the 10-minute pause. Do not trust the frame's row data.
- On close or error: reconnect after 2, 4, 8 … up to 60 s while still in the foreground. Leave it closed in the background.
- Every return to the foreground reads app_config again (the 10-minute pause becomes 15 s).
- What changes must show at once, without the person leaving the page and without losing where they are (no
  navigation reset): «يومك» order and hiding, the announcement, the feature switches, the words (tr()), the Home photo,
  the share backgrounds list, the adhan sounds list.
- Checked by hand on Dec 23: join reply `phx_reply` status ok, then a `system` "Subscribed to PostgreSQL", then a
  change arrives about 1 s after the write.

## 2. New key `adhan_sounds` (see the SQL file for the exact shape)
- Read it with the other D240 keys, each key alone; a bad value leaves the app's own list.
- Built-in ids: "first", "second", "system" (the existing two clips and the system sound). New ids: ^[a-z0-9-]{1,40}$
  with "file" (^[A-Za-z0-9._-]{1,80}\.wav$) and "seconds" (0 < s <= 30). name <= 40 chars. hidden true = left out.
  Listed first in the listed order, the built-ins not listed after in the app's order; at most 12.
- Download each new file (https …/storage/v1/object/public/adhan-sounds/<file>, at most 3 MB, must start with "RIFF"
  and "WAVE") in the background; delete files no longer listed. A sound shows in the list only once its file is on
  the phone.
- iPhone: save in Library/Sounds/<file> so UNNotificationSound(named: <file>) plays it; the preview player plays the same file.
- Android: on Android the sound belongs to the channel, so each new sound gets its own channel
  `adhan.remote.<file without .wav>` with that file as its sound (made readable to the system, e.g. FileProvider +
  grantUriPermission to com.android.systemui, or MediaStore); delete channels of removed sounds. Must be tried on a phone.
- The person's choice is stored by id. If the chosen sound is hidden, removed or not downloaded yet, notices use "first"
  until it is ready; the choice itself is kept. After a sound list change, reschedule the adhan notices so they use the
  right sound.
