-- SPDX-License-Identifier: GPL-2.0-or-later
-- iceland-device (0.28.53-32): "audio becoming noisy" for the OnePlus Pad 4.
--
-- When wired headphones go away the music must not carry on out of the
-- speakers. WirePlumber's own linking/mpris-pause.lua (linking.pause-playback)
-- already pauses the MPRIS players of a sink node that disappears (Bluetooth
-- and USB headphones). A headset on the tablet's own card is a route of the
-- same card instead: unplugging it switches the route, the sink stays, and
-- nothing pauses. This script covers that case:
--   * it watches the Output routes of every audio device whose name or
--     description says headphone / headset;
--   * when such a route goes from available "yes" to "no", it mutes the
--     application playback streams for NOISY_MUTE_MS (notifications, alarms,
--     calls and accessibility are left alone), asks every MPRIS player to
--     pause, and then restores the mute state it changed;
--   * headphones coming back inside the window end the mute at once.
-- Off: wpctl settings iceland.noisy false (or remove 66-iceland-noisy.conf).
--
-- Idea from Android's ACTION_AUDIO_BECOMING_NOISY and the approach in
-- Reixo0/nx809j-mainline (alarm-routing script; re-implemented here for
-- routes on one card, no code taken).

cutils = require ("common-utils")
log = Log.open_topic ("s-iceland-noisy")

NOISY_MUTE_MS = 1500
SKIP_ROLES = {
  event = true, notification = true, alarm = true, phone = true,
  communication = true, accessibility = true,
}

-- [device bound-id] = { [route name] = available }
route_state = {}
-- [node bound-id] = true for the streams this script muted
muted_by_us = {}
generation = 0

function enabled ()
  local s = Settings.get ("iceland.noisy")
  if s == nil then
    return true
  end
  return s:parse () ~= false
end

function isHeadphoneRoute (route)
  local text = string.lower ((route.name or "") .. " " .. (route.description or ""))
  return text:find ("headphone", 1, true) ~= nil or text:find ("headset", 1, true) ~= nil
end

-- Returns the description of a headphone route that was available and no
-- longer is, or nil; "back" is true when one became available again.
function scanRoutes (device)
  local id = device ["bound-id"]
  local prev = route_state [id] or {}
  local now = {}
  local lost, back = nil, false

  for p in device:iterate_params ("EnumRoute") do
    local route = cutils.parseParam (p, "EnumRoute")
    if route and route.direction == "Output" and isHeadphoneRoute (route) then
      local name = route.name or tostring (route.index)
      now [name] = route.available
      if prev [name] == "yes" and route.available == "no" then
        lost = route.description or name
      elseif prev [name] == "no" and route.available == "yes" then
        back = true
      end
    end
  end

  route_state [id] = now
  return lost, back
end

function isMuted (node)
  for p in node:iterate_params ("Props") do
    local props = cutils.parseParam (p, "Props")
    if props and props.mute then
      return true
    end
  end
  return false
end

function setMute (node, on)
  node:set_param ("Props", Pod.Object {
    "Spa:Pod:Object:Param:Props", "Props",
    mute = on,
  })
end

function muteAppStreams ()
  local om = cutils.get_object_manager ("node")
  for node in om:iterate { type = "node",
      Constraint { "media.class", "=", "Stream/Output/Audio" } } do
    local props = node.properties
    local role = string.lower (props ["media.role"] or "")
    local id = node ["bound-id"]
    -- filter-chain / loopback halves carry a link group: never touch those
    if props ["node.link-group"] == nil and not SKIP_ROLES [role]
        and not muted_by_us [id] and not isMuted (node) then
      setMute (node, true)
      muted_by_us [id] = true
    end
  end
end

function restoreStreams ()
  local om = cutils.get_object_manager ("node")
  for id in pairs (muted_by_us) do
    local node = om:lookup { type = "node",
        Constraint { "bound-id", "=", id, type = "gobject" } }
    if node then
      setMute (node, false)
    end
  end
  muted_by_us = {}
end

function pausePlayers (why)
  local mpris = Plugin.find ("mpris")
  if not mpris then
    log:info ("no mpris plugin: streams muted only")
    return
  end
  for _, player in ipairs (mpris:call ("get-players")) do
    log:info (string.format ("%s: pausing %s", why, tostring (player ["name"])))
    mpris:call ("pause", player ["name"])
  end
end

function becomingNoisy (why)
  generation = generation + 1
  local gen = generation
  muteAppStreams ()
  pausePlayers (why)
  Core.timeout_add (NOISY_MUTE_MS, function ()
    if gen == generation then
      restoreStreams ()
    end
    return false
  end)
end

SimpleEventHook {
  name = "iceland/noisy-routes",
  -- reads only the EnumRoute availability the device reports, so it needs
  -- no ordering against the route policy hooks
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "device-params-changed" },
      Constraint { "event.subject.param-id", "=", "EnumRoute" },
    },
  },
  execute = function (event)
    local device = event:get_subject ()
    if device.properties ["media.class"] ~= "Audio/Device" then
      return
    end
    local lost, back = scanRoutes (device)
    if not enabled () then
      return
    end
    if lost then
      becomingNoisy ("headphones unplugged (" .. lost .. ")")
    elseif back and next (muted_by_us) ~= nil then
      generation = generation + 1
      restoreStreams ()
    end
  end
}:register ()
