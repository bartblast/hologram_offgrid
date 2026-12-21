defmodule Offgrid.Components.MapSurfaceTest do
  # Each test sees only its own rows, rolled back when it ends.
  use Hologram.Test.DatabaseCase, async: true

  import Offgrid.FeatureHelpers

  alias Hologram.Auth
  alias Hologram.Server
  alias Hologram.Server.Broadcast
  alias Offgrid.Components.MapSurface

  setup do
    trip = create_trip(unique("japan"))
    user = create_user("Nora Vale", "#{unique("nora")}@offgrid.test")

    :ok = Auth.grant_role(user, :member, trip)

    [server: %Server{session_id: "nora-session", user_id: user.id}, trip: trip, user: user]
  end

  describe "command/3" do
    test "moves the signed-in member's cursor, not the one the params name", context do
      params = %{id: "forged", initials: "XX", trip_id: context.trip.id, x: 10.0, y: 20.0}

      assert %Server{broadcasts: [%Broadcast{params: broadcast}]} =
               MapSurface.command(:cursor, params, context.server)

      assert {broadcast[:id], broadcast[:initials]} == {context.user.id, "NV"}
    end
  end
end
