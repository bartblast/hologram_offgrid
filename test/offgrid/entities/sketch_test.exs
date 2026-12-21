defmodule Offgrid.Entities.SketchTest do
  # Each test sees only its own rows, rolled back when it ends.
  use Hologram.Test.DatabaseCase, async: true

  import Offgrid.Entities.Sketch, only: [new: 1]
  import Offgrid.FeatureHelpers, only: [create_trip: 1, create_user: 2, unique: 1]

  alias Hologram.Auth
  alias Hologram.Entity
  alias Offgrid.Entities.Sketch

  @author_id "035EiLnRb6cLNoFi4rm91W"
  @path "M135.7681,-35.0116 L139.6503,-35.6762"
  @trip_id "035EiLou9oiLKXeepHhpcl"

  describe "Auth.can?/3" do
    setup do
      [
        trip: create_trip(unique("japan")),
        user: create_user("Nora Vale", "#{unique("nora")}@offgrid.test")
      ]
    end

    test "lets a member draw on their trip", %{trip: trip, user: user} do
      :ok = Auth.grant_role(user, :member, trip)

      sketch = new(author_id: user.id, color: "#ff2d55", path: @path, trip_id: trip.id)

      assert Auth.can?(user, :create, sketch)
    end

    test "refuses somebody with no role on the trip", %{trip: trip, user: user} do
      sketch = new(author_id: user.id, color: "#ff2d55", path: @path, trip_id: trip.id)

      refute Auth.can?(user, :create, sketch)
    end

    test "refuses a member drawing in somebody else's name", %{trip: trip, user: user} do
      :ok = Auth.grant_role(user, :member, trip)
      other = create_user("Tom Reyes", "#{unique("tom")}@offgrid.test")

      sketch = new(author_id: other.id, color: "#ff2d55", path: @path, trip_id: trip.id)

      refute Auth.can?(user, :create, sketch)
    end
  end

  describe "Entity.validate/1" do
    test "accepts a complete sketch" do
      sketch = new(author_id: @author_id, color: "#ff2d55", path: @path, trip_id: @trip_id)

      assert Entity.validate(sketch) == :ok
    end

    test "refuses a stroke with no path" do
      sketch = new(author_id: @author_id, color: "#ff2d55", trip_id: @trip_id)

      assert Entity.validate(sketch) == {:error, %{path: [:required]}}
    end

    test "refuses a stroke with no colour" do
      sketch = new(author_id: @author_id, path: @path, trip_id: @trip_id)

      assert Entity.validate(sketch) == {:error, %{color: [:required]}}
    end

    test "refuses a stroke with no author" do
      sketch = new(color: "#ff2d55", path: @path, trip_id: @trip_id)

      assert Entity.validate(sketch) == {:error, %{author_id: [:required]}}
    end

    test "refuses a stroke on no trip" do
      sketch = new(author_id: @author_id, color: "#ff2d55", path: @path)

      assert Entity.validate(sketch) == {:error, %{trip_id: [:required]}}
    end
  end

  describe "new/1" do
    test "holds the stroke as it was given" do
      sketch = new(author_id: @author_id, color: "#ff2d55", path: @path, trip_id: @trip_id)

      assert %Sketch{
               author_id: @author_id,
               color: "#ff2d55",
               path: @path,
               trip_id: @trip_id,
               created_at: nil,
               updated_at: nil
             } = sketch

      assert is_binary(sketch.id)
    end
  end
end
