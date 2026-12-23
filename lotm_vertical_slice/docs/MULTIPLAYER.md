# Multiplayer & Co-Op (Alpha)

> **Status:** Online co-op is currently **Alpha** (LAN and direct IP/port-forward). Automated in-process replication tests verify `MultiplayerSpawner` + `MultiplayerSynchronizer` state replication and server-authoritative combat/world-edit rejection.

## Architecture (v1.8.0+)

- **Replication:** `OnlineCrossplayAndMobileSystem` (`scripts/core/online_crossplay.gd`) mounts a `MultiplayerSpawner` (`PlayerSpawner`) targeting a `ReplicatedPlayers` root node. Each authenticated peer receives a `NetworkedPlayerProxy` (`scripts/net/networked_player_proxy.gd`) carrying a `MultiplayerSynchronizer` (`SceneReplicationConfig` syncing `synced_position`, `synced_yaw`, `synced_anim_state`, and `display_name`) with smooth client-side interpolation.
- **Server Authority:** The host (`peer_id == 1`) validates all combat actions and world edits via RPCs with per-peer cooldowns, monotonic nonces, distance/speed sanity clamps, room-code admission, and mute/block/report moderation.

## Hosting & Joining (LAN / Direct IP)

1. **Host:** Open **Multiplayer / Co-Op → Host Session** (default port `9050` UDP for ENet or WebSocket for mobile cross-play). Share the generated `TAROS-...` room code and your LAN IP (or public IP with UDP/TCP port `9050` forwarded on your router).
2. **Join:** Open **Multiplayer / Co-Op → Join Session**, enter the host URL/IP and room code, and press **Join**.
3. **NAT / Firewall:** On Windows/Linux/macOS firewalls, allow inbound connections on port `9050` for the host machine. Relay / UPnP hole-punching is planned for a future beta release.
