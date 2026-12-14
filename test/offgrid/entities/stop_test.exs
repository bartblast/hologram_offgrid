defmodule Offgrid.Entities.StopTest do
  # Each test sees only its own rows, rolled back when it ends.
  use Hologram.Test.DatabaseCase, async: true

  import Offgrid.Entities.Stop, only: [new: 1]
  import Offgrid.FeatureHelpers, only: [create_trip: 1, create_user: 2, unique: 1]

  alias Hologram.Auth
  alias Hologram.DB
  alias Hologram.Entity
  alias Offgrid.Entities.Stop
  alias Offgrid.Entities.Trip

  @trip_id "035EiLoAjQkdyf7MaSTYMe"

  describe "Auth.can?/3" do
    setup do
      [
        trip: create_trip(unique("japan")),
        user: create_user("Nora Vale", "#{unique("nora")}@offgrid.test")
      ]
    end

    test "lets a member do anything to a stop on their trip", %{trip: trip, user: user} do
      :ok = Auth.grant_role(user, :member, trip)

      stop = new(date: ~D[2026-03-30], name: "Ryokan", trip_id: trip.id)

      assert Auth.can?(user, :create, stop)
      assert Auth.can?(user, :read, stop)
      assert Auth.can?(user, :update, stop)
      assert Auth.can?(user, :delete, stop)
    end

    test "refuses somebody with no role on the trip", %{trip: trip, user: user} do
      stop = new(date: ~D[2026-03-30], name: "Ryokan", trip_id: trip.id)

      refute Auth.can?(user, :create, stop)
    end

    test "lets a member move a stop only into another trip they are on", %{trip: trip, user: user} do
      :ok = Auth.grant_role(user, :member, trip)

      other =
        [
          basemap_id: trip.basemap_id,
          ends_on: ~D[2026-08-14],
          name: "Iceland, ring road",
          starts_on: ~D[2026-08-01]
        ]
        |> Trip.new()
        |> DB.create!()

      stop =
        [date: ~D[2026-03-30], name: "Ryokan", trip_id: trip.id]
        |> new()
        |> DB.create!()

      refute Auth.can?(user, :update, stop, trip_id: other.id)
      assert Auth.can?(user, :update, stop, name: "Onsen")

      :ok = Auth.grant_role(user, :member, other)

      assert Auth.can?(user, :update, stop, trip_id: other.id)
    end

    # An organizer's role extends the member's, so the member rules reach organizers too.
    test "lets an organizer do anything to a stop on their trip", %{trip: trip, user: user} do
      :ok = Auth.grant_role(user, :organizer, trip)

      stop = new(date: ~D[2026-03-30], name: "Ryokan", trip_id: trip.id)

      assert Auth.can?(user, :create, stop)
      assert Auth.can?(user, :read, stop)
      assert Auth.can?(user, :update, stop)
      assert Auth.can?(user, :delete, stop)
    end
  end

  describe "Entity.validate/1" do
    test "accepts a complete stop" do
      stop = new(date: ~D[2026-03-30], name: "Ryokan", time: ~T[11:00:00], trip_id: @trip_id)

      assert Entity.validate(stop) == :ok
    end

    test "refuses a missing name" do
      stop = new(date: ~D[2026-03-30], trip_id: @trip_id)

      assert Entity.validate(stop) == {:error, %{name: [:required]}}
    end

    test "refuses a time that is not a time" do
      stop = new(date: ~D[2026-03-30], name: "Ryokan", time: "11:00", trip_id: @trip_id)

      assert Entity.validate(stop) == {:error, %{time: [{:type, :time}]}}
    end

    test "refuses a stop with no trip" do
      stop = new(date: ~D[2026-03-30], name: "Ryokan")

      assert Entity.validate(stop) == {:error, %{trip_id: [:required]}}
    end
  end

  describe "new/1" do
    test "applies defaults to absent optional attributes" do
      stop = new(date: ~D[2026-03-30], name: "Ryokan")

      assert %Stop{
               date: ~D[2026-03-30],
               description: nil,
               lat: nil,
               lng: nil,
               name: "Ryokan",
               time: nil,
               created_at: nil,
               updated_at: nil
             } = stop

      assert is_binary(stop.id)
    end

    test "holds a time of day" do
      stop = new(date: ~D[2026-03-30], name: "Ryokan", time: ~T[11:00:00])

      assert stop.time == ~T[11:00:00]
    end
  end
end
