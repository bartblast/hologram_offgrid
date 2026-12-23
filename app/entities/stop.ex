defmodule Offgrid.Entities.Stop do
  @moduledoc """
  A place on a trip's itinerary. Its rules come from `Offgrid.Policies.TripMembers`: whoever is
  on the trip may do anything to its stops.
  """

  use Hologram.Entity

  alias Offgrid.Entities.Trip
  alias Offgrid.Policies.TripMembers

  attribute :date, :date
  attribute :description, :string, optional: true
  attribute :lat, :float, optional: true
  attribute :lng, :float, optional: true
  attribute :name, :string
  attribute :time, :time, optional: true

  relationship :trip, Trip

  policy TripMembers

  @typedoc """
  What is being typed into a stop's name or description: the text as it is in the input, the
  stop and the field it belongs to, whether it's saved yet, and what the last save was refused
  for.
  """
  @type typed :: %{
          error: String.t() | nil,
          field: :description | :name,
          saved: boolean,
          stop_id: String.t(),
          value: String.t()
        }

  @doc """
  Returns the value to store for the text typed into the given field.

  An emptied description is a stop without one. An empty name stays empty, so the write is
  refused and the field can say why.
  """
  @spec typed_value(atom, String.t()) :: String.t() | nil
  def typed_value(:description, ""), do: nil

  def typed_value(_field, value), do: value

  @doc """
  Returns the stop as it reads while somebody types over its name or description, for the places
  that show the text before it's saved.

  Text that is saved, or typed into another stop, changes nothing, and neither does an empty
  name, which can't be saved.
  """
  @spec with_typed(t, typed | nil) :: t
  def with_typed(stop, %{field: :name, value: ""}), do: stop

  def with_typed(%{id: id} = stop, %{field: field, saved: false, stop_id: id, value: value}) do
    Map.put(stop, field, typed_value(field, value))
  end

  def with_typed(stop, _typed), do: stop
end
