defmodule Offgrid.Queries do
  @moduledoc """
  The queries more than one component or page reads, each written once.

  A component's `derived` field calls in here, naming the props the query reads.
  """

  use Hologram.DB

  alias Hologram.Auth.RoleGrant
  alias Hologram.Query
  alias Offgrid.Entities.Stop
  alias Offgrid.Entities.Trip

  @doc """
  Returns the query for the given trip's stops in itinerary order: day, then time, then
  creation. Postgres and the client both sort nulls last, so an untimed stop ends its day.
  """
  @spec itinerary(String.t()) :: Query.t()
  def itinerary(trip_id) do
    Stop
    |> filter(trip_id == ^trip_id)
    |> sort([date, time, created_at])
  end

  @doc """
  Returns the query for the grants on the given trip, oldest first, which is the join order
  `Offgrid.MemberColor` colours people by. A nil entity id is the type-wide "member of every
  trip" grant, which counts as membership too.
  """
  @spec members(String.t()) :: Query.t()
  def members(trip_id) do
    RoleGrant
    |> filter(entity_type == Trip and entity_id in [^trip_id, nil])
    |> sort(created_at)
  end

  @doc """
  Returns the query for the given trip.
  """
  @spec trip(String.t()) :: Query.t()
  def trip(trip_id) do
    Trip
    |> filter(id == ^trip_id)
    |> one()
  end

  @doc """
  Returns the query for the given trip together with its basemap.

  The browser's first sync brings one entity type at a time, so a render can find the trip
  before its basemap. The filter on the basemap's id leaves the trip out until both are there,
  so whoever reads it never meets a trip with a nil basemap.
  """
  @spec trip_with_basemap(String.t()) :: Query.t()
  def trip_with_basemap(trip_id) do
    Trip
    |> filter(id == ^trip_id and basemap.id != nil)
    |> include(basemap)
    |> one()
  end
end
