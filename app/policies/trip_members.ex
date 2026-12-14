defmodule Offgrid.Policies.TripMembers do
  @moduledoc """
  The rules for anything that belongs to a trip: whoever is on the trip may read, create,
  update and delete it. An entity taking this policy on must have a `trip` relationship.

  `to: {:member, trip}` asks whether the actor holds the member role on the referenced trip,
  and organizers count because their role extends member. `via: trip` would not work: it asks
  the trip about the same operation, and the trip lets everyone create, so anyone could create
  on any trip, while deleting would be left to organizers.

  An update line checks the trip as stored, before the change, so `to:` alone would let a
  member point the entity at a trip they aren't on. `has_role(:member, new(trip))` checks the
  trip the update leaves it on as well, which is the stored one when the trip doesn't change.
  That check counts only a member role on that one trip, so a member grant on every trip at
  once, which the app never makes, doesn't cover updates.
  """

  use Hologram.Policy

  allow :create, to: {:member, trip}
  allow :delete, to: {:member, trip}
  allow :read, to: {:member, trip}
  allow :update, to: {:member, trip}, when: has_role(:member, new(trip))
end
