defmodule Offgrid.Pages.TripPageTest do
  # Each test sees only its own rows, rolled back when it ends.
  use Hologram.Test.DatabaseCase, async: true

  import Offgrid.FeatureHelpers

  alias Hologram.Auth
  alias Hologram.Server
  alias Hologram.Server.Broadcast
  alias Offgrid.Pages.TripPage

  setup do
    trip = create_trip(unique("japan"))
    user = create_user("Nora Vale", "#{unique("nora")}@offgrid.test")

    :ok = Auth.grant_role(user, :member, trip)

    [server: %Server{session_id: "nora-session", user_id: user.id}, trip: trip, user: user]
  end

  describe "command/3" do
    test "announces the signed-in member, not the one the params name", context do
      params = whereabouts(context.trip, id: "forged", initials: "XX")

      assert sender(TripPage.command(:announce, params, context.server)) ==
               {context.user.id, "NV"}
    end

    test "answers as the signed-in member, not the one the params name", context do
      params = whereabouts(context.trip, id: "forged", initials: "XX")

      assert sender(TripPage.command(:answer, params, context.server)) ==
               {context.user.id, "NV"}
    end

    test "tells what the signed-in member has open, not the one the params name", context do
      params = whereabouts(context.trip, id: "forged", initials: "XX")

      assert sender(TripPage.command(:editing, params, context.server)) ==
               {context.user.id, "NV"}
    end
  end

  defp sender(%Server{broadcasts: [%Broadcast{params: params}]}) do
    {params[:id], params[:initials]}
  end

  defp whereabouts(trip, forged) do
    Map.merge(%{field: nil, seq: 1, stop_id: nil, trip_id: trip.id}, Map.new(forged))
  end
end
